import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/supabase/supabase_config.dart';

/// Set of user IDs the current user is following.
class FollowNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    _load();
    return {};
  }

  Future<void> _load() async {
    if (!SupabaseConfig.isInitialized) return;
    final me = SupabaseConfig.client.auth.currentUser?.id;
    if (me == null) return;
    final rows = await SupabaseConfig.client
        .from('follows')
        .select('following_id')
        .eq('follower_id', me);
    state = {for (final r in rows) r['following_id'] as String};
  }

  bool isFollowing(String userId) => state.contains(userId);

  Future<void> follow(String userId) async {
    if (!SupabaseConfig.isInitialized) return;
    final me = SupabaseConfig.client.auth.currentUser?.id;
    if (me == null || me == userId) return;
    state = {...state, userId}; // optimistic
    try {
      await SupabaseConfig.client.from('follows').insert({
        'follower_id': me,
        'following_id': userId,
      });
    } catch (_) {
      state = state.difference({userId}); // revert
    }
  }

  Future<void> unfollow(String userId) async {
    if (!SupabaseConfig.isInitialized) return;
    final me = SupabaseConfig.client.auth.currentUser?.id;
    if (me == null) return;
    state = state.difference({userId}); // optimistic
    try {
      await SupabaseConfig.client
          .from('follows')
          .delete()
          .eq('follower_id', me)
          .eq('following_id', userId);
    } catch (_) {
      state = {...state, userId}; // revert
    }
  }
}

final followProvider =
    NotifierProvider<FollowNotifier, Set<String>>(FollowNotifier.new);

/// Follower/following counts for a specific profile.
final followCountsProvider =
    FutureProvider.family<Map<String, int>, String>((ref, userId) async {
  if (!SupabaseConfig.isInitialized) {
    return {'follower_count': 0, 'following_count': 0};
  }
  final row = await SupabaseConfig.client
      .from('profiles')
      .select('follower_count, following_count')
      .eq('id', userId)
      .maybeSingle();
  if (row == null) return {'follower_count': 0, 'following_count': 0};
  return {
    'follower_count': (row['follower_count'] as int?) ?? 0,
    'following_count': (row['following_count'] as int?) ?? 0,
  };
});
