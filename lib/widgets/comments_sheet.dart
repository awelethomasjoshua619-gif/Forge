import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../core/theme/forge_theme.dart';
import '../models/post.dart';
import '../providers/feed_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/moderation_provider.dart';
import '../core/supabase/supabase_config.dart';
import 'avatar_widget.dart';

class CommentsSheet extends ConsumerStatefulWidget {
  final Post post;
  const CommentsSheet({super.key, required this.post});

  @override
  ConsumerState<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<CommentsSheet> {
  final _controller = TextEditingController();
  bool _sending = false;
  bool _anon = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(commentsProvider(widget.post.id).notifier).addComment(
        postId: widget.post.id,
        content: text,
        isAnonymous: _anon,
      );
      _controller.clear();
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _showCommentReportDialog(String commentId) {
    const reasons = [
      ('spam', 'Spam or advertising'),
      ('harassment', 'Harassment or bullying'),
      ('inappropriate', 'Inappropriate or offensive'),
      ('other', 'Other'),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeTheme.surface,
        title: const Text('Report reply', style: TextStyle(color: ForgeTheme.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Why are you reporting this reply?',
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 12),
            ...reasons.map(
              (r) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(r.$2, style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ref.read(moderationProvider.notifier).reportComment(commentId, r.$1);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Report submitted — thank you.')),
                    );
                  }
                },
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: ForgeTheme.textMuted)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final commentsAsync = ref.watch(commentsProvider(widget.post.id));
    final profile = ref.watch(profileProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (_, scrollCtrl) => Column(
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: ForgeTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Text(
                  '${widget.post.commentCount} replies',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, color: ForgeTheme.textSecondary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(color: ForgeTheme.border, height: 0),

          // Comments list
          Expanded(
            child: commentsAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
              error: (e, _) => Center(child: Text(e.toString())),
              data: (comments) {
                if (comments.isEmpty) {
                  return const Center(
                    child: Text(
                      'No replies yet. Be the first.',
                      style: TextStyle(color: ForgeTheme.textMuted),
                    ),
                  );
                }
                return ListView.separated(
                  controller: scrollCtrl,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  itemCount: comments.length,
                  separatorBuilder: (_, _) =>
                      const Divider(color: ForgeTheme.border, height: 20),
                  itemBuilder: (_, i) {
                    final c = comments[i];
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AvatarWidget(
                          name: c.isAnonymous ? '?' : (c.author?.name ?? 'B'),
                          avatarUrl: c.isAnonymous ? null : c.author?.avatarUrl,
                          size: 34,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    c.isAnonymous ? 'Anonymous' : (c.author?.name ?? 'Brother'),
                                    style: const TextStyle(
                                      color: ForgeTheme.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    timeago.format(c.createdAt),
                                    style: const TextStyle(
                                      color: ForgeTheme.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (!c.isAnonymous &&
                                      (!SupabaseConfig.isInitialized ||
                                          c.authorId != SupabaseConfig.client.auth.currentUser?.id))
                                    SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: IconButton(
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(
                                          Icons.more_horiz,
                                          color: ForgeTheme.textMuted,
                                          size: 16,
                                        ),
                                        onPressed: () => _showCommentReportDialog(c.id),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                c.content,
                                style: const TextStyle(
                                  color: ForgeTheme.textPrimary,
                                  fontSize: 14,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // Input
          Container(
            decoration: const BoxDecoration(
              color: ForgeTheme.surface,
              border: Border(top: BorderSide(color: ForgeTheme.border, width: 0.5)),
            ),
            padding: EdgeInsets.fromLTRB(
              12, 8, 12,
              8 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  AvatarWidget(
                    name: profile?.name ?? 'Me',
                    avatarUrl: profile?.avatarUrl,
                    size: 32,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Reply…',
                        hintStyle: const TextStyle(color: ForgeTheme.textMuted),
                        filled: true,
                        fillColor: ForgeTheme.surfaceElevated,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: Icon(
                      _anon ? Icons.visibility_off : Icons.visibility_off_outlined,
                      color: _anon ? Colors.white : ForgeTheme.textMuted,
                      size: 20,
                    ),
                    tooltip: 'Post anonymously',
                    onPressed: () => setState(() => _anon = !_anon),
                  ),
                  GestureDetector(
                    onTap: _send,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: _sending
                          ? const Padding(
                              padding: EdgeInsets.all(8),
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.send_rounded, color: Colors.white, size: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

