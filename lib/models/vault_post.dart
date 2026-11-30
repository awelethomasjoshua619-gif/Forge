class VaultPost {
  final String id;
  final String threadSlug;
  final String threadTitle;
  final String authorAlias;
  final String body;
  final DateTime createdAt;

  const VaultPost({
    required this.id,
    required this.threadSlug,
    required this.threadTitle,
    required this.authorAlias,
    required this.body,
    required this.createdAt,
  });

  factory VaultPost.fromMap(Map<String, dynamic> map) {
    final thread = map['vault_threads'] as Map<String, dynamic>? ?? const {};
    final rawAlias = map['author_alias'] as String;
    return VaultPost(
      id: map['id'] as String,
      threadSlug: (thread['slug'] as String?) ?? 'general',
      threadTitle: (thread['title'] as String?) ?? 'General',
      authorAlias: rawAlias.replaceAll('-', '').substring(0, 6).toUpperCase(),
      body: map['body'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
