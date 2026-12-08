import 'dart:async';

import 'package:khatma/data/khatma_repository.dart';
import 'package:khatma/domain/khatma/claims.dart';
import 'package:khatma/domain/khatma/division_unit.dart';
import 'package:khatma/domain/khatma/khatma.dart';
import 'package:khatma/domain/khatma/khatma_scope.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';

/// In-memory stand-in for the backend, following the same rules.
class FakeKhatmaRepository implements KhatmaRepository {
  FakeKhatmaRepository({this.myUserId = 'me', this.myName = 'محمد'});

  final String myUserId;
  final String myName;
  final khatmas = <String, Khatma>{};
  final members = <String, List<Member>>{};
  final claims = <String, List<Claim>>{};
  final rounds = <String, List<CompletedRound>>{};
  final _changes = StreamController<void>.broadcast();
  int _ids = 0;
  String _id(String p) => '$p${++_ids}';

  @override
  Future<List<KhatmaSummary>> myKhatmas() async => [
    for (final k in khatmas.values)
      if (k.kind == KhatmaKind.group &&
          members[k.id]!.any((m) => m.userId == myUserId))
        KhatmaSummary(
          khatma: k,
          quartersRead: claims[k.id]!.fold(
            0,
            (n, c) => n + c.readQuarters.length,
          ),
          myStatus: members[k.id]!
              .firstWhere((m) => m.userId == myUserId)
              .status,
        ),
  ];

  DateTime personalCreatedAt = DateTime(2026, 12, 1, 9);

  @override
  Future<KhatmaDetails?> myPersonalKhatma() async {
    final k = khatmas.values
        .where((k) => k.kind == KhatmaKind.individual && k.isActive)
        .lastOrNull;
    return k == null ? null : details(k.id);
  }

  @override
  Future<String> createPersonal({
    required String title,
    required int days,
    KhatmaScope scope = KhatmaScope.quran,
  }) async {
    final id = await create(
      KhatmaDraft(
        title: title,
        scope: scope,
        unit: DivisionUnit.quarter,
        endsAt: DateTime(
          personalCreatedAt.year,
          personalCreatedAt.month,
          personalCreatedAt.day + days - 1,
          23,
          59,
        ),
      ),
    );
    final k = khatmas[id]!;
    khatmas[id] = Khatma(
      id: id,
      title: k.title,
      unit: k.unit,
      joinMode: k.joinMode,
      endsAt: k.endsAt,
      recurrence: k.recurrence,
      round: 1,
      inviteCode: 'SOLO01',
      isActive: true,
      kind: KhatmaKind.individual,
      scope: scope,
      createdAt: personalCreatedAt,
    );
    await claim(
      khatmas[id]!,
      members[id]!.single.id,
      QuarterRange(1, scope.quarterCount),
    );
    return id;
  }

  @override
  Future<String> create(KhatmaDraft d) async {
    final id = _id('k');
    khatmas[id] = Khatma(
      id: id,
      title: d.title.trim(),
      unit: d.unit,
      joinMode: d.joinMode,
      endsAt: d.endsAt,
      recurrence: d.recurrence,
      recurrenceDays: d.recurrenceDays,
      round: 1,
      inviteCode: 'ABC123',
      isActive: true,
      dedicationType: d.dedicationType,
      dedicationName: d.dedicationName,
      dedicationDua: d.dedicationDua,
      scope: d.scope,
    );
    members[id] = [
      Member(
        id: _id('m'),
        userId: myUserId,
        displayName: myName,
        role: MemberRole.owner,
        status: MemberStatus.active,
      ),
    ];
    claims[id] = [];
    return id;
  }

  @override
  Future<KhatmaDetails> details(String khatmaId) async => KhatmaDetails(
    khatma: khatmas[khatmaId]!,
    members: List.of(members[khatmaId]!),
    claims: List.of(claims[khatmaId]!),
    myUserId: myUserId,
    completedRounds: List.of(rounds[khatmaId] ?? const []),
  );

  @override
  Stream<void> changes(String khatmaId) => _changes.stream;

  @override
  Future<KhatmaPreview> preview(String code) async {
    final k = khatmas.values
        .where((k) => k.inviteCode == code.trim().toUpperCase())
        .firstOrNull;
    if (k == null) throw InviteNotFound();
    return KhatmaPreview(
      title: k.title,
      joinMode: k.joinMode,
      endsAt: k.endsAt,
      memberCount: members[k.id]!.length,
    );
  }

  @override
  Future<MemberStatus> join(String code) async {
    final k = khatmas.values
        .where((k) => k.inviteCode == code.trim().toUpperCase())
        .firstOrNull;
    if (k == null) throw InviteNotFound();
    final status = k.joinMode == JoinMode.link
        ? MemberStatus.active
        : MemberStatus.pending;
    members[k.id]!.add(
      Member(
        id: _id('m'),
        userId: myUserId,
        displayName: myName,
        role: MemberRole.member,
        status: status,
      ),
    );
    return status;
  }

  String _khatmaOfClaim(String claimId) =>
      claims.entries.firstWhere((e) => e.value.any((c) => c.id == claimId)).key;

