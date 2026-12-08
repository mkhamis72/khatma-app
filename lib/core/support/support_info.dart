import 'package:supabase_flutter/supabase_flutter.dart';

/// Where a donation to support the app can be sent. The owner fills these
/// in the Supabase table `support_info`; an empty value is not shown.
class SupportInfo {
  const SupportInfo({
    this.instapay = '',
    this.vodafoneCash = '',
    this.paypal = '',
  });

  factory SupportInfo.fromRow(Map<String, dynamic> row) => SupportInfo(
    instapay: (row['instapay'] as String? ?? '').trim(),
    vodafoneCash: (row['vodafone_cash'] as String? ?? '').trim(),
    paypal: (row['paypal'] as String? ?? '').trim(),
  );

  /// InstaPay address (name@instapay) or payment link.
  final String instapay;

  /// Vodafone Cash wallet number.
  final String vodafoneCash;

  /// PayPal link.
  final String paypal;

  /// Nothing filled in yet: the donation card stays hidden.
  bool get isEmpty =>
      instapay.isEmpty && vodafoneCash.isEmpty && paypal.isEmpty;
}

/// Loads [SupportInfo].
abstract interface class SupportSource {
  Future<SupportInfo> load();
}

/// No donation details (tests, or when the backend can't be reached).
class NoSupport implements SupportSource {
  const NoSupport();

  @override
  Future<SupportInfo> load() async => const SupportInfo();
}

class SupabaseSupportSource implements SupportSource {
  SupabaseSupportSource(this._client);

  final SupabaseClient _client;

  @override
  Future<SupportInfo> load() async {
    try {
      final row = await _client
          .from('support_info')
          .select()
          .eq('id', 1)
          .maybeSingle();
      return row == null ? const SupportInfo() : SupportInfo.fromRow(row);
    } catch (_) {
      // Offline, or the table isn't there yet: just hide the card.
      return const SupportInfo();
    }
  }
}
