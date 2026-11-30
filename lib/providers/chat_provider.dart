import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../models/chat.dart';
import '../models/user_profile.dart';
import 'auth_provider.dart';

// ── Chat rooms list with Supabase Realtime ─────────────────────────

class ChatRoomsNotifier extends AsyncNotifier<List<ChatRoom>> {
  RealtimeChannel? _channel;

  @override
  Future<List<ChatRoom>> build() async {
    ref.onDispose(() => _channel?.unsubscribe());
    _subscribe();
    return _fetch();
  }

  Future<List<ChatRoom>> _fetch() async {
    if (!SupabaseConfig.isInitialized) return [];
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return [];

    // Get conversations the user is a member of
    final memberships = await SupabaseConfig.client
        .from('conversation_members')
        .select('conversation_id, last_read_at')
        .eq('user_id', userId);

    if (memberships.isEmpty) return [];
    final roomIds = memberships.map((m) => m['conversation_id'] as String).toList();

    final rooms = await SupabaseConfig.client
        .from('conversations')
        .select()
        .inFilter('id', roomIds)
        .order('created_at', ascending: false);

    final result = <ChatRoom>[];
    for (final r in rooms) {
      final convId = r['id'] as String;

      // Fetch members
      final memberData = await SupabaseConfig.client
          .from('conversation_members')
          .select('profiles(*)')
          .eq('conversation_id', convId);

      final members = <UserProfile>[];
      for (final m in memberData) {
        if (m['profiles'] != null) {
          members.add(
            UserProfile.fromMap(m['profiles'] as Map<String, dynamic>),
          );
        }
      }

      // Fetch last message
      final lastMsgData = await SupabaseConfig.client
          .from('messages')
          .select('*, profiles(*)')
          .eq('conversation_id', convId)
          .order('created_at', ascending: false)
          .limit(1)
          .maybeSingle();

      final lastMsg =
          lastMsgData != null ? ChatMessage.fromMap(lastMsgData) : null;

      // Unread count
      final myMembership = memberships.firstWhere(
        (m) => m['conversation_id'] == convId,
        orElse: () => <String, dynamic>{},
      );
      final lastReadStr = myMembership['last_read_at'] as String?;
      int unread = 0;
      if (lastReadStr != null) {
        final unreadData = await SupabaseConfig.client
            .from('messages')
            .select('id')
            .eq('conversation_id', convId)
            .neq('sender_id', userId)
            .gt('created_at', lastReadStr);
        unread = unreadData.length;
      }

      result.add(
        ChatRoom(
          id: convId,
          name: r['title'] as String?,
          isDirect: !(r['is_group'] as bool? ?? false),
          members: members,
          lastMessage: lastMsg,
          unreadCount: unread,
          updatedAt: lastMsg?.createdAt ?? DateTime.parse(r['created_at'] as String),
        ),
      );
    }
    return result;
  }

  void _subscribe() {
    if (!SupabaseConfig.isInitialized) return;
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;

    _channel = SupabaseConfig.client
        .channel('conversations_$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          callback: (_) async {
            final fresh = await _fetch();
            if (state.hasValue) state = AsyncData(fresh);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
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

  Future<ChatRoom> createDirectMessage(String otherUserId) async {
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) throw Exception('Not authenticated');

    // Check if DM already exists
    final existing = state.value?.where((r) {
      return r.isDirect &&
          r.members.any((m) => m.id == otherUserId) &&
          r.members.any((m) => m.id == userId);
    }).firstOrNull;
    if (existing != null) return existing;

    // Create new conversation
    final room = await SupabaseConfig.client
        .from('conversations')
        .insert({
          'is_group': false,
          'created_by': userId,
        })
        .select()
        .single();

    // Add both members
    await SupabaseConfig.client.from('conversation_members').insert([
      {'conversation_id': room['id'], 'user_id': userId},
      {'conversation_id': room['id'], 'user_id': otherUserId},
    ]);

    await refresh();
    return state.value!.firstWhere((r) => r.id == room['id'] as String);
  }
}

final chatRoomsProvider =
    AsyncNotifierProvider<ChatRoomsNotifier, List<ChatRoom>>(
      ChatRoomsNotifier.new,
    );

// ── Messages in a conversation ────────────────────────────────────

class MessagesNotifier extends FamilyAsyncNotifier<List<ChatMessage>, String> {
  RealtimeChannel? _channel;

  @override
  Future<List<ChatMessage>> build(String roomId) async {
    ref.onDispose(() => _channel?.unsubscribe());
    _subscribe(roomId);
    return _fetch(roomId);
  }

  Future<List<ChatMessage>> _fetch(String roomId) async {
    if (!SupabaseConfig.isInitialized) return [];
    final data = await SupabaseConfig.client
        .from('messages')
        .select('*, profiles(*)')
        .eq('conversation_id', roomId)
        .order('created_at')
        .limit(100);
    return [for (final m in data) ChatMessage.fromMap(m)];
  }

  void _subscribe(String roomId) {
    if (!SupabaseConfig.isInitialized) return;
    _channel = SupabaseConfig.client
        .channel('public:messages:$roomId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: roomId,
          ),
          callback: (payload) async {
            final msgData = await SupabaseConfig.client
                .from('messages')
                .select('*, profiles(*)')
                .eq('id', payload.newRecord['id'] as String)
                .single();
            final msg = ChatMessage.fromMap(msgData);
            if (state.hasValue) {
              state = AsyncData([...state.value!, msg]);
            }
          },
        )
        .subscribe();
  }

  Future<void> send(String content) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) return;
    final roomId = arg;
    await SupabaseConfig.client.from('messages').insert({
      'conversation_id': roomId,
      'sender_id': userId,
      'body': content,
    });
  }

  Future<void> markRead() async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null || !state.hasValue) return;
    final roomId = arg;
    await SupabaseConfig.client
        .from('conversation_members')
        .update({'last_read_at': DateTime.now().toIso8601String()})
        .eq('conversation_id', roomId)
        .eq('user_id', userId);
  }
}

final messagesProvider =
    AsyncNotifierProviderFamily<MessagesNotifier, List<ChatMessage>, String>(
      MessagesNotifier.new,
    );
