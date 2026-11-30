enum NotificationType {
  like,
  comment,
  mention,
  follow,
  challenge,
  system,
}

class AppNotification {
  final String id;
  final String userId;
  final String title;
  final String body;
  final NotificationType type;
  final String? actorId;
  final String? actorName;
  final String? actorAvatarUrl;
  final String? resourceId;
  final bool isRead;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    this.actorId,
    this.actorName,
    this.actorAvatarUrl,
    this.resourceId,
    this.isRead = false,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    NotificationType parseType(String? val) {
      switch (val) {
        case 'like':
          return NotificationType.like;
        case 'comment':
          return NotificationType.comment;
        case 'mention':
          return NotificationType.mention;
        case 'follow':
          return NotificationType.follow;
        case 'challenge':
          return NotificationType.challenge;
        default:
          return NotificationType.system;
      }
    }

    return AppNotification(
      id: json['id'] as String,
      userId: json['user_id'] as String? ?? '',
      title: json['title'] as String? ?? 'Brotherhood Update',
      body: json['body'] as String? ?? '',
      type: parseType(json['type'] as String?),
      actorId: json['actor_id'] as String?,
      actorName: json['actor_name'] as String?,
      actorAvatarUrl: json['actor_avatar_url'] as String?,
      resourceId: json['resource_id'] as String?,
      isRead: json['is_read'] as bool? ?? false,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'title': title,
        'body': body,
        'type': type.name,
        'actor_id': actorId,
        'actor_name': actorName,
        'actor_avatar_url': actorAvatarUrl,
        'resource_id': resourceId,
        'is_read': isRead,
        'created_at': createdAt.toIso8601String(),
      };
}
