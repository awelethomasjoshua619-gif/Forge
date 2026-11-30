import 'package:flutter/foundation.dart';
import '../core/supabase/supabase_config.dart';

/// Service managing device push notification tokens for FORGE.
///
/// Integrates with Supabase profiles table (`fcm_token`) so that backend
/// Edge Functions can route chat and response push notifications to the user.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  String? _currentToken;

  /// Returns the currently registered token, if any.
  String? get currentToken => _currentToken;

  /// Register or update the device FCM token on the user's Supabase profile.
  Future<void> syncToken(String token) async {
    _currentToken = token;
    if (!SupabaseConfig.isInitialized) return;

    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'fcm_token': token})
          .eq('id', userId);
      debugPrint('[NotificationService] Push token registered for user: $userId');
    } catch (e) {
      debugPrint('[NotificationService] Failed to sync push token: $e');
    }
  }

  /// Clear the push token on sign-out so notifications stop delivering
  /// to this device for the previous account.
  Future<void> clearToken() async {
    if (!SupabaseConfig.isInitialized) return;

    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'fcm_token': null})
          .eq('id', userId);
      _currentToken = null;
      debugPrint('[NotificationService] Push token cleared on sign-out.');
    } catch (e) {
      debugPrint('[NotificationService] Failed to clear push token: $e');
    }
  }
}
