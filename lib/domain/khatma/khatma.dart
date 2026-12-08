import 'division_unit.dart';
import 'khatma_scope.dart';
import 'quarter_range.dart';

enum JoinMode { link, approval }

enum KhatmaKind { group, individual }

enum DedicationType { deceased, healing, intention }

enum Recurrence { once, weekly, monthly, everyNDays }

enum MemberRole { owner, admin, member }

enum MemberStatus { active, pending }

/// What the creator fills in to start a khatma.
class KhatmaDraft {
  const KhatmaDraft({
    required this.title,
    required this.unit,
    required this.endsAt,
    this.scope = KhatmaScope.quran,
    this.joinMode = JoinMode.link,
    this.dedicationType,
    this.dedicationName,
    this.dedicationDua,
    this.recurrence = Recurrence.once,
    this.recurrenceDays,
  });

  final String title;
  final DivisionUnit unit;
  final DateTime endsAt;
  final KhatmaScope scope;
  final JoinMode joinMode;
  final DedicationType? dedicationType;
  final String? dedicationName;
  final String? dedicationDua;
  final Recurrence recurrence;
  final int? recurrenceDays;
}

class Khatma {
  const Khatma({
    required this.id,
    required this.title,
    required this.unit,
    required this.joinMode,
    required this.endsAt,
    required this.recurrence,
    required this.round,
    required this.inviteCode,
    required this.isActive,
    this.isCompleted = false,
    this.kind = KhatmaKind.group,
    this.scope = KhatmaScope.quran,
    this.createdAt,
    this.recurrenceDays,
    this.dedicationType,
    this.dedicationName,
    this.dedicationDua,
  });

  final String id;
  final String title;
  final DivisionUnit unit;
  final JoinMode joinMode;
  final DateTime endsAt;
  final Recurrence recurrence;
  final int? recurrenceDays;
  final int round;
  final String inviteCode;
  final bool isActive;

  /// A one-time khatma whose quarters have all been read.
  final bool isCompleted;

  final KhatmaKind kind;

  /// The whole Quran, or Surat Al-Baqarah.
  final KhatmaScope scope;
  final DateTime? createdAt;
  final DedicationType? dedicationType;
  final String? dedicationName;
  final String? dedicationDua;
}

class Member {
  const Member({
    required this.id,
    required this.displayName,
    required this.role,
    required this.status,
    this.userId,
  });

  final String id;

  /// Null for someone without the app; an admin acts for them.
  final String? userId;
  final String displayName;
  final MemberRole role;
  final MemberStatus status;

  bool get isAdmin => role != MemberRole.member;
  bool get hasApp => userId != null;
}

class Claim {
  const Claim({
    required this.id,
    required this.memberId,
    required this.range,
    required this.readQuarters,
  });

  final String id;
  final String memberId;
  final QuarterRange range;
  final Set<int> readQuarters;

  bool get isComplete => range.quarters.every(readQuarters.contains);
}

/// A finished round of a khatma.
class CompletedRound {
  const CompletedRound({
    required this.round,
    required this.completedAt,
    required this.participants,
  });

  final int round;
  final DateTime completedAt;
  final int participants;
}

/// Everything the khatma screen shows.
class KhatmaDetails {
  const KhatmaDetails({
    required this.khatma,
    required this.members,
    required this.claims,
    required this.myUserId,
    this.completedRounds = const [],
  });

  final Khatma khatma;
  final List<Member> members;
  final List<Claim> claims;
  final String myUserId;

  /// Oldest first.
  final List<CompletedRound> completedRounds;

  CompletedRound? get lastCompleted => completedRounds.lastOrNull;

  /// The admin is asked what to do from 48 hours before the end date.
  static const deadlineWarning = Duration(hours: 48);

  bool deadlineNear(DateTime now) =>
      khatma.isActive && !now.isBefore(khatma.endsAt.subtract(deadlineWarning));

  bool deadlinePassed(DateTime now) =>
      khatma.isActive && now.isAfter(khatma.endsAt);

  /// Claimed shares that are not fully read yet.
  List<Claim> get unfinishedClaims =>
      claims.where((c) => !c.isComplete).toList();

  int get unclaimedQuarters => khatma.scope.quarterCount - quartersClaimed;

  Member? get me => members.where((m) => m.userId == myUserId).firstOrNull;

  bool get iAmAdmin => me?.isAdmin ?? false;

  Member? memberById(String id) => members.where((m) => m.id == id).firstOrNull;

  Claim? claimAt(int quarter) =>
      claims.where((c) => c.range.contains(quarter)).firstOrNull;

  /// Quarters read across all shares, out of the khatma's quarter count.
  int get quartersRead => claims.fold(0, (n, c) => n + c.readQuarters.length);

  int get quartersClaimed => claims.fold(0, (n, c) => n + c.range.length);
}

/// What someone sees before joining with a code.
class KhatmaPreview {
  const KhatmaPreview({
    required this.title,
    required this.joinMode,
    required this.endsAt,
    required this.memberCount,
    this.dedicationType,
    this.dedicationName,
  });

  final String title;
  final JoinMode joinMode;
  final DateTime endsAt;
  final int memberCount;
  final DedicationType? dedicationType;
  final String? dedicationName;
}

/// A khatma in the "my khatmas" list.
class KhatmaSummary {
  const KhatmaSummary({
    required this.khatma,
    required this.quartersRead,
    required this.myStatus,
  });

  final Khatma khatma;
  final int quartersRead;
  final MemberStatus myStatus;
}
