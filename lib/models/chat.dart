import 'user_profile.dart';

class ChatRoom {
  final String id;
  final String? name;
  final String? avatarUrl;
  final bool isDirect;
  final bool isOnline;
  final List<UserProfile> members;
  final ChatMessage? lastMessage;
  final int unreadCount;
  final DateTime? updatedAt;

  const ChatRoom({
    required this.id,
    this.name,
    this.avatarUrl,
    required this.isDirect,
    this.isOnline = false,
    this.members = const [],
    this.lastMessage,
    this.unreadCount = 0,
    this.updatedAt,
  });

  factory ChatRoom.fromMap(Map<String, dynamic> m) => ChatRoom(
    id: m['id'] as String,
    name: (m['title'] ?? m['name']) as String?,
    avatarUrl: m['avatar_url'] as String?,
    isDirect: m['is_group'] != null ? !(m['is_group'] as bool) : (m['is_direct'] as bool? ?? true),
    isOnline: m['is_online'] as bool? ?? false,
    updatedAt: m['updated_at'] != null
        ? DateTime.parse(m['updated_at'] as String)
        : (m['created_at'] != null ? DateTime.parse(m['created_at'] as String) : null),
  );

  String displayName(String currentUserId) {
    if (name != null && name!.isNotEmpty) return name!;
    if (isDirect && members.isNotEmpty) {
      final other = members.firstWhere(
        (m) => m.id != currentUserId,
        orElse: () => members.first,
      );
      return other.name;
    }
    return 'Brothers Group';
  }

  String? displayAvatar(String currentUserId) {
    if (avatarUrl != null && avatarUrl!.isNotEmpty) return avatarUrl;
    if (isDirect && members.isNotEmpty) {
      final other = members.firstWhere(
        (m) => m.id != currentUserId,
        orElse: () => members.first,
      );
      return other.avatarUrl;
    }
    return null;
  }

  ChatRoom copyWith({
    String? id,
    String? name,
    String? avatarUrl,
    bool? isDirect,
    bool? isOnline,
    List<UserProfile>? members,
    ChatMessage? lastMessage,
    int? unreadCount,
    DateTime? updatedAt,
  }) {
    return ChatRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isDirect: isDirect ?? this.isDirect,
      isOnline: isOnline ?? this.isOnline,
      members: members ?? this.members,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class ChatMessage {
  final String id;
  final String roomId;
  final String senderId;
  final UserProfile? sender;
  final String content;
  final String type; // 'text' | 'image' | 'system'
  final bool isRead;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.senderId,
    this.sender,
    required this.content,
    this.type = 'text',
    this.isRead = false,
    required this.createdAt,
  });

  factory ChatMessage.fromMap(Map<String, dynamic> m) => ChatMessage(
    id: m['id'] as String,
    roomId: (m['conversation_id'] ?? m['room_id'] ?? '') as String,
    senderId: (m['sender_id'] ?? '') as String,
    sender:
        m['profiles'] != null
            ? UserProfile.fromMap(m['profiles'] as Map<String, dynamic>)
            : null,
    content: (m['body'] ?? m['content'] ?? '') as String,
    type: m['type'] as String? ?? 'text',
    isRead: m['is_read'] as bool? ?? false,
    createdAt: DateTime.parse(
      m['created_at'] as String? ?? DateTime.now().toIso8601String(),
    ),
  );

  ChatMessage copyWith({
    String? id,
    String? roomId,
    String? senderId,
    UserProfile? sender,
    String? content,
    String? type,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      senderId: senderId ?? this.senderId,
      sender: sender ?? this.sender,
      content: content ?? this.content,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
