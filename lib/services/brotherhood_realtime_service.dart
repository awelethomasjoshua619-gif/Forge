import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../models/brother_story.dart';
import '../models/challenge.dart';
import '../models/upcoming_event.dart';
import '../models/user_profile.dart';
import '../models/chat.dart';
import '../providers/auth_provider.dart';

/// BrotherhoodRealtimeService
/// Central real-time reactive service powered by Supabase Realtime subscriptions.
/// Handles stories, upcoming events, challenges, conversations, and live messaging.
class BrotherhoodRealtimeService {
  BrotherhoodRealtimeService._() {
    _initialize();
  }
  static final instance = BrotherhoodRealtimeService._();

  // Channels
  RealtimeChannel? _profilesChannel;
  RealtimeChannel? _eventsChannel;
  RealtimeChannel? _challengesChannel;
  RealtimeChannel? _conversationsChannel;
  final Map<String, RealtimeChannel> _messageChannels = {};

  // ── Active Stories ──────────────────────────────────────────────
  List<BrotherStory> _stories = [];
  final StreamController<List<BrotherStory>> _storiesController =
      StreamController<List<BrotherStory>>.broadcast();
  Stream<List<BrotherStory>> get storiesStream async* {
    yield List.unmodifiable(_stories);
    yield* _storiesController.stream;
  }

  // ── Upcoming Events ─────────────────────────────────────────────
  List<UpcomingEvent> _events = [];
  final StreamController<List<UpcomingEvent>> _eventsController =
      StreamController<List<UpcomingEvent>>.broadcast();
  Stream<List<UpcomingEvent>> get eventsStream async* {
    yield List.unmodifiable(_events);
    yield* _eventsController.stream;
  }

  // ── Challenges ──────────────────────────────────────────────────
  List<Challenge> _challenges = [];
  final StreamController<List<Challenge>> _challengesController =
      StreamController<List<Challenge>>.broadcast();
  Stream<List<Challenge>> get challengesStream async* {
    yield List.unmodifiable(_challenges);
    yield* _challengesController.stream;
  }

  // ── Chat Rooms / Conversations ──────────────────────────────────
  List<ChatRoom> _rooms = [];
  final StreamController<List<ChatRoom>> _roomsController =
      StreamController<List<ChatRoom>>.broadcast();
  Stream<List<ChatRoom>> get roomsStream async* {
    yield List.unmodifiable(_rooms);
    yield* _roomsController.stream;
  }

  // ── Room Messages ───────────────────────────────────────────────
  final Map<String, List<ChatMessage>> _roomMessages = {};
  final Map<String, StreamController<List<ChatMessage>>> _roomControllers = {};

  // ── Mentor Availability ─────────────────────────────────────────
  final Map<int, bool> _juneAvailability = {
    1: true, 2: false, 4: true, 5: true, 6: true, 7: false,
    8: true, 9: true, 11: false, 12: true, 13: true, 15: true,
    16: false, 17: true, 18: true, 20: true, 21: true, 22: false,
    23: true, 24: true, 25: false, 26: true, 28: true, 29: true, 30: false,
  };
  final StreamController<Map<int, bool>> _availabilityController =
      StreamController<Map<int, bool>>.broadcast();
  Stream<Map<int, bool>> get availabilityStream async* {
    yield Map.unmodifiable(_juneAvailability);
    yield* _availabilityController.stream;
  }

  UserProfile _mentorProfile = UserProfile(
    id: '',
    username: 'mentor',
    displayName: 'Brotherhood Mentor',
    bio: '',
    tier: 'elder',
    isVerified: false,
    isOnline: false,
    rating: 0.0,
    reviewsCount: 0,
    tags: const [],
    createdAt: DateTime(2025, 1, 1),
  );
  UserProfile get mentorProfile => _mentorProfile;

  String? get _currentUserId {
    if (!SupabaseConfig.isInitialized) return null;
    return SupabaseConfig.client.auth.currentUser?.id;
  }

  void _initialize() {
    if (!SupabaseConfig.isInitialized) return;
    refreshAll();
  }

  Future<void> refreshAll() async {
    if (!SupabaseConfig.isInitialized) return;
    _setupRealtimeSubscriptions();
    await Future.wait([
      _fetchStories(),
      _fetchEvents(),
      _fetchChallenges(),
      _fetchRooms(),
      _fetchMentorProfile(),
    ]);
  }

