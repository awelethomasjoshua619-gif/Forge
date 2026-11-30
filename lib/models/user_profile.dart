class UserProfile {
  final String id;
  final String username;
  final String? displayName;
  final String? avatarUrl;
  final String? coverUrl;
  final String? bio;
  final int xp;
  final int streak;
  final int reputationScore;
  final String tier; // 'recruit' | 'brother' | 'veteran' | 'elder'
  final bool isVerified;
  final bool isOnline;
  final double rating;
  final int reviewsCount;
  final int followerCount;
  final int followingCount;
  final List<String> tags;
  final DateTime createdAt;

  const UserProfile({
    required this.id,
    required this.username,
    this.displayName,
    this.avatarUrl,
    this.coverUrl,
    this.bio,
    this.xp = 0,
    this.streak = 0,
    this.reputationScore = 0,
    this.tier = 'recruit',
    this.isVerified = false,
    this.isOnline = false,
    this.rating = 5.0,
    this.reviewsCount = 0,
    this.followerCount = 0,
    this.followingCount = 0,
    this.tags = const [],
    required this.createdAt,
  });

  factory UserProfile.fromMap(Map<String, dynamic> m) => UserProfile(
    id: m['id'] as String,
    username: m['username'] as String? ?? 'anonymous',
    displayName: m['display_name'] as String?,
    avatarUrl: m['avatar_url'] as String?,
    coverUrl: m['cover_url'] as String?,
    bio: m['bio'] as String?,
    xp: (m['xp'] as int?) ?? 0,
    streak: (m['streak'] as int?) ?? 0,
    reputationScore: (m['reputation_score'] as int?) ?? 0,
    tier: m['tier'] as String? ?? 'recruit',
    isVerified: m['is_verified'] as bool? ?? false,
    isOnline: m['is_online'] as bool? ?? false,
    rating: (m['rating'] as num?)?.toDouble() ?? 5.0,
    reviewsCount: (m['reviews_count'] as int?) ?? 0,
    followerCount: (m['follower_count'] as int?) ?? 0,
    followingCount: (m['following_count'] as int?) ?? 0,
    tags: (m['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? const [],
    createdAt: DateTime.parse(
      m['created_at'] as String? ?? DateTime.now().toIso8601String(),
    ),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'username': username,
    'display_name': displayName,
    'avatar_url': avatarUrl,
    'cover_url': coverUrl,
    'bio': bio,
    'xp': xp,
    'streak': streak,
    'reputation_score': reputationScore,
    'tier': tier,
    'is_verified': isVerified,
    'is_online': isOnline,
    'rating': rating,
    'reviews_count': reviewsCount,
    'follower_count': followerCount,
    'following_count': followingCount,
    'tags': tags,
  };

  UserProfile copyWith({
    String? id,
    String? username,
    String? displayName,
    String? avatarUrl,
    String? coverUrl,
    String? bio,
    int? xp,
    int? streak,
    int? reputationScore,
    String? tier,
    bool? isVerified,
    bool? isOnline,
    double? rating,
    int? reviewsCount,
    int? followerCount,
    int? followingCount,
    List<String>? tags,
    DateTime? createdAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      bio: bio ?? this.bio,
      xp: xp ?? this.xp,
      streak: streak ?? this.streak,
      reputationScore: reputationScore ?? this.reputationScore,
      tier: tier ?? this.tier,
      isVerified: isVerified ?? this.isVerified,
      isOnline: isOnline ?? this.isOnline,
      rating: rating ?? this.rating,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      followerCount: followerCount ?? this.followerCount,
      followingCount: followingCount ?? this.followingCount,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  String get name => displayName ?? username;
}
