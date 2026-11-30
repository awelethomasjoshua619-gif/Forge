class BrotherStory {
  final String id;
  final String userId;
  final String name;
  final String? avatarUrl;
  final bool isUser;
  final bool hasUnread;
  final DateTime createdAt;

  const BrotherStory({
    required this.id,
    required this.userId,
    required this.name,
    this.avatarUrl,
    this.isUser = false,
    this.hasUnread = false,
    required this.createdAt,
  });

  BrotherStory copyWith({
    String? id,
    String? userId,
    String? name,
    String? avatarUrl,
    bool? isUser,
    bool? hasUnread,
    DateTime? createdAt,
  }) {
    return BrotherStory(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      isUser: isUser ?? this.isUser,
      hasUnread: hasUnread ?? this.hasUnread,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
