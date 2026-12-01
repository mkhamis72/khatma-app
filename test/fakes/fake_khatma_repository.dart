import 'dart:async';

import 'package:khatma/data/khatma_repository.dart';
import 'package:khatma/domain/khatma/claims.dart';
import 'package:khatma/domain/khatma/khatma.dart';
import 'package:khatma/domain/khatma/quarter_range.dart';

/// In-memory stand-in for the backend, following the same rules.
class FakeKhatmaRepository implements KhatmaRepository {
  FakeKhatmaRepository({this.myUserId = 'me', this.myName = 'محمد'});

  final String myUserId;
  final String myName;
  final khatmas = <String, Khatma>{};
  final members = <String, List<Member>>{};
  final claims = <String, List<Claim>>{};
  final _changes = StreamController<void>.broadcast();
  int _ids = 0;
  String _id(String p) => '$p${++_ids}';

  @override
  Future<List<KhatmaSummary>> myKhatmas() async => [
    for (final k in khatmas.values)
      if (members[k.id]!.any((m) => m.userId == myUserId))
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
  );

  @override
  Stream<void> changes(String khatmaId) => _changes.stream;

  @override
  Future<KhatmaPreview> preview(String code) async {
    final k = khatmas.values
        .where((k) => k.inviteCode == code.toUpperCase())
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
        .where((k) => k.inviteCode == code.toUpperCase())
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
    if (validateClaim(range, khatma.unit, existing) != null) throw ShareTaken();
    claims[khatma.id]!.add(
      Claim(id: _id('c'), memberId: memberId, range: range, readQuarters: {}),
    );
  }

  @override
  Future<void> unclaim(String claimId) async =>
      claims[_khatmaOfClaim(claimId)]!.removeWhere((c) => c.id == claimId);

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
  }
}
