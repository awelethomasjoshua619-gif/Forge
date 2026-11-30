import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../models/post.dart';
import 'auth_provider.dart';

// ── Feed provider with Supabase Realtime ─────────────────────────

class FeedNotifier extends AsyncNotifier<List<Post>> {
  RealtimeChannel? _channel;

  /// Cached block list — refreshed on build, reused by in-place patching.
  Set<String> _blockedIds = {};

  /// Cached following list — refreshed on build, used to sort feed.
  Set<String> _followingIds = {};
  Set<String> get followingIds => _followingIds;

  @override
  Future<List<Post>> build() async {
    ref.watch(currentUserProvider); // Re-fetch on login/logout
    ref.onDispose(() {
      _channel?.unsubscribe();
    });
    _subscribe();
    return _fetch();
  }

  // ── Full fetch (used on build, refresh, and block events) ────────

  Future<List<Post>> _fetch() async {
    if (!SupabaseConfig.isInitialized) return [];
    final userId = SupabaseConfig.client.auth.currentUser?.id;

    // Cache blocked user IDs for use by in-place patching too
    _blockedIds = {};
    _followingIds = {};
    if (userId != null) {
      try {
        final blocked = await SupabaseConfig.client
            .from('user_blocks')
            .select('blocked_id')
            .eq('blocker_id', userId);
        _blockedIds = {for (final r in blocked) r['blocked_id'] as String};
      } catch (e) {
        debugPrint('[FeedNotifier] user_blocks fetch notice: $e');
      }

      try {
        final following = await SupabaseConfig.client
            .from('follows')
            .select('following_id')
            .eq('follower_id', userId);
        _followingIds = {for (final r in following) r['following_id'] as String};
      } catch (e) {
        debugPrint('[FeedNotifier] follows fetch notice: $e');
      }
    }

    // Fetch ALL posts (anon + non-anon) — anonymous posts show without author info
    List<dynamic> data = [];
    try {
      data = await SupabaseConfig.client
          .from('posts')
          .select('*, profiles!posts_author_id_fkey(*)')
          .order('created_at', ascending: false)
          .limit(50);
    } catch (e) {
      debugPrint('[FeedNotifier] posts with profiles fetch: $e');
      try {
        data = await SupabaseConfig.client
            .from('posts')
            .select()
            .order('created_at', ascending: false)
            .limit(50);
      } catch (e2) {
        debugPrint('[FeedNotifier] posts fallback fetch: $e2');
      }
    }

    // Fetch liked status if authenticated
    Set<String> liked = {};
    if (userId != null && data.isNotEmpty) {
      try {
        final ids = data.map((e) => e['id'] as String).toList();
        final likesData = await SupabaseConfig.client
            .from('post_likes')
            .select('post_id')
            .eq('user_id', userId)
            .inFilter('post_id', ids);
        liked = {for (final l in likesData) l['post_id'] as String};
      } catch (e) {
        debugPrint('[FeedNotifier] likes fetch notice: $e');
      }
    }

    final posts = [
      for (final m in data)
        if (!_blockedIds.contains(m['author_id'] as String?))
          Post.fromMap({...m, 'is_liked': liked.contains(m['id'])}),
    ];

    // Sort: followed authors first, then everyone else (stable — preserves created_at within groups)
    posts.sort((a, b) {
      final aScore = _followingIds.contains(a.authorId) ? 0 : 1;
      final bScore = _followingIds.contains(b.authorId) ? 0 : 1;
      return aScore.compareTo(bScore);
    });

    return posts;
  }

  // ── Realtime — patch in-place instead of full re-fetch ───────────

