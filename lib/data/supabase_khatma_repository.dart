import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/khatma/division_unit.dart';
import '../domain/khatma/khatma.dart';
import '../domain/khatma/khatma_scope.dart';
import '../domain/khatma/quarter_range.dart';
import 'khatma_repository.dart';

class SupabaseKhatmaRepository implements KhatmaRepository {
  SupabaseKhatmaRepository(this._client);

  final SupabaseClient _client;

  String get _me => _client.auth.currentUser!.id;

  // --- Mapping between database text values and Dart enums ---------------

  static const _units = {
    'juz': DivisionUnit.juz,
    'hizb': DivisionUnit.hizb,
    'half_hizb': DivisionUnit.halfHizb,
    'quarter': DivisionUnit.quarter,
  };
  static const _recurrences = {
    'once': Recurrence.once,
    'weekly': Recurrence.weekly,
    'monthly': Recurrence.monthly,
    'every_n_days': Recurrence.everyNDays,
  };

  static String _key<T>(Map<String, T> map, T value) =>
      map.entries.firstWhere((e) => e.value == value).key;

  static Khatma _khatma(Map<String, dynamic> r) => Khatma(
    id: r['id'] as String,
    title: r['title'] as String,
    unit: _units[r['division_unit']]!,
    joinMode: JoinMode.values.byName(r['join_mode'] as String),
    endsAt: DateTime.parse(r['ends_at'] as String).toLocal(),
    recurrence: _recurrences[r['recurrence']]!,
    recurrenceDays: r['recurrence_days'] as int?,
    round: r['round'] as int,
    inviteCode: r['invite_code'] as String,
    isActive: r['status'] == 'active',
    isCompleted: r['status'] == 'completed',
    kind: r['kind'] == 'individual' ? KhatmaKind.individual : KhatmaKind.group,
    scope: r['scope'] == 'baqarah' ? KhatmaScope.baqarah : KhatmaScope.quran,
    createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
    dedicationType: switch (r['dedication_type']) {
      final String t => DedicationType.values.byName(t),
      _ => null,
    },
    dedicationName: r['dedication_name'] as String?,
    dedicationDua: r['dedication_dua'] as String?,
  );

  static Member _member(Map<String, dynamic> r) => Member(
    id: r['id'] as String,
    userId: r['user_id'] as String?,
    displayName: r['display_name'] as String,
    role: MemberRole.values.byName(r['role'] as String),
    status: MemberStatus.values.byName(r['status'] as String),
  );

  static Claim _claim(Map<String, dynamic> r) => Claim(
    id: r['id'] as String,
    memberId: r['member_id'] as String,
    range: QuarterRange(r['first_quarter'] as int, r['last_quarter'] as int),
    readQuarters: {
      for (final l in (r['reading_log'] as List? ?? const []))
        (l as Map<String, dynamic>)['quarter'] as int,
    },
  );

  // --- Queries -------------------------------------------------------------

  @override
  Future<List<KhatmaSummary>> myKhatmas() async {
    final rows = await _client
        .from('khatma_members')
        .select('status, khatmas!inner(*)')
        .eq('user_id', _me)
        .eq('khatmas.kind', 'group')
        .neq('khatmas.status', 'cancelled')
        .order('created_at', ascending: false);
    final khatmas = [
      for (final r in rows)
        (
          _khatma(r['khatmas'] as Map<String, dynamic>),
          MemberStatus.values.byName(r['status'] as String),
        ),
    ];
    if (khatmas.isEmpty) return [];

    final claims = await _client
        .from('claims')
        .select('khatma_id, round, reading_log(quarter)')
        .inFilter('khatma_id', [for (final (k, _) in khatmas) k.id]);
    final read = <String, int>{};
    for (final c in claims) {
      final k = khatmas.firstWhere((e) => e.$1.id == c['khatma_id']).$1;
      if (c['round'] != k.round) continue;
      read[k.id] = (read[k.id] ?? 0) + (c['reading_log'] as List).length;
    }
    return [
      for (final (k, status) in khatmas)
        KhatmaSummary(
          khatma: k,
          quartersRead: read[k.id] ?? 0,
          myStatus: status,
        ),
    ];
  }

