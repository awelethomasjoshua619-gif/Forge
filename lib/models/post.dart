import 'user_profile.dart';

class Post {
  final String id;
  final String authorId;
  final UserProfile? author;
  final String content;
  final String? imageUrl;
  final String category; // 'general' | 'career' | 'finance' | 'mental' | 'fitness'
  final bool isAnonymous;
  final int likeCount;
  final int commentCount;
  final int repostCount;
  final bool isLiked;
  final DateTime createdAt;

  const Post({
    required this.id,
    required this.authorId,
    this.author,
    required this.content,
    this.imageUrl,
    this.category = 'general',
    this.isAnonymous = false,
    this.likeCount = 0,
    this.commentCount = 0,
    this.repostCount = 0,
    this.isLiked = false,
    required this.createdAt,
  });

  factory Post.fromMap(Map<String, dynamic> m) => Post(
    id: m['id'] as String,
    authorId: m['author_id'] as String,
    author:
        m['profiles'] != null
            ? UserProfile.fromMap(m['profiles'] as Map<String, dynamic>)
            : (m['author'] != null
                ? UserProfile.fromMap(m['author'] as Map<String, dynamic>)
                : null),
    content: (m['body'] ?? m['content'] ?? '') as String,
    imageUrl: (m['media_path'] ?? m['image_url']) as String?,
    category: m['category'] as String? ?? 'general',
    isAnonymous: m['is_anonymous'] as bool? ?? false,
    likeCount: (m['like_count'] as int?) ?? 0,
    commentCount: (m['comment_count'] as int?) ?? 0,
    repostCount: (m['repost_count'] as int?) ?? 0,
    isLiked: m['is_liked'] as bool? ?? false,
    createdAt: DateTime.parse(m['created_at'] as String),
  );

  Post copyWith({
    bool? isLiked,
    int? likeCount,
    int? commentCount,
    int? repostCount,
  }) => Post(
    id: id,
    authorId: authorId,
    author: author,
    content: content,
    imageUrl: imageUrl,
    category: category,
    isAnonymous: isAnonymous,
    likeCount: likeCount ?? this.likeCount,
    commentCount: commentCount ?? this.commentCount,
    repostCount: repostCount ?? this.repostCount,
    isLiked: isLiked ?? this.isLiked,
    createdAt: createdAt,
  );
}

class Comment {
  final String id;
  final String postId;
  final String authorId;
  final UserProfile? author;
  final String content;
  final bool isAnonymous;
  final DateTime createdAt;

  const Comment({
    required this.id,
    required this.postId,
    required this.authorId,
    this.author,
    required this.content,
    this.isAnonymous = false,
    required this.createdAt,
  });

  factory Comment.fromMap(Map<String, dynamic> m) => Comment(
    id: m['id'] as String,
    postId: m['post_id'] as String,
    authorId: m['author_id'] as String,
    author:
        m['profiles'] != null
            ? UserProfile.fromMap(m['profiles'] as Map<String, dynamic>)
            : (m['author'] != null
                ? UserProfile.fromMap(m['author'] as Map<String, dynamic>)
                : null),
    content: (m['body'] ?? m['content'] ?? '') as String,
    isAnonymous: m['is_anonymous'] as bool? ?? false,
    createdAt: DateTime.parse(m['created_at'] as String),
  );
}