  @override
  Future<void> claim(Khatma khatma, String memberId, QuarterRange range) async {
    final existing = claims[khatma.id]!.map((c) => c.range);
    if (validateClaim(range, khatma.unit, existing, scope: khatma.scope) !=
        null) {
      throw ShareTaken();
    }
    claims[khatma.id]!.add(
      Claim(id: _id('c'), memberId: memberId, range: range, readQuarters: {}),
    );
  }

  @override
  Future<void> unclaim(String claimId) async =>
      claims[_khatmaOfClaim(claimId)]!.removeWhere((c) => c.id == claimId);

  @override
  Future<void> releaseUnits(String claimId, QuarterRange units) async {
    final list = claims[_khatmaOfClaim(claimId)]!;
    final c = list.firstWhere((c) => c.id == claimId);
    if (units.quarters.any(c.readQuarters.contains)) throw StateError('read');
    list.remove(c);
    if (units.first > c.range.first) {
      list.add(
        Claim(
          id: c.id,
          memberId: c.memberId,
          range: QuarterRange(c.range.first, units.first - 1),
          readQuarters: c.readQuarters.where((q) => q < units.first).toSet(),
        ),
      );
    }
    if (units.last < c.range.last) {
      list.add(
        Claim(
          id: _id('c'),
          memberId: c.memberId,
          range: QuarterRange(units.last + 1, c.range.last),
          readQuarters: c.readQuarters.where((q) => q > units.last).toSet(),
        ),
      );
    }
  }

  @override
  Future<void> setRead(
    String claimId,
    Iterable<int> quarters,
    bool read,
  ) async {
    final list = claims[_khatmaOfClaim(claimId)]!;
    final i = list.indexWhere((c) => c.id == claimId);
    final c = list[i];
    final set = {...c.readQuarters};
    read ? set.addAll(quarters) : set.removeAll(quarters);
    list[i] = Claim(
      id: c.id,
      memberId: c.memberId,
      range: c.range,
      readQuarters: set,
    );
    final kid = _khatmaOfClaim(claimId);
    final total = claims[kid]!.fold(0, (n, c) => n + c.readQuarters.length);
    if (total == khatmas[kid]!.scope.quarterCount &&
        khatmas[kid]!.recurrence == Recurrence.once) {
      completeOnce(kid);
    }
  }

  Khatma _with(Khatma k, {DateTime? endsAt, bool? completed}) => Khatma(
    id: k.id,
    title: k.title,
    unit: k.unit,
    joinMode: k.joinMode,
    endsAt: endsAt ?? k.endsAt,
    recurrence: k.recurrence,
    recurrenceDays: k.recurrenceDays,
    round: k.round,
    inviteCode: k.inviteCode,
    isActive: !(completed ?? k.isCompleted),
    isCompleted: completed ?? k.isCompleted,
    kind: k.kind,
    scope: k.scope,
    createdAt: k.createdAt,
    dedicationType: k.dedicationType,
    dedicationName: k.dedicationName,
    dedicationDua: k.dedicationDua,
  );

  /// Finishes a one-time khatma, as the database does when the last
  /// quarter is read.
  void completeOnce(String khatmaId, {DateTime? at}) {
    rounds[khatmaId] = [
      CompletedRound(
        round: 1,
        completedAt: at ?? DateTime(2026, 12, 1),
        participants: 3,
      ),
    ];
    khatmas[khatmaId] = _with(khatmas[khatmaId]!, completed: true);
  }

  final reopened = <String>[];

  @override
  Future<void> postpone(String khatmaId, DateTime endsAt) async =>
      khatmas[khatmaId] = _with(khatmas[khatmaId]!, endsAt: endsAt);

  @override
  Future<void> reopenClaim(String claimId) async {
    reopened.add(claimId);
    await unclaim(claimId);
  }

  @override
  Future<void> addMemberWithoutApp(String khatmaId, String name) async =>
      members[khatmaId]!.add(
        Member(
          id: _id('m'),
          displayName: name,
          role: MemberRole.member,
          status: MemberStatus.active,
        ),
      );

  Future<void> _update(String memberId, Member Function(Member) f) async {
    for (final list in members.values) {
      final i = list.indexWhere((m) => m.id == memberId);
      if (i >= 0) list[i] = f(list[i]);
    }
  }

  @override
  Future<void> approve(String memberId) => _update(
    memberId,
    (m) => Member(
      id: m.id,
      userId: m.userId,
      displayName: m.displayName,
      role: m.role,
      status: MemberStatus.active,
    ),
  );

  @override
  Future<void> setAdmin(String memberId, bool admin) => _update(
    memberId,
    (m) => Member(
      id: m.id,
      userId: m.userId,
      displayName: m.displayName,
      role: admin ? MemberRole.admin : MemberRole.member,
      status: m.status,
    ),
  );

  @override
  Future<void> removeMember(String memberId) async {
    for (final list in members.values) {
      list.removeWhere((m) => m.id == memberId);
    }
    for (final list in claims.values) {
      list.removeWhere((c) => c.memberId == memberId && c.readQuarters.isEmpty);
    }
  }

  @override
  Future<void> leave(String khatmaId) => removeMember(
    members[khatmaId]!.firstWhere((m) => m.userId == myUserId).id,
  );

  @override
  Future<void> cancel(String khatmaId) async {
    khatmas.remove(khatmaId);
    members.remove(khatmaId);
    claims.remove(khatmaId);
    rounds.remove(khatmaId);
  }
}
