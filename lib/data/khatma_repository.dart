import '../domain/khatma/khatma.dart';
import '../domain/khatma/khatma_scope.dart';
import '../domain/khatma/quarter_range.dart';

class InviteNotFound implements Exception {}

class ShareTaken implements Exception {}

/// Reads and writes khatmas. Screens depend on this interface so tests can
/// run without a backend.
abstract class KhatmaRepository {
  /// Group khatmas the user belongs to.
  Future<List<KhatmaSummary>> myKhatmas();

  /// The user's current personal khatma, if any.
  Future<KhatmaDetails?> myPersonalKhatma();

  /// Starts a personal khatma over [days] days, with the whole Quran as the
  /// user's own share.
  Future<String> createPersonal({
    required String title,
    required int days,
    KhatmaScope scope = KhatmaScope.quran,
  });

  Future<String> create(KhatmaDraft draft);

  Future<KhatmaDetails> details(String khatmaId);

  /// Emits whenever someone changes shares, readings or members.
  Stream<void> changes(String khatmaId);

  /// Throws [InviteNotFound].
  Future<KhatmaPreview> preview(String code);

  /// Returns the new membership status. Throws [InviteNotFound].
  Future<MemberStatus> join(String code);

  /// Throws [ShareTaken] when someone claimed part of it first.
  Future<void> claim(Khatma khatma, String memberId, QuarterRange range);

  /// Cancels a whole unread share.
  Future<void> unclaim(String claimId);

  /// Cancels some unread units of a share, keeping the rest.
  Future<void> releaseUnits(String claimId, QuarterRange units);

  Future<void> setRead(String claimId, Iterable<int> quarters, bool read);

  /// Moves the end date (admins).
  Future<void> postpone(String khatmaId, DateTime endsAt);

  /// Keeps the fully read units of a late share with its member and frees
  /// the rest (admins).
  Future<void> reopenClaim(String claimId);

  Future<void> addMemberWithoutApp(String khatmaId, String name);

  Future<void> approve(String memberId);

  Future<void> setAdmin(String memberId, bool admin);

  /// Removes a member (admins). Unread parts of their current shares
  /// become free; if they read anything they stay listed by name.
  Future<void> removeMember(String memberId);

  /// Leaves the khatma, or withdraws a join request that is still waiting.
  /// Same rules as [removeMember]. The owner can't leave.
  Future<void> leave(String khatmaId);

  /// Cancels the khatma for everyone (owner only). It stops being listed
  /// and nothing more can be claimed or read in it.
  Future<void> cancel(String khatmaId);
}
