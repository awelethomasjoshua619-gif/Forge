import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/supabase/supabase_config.dart';

// ── Moderation provider — Block & Report (Apple/Google UGC requirement) ──

class ModerationNotifier extends Notifier<Set<String>> {
  /// Set of user IDs the current user has blocked.
  @override
  Set<String> build() {
    _loadBlocked();
    return {};
  }

  Future<void> _loadBlocked() async {
    if (!SupabaseConfig.isInitialized) return;
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;
    final rows = await SupabaseConfig.client
        .from('user_blocks')
        .select('blocked_id')
        .eq('blocker_id', userId);
    state = {for (final r in rows) r['blocked_id'] as String};
  }

  /// Returns true if [userId] is currently blocked by the signed-in user.
  bool isBlocked(String userId) => state.contains(userId);

  /// Block a user. Idempotent — safe to call twice.
  Future<void> blockUser(String userId) async {
    if (!SupabaseConfig.isInitialized) return;
    final me = SupabaseConfig.client.auth.currentUser?.id;
    if (me == null || me == userId) return;
    await SupabaseConfig.client.from('user_blocks').upsert({
      'blocker_id': me,
      'blocked_id': userId,
    });
    state = {...state, userId};
  }

  /// Unblock a user.
  Future<void> unblockUser(String userId) async {
    if (!SupabaseConfig.isInitialized) return;
    final me = SupabaseConfig.client.auth.currentUser?.id;
    if (me == null) return;
    await SupabaseConfig.client
        .from('user_blocks')
        .delete()
        .eq('blocker_id', me)
        .eq('blocked_id', userId);
    state = state.difference({userId});
  }

  /// Report a post for the given [reason].
  Future<void> reportPost(String postId, String reason) async {
    if (!SupabaseConfig.isInitialized) return;
    final me = SupabaseConfig.client.auth.currentUser?.id;
    if (me == null) return;
    await SupabaseConfig.client.from('content_reports').upsert({
      'reporter_id': me,
      'post_id': postId,
      'reason': reason,
      'status': 'pending',
    });
  }

  /// Report a comment for the given [reason].
  Future<void> reportComment(String commentId, String reason) async {
    if (!SupabaseConfig.isInitialized) return;
    final me = SupabaseConfig.client.auth.currentUser?.id;
    if (me == null) return;
    await SupabaseConfig.client.from('content_reports').upsert({
      'reporter_id': me,
      'comment_id': commentId,
      'reason': reason,
      'status': 'pending',
    });
  }
}

final moderationProvider =
    NotifierProvider<ModerationNotifier, Set<String>>(ModerationNotifier.new);
