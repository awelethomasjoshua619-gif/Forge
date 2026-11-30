import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../models/user_profile.dart';
import 'auth_provider.dart';

class LeaderboardNotifier extends AsyncNotifier<List<UserProfile>> {
  RealtimeChannel? _channel;

  @override
  Future<List<UserProfile>> build() async {
    ref.watch(currentUserProvider); // Re-fetch on login/logout
    ref.onDispose(() => _channel?.unsubscribe());
    _subscribe();
    return _fetch();
  }

  Future<List<UserProfile>> _fetch() async {
    if (!SupabaseConfig.isInitialized) return [];
    try {
      final data = await SupabaseConfig.client
          .from('profiles')
          .select()
          .order('xp', ascending: false)
          .limit(50);
      return [for (final m in data) UserProfile.fromMap(m)];
    } catch (_) {
      try {
        final data = await SupabaseConfig.client
            .from('profiles')
            .select()
            .order('created_at', ascending: false)
            .limit(50);
        return [for (final m in data) UserProfile.fromMap(m)];
      } catch (_) {
        return [];
      }
    }
  }

  void _subscribe() {
    if (!SupabaseConfig.isInitialized) return;
    _channel = SupabaseConfig.client
        .channel('public:profiles_leaderboard')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) async {
            final fresh = await _fetch();
            if (state.hasValue) state = AsyncData(fresh);
          },
        )
        .subscribe();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }
}

final leaderboardProvider =
    AsyncNotifierProvider<LeaderboardNotifier, List<UserProfile>>(
      LeaderboardNotifier.new,
    );
