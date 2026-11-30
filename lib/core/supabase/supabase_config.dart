import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase credentials are injected at build/run time. Never commit service-role
/// keys or production secrets to the mobile application.
class SupabaseConfig {
  static const String passwordResetRedirectUrl =
      'forge://reset-password';
  static const String url = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://kkqpyrqrpijdtxapbupo.supabase.co',
  );
  static const String publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: String.fromEnvironment(
      'SUPABASE_ANON_KEY',
      defaultValue: 'sb_publishable_Q37Wat05ndrxH911Q5L1xg_aydpXm0R',
    ),
  );

  static bool get isConfigured =>
      url.startsWith('https://') && publishableKey.isNotEmpty;
  static bool _initialized = false;
  static bool get isInitialized => _initialized;

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError('FORGE is not connected. Configure SUPABASE_URL and SUPABASE_ANON_KEY.');
    }
    return Supabase.instance.client;
  }

  static Future<void> init() async {
    if (!isConfigured) return; // App can show setup guidance without fake auth.
    await Supabase.initialize(url: url, publishableKey: publishableKey);
    _initialized = true;
  }
}