  @override
  Future<KhatmaDetails?> myPersonalKhatma() async {
    final row = await _client
        .from('khatmas')
        .select('id')
        .eq('kind', 'individual')
        .eq('created_by', _me)
        .eq('status', 'active')
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (row == null) return null;
    return details(row['id'] as String);
  }

  @override
  Future<String> createPersonal({
    required String title,
    required int days,
    KhatmaScope scope = KhatmaScope.quran,
  }) async {
    final today = DateTime.now();
    final end = DateTime(today.year, today.month, today.day + days - 1, 23, 59);
    final row = await _client
        .from('khatmas')
        .insert({
          'title': title,
          'kind': 'individual',
          'division_unit': 'quarter',
          'join_mode': 'approval',
          'ends_at': end.toUtc().toIso8601String(),
          ..._scope(scope),
        })
        .select('id')
        .single();
    final id = row['id'] as String;
    final me = await _client
        .from('khatma_members')
        .select('id')
        .eq('khatma_id', id)
        .eq('user_id', _me)
        .single();
    await _client.from('claims').insert({
      'khatma_id': id,
      'round': 1,
      'member_id': me['id'],
      'first_quarter': 1,
      'last_quarter': scope.quarterCount,
    });
    return id;
  }

  @override
  Future<String> create(KhatmaDraft d) async {
    final row = await _client
        .from('khatmas')
        .insert({
          'title': d.title.trim(),
          'division_unit': _key(_units, d.unit),
          'join_mode': d.joinMode.name,
          'ends_at': d.endsAt.toUtc().toIso8601String(),
          'recurrence': _key(_recurrences, d.recurrence),
          'recurrence_days': d.recurrence == Recurrence.everyNDays
              ? d.recurrenceDays
              : null,
          'dedication_type': d.dedicationType?.name,
          'dedication_name': _blankToNull(d.dedicationName),
          'dedication_dua': _blankToNull(d.dedicationDua),
          ..._scope(d.scope),
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  /// Left out for the whole Quran, so creating one works before the
  /// scope column is added.
  static Map<String, Object> _scope(KhatmaScope s) =>
      s == KhatmaScope.quran ? const {} : {'scope': s.name};

  static String? _blankToNull(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  @override
  Future<KhatmaDetails> details(String khatmaId) async {
    final k = _khatma(
      await _client.from('khatmas').select().eq('id', khatmaId).single(),
    );
    final results = await Future.wait([
      _client
          .from('khatma_members')
          .select()
          .eq('khatma_id', khatmaId)
          .order('created_at'),
      _client
          .from('claims')
          .select(
            'id, member_id, first_quarter, last_quarter, reading_log(quarter)',
          )
          .eq('khatma_id', khatmaId)
          .eq('round', k.round)
          .order('first_quarter'),
      _client
          .from('khatma_rounds')
          .select()
          .eq('khatma_id', khatmaId)
          .order('round'),
    ]);
    return KhatmaDetails(
      khatma: k,
      members: [for (final r in results[0]) _member(r)],
      claims: [for (final r in results[1]) _claim(r)],
      myUserId: _me,
      completedRounds: [
        for (final r in results[2])
          CompletedRound(
            round: r['round'] as int,
            completedAt: DateTime.parse(r['completed_at'] as String).toLocal(),
            participants: r['participants'] as int,
          ),
      ],
    );
  }

  @override
  Stream<void> changes(String khatmaId) {
    late final StreamController<void> controller;
    late final RealtimeChannel channel;
    void emit(PostgresChangePayload _) => controller.add(null);
    final filter = PostgresChangeFilter(
      type: PostgresChangeFilterType.eq,
      column: 'khatma_id',
      value: khatmaId,
    );
    controller = StreamController<void>(
      onListen: () {
        channel = _client
            .channel('khatma:$khatmaId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'claims',
              filter: filter,
              callback: emit,
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'khatma_members',
              filter: filter,
              callback: emit,
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'khatma_rounds',
              filter: filter,
              callback: emit,
            )
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'khatmas',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'id',
                value: khatmaId,
              ),
              callback: emit,
            )
            // reading_log has no khatma_id; RLS limits it to our khatmas.
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'reading_log',
              callback: emit,
            )
            .subscribe();
      },
      onCancel: () => _client.removeChannel(channel),
    );
    return controller.stream;
  }

  @override
  Future<KhatmaPreview> preview(String code) async {
    final rows =
        await _client.rpc('preview_khatma', params: {'code': code}) as List;
    if (rows.isEmpty) throw InviteNotFound();
    final r = rows.first as Map<String, dynamic>;
    return KhatmaPreview(
      title: r['title'] as String,
      joinMode: JoinMode.values.byName(r['join_mode'] as String),
      endsAt: DateTime.parse(r['ends_at'] as String).toLocal(),
      memberCount: r['member_count'] as int,
      dedicationType: switch (r['dedication_type']) {
        final String t => DedicationType.values.byName(t),
        _ => null,
      },
      dedicationName: r['dedication_name'] as String?,
    );
  }

  @override
  Future<MemberStatus> join(String code) async {
    try {
      final status = await _client.rpc('join_khatma', params: {'code': code});
      return MemberStatus.values.byName(status as String);
    } on PostgrestException catch (e) {
      if (e.code == 'P0002') throw InviteNotFound();
      rethrow;
    }
  }

  // --- Writes --------------------------------------------------------------

  @override
  Future<void> claim(Khatma khatma, String memberId, QuarterRange range) async {
    try {
      await _client.from('claims').insert({
        'khatma_id': khatma.id,
        'round': khatma.round,
        'member_id': memberId,
        'first_quarter': range.first,
        'last_quarter': range.last,
      });
    } on PostgrestException catch (e) {
      // 23P01: exclusion constraint (overlap with someone else's share).
      if (e.code == '23P01') throw ShareTaken();
      rethrow;
    }
  }

  @override
  Future<void> unclaim(String claimId) =>
      _client.from('claims').delete().eq('id', claimId);

  @override
  Future<void> releaseUnits(String claimId, QuarterRange units) => _client.rpc(
    'release_quarters',
    params: {'claim': claimId, 'first_q': units.first, 'last_q': units.last},
  );

  @override
  Future<void> setRead(
    String claimId,
    Iterable<int> quarters,
    bool read,
  ) async {
    final qs = quarters.toList();
    if (qs.isEmpty) return;
    if (read) {
      await _client
          .from('reading_log')
          .upsert(
            [
              for (final q in qs) {'claim_id': claimId, 'quarter': q},
            ],
            onConflict: 'claim_id,quarter',
            ignoreDuplicates: true,
          );
    } else {
      await _client
          .from('reading_log')
          .delete()
          .eq('claim_id', claimId)
          .inFilter('quarter', qs);
    }
  }

  @override
  Future<void> postpone(String khatmaId, DateTime endsAt) => _client
      .from('khatmas')
      .update({'ends_at': endsAt.toUtc().toIso8601String()})
      .eq('id', khatmaId);

  @override
  Future<void> reopenClaim(String claimId) =>
      _client.rpc('reopen_claim', params: {'claim': claimId});

  @override
  Future<void> addMemberWithoutApp(String khatmaId, String name) =>
      _client.from('khatma_members').insert({
        'khatma_id': khatmaId,
        'display_name': name.trim(),
        'added_by': _me,
      });

  @override
  Future<void> approve(String memberId) => _client
      .from('khatma_members')
      .update({'status': 'active'})
      .eq('id', memberId);

  @override
  Future<void> setAdmin(String memberId, bool admin) => _client
      .from('khatma_members')
      .update({'role': admin ? 'admin' : 'member'})
      .eq('id', memberId);

  @override
  Future<void> removeMember(String memberId) =>
      _client.rpc('leave_khatma', params: {'member': memberId});

  @override
  Future<void> leave(String khatmaId) async {
    final row = await _client
        .from('khatma_members')
        .select('id')
        .eq('khatma_id', khatmaId)
        .eq('user_id', _me)
        .single();
    await removeMember(row['id'] as String);
  }

  @override
  Future<void> cancel(String khatmaId) =>
      _client.rpc<void>('cancel_khatma', params: {'khatma': khatmaId});
}