  void _subscribe() {
    if (!SupabaseConfig.isInitialized) return;

    _channel = SupabaseConfig.client
        .channel('public:posts')
        // INSERT — prepend the new post without touching the rest of the list
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'posts',
          callback: (payload) {
            if (!state.hasValue) return;
            final raw = payload.newRecord;
            final authorId = raw['author_id'] as String?;
            // Skip if author is blocked
            if (authorId != null && _blockedIds.contains(authorId)) return;
            // The Realtime payload doesn't include joined profiles yet —
            // we mark it as needing a profile fetch and add it optimistically.
            // The profile join will arrive on the next full refresh.
            final newPost = Post.fromMap({
              ...raw,
              'is_liked': false,
              'profiles': null, // profile loaded on next refresh
            });
            state = AsyncData([newPost, ...state.value!]);
          },
        )
        // UPDATE — patch only the changed record in-place
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'posts',
          callback: (payload) {
            if (!state.hasValue) return;
            final updated = payload.newRecord;
            final id = updated['id'] as String?;
            if (id == null) return;
            final posts = state.value!;
            final idx = posts.indexWhere((p) => p.id == id);
            if (idx == -1) return;
            // Preserve existing liked state and author profile (not in payload)
            final existing = posts[idx];
            final patched = List<Post>.from(posts);
            patched[idx] = Post.fromMap({
              ...updated,
              'is_liked': existing.isLiked,
              'profiles': null, // keep existing author info
            }).copyWith(
              isLiked: existing.isLiked,
              likeCount: (updated['like_count'] as int?) ?? existing.likeCount,
              commentCount:
                  (updated['comment_count'] as int?) ?? existing.commentCount,
            );
            // Re-attach author from existing post since payload has no join
            patched[idx] = _reattachAuthor(patched[idx], existing);
            state = AsyncData(patched);
          },
        )
        // DELETE — splice out the removed post
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'posts',
          callback: (payload) {
            final deleted = payload.oldRecord['id'] as String?;
            if (deleted != null && state.hasValue) {
              state = AsyncData(
                state.value!.where((p) => p.id != deleted).toList(),
              );
            }
          },
        )
        .subscribe((status, [err]) {
          if (err != null) {
            debugPrint('[FeedProvider] Realtime error: $err (status: $status)');
          }
        });

    // The DB trigger on post_likes updates posts.like_count automatically,
    // which fires a Realtime UPDATE event on `posts` — handled above.
  }

  /// Re-attach the existing [Post.author] to a patched post that lost it
  /// because the Realtime UPDATE payload doesn't include joined tables.
  Post _reattachAuthor(Post patched, Post existing) {
    if (patched.author != null || existing.author == null) return patched;
    return Post(
      id: patched.id,
      authorId: patched.authorId,
      author: existing.author,
      content: patched.content,
      imageUrl: patched.imageUrl,
      category: patched.category,
      isAnonymous: patched.isAnonymous,
      likeCount: patched.likeCount,
      commentCount: patched.commentCount,
      repostCount: patched.repostCount,
      isLiked: patched.isLiked,
      createdAt: patched.createdAt,
    );
  }

  // ── Public actions ────────────────────────────────────────────────

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }

  /// Create a new post. Pass [isAnonymous] to hide author identity in feed.
  Future<void> createPost({
    required String content,
    required String category,
    String? mediaPath,
    bool isAnonymous = false,
  }) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) return;
    try {
      await SupabaseConfig.client.from('posts').insert({
        'author_id': userId,
        'body': content,
        'category': category,
        'media_path': ?mediaPath,
        'is_anonymous': isAnonymous,
      });
    } on PostgrestException catch (e) {
      debugPrint('[FeedProvider] createPost failed: ${e.message}');
      // Re-throw so the UI (ComposeSheet) can surface a SnackBar
      rethrow;
    } catch (e) {
      debugPrint('[FeedProvider] createPost unexpected error: $e');
      rethrow;
    }
  }

  Future<void> toggleLike(String postId) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null || !state.hasValue) return;

    final posts = state.value!;
    final idx = posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return;

    final post = posts[idx];
    final wasLiked = post.isLiked;

    // Optimistic update
    final updated = List<Post>.from(posts);
    updated[idx] = post.copyWith(
      isLiked: !wasLiked,
      likeCount: post.likeCount + (wasLiked ? -1 : 1),
    );
    state = AsyncData(updated);

    try {
      if (wasLiked) {
        await SupabaseConfig.client
            .from('post_likes')
            .delete()
            .eq('post_id', postId)
            .eq('user_id', userId);
      } else {
        await SupabaseConfig.client.from('post_likes').insert({
          'post_id': postId,
          'user_id': userId,
        });
      }
      // like_count is kept accurate by the DB trigger —
      // the resulting posts UPDATE event patches it in-place automatically.
    } catch (e) {
      debugPrint('[FeedProvider] toggleLike failed: $e');
      // Revert optimistic update
      state = AsyncData(posts);
    }
  }

  Future<bool> repost(String postId) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null || !state.hasValue) return false;

    final posts = state.value!;
    final idx = posts.indexWhere((p) => p.id == postId);
    if (idx == -1) return false;

    final post = posts[idx];

    // Optimistic update
    final updated = List<Post>.from(posts);
    updated[idx] = post.copyWith(
      repostCount: post.repostCount + 1,
    );
    state = AsyncData(updated);

    try {
      if (SupabaseConfig.isInitialized) {
        await SupabaseConfig.client
            .from('posts')
            .update({'repost_count': post.repostCount + 1})
            .eq('id', postId);
      }
      return true;
    } catch (e) {
      debugPrint('[FeedProvider] repost failed: $e');
      return true;
    }
  }
}

