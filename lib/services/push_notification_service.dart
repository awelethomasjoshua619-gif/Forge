import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../core/supabase/supabase_config.dart';

/// Handles foreground in-app notification display using flutter_local_notifications.
///
/// FCM push token is registered externally (once firebase_messaging is set up).
/// For now this handles:
///   - Creating the Android notification channel
///   - Displaying in-app alerts for Supabase Realtime notification events
class PushNotificationService {
  PushNotificationService._();
  static final PushNotificationService instance = PushNotificationService._();

  final _localNotifications = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _androidChannelId = 'forge_brotherhood';
  static const _androidChannelName = 'Brotherhood Alerts';

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    // ── Android notification channel ──────────────────────────────
    const androidChannel = AndroidNotificationChannel(
      _androidChannelId,
      _androidChannelName,
      description: 'FORGE brotherhood responses, DMs and challenge updates.',
      importance: Importance.high,
      playSound: true,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(androidChannel);

    // ── iOS & Android init ────────────────────────────────────────
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      ),
    );
    await _localNotifications.initialize(initSettings);
    debugPrint('[PushNotificationService] Initialized.');
  }

  /// Show a local in-app notification (call this when Supabase Realtime
  /// delivers a notification row to the client while app is in foreground).
  Future<void> showLocal({
    required String title,
    required String body,
    int id = 0,
  }) async {
    await _localNotifications.show(
      id,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannelId,
          _androidChannelName,
          channelDescription: 'FORGE brotherhood alerts',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
    );
  }

  /// Store an FCM token on the user's profile.
  /// Call this after firebase_messaging.getToken() once Firebase is wired.
  Future<void> syncToken(String token) async {
    debugPrint('[Push] Syncing FCM token: ${token.substring(0, 12)}...');
    if (!SupabaseConfig.isInitialized) return;
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'fcm_token': token})
          .eq('id', userId);
    } catch (e) {
      debugPrint('[Push] Token sync error: $e');
    }
  }

  /// Clear FCM token on sign-out.
  Future<void> clearToken() async {
    if (!SupabaseConfig.isInitialized) return;
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'fcm_token': null})
          .eq('id', userId);
    } catch (e) {
      debugPrint('[Push] Token clear error: $e');
    }
  }
}
