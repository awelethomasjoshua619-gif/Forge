import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../models/user_profile.dart';
import '../services/brotherhood_realtime_service.dart';

class BrotherUser {
  final String id, email, username, displayName;
  final String? avatarUrl;
  final String tier;
  const BrotherUser({
    required this.id,
    required this.email,
    required this.username,
    required this.displayName,
    this.avatarUrl,
    this.tier = 'brother',
  });

  String get name => displayName.isNotEmpty ? displayName : username;
}

class AuthStateData {
  final BrotherUser? user;
  final bool isLoading;
  final String? error;
  const AuthStateData({this.user, this.isLoading = false, this.error});
  bool get isAuthenticated => user != null;
  AuthStateData copyWith({
    BrotherUser? user,
    bool? isLoading,
    String? error,
    bool clearUser = false,
  }) => AuthStateData(
    user: clearUser ? null : (user ?? this.user),
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

class AuthNotifier extends StateNotifier<AuthStateData> {
  StreamSubscription? _subscription;
  AuthNotifier() : super(const AuthStateData(isLoading: true)) {
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (!SupabaseConfig.isInitialized) {
      state = const AuthStateData(
        isLoading: false,
        error: 'Supabase is not configured.',
      );
      return;
    }
    try {
      final client = SupabaseConfig.client;
      await _applySession(client.auth.currentSession);
      _subscription = client.auth.onAuthStateChange.listen(
        (data) {
          switch (data.event) {
            case AuthChangeEvent.signedOut:
              // Clear local state; GoRouter redirect will route to '/sign-in'.
              state = const AuthStateData(isLoading: false);
            case AuthChangeEvent.initialSession:
            case AuthChangeEvent.signedIn:
            case AuthChangeEvent.tokenRefreshed:
            case AuthChangeEvent.userUpdated:
              _applySession(data.session);
            default:
              _applySession(data.session);
          }
        },
        onError: (_) => state = const AuthStateData(
          isLoading: false,
          error: 'Authentication state could not be refreshed.',
        ),
      );
    } catch (_) {
      state = const AuthStateData(
        isLoading: false,
        error: 'Unable to initialise authentication.',
      );
    }
  }

  Future<void> _applySession(dynamic session) async {
    if (session == null || session.user == null) {
      state = const AuthStateData(isLoading: false);
      return;
    }
    state = state.copyWith(isLoading: true, error: null);
    try {
      final authUser = session.user;
      final row = await SupabaseConfig.client
          .from('profiles')
          .select('id, username, display_name, avatar_url, tier')
          .eq('id', authUser.id)
          .maybeSingle();
      final metadata = authUser.userMetadata ?? <String, dynamic>{};
      final username =
          (row?['username'] ??
                  metadata['username'] ??
                  authUser.email?.split('@').first ??
                  'brother')
              .toString();
      state = AuthStateData(
        user: BrotherUser(
          id: authUser.id,
          email: authUser.email ?? '',
          username: username,
          displayName: (row?['display_name'] ?? username).toString(),
          avatarUrl: row?['avatar_url'] as String?,
          tier: (row?['tier'] ?? 'brother').toString(),
        ),
      );
    } catch (_) {
      // Authentication remains tied to the verified Supabase session. Profile
      // lookup failure must not fabricate a local account or grant privileges.
      final authUser = session.user;
      final username =
          (authUser.userMetadata?['username'] ??
                  authUser.email?.split('@').first ??
                  'brother')
              .toString();
      state = AuthStateData(
        user: BrotherUser(
          id: authUser.id,
          email: authUser.email ?? '',
          username: username,
          displayName: username,
        ),
      );
    }
    // Refresh all realtime channels and live data for the authenticated user
    BrotherhoodRealtimeService.instance.refreshAll();
  }

  Future<void> signIn({required String email, required String password}) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      if (!SupabaseConfig.isInitialized) {
        throw StateError(
          'FORGE is not configured. Add your Supabase project URL and publishable anon key.',
        );
      }
      await SupabaseConfig.client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _message(e));
      rethrow;
    }
  }

  Future<void> signUp({
    required String username,
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      if (!SupabaseConfig.isInitialized) {
        throw StateError(
          'FORGE is not configured. Add your Supabase project URL and publishable anon key.',
        );
      }
      if (!RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(username)) {
        throw ArgumentError(
          'Username must be 3–24 characters using letters, numbers or underscores.',
        );
      }
      if (password.length < 12) {
        throw ArgumentError('Use a password with at least 12 characters.');
      }
      await SupabaseConfig.client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'username': username.trim()},
      );
      // Email-confirmation projects may intentionally return no session.
      // Router remains unauthenticated until Supabase emits a real session.
      state = state.copyWith(isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: _message(e));
      rethrow;
    }
  }

  Future<void> signOut() async {
    if (SupabaseConfig.isInitialized) {
      await SupabaseConfig.client.auth.signOut();
    }
    state = const AuthStateData(isLoading: false);
  }

  Future<void> resetPassword(String email) async {
    if (!SupabaseConfig.isInitialized) {
      throw StateError('FORGE is not configured.');
    }
    await SupabaseConfig.client.auth.resetPasswordForEmail(
      email.trim(),
      redirectTo: SupabaseConfig.passwordResetRedirectUrl,
    );
  }

  Future<void> updatePassword(String password) async {
    if (!SupabaseConfig.isInitialized) {
      throw StateError('FORGE is not configured.');
    }
    if (password.length < 12) {
      throw ArgumentError('Use a password with at least 12 characters.');
    }
    await SupabaseConfig.client.auth.updateUser(
      UserAttributes(password: password),
    );
  }

  String _message(Object e) {
    final raw = e
        .toString()
        .replaceFirst('Exception: ', '')
        .replaceFirst('AuthException: ', '');
    final normalized = raw.toLowerCase();
    if (normalized.contains('429') ||
        normalized.contains('rate limit') ||
        normalized.contains('too many requests')) {
      return 'Too many attempts. Wait before trying again, and check your inbox for a verification email.';
    }
    if (normalized.contains('invalid login credentials')) {
      return 'Email or password is incorrect.';
    }
    if (normalized.contains('email not confirmed')) {
      return 'Verify your email before signing in. Check your inbox for the confirmation link.';
    }
    return raw.length > 220 ? '${raw.substring(0, 220)}…' : raw;
  }

  Future<void> reloadProfile() async {
    if (!SupabaseConfig.isInitialized) return;
    final session = SupabaseConfig.client.auth.currentSession;
    if (session != null) {
      await _applySession(session);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

final authStateProvider = StateNotifierProvider<AuthNotifier, AuthStateData>(
  (ref) => AuthNotifier(),
);
final currentUserProvider = Provider<BrotherUser?>(
  (ref) => ref.watch(authStateProvider).user,
);
final profileProvider = Provider<UserProfile?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return UserProfile(
    id: user.id,
    username: user.username,
    displayName: user.displayName,
    avatarUrl: user.avatarUrl,
    tier: user.tier,
    isVerified: false,
    isOnline: false,
    createdAt: DateTime.now(),
  );
});

class AuthService {
  final Ref _ref;
  AuthService(this._ref);
  Future<void> signIn({required String email, required String password}) => _ref
      .read(authStateProvider.notifier)
      .signIn(email: email, password: password);
  Future<void> quickDemoSignIn() async =>
      throw UnsupportedError('Demo sign-in is disabled in production builds.');
  Future<void> signUp({
    required String email,
    required String password,
    required String username,
  }) => _ref
      .read(authStateProvider.notifier)
      .signUp(email: email, password: password, username: username);
  Future<void> signOut() => _ref.read(authStateProvider.notifier).signOut();
  Future<void> resetPassword(String email) =>
      _ref.read(authStateProvider.notifier).resetPassword(email);
  Future<void> updatePassword(String password) =>
      _ref.read(authStateProvider.notifier).updatePassword(password);
}

final authServiceProvider = Provider<AuthService>((ref) => AuthService(ref));