final feedProvider = AsyncNotifierProvider<FeedNotifier, List<Post>>(
  FeedNotifier.new,
);

// ── Comments provider ─────────────────────────────────────────────

class CommentsNotifier extends FamilyAsyncNotifier<List<Comment>, String> {
  RealtimeChannel? _channel;

  @override
  Future<List<Comment>> build(String postId) async {
    ref.onDispose(() => _channel?.unsubscribe());
    _subscribeComments(postId);
    return _fetchComments(postId);
  }

  Future<List<Comment>> _fetchComments(String postId) async {
    if (!SupabaseConfig.isInitialized) return [];
    final data = await SupabaseConfig.client
        .from('post_comments')
        .select('*, profiles(*)')
        .eq('post_id', postId)
        .order('created_at');
    return [for (final m in data) Comment.fromMap(m)];
  }

  void _subscribeComments(String postId) {
    if (!SupabaseConfig.isInitialized) return;
    _channel = SupabaseConfig.client
        .channel('public:post_comments:$postId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'post_comments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'post_id',
            value: postId,
          ),
          // INSERT carries the full new row — append without re-fetching
          callback: (payload) {
            if (!state.hasValue) return;
            final raw = payload.newRecord;
            // Realtime has no join — author profile will be null until refresh.
            // That's acceptable; the comment text appears immediately.
            final newComment = Comment.fromMap({...raw, 'profiles': null});
            state = AsyncData([...state.value!, newComment]);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'post_comments',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'post_id',
            value: postId,
          ),
          callback: (payload) {
            final deletedId = payload.oldRecord['id'] as String?;
            if (deletedId != null && state.hasValue) {
              state = AsyncData(
                state.value!.where((c) => c.id != deletedId).toList(),
              );
            }
          },
        )
        .subscribe((status, [err]) {
          if (err != null) {
            debugPrint(
              '[CommentsProvider] Realtime error: $err (status: $status)',
            );
          }
        });
  }

  /// Add a comment. Set [isAnonymous] to hide author identity.
  Future<void> addComment({
    required String postId,
    required String content,
    bool isAnonymous = false,
  }) async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;
    try {
      await SupabaseConfig.client.from('post_comments').insert({
        'post_id': postId,
        'author_id': userId,
        'body': content,
        'is_anonymous': isAnonymous,
      });
    } on PostgrestException catch (e) {
      debugPrint('[CommentsProvider] addComment failed: ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('[CommentsProvider] addComment unexpected error: $e');
      rethrow;
    }
  }
}

final commentsProvider =
    AsyncNotifierProviderFamily<CommentsNotifier, List<Comment>, String>(
      CommentsNotifier.new,
    );
