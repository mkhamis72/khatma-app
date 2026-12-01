// FCM registration tokens (getToken/onTokenRefresh) are deprecated in
// favour of installation ids, but tokens are what the HTTP v1 send API in
// supabase/functions/notify takes today.
// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../backend/firebase_config.dart';

/// Notifications from the server about group khatmas: join requests,
/// approvals, completed rounds and the 48-hour deadline.
abstract class PushService {
  /// A khatma whose notification the user tapped, waiting to be opened.
  ValueNotifier<String?> get openedKhatma;

  /// Asks for permission and saves this phone for the signed-in user.
  Future<void> register();

  /// Stops notifications to this phone, before signing out.
  Future<void> unregister();
}

/// Used on the web and in tests.
class NoPush implements PushService {
  @override
  final openedKhatma = ValueNotifier<String?>(null);

  @override
  Future<void> register() async {}

  @override
  Future<void> unregister() async {}
}

class FirebasePushService implements PushService {
  FirebasePushService._(this._client);

  /// Must match the channel_id the `notify` Edge Function sends.
  static const channelId = 'khatma_updates';

  final SupabaseClient _client;
  StreamSubscription<String>? _refresh;

  @override
  final openedKhatma = ValueNotifier<String?>(null);

  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  static Future<PushService> create(SupabaseClient client) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return NoPush();
    }
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: FirebaseConfig.apiKey,
          appId: FirebaseConfig.appId,
          messagingSenderId: FirebaseConfig.messagingSenderId,
          projectId: FirebaseConfig.projectId,
        ),
      );
      await _createChannel();
      final service = FirebasePushService._(client);
      FirebaseMessaging.onMessageOpenedApp.listen(service._opened);
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) service._opened(initial);
      return service;
    } catch (e) {
      // The app works without notifications.
      debugPrint('push unavailable: $e');
      return NoPush();
    }
  }

  static Future<void> _createChannel() async {
    final l10n = lookupAppLocalizations(const Locale('ar'));
    await FlutterLocalNotificationsPlugin()
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            channelId,
            l10n.pushChannel,
            importance: Importance.high,
          ),
        );
  }

  void _opened(RemoteMessage m) {
    if (m.data['khatma_id'] case final String id when id.isNotEmpty) {
      openedKhatma.value = id;
    }
  }

  Future<void> _save(String token) =>
      _client.rpc('register_push_token', params: {'token': token});

  @override
  Future<void> register() async {
    if (_client.auth.currentUser == null) return;
    final settings = await _fcm.requestPermission();
    if (settings.authorizationStatus == AuthorizationStatus.denied) return;
    final token = await _fcm.getToken();
    if (token != null) await _save(token);
    _refresh ??= _fcm.onTokenRefresh.listen((t) => _save(t).ignore());
  }

  @override
  Future<void> unregister() async {
    await _refresh?.cancel();
    _refresh = null;
    final token = await _fcm.getToken();
    if (token != null) {
      await _client.from('push_tokens').delete().eq('token', token);
    }
    await _fcm.deleteToken();
  }
}
