import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import '../core/theme/forge_motion.dart';
import '../core/theme/forge_theme.dart';
import '../core/supabase/supabase_config.dart';
import '../models/post.dart';
import '../providers/feed_provider.dart';
import '../providers/moderation_provider.dart';
import '../services/haptic_service.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/rank.dart';
import 'iron_reaction_picker.dart';
import 'avatar_widget.dart';
import 'comments_sheet.dart';

class PostCard extends ConsumerWidget {
  final Post post;
  const PostCard({super.key, required this.post});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDark;
    final primaryColor = context.textPrimary;
    final mutedColor = context.textMuted;
    final catColor = post.category.toLowerCase() == 'general'
        ? context.textSecondary
        : (isDark ? const Color(0xFFE0E0E0) : const Color(0xFF374151));

    final authorName = post.isAnonymous
        ? 'Anonymous'
        : (post.author?.name ?? 'Brother');
    final authorHandle = post.isAnonymous
        ? null
        : (post.author != null ? '@${post.author!.username}' : null);

    return InkWell(
      onTap: () => _showComments(context, post),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar
            GestureDetector(
              onTap: () {
                if (!post.isAnonymous && post.authorId.isNotEmpty) {
                  context.push('/profile/${post.authorId}', extra: post.author);
                }
              },
              child: AvatarWidget(
                name: post.isAnonymous ? '?' : authorName,
                avatarUrl: post.isAnonymous ? null : post.author?.avatarUrl,
                size: 44,
              ),
            ),
            const SizedBox(width: 14),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Author row
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (!post.isAnonymous && post.authorId.isNotEmpty) {
                            context.push('/profile/${post.authorId}', extra: post.author);
                          }
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              authorName,
                              style: TextStyle(
                                color: primaryColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            if (post.author?.isVerified == true) ...[
                              const SizedBox(width: 3),
                              Icon(Icons.verified, color: primaryColor, size: 14),
                            ],
                            if (authorHandle != null) ...[
                              const SizedBox(width: 4),
                              Text(
                                authorHandle,
                                style: TextStyle(color: mutedColor, fontSize: 13),
                              ),
                            ],
                            if (!post.isAnonymous && post.author != null) ...[
                              const SizedBox(width: 6),
                              _buildRankBadge(context, post.author!.tier, post.author!.xp),
                            ],
                          ],
                        ),
                      ),
                      const Spacer(),
                      Text(
                        timeago.format(post.createdAt),
                        style: TextStyle(color: mutedColor, fontSize: 12),
                      ),
                      // 3-dot moderation menu (hidden for anonymous / own posts)
                      if (!post.isAnonymous &&
                          (!SupabaseConfig.isInitialized ||
                              post.authorId != SupabaseConfig.client.auth.currentUser?.id))
                        IconButton(
                          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                          padding: EdgeInsets.zero,
                          tooltip: 'Post options',
                          icon: Icon(
                            Icons.more_horiz,
                            color: mutedColor,
                            size: 20,
                          ),
                          onPressed: () => _showModerationMenu(context, ref),
                        ),
                    ],
                  ),

                  // Category tag
                  if (post.category != 'general') ...[
                    const SizedBox(height: 4),
                    Text(
                      post.category.toUpperCase(),
                      style: TextStyle(
                        color: catColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],

                  // Post body
                  const SizedBox(height: 6),
                  Text(
                    post.content,
                    style: TextStyle(
                      color: primaryColor,
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),

                  // Media attachment (Photo or Video)
                  if (post.imageUrl != null && post.imageUrl!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _PostMediaViewer(mediaUrl: post.imageUrl!.trim()),
                  ],

                  const SizedBox(height: 10),

                  // Actions row (X-style)
                  Row(
                    children: [
                      _ActionBtn(
                        icon: Icons.chat_bubble_outline,
                        count: post.commentCount,
                        color: mutedColor,
                        semanticLabel: 'Comments, ${post.commentCount}',
                        onTap: () => _showComments(context, post),
                      ),
                      const SizedBox(width: 10),
                      _ActionBtn(
                        icon: Icons.repeat_rounded,
                        count: post.repostCount,
                        color: mutedColor,
                        semanticLabel: 'Repost, ${post.repostCount}',
                        onTap: () async {
                          HapticService.medium();
                          final ok = await ref.read(feedProvider.notifier).repost(post.id);
                          if (ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Reposted to the Brotherhood.'),
                                duration: Duration(seconds: 1),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(width: 10),
                      _ActionBtn(
                        svgAsset: 'assets/icons/flame.svg',
                        count: post.likeCount,
                        color: post.isLiked ? (isDark ? Colors.white : Colors.black) : mutedColor,
                        isActive: post.isLiked,
                        semanticLabel: post.isLiked ? 'Stand down Forge reaction, ${post.likeCount}' : 'Forge reaction, ${post.likeCount}',
                        tooltip: 'Forge (Hold for reactions)',
                        onTap: () {
                          HapticService.light();
                          ref.read(feedProvider.notifier).toggleLike(post.id);
                        },
                        onLongPress: () async {
                          final selected = await IronReactionPicker.show(context);
                          if (selected != null) {
                            if (!post.isLiked) {
                              await ref.read(feedProvider.notifier).toggleLike(post.id);
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('${selected.label} reaction logged.'),
                                  duration: const Duration(seconds: 1),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        },
                      ),
                      const Spacer(),
                      _ActionBtn(
                        icon: Icons.share_outlined,
                        count: null,
                        color: mutedColor,
                        semanticLabel: 'Share post',
                        onTap: () {
                          HapticService.light();
                          SharePlus.instance.share(
                            ShareParams(
                              text: '${post.content}\n\n— Shared via FORGE: The Brotherhood Network',
                              subject: 'FORGE Discussion',
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showModerationMenu(BuildContext context, WidgetRef ref) {
    final authorName = post.author?.name ?? 'this brother';
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: ForgeTheme.textMuted.withAlpha(80),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: Colors.white),
              title: const Text('Report post', style: TextStyle(color: ForgeTheme.textPrimary)),
              onTap: () {
                Navigator.pop(context);
                _showReportDialog(context, ref);
              },
            ),
            if (post.authorId.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.block, color: ForgeTheme.textMuted),
                title: Text(
                  'Block $authorName',
                  style: const TextStyle(color: ForgeTheme.textPrimary),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _confirmBlock(context, ref, authorName);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  void _showReportDialog(BuildContext context, WidgetRef ref) {
    const reasons = [
      ('spam', 'Spam or advertising'),
      ('harassment', 'Harassment or bullying'),
      ('inappropriate', 'Sexually inappropriate'),
      ('misinformation', 'False information'),
      ('other', 'Other'),
    ];

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeTheme.surface,
        title: const Text('Report post', style: TextStyle(color: ForgeTheme.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Why are you reporting this post?',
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
                  await ref.read(moderationProvider.notifier).reportPost(post.id, r.$1);
                  if (context.mounted) {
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

  void _confirmBlock(BuildContext context, WidgetRef ref, String authorName) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeTheme.surface,
        title: Text(
          'Block $authorName?',
          style: const TextStyle(color: ForgeTheme.textPrimary),
        ),
        content: const Text(
          "You won't see their posts or comments anymore.",
          style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: ForgeTheme.textMuted)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(moderationProvider.notifier).blockUser(post.authorId);
              await ref.read(feedProvider.notifier).refresh();
            },
            child: const Text('Block', style: TextStyle(color: Color(0xFFCCCCCC))),
          ),
        ],
      ),
    );
  }

  void _showComments(BuildContext context, Post post) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => CommentsSheet(post: post),
    );
  }

  Widget _buildRankBadge(BuildContext context, String tier, int xp) {
    final rank = BrotherhoodRank.fromTierOrXp(tier, xp);
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF191919) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE5E7EB),
          width: 0.8,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            rank.svgAsset,
            width: 10,
            height: 10,
            colorFilter: ColorFilter.mode(
              isDark ? Colors.white70 : Colors.black87,
              BlendMode.srcIn,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            rank.code,
            style: TextStyle(
              color: isDark ? Colors.white : Colors.black,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData? icon;
  final String? svgAsset;
  final int? count;
  final Color color;
  final bool isActive;
  final String semanticLabel;
  final String? tooltip;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const _ActionBtn({
    this.icon,
    this.svgAsset,
    required this.count,
    required this.color,
    this.isActive = false,
    required this.semanticLabel,
    this.tooltip,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    Widget childIcon;
    if (svgAsset != null) {
      childIcon = SvgPicture.asset(
        svgAsset!,
        width: 19,
        height: 19,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    } else {
      childIcon = Icon(icon, color: color, size: 19);
    }

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: tooltip ?? '',
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedScale(
                    scale: isActive ? 1.15 : 1.0,
                    duration: ForgeMotion.duration(context),
                    curve: Curves.easeOutBack,
                    child: childIcon,
                  ),
                  if (count != null && count! > 0) ...[
                    const SizedBox(width: 5),
                    Text(
                      _format(count!),
                      style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _format(int n) {
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return '$n';
  }
}

class _PostMediaViewer extends StatelessWidget {
  final String mediaUrl;
  const _PostMediaViewer({required this.mediaUrl});

  bool get _isVideo {
    final lower = mediaUrl.toLowerCase();
    return lower.contains('.mp4') ||
        lower.contains('.mov') ||
        lower.contains('.m4v') ||
        lower.contains('.webm') ||
        lower.startsWith('data:video');
  }

  @override
  Widget build(BuildContext context) {
    if (_isVideo) {
      return _InlineVideoPlayer(videoUrl: mediaUrl);
    }

    final isDark = context.isDark;

    Widget imageWidget;
    if (mediaUrl.startsWith('data:image')) {
      try {
        final commaIdx = mediaUrl.indexOf(',');
        final rawBase64 = commaIdx != -1 ? mediaUrl.substring(commaIdx + 1) : mediaUrl;
        final bytes = base64Decode(rawBase64);
        imageWidget = Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: 220,
        );
      } catch (_) {
        imageWidget = const SizedBox.shrink();
      }
    } else if (mediaUrl.startsWith('http')) {
      imageWidget = CachedNetworkImage(
        imageUrl: mediaUrl,
        fit: BoxFit.cover,
        width: double.infinity,
        height: 220,
        placeholder: (_, _) => Container(
          height: 220,
          color: isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6),
          child: const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        errorWidget: (_, _, _) => Container(
          height: 120,
          color: isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6),
          child: Center(
            child: Icon(Icons.broken_image_outlined, color: context.textMuted),
          ),
        ),
      );
    } else {
      // Local file
      try {
        final file = File(mediaUrl);
        if (file.existsSync()) {
          imageWidget = Image.file(
            file,
            fit: BoxFit.cover,
            width: double.infinity,
            height: 220,
          );
        } else {
          imageWidget = const SizedBox.shrink();
        }
      } catch (_) {
        imageWidget = const SizedBox.shrink();
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: context.border, width: 0.8),
          borderRadius: BorderRadius.circular(14),
        ),
        child: imageWidget,
      ),
    );
  }
}

class _InlineVideoPlayer extends StatefulWidget {
  final String videoUrl;
  const _InlineVideoPlayer({required this.videoUrl});

  @override
  State<_InlineVideoPlayer> createState() => _InlineVideoPlayerState();
}

class _InlineVideoPlayerState extends State<_InlineVideoPlayer> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  Future<void> _initPlayer() async {
    try {
      if (widget.videoUrl.startsWith('http')) {
        _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      } else if (widget.videoUrl.startsWith('data:video')) {
        // Base64 video: write to temp file
        final commaIdx = widget.videoUrl.indexOf(',');
        final rawBase64 = commaIdx != -1 ? widget.videoUrl.substring(commaIdx + 1) : widget.videoUrl;
        final bytes = base64Decode(rawBase64);
        final tempFile = File('${Directory.systemTemp.path}/forge_post_vid_${DateTime.now().millisecondsSinceEpoch}.mp4');
        await tempFile.writeAsBytes(bytes);
        _controller = VideoPlayerController.file(tempFile);
      } else {
        _controller = VideoPlayerController.file(File(widget.videoUrl));
      }

      await _controller?.initialize();
      _controller?.setLooping(true);
      _controller?.setVolume(0); // Start muted
      if (mounted) {
        setState(() => _initialized = true);
      }
    } catch (e) {
      if (mounted) setState(() => _hasError = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (_controller == null || !_initialized) return;
    setState(() {
      if (_controller!.value.isPlaying) {
        _controller!.pause();
      } else {
        _controller!.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    if (_hasError) {
      return Container(
        height: 120,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.border, width: 0.8),
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.videocam_off_outlined, color: context.textMuted, size: 20),
              const SizedBox(width: 8),
              Text('Video unavailable', style: TextStyle(color: context.textMuted, fontSize: 13)),
            ],
          ),
        ),
      );
    }

    if (!_initialized || _controller == null) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.border, width: 0.8),
        ),
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final isPlaying = _controller!.value.isPlaying;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: GestureDetector(
        onTap: _togglePlay,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black,
            border: Border.all(color: context.border, width: 0.8),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              AspectRatio(
                aspectRatio: _controller!.value.aspectRatio.clamp(0.8, 1.8),
                child: VideoPlayer(_controller!),
              ),
              if (!isPlaying)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.videocam, color: Colors.white, size: 12),
                      SizedBox(width: 4),
                      Text(
                        'CLIP',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