  void _setupRealtimeSubscriptions() {
    if (!SupabaseConfig.isInitialized) return;
    final client = SupabaseConfig.client;

    // 1. Profiles Realtime
    _profilesChannel = client
        .channel('public:profiles_realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'profiles',
          callback: (_) {
            _fetchStories();
            _fetchMentorProfile();
          },
        )
        .subscribe();

    // 2. Events Realtime
    _eventsChannel = client
        .channel('public:events_realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'events',
          callback: (_) => _fetchEvents(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'event_attendees',
          callback: (_) => _fetchEvents(),
        )
        .subscribe();

    // 3. Challenges Realtime
    _challengesChannel = client
        .channel('public:challenges_realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'challenges',
          callback: (_) => _fetchChallenges(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'challenge_participants',
          callback: (_) => _fetchChallenges(),
        )
        .subscribe();

    // 4. Conversations Realtime
    _conversationsChannel = client
        .channel('public:conversations_realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          callback: (_) => _fetchRooms(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          callback: (_) => _fetchRooms(),
        )
        .subscribe();
  }

  // ── 1. Realtime Stories / Active Brothers ─────────────────────────
  Future<void> _fetchStories() async {
    if (!SupabaseConfig.isInitialized) return;
    try {
      final client = SupabaseConfig.client;
      final currentUid = _currentUserId;

      final data = await client
          .from('profiles')
          .select()
          .order('updated_at', ascending: false)
          .limit(20);

      final stories = <BrotherStory>[];

      // Add current user first
      if (currentUid != null) {
        final me = data.firstWhere(
          (p) => p['id'] == currentUid,
          orElse: () => <String, dynamic>{},
        );
        stories.add(
          BrotherStory(
            id: 'story-me',
            userId: currentUid,
            name: me['display_name'] ?? me['username'] ?? 'You',
            avatarUrl: me['avatar_url'] as String?,
            isUser: true,
            hasUnread: false,
            createdAt: DateTime.now(),
          ),
        );
      }

      // Fetch IDs of brothers the current user actually follows
      Set<String> followingIds = {};
      if (currentUid != null) {
        try {
          final followRows = await client
              .from('follows')
              .select('following_id')
              .eq('follower_id', currentUid);
          followingIds = {for (final r in followRows) r['following_id'] as String};
        } catch (_) {}
      }

      for (final p in data) {
        final pid = p['id'] as String?;
        if (pid == null || pid == currentUid) continue;
        // Strictly only show updates from brothers the user is actively following!
        if (!followingIds.contains(pid)) continue;

        stories.add(
          BrotherStory(
            id: 'story-$pid',
            userId: pid,
            name: (p['display_name'] ?? p['username'] ?? 'Brother') as String,
            avatarUrl: p['avatar_url'] as String?,
            isUser: false,
            hasUnread: p['is_online'] as bool? ?? false,
            createdAt: DateTime.parse(
              p['updated_at'] as String? ?? DateTime.now().toIso8601String(),
            ),
          ),
        );
      }

      _stories = stories;
      _storiesController.add(List.unmodifiable(_stories));
    } catch (e) {
      debugPrint('[Realtime] Error in _fetchStories: $e');
      _storiesController.add(List.unmodifiable(_stories));
    }
  }

  Future<void> addStory(String title) async {
    if (!SupabaseConfig.isInitialized) {
      final newStory = BrotherStory(
        id: 'story-${DateTime.now().millisecondsSinceEpoch}',
        userId: 'user-me',
        name: 'You',
        isUser: true,
        hasUnread: false,
        createdAt: DateTime.now(),
      );
      if (_stories.isNotEmpty && _stories.first.isUser) {
        _stories[0] = newStory;
      } else {
        _stories.insert(0, newStory);
      }
      _storiesController.add(List.unmodifiable(_stories));
      return;
    }

    final userId = _currentUserId;
    if (userId == null) return;

    try {
      // Post to posts table and update profile bio/updated_at
      await SupabaseConfig.client.from('posts').insert({
        'author_id': userId,
        'body': title,
        'category': 'general',
      });

      await SupabaseConfig.client.from('profiles').update({
        'bio': title,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);

      await _fetchStories();
    } catch (_) {}
  }

  // ── 2. Realtime Upcoming Events ──────────────────────────────────
  Future<void> _fetchEvents() async {
    if (!SupabaseConfig.isInitialized) return;
    try {
      final client = SupabaseConfig.client;
      final currentUid = _currentUserId;

      final data = await client
          .from('events')
          .select('*, profiles!events_created_by_fkey(*), event_attendees(*)')
          .order('starts_at', ascending: true)
          .limit(20);

      final events = <UpcomingEvent>[];
      for (final m in data) {
        events.add(UpcomingEvent.fromMap(m, currentUserId: currentUid));
      }

      _events = events;
      _eventsController.add(List.unmodifiable(_events));
    } catch (e) {
      debugPrint('[Realtime] Error in _fetchEvents: $e');
      _eventsController.add(List.unmodifiable(_events));
    }
  }

  Future<void> toggleJoinEvent(String eventId) async {
    final uid = _currentUserId;
    if (uid == null || !SupabaseConfig.isInitialized) {
      final idx = _events.indexWhere((e) => e.id == eventId);
      if (idx != -1) {
        _events[idx] = _events[idx].copyWith(isJoined: !_events[idx].isJoined);
        _eventsController.add(List.unmodifiable(_events));
      }
      return;
    }

    try {
      final existing = await SupabaseConfig.client
          .from('event_attendees')
          .select()
          .eq('event_id', eventId)
          .eq('user_id', uid)
          .maybeSingle();

      if (existing != null) {
        await SupabaseConfig.client
            .from('event_attendees')
            .delete()
            .eq('event_id', eventId)
            .eq('user_id', uid);
      } else {
        await SupabaseConfig.client.from('event_attendees').insert({
          'event_id': eventId,
          'user_id': uid,
        });
      }
      await _fetchEvents();
    } catch (_) {}
  }

  Future<void> bookCall({
    required DateTime date,
    required String timeRange,
    required String mentorName,
    String? mentorAvatar,
  }) async {
    final uid = _currentUserId;
    if (uid == null || !SupabaseConfig.isInitialized) {
      final newEvent = UpcomingEvent(
        id: 'event-booked-${DateTime.now().millisecondsSinceEpoch}',
        title: '1-on-1 Mentorship Call',
        mentorName: mentorName,
        mentorAvatar: mentorAvatar,
        date: date,
        timeRange: timeRange,
        category: 'Direct Mentorship',
        isJoined: true,
      );
      _events.insert(0, newEvent);
      _eventsController.add(List.unmodifiable(_events));
      return;
    }

    try {
      final inserted = await SupabaseConfig.client
          .from('events')
          .insert({
            'title': '1-on-1 Mentorship Call',
            'description': 'Mentorship session with $mentorName',
            'starts_at': date.toIso8601String(),
            'ends_at': date.add(const Duration(hours: 1)).toIso8601String(),
            'location_label': 'Direct Mentorship',
            'created_by': uid,
          })
          .select()
          .single();

      await SupabaseConfig.client.from('event_attendees').insert({
        'event_id': inserted['id'],
        'user_id': uid,
      });

      await _fetchEvents();
    } catch (_) {}
  }

  // ── 3. Realtime Challenges ───────────────────────────────────────
  Future<void> _fetchChallenges() async {
    if (!SupabaseConfig.isInitialized) return;
    try {
      final client = SupabaseConfig.client;
      final currentUid = _currentUserId;

      final data = await client
          .from('challenges')
          .select('*, challenge_participants(*, profiles(*))')
          .order('created_at', ascending: true)
          .limit(20);

      final challenges = <Challenge>[];
      for (final m in data) {
        challenges.add(Challenge.fromMap(m, currentUserId: currentUid));
      }

      _challenges = challenges;
      _challengesController.add(List.unmodifiable(_challenges));
    } catch (e) {
      debugPrint('[Realtime] Error in _fetchChallenges: $e');
      _challengesController.add(List.unmodifiable(_challenges));
    }
  }

  Future<void> logChallengeProgress(String challengeId, int amount) async {
    final uid = _currentUserId;
    if (uid == null || !SupabaseConfig.isInitialized) {
      final idx = _challenges.indexWhere((c) => c.id == challengeId);
      if (idx != -1) {
        final cur = _challenges[idx];
        final newCount = (cur.currentCount + amount).clamp(0, cur.targetCount);
        final newProgress = (newCount / cur.targetCount).clamp(0.0, 1.0);
        _challenges[idx] = cur.copyWith(
          currentCount: newCount,
          progress: newProgress,
        );
        _challengesController.add(List.unmodifiable(_challenges));
      }
      return;
    }

    try {
      final existing = await SupabaseConfig.client
          .from('challenge_participants')
          .select()
          .eq('challenge_id', challengeId)
          .eq('user_id', uid)
          .maybeSingle();

      if (existing != null) {
        final currentProgress = (existing['progress'] as num?)?.toInt() ?? 0;
        final newProgress = (currentProgress + amount).clamp(0, 100);
        await SupabaseConfig.client
            .from('challenge_participants')
            .update({'progress': newProgress})
            .eq('challenge_id', challengeId)
            .eq('user_id', uid);
      } else {
        await SupabaseConfig.client.from('challenge_participants').insert({
          'challenge_id': challengeId,
          'user_id': uid,
          'progress': amount.clamp(0, 100),
        });
      }

      await _fetchChallenges();
    } catch (_) {}
  }

  Future<void> createChallenge({
    required String title,
    required String description,
    required int targetCount,
    required String tag,
  }) async {
    final uid = _currentUserId;
    if (uid == null || !SupabaseConfig.isInitialized) {
      final newChallenge = Challenge(
        id: 'challenge-${DateTime.now().millisecondsSinceEpoch}',
        tag: tag,
        title: title,
        subtitle: description,
        progress: 0.0,
        currentCount: 0,
        targetCount: targetCount,
        participantUrls: const [],
        extraParticipants: 0,
      );
      _challenges.insert(0, newChallenge);
      _challengesController.add(List.unmodifiable(_challenges));
      return;
    }

    try {
      final inserted = await SupabaseConfig.client
          .from('challenges')
          .insert({
            'title': title,
            'description': description,
            'target': targetCount,
            'tag': tag,
            'created_by': uid,
            'starts_at': DateTime.now().toIso8601String(),
            'ends_at': DateTime.now().add(const Duration(days: 30)).toIso8601String(),
          })
          .select()
          .single();

      await SupabaseConfig.client.from('challenge_participants').insert({
        'challenge_id': inserted['id'],
        'user_id': uid,
        'progress': 0,
      });

      await _fetchChallenges();
    } catch (_) {}
  }

  // ── 4. Realtime Chat Rooms & Conversations ───────────────────────
  Future<void> _fetchRooms() async {
    if (!SupabaseConfig.isInitialized) return;
    try {
      final client = SupabaseConfig.client;
      final uid = _currentUserId;
      if (uid == null) return;

      final memberships = await client
          .from('conversation_members')
          .select('conversation_id, last_read_at')
          .eq('user_id', uid);

      if (memberships.isEmpty) {
        _rooms = [];
        _roomsController.add(List.unmodifiable(_rooms));
        return;
      }
      final cIds = memberships.map((m) => m['conversation_id'] as String).toList();

      final convData = await client
          .from('conversations')
          .select()
          .inFilter('id', cIds)
          .order('created_at', ascending: false);

      final rooms = <ChatRoom>[];
      for (final c in convData) {
        final convId = c['id'] as String;

        // Fetch members with profiles
        final memberRows = await client
            .from('conversation_members')
            .select('user_id, profiles(*)')
            .eq('conversation_id', convId);

        final members = <UserProfile>[];
        for (final mr in memberRows) {
          if (mr['profiles'] != null) {
            members.add(UserProfile.fromMap(mr['profiles'] as Map<String, dynamic>));
          }
        }

        // Fetch last message
        final lastMsgRow = await client
            .from('messages')
            .select('*, profiles(*)')
            .eq('conversation_id', convId)
            .order('created_at', ascending: false)
            .limit(1)
            .maybeSingle();

        final lastMsg = lastMsgRow != null ? ChatMessage.fromMap(lastMsgRow) : null;

        // Unread count
        final myMembership = memberships.firstWhere(
          (m) => m['conversation_id'] == convId,
          orElse: () => <String, dynamic>{},
        );
        final lastReadStr = myMembership['last_read_at'] as String?;
        int unread = 0;
        if (lastReadStr != null) {
          final unreadRows = await client
              .from('messages')
              .select('id')
              .eq('conversation_id', convId)
              .neq('sender_id', uid)
              .gt('created_at', lastReadStr);
          unread = unreadRows.length;
        }

        rooms.add(
          ChatRoom(
            id: convId,
            name: c['title'] as String?,
            isDirect: !(c['is_group'] as bool? ?? false),
            members: members,
            lastMessage: lastMsg,
            unreadCount: unread,
            updatedAt: lastMsg?.createdAt ?? DateTime.parse(c['created_at'] as String),
          ),
        );
      }

      _rooms = rooms;
      _roomsController.add(List.unmodifiable(_rooms));
    } catch (e) {
      debugPrint('[Realtime] Error in _fetchRooms: $e');
      _roomsController.add(List.unmodifiable(_rooms));
    }
  }

  Stream<List<ChatMessage>> getMessagesStream(String roomId) async* {
    if (!_roomControllers.containsKey(roomId)) {
      _roomControllers[roomId] = StreamController<List<ChatMessage>>.broadcast();
    }

    if (SupabaseConfig.isInitialized) {
      _fetchRoomMessages(roomId);
      _subscribeToRoomMessages(roomId);
    }
    yield List.unmodifiable(_roomMessages[roomId] ?? []);
    yield* _roomControllers[roomId]!.stream;
  }

  Future<void> _fetchRoomMessages(String roomId) async {
    if (!SupabaseConfig.isInitialized) return;
    try {
      final rows = await SupabaseConfig.client
          .from('messages')
          .select('*, profiles(*)')
          .eq('conversation_id', roomId)
          .order('created_at', ascending: true)
          .limit(100);

      final msgs = [for (final r in rows) ChatMessage.fromMap(r)];
      _roomMessages[roomId] = msgs;
      if (_roomControllers.containsKey(roomId) && !_roomControllers[roomId]!.isClosed) {
        _roomControllers[roomId]!.add(List.unmodifiable(msgs));
      }
    } catch (_) {}
  }

  void _subscribeToRoomMessages(String roomId) {
    if (!SupabaseConfig.isInitialized || _messageChannels.containsKey(roomId)) return;

    final channel = SupabaseConfig.client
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
            final newId = payload.newRecord['id'] as String?;
            if (newId != null) {
              final row = await SupabaseConfig.client
                  .from('messages')
                  .select('*, profiles(*)')
                  .eq('id', newId)
                  .maybeSingle();
              if (row != null) {
                final newMsg = ChatMessage.fromMap(row);
                _roomMessages.putIfAbsent(roomId, () => []).add(newMsg);
                if (_roomControllers.containsKey(roomId) &&
                    !_roomControllers[roomId]!.isClosed) {
                  _roomControllers[roomId]!.add(List.unmodifiable(_roomMessages[roomId]!));
                }
                _fetchRooms();
              }
            }
          },
        )
        .subscribe();

    _messageChannels[roomId] = channel;
  }

  Future<void> sendMessage({
    required String roomId,
    required String content,
    required String senderId,
    String type = 'text',
  }) async {
    final uid = _currentUserId ?? senderId;

    if (!SupabaseConfig.isInitialized) {
      final newMsg = ChatMessage(
        id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
        roomId: roomId,
        senderId: uid,
        content: content,
        type: type,
        isRead: false,
        createdAt: DateTime.now(),
      );

      _roomMessages.putIfAbsent(roomId, () => []).add(newMsg);
      if (_roomControllers.containsKey(roomId) && !_roomControllers[roomId]!.isClosed) {
        _roomControllers[roomId]!.add(List.unmodifiable(_roomMessages[roomId]!));
      }

      final rIdx = _rooms.indexWhere((r) => r.id == roomId);
      if (rIdx != -1) {
        final updatedRoom = _rooms[rIdx].copyWith(
          lastMessage: newMsg,
          updatedAt: DateTime.now(),
        );
        _rooms.removeAt(rIdx);
        _rooms.insert(0, updatedRoom);
        _roomsController.add(List.unmodifiable(_rooms));
      }
      return;
    }

    try {
      await SupabaseConfig.client.from('messages').insert({
        'conversation_id': roomId,
        'sender_id': uid,
        'body': content,
        'type': type,
      });
      await _fetchRoomMessages(roomId);
      await _fetchRooms();
    } catch (_) {}
  }

  void sendSystemMessageToRoom(String roomId, String text) {
    sendMessage(roomId: roomId, content: text, senderId: 'system');
  }

  Future<void> markRoomAsRead(String roomId) async {
    final uid = _currentUserId;
    if (uid != null && SupabaseConfig.isInitialized) {
      try {
        await SupabaseConfig.client
            .from('conversation_members')
            .update({'last_read_at': DateTime.now().toIso8601String()})
            .eq('conversation_id', roomId)
            .eq('user_id', uid);
      } catch (_) {}
    }

    final rIdx = _rooms.indexWhere((r) => r.id == roomId);
    if (rIdx != -1 && _rooms[rIdx].unreadCount > 0) {
      _rooms[rIdx] = _rooms[rIdx].copyWith(unreadCount: 0);
      _roomsController.add(List.unmodifiable(_rooms));
    }
  }

  Future<void> markAllRoomsRead() async {
    final uid = _currentUserId;
    if (uid != null && SupabaseConfig.isInitialized) {
      try {
        await SupabaseConfig.client
            .from('conversation_members')
            .update({'last_read_at': DateTime.now().toIso8601String()})
            .eq('user_id', uid);
      } catch (_) {}
    }
    for (int i = 0; i < _rooms.length; i++) {
      if (_rooms[i].unreadCount > 0) {
        _rooms[i] = _rooms[i].copyWith(unreadCount: 0);
      }
    }
    _roomsController.add(List.unmodifiable(_rooms));
  }

  /// Finds an existing direct conversation with [otherUserId] or creates a new one.
  Future<String?> getOrCreateDirectConversation(String otherUserId) async {
    final uid = _currentUserId;
    if (uid == null || !SupabaseConfig.isInitialized) return null;

    try {
      final client = SupabaseConfig.client;

      final myMemberships = await client
          .from('conversation_members')
          .select('conversation_id')
          .eq('user_id', uid);

      final myIds = myMemberships.map((m) => m['conversation_id'] as String).toList();
      if (myIds.isNotEmpty) {
        final match = await client
            .from('conversation_members')
            .select('conversation_id, conversations!inner(is_group)')
            .eq('user_id', otherUserId)
            .eq('conversations.is_group', false)
            .inFilter('conversation_id', myIds)
            .maybeSingle();

        if (match != null) {
          final existingId = match['conversation_id'] as String;
          await _fetchRooms();
          return existingId;
        }
      }

      final convRow = await client
          .from('conversations')
          .insert({'is_group': false})
          .select('id')
          .single();

      final newConvId = convRow['id'] as String;

      await client.from('conversation_members').insert([
        {'conversation_id': newConvId, 'user_id': uid},
        {'conversation_id': newConvId, 'user_id': otherUserId},
      ]);

      await _fetchRooms();
      return newConvId;
    } catch (_) {
      return null;
    }
  }

  // ── 5. Realtime Mentor Profile ──────────────────────────────────
  Future<void> _fetchMentorProfile() async {
    if (!SupabaseConfig.isInitialized) return;
    try {
      final rows = await SupabaseConfig.client
          .from('profiles')
          .select()
          .inFilter('tier', ['mentor', 'elder', 'admin'])
          .limit(1);

      if (rows.isNotEmpty) {
        _mentorProfile = UserProfile.fromMap(rows.first);
      }
    } catch (_) {}
  }

  void markDayBooked(int day) {
    _juneAvailability[day] = false;
    _availabilityController.add(Map.unmodifiable(_juneAvailability));
  }

  void dispose() {
    _profilesChannel?.unsubscribe();
    _eventsChannel?.unsubscribe();
    _challengesChannel?.unsubscribe();
    _conversationsChannel?.unsubscribe();
    for (final ch in _messageChannels.values) {
      ch.unsubscribe();
    }
    _storiesController.close();
    _eventsController.close();
    _challengesController.close();
    _roomsController.close();
    for (final c in _roomControllers.values) {
      c.close();
    }
    _availabilityController.close();
  }
}

// ── Riverpod Providers for Real-time Brotherhood Data ─────────────

final brotherhoodStoriesProvider = StreamProvider<List<BrotherStory>>((ref) {
  ref.watch(currentUserProvider);
  return BrotherhoodRealtimeService.instance.storiesStream;
});

final brotherhoodEventsProvider = StreamProvider<List<UpcomingEvent>>((ref) {
  ref.watch(currentUserProvider);
  return BrotherhoodRealtimeService.instance.eventsStream;
});

final brotherhoodChallengesProvider = StreamProvider<List<Challenge>>((ref) {
  ref.watch(currentUserProvider);
  return BrotherhoodRealtimeService.instance.challengesStream;
});

final brotherhoodRoomsProvider = StreamProvider<List<ChatRoom>>((ref) {
  ref.watch(currentUserProvider);
  return BrotherhoodRealtimeService.instance.roomsStream;
});

final brotherhoodMessagesProvider =
    StreamProvider.family<List<ChatMessage>, String>((ref, roomId) {
  return BrotherhoodRealtimeService.instance.getMessagesStream(roomId);
});

final brotherhoodAvailabilityProvider = StreamProvider<Map<int, bool>>((ref) {
  return BrotherhoodRealtimeService.instance.availabilityStream;
});
