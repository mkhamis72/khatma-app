import '../domain/khatma/khatma.dart';
import '../domain/khatma/quarter_range.dart';

class InviteNotFound implements Exception {}

class ShareTaken implements Exception {}

/// Reads and writes khatmas. Screens depend on this interface so tests can
/// run without a backend.
abstract class KhatmaRepository {
  Future<List<KhatmaSummary>> myKhatmas();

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

  Future<void> unclaim(String claimId);

  Future<void> setRead(String claimId, Iterable<int> quarters, bool read);

  Future<void> addMemberWithoutApp(String khatmaId, String name);

  Future<void> approve(String memberId);

  Future<void> setAdmin(String memberId, bool admin);

  Future<void> removeMember(String memberId);
}
