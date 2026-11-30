import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase/supabase_config.dart';
import '../models/vault_post.dart';
import 'auth_provider.dart';

class VaultNotifier extends AsyncNotifier<List<VaultPost>> {
  RealtimeChannel? _channel;

  @override
  Future<List<VaultPost>> build() async {
    ref.watch(currentUserProvider); // Re-fetch on login/logout
    ref.onDispose(() => _channel?.unsubscribe());
    if (SupabaseConfig.isInitialized) {
      _channel = SupabaseConfig.client
          .channel('public:vault_posts')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'vault_posts',
            callback: (_) async {
              final posts = await _fetch();
              if (state.hasValue) state = AsyncData(posts);
            },
          )
          .subscribe();
    }
    return _fetch();
  }

  Future<List<VaultPost>> _fetch() async {
    if (!SupabaseConfig.isInitialized) return [];
    try {
      final rows = await SupabaseConfig.client
          .from('vault_posts')
          .select(
            'id, thread_id, author_alias, body, created_at, vault_threads(slug,title)',
          )
          .order('created_at', ascending: false)
          .limit(50);
      return rows.map((row) => VaultPost.fromMap(row)).toList();
    } catch (e) {
      debugPrint('[VaultNotifier] Error fetching vault posts: $e');
      return [];
    }
  }

  Future<void> createPost({
    required String body,
    required String threadSlug,
  }) async {
    if (!SupabaseConfig.isInitialized) {
      throw StateError('FORGE is not connected. Configure Supabase first.');
    }
    await SupabaseConfig.client.rpc(
      'create_vault_post',
      params: {'p_body': body.trim(), 'p_thread_slug': threadSlug},
    );
    await refresh();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }
}

final vaultProvider = AsyncNotifierProvider<VaultNotifier, List<VaultPost>>(
  VaultNotifier.new,
);
