import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/forge_motion.dart';
import '../../core/theme/forge_theme.dart';
import '../../core/supabase/supabase_config.dart';
import '../../widgets/forge_app_bar.dart';
import '../../widgets/brother_story_reel.dart';
import '../../models/upcoming_event.dart';
import '../../services/brotherhood_realtime_service.dart';
import '../../providers/feed_provider.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/post_card.dart';
import '../../widgets/compose_sheet.dart';
import '../../widgets/daily_lock_in_card.dart';
import '../../widgets/forge_state_views.dart';
import '../../services/haptic_service.dart';

enum FeedFilterMode { all, following, media }

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  FeedFilterMode _filterMode = FeedFilterMode.all;

  void _openCompose(BuildContext context) {
    HapticService.selection();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: ForgeMotion.sheetAnimation(context),
      builder: (_) => const ComposeSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eventsAsync = ref.watch(brotherhoodEventsProvider);
    final challengesAsync = ref.watch(brotherhoodChallengesProvider);
    final roomsAsync = ref.watch(brotherhoodRoomsProvider);
    final feedAsync = ref.watch(feedProvider);
    final unreadNotifs = ref.watch(unreadNotificationsCountProvider);

    final events = eventsAsync.value ?? [];
    final challenges = challengesAsync.value ?? [];
    final rooms = roomsAsync.value ?? [];
    final isDark = context.isDark;
    final primaryColor = context.textPrimary;

    return Scaffold(
      backgroundColor: context.bg,
      appBar: BrotherhoodAppBar(
        showNotificationBadge: unreadNotifs > 0,
        onSearchTap: () => context.push('/search'),
        onNotificationTap: () => context.push('/notifications'),
      ),
      body: RefreshIndicator(
        color: primaryColor,
        backgroundColor: context.surfaceElevated,
        onRefresh: () async {
          HapticService.light();
          await ref.read(feedProvider.notifier).refresh();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.only(bottom: 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Active Brothers Story Reel
              const BrotherStoryReel(),

              // 2. Daily Lock-In Accountability Standup
              const DailyLockInCard(),

              const SizedBox(height: 24),

              // 3. Streamlined Brotherhood Pulse Strip (Quick Access)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: _PulsePill(
                        icon: Icons.shield_outlined,
                        label: 'Challenges',
                        count: '${challenges.length}',
                        onTap: () {
                          HapticService.selection();
                          context.push('/challenges');
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PulsePill(
                        icon: Icons.event_available_outlined,
                        label: 'Events',
                        count: '${events.length}',
                        onTap: () {
                          HapticService.selection();
                          context.push('/events');
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _PulsePill(
                        icon: Icons.chat_bubble_outline_rounded,
                        label: 'Brothers',
                        count: '${rooms.length}',
                        onTap: () {
                          HapticService.selection();
                          context.go('/chats');
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // 4. Compact Live Event Highlight (if scheduled event exists)
              if (events.isNotEmpty) ...[
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _CompactEventBanner(
                    event: events.first,
                    onTap: () => context.push('/events'),
                  ),
                ),
              ],

              const SizedBox(height: 28),

              // 5. Section Header for Discussions Feed + Filter Pills
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Community',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Wins, progress and accountability',
                              style: TextStyle(
                                color: context.textMuted,
                                fontSize: 12,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () => _openCompose(context),
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E1E1E)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: context.border,
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.add, size: 16, color: primaryColor),
                                const SizedBox(width: 4),
                                Text(
                                  'Share',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Quick Filter Pills: All | Following | Media
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildFeedFilterPill(
                            label: 'All Updates',
                            mode: FeedFilterMode.all,
                            icon: Icons.public_rounded,
                          ),
                          const SizedBox(width: 8),
                          _buildFeedFilterPill(
                            label: 'Following Only',
                            mode: FeedFilterMode.following,
                            icon: Icons.people_alt_outlined,
                          ),
                          const SizedBox(width: 8),
                          _buildFeedFilterPill(
                            label: 'Media Clips',
                            mode: FeedFilterMode.media,
                            icon: Icons.play_circle_outline_rounded,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 6. Realtime Posts Feed
              feedAsync.when(
                loading: () => const ForgeLoadingView(
                  message: 'Loading brotherhood feed…',
                ),
                error: (e, _) => ForgeErrorView(
                  title: 'Unable to load feed',
                  message: '$e',
                  onRetry: () => ref.read(feedProvider.notifier).refresh(),
                ),
                data: (posts) {
                  var filteredPosts = posts;
                  if (_filterMode == FeedFilterMode.following) {
                    final followingIds = ref
                        .watch(feedProvider.notifier)
                        .followingIds;
                    final currentUid =
                        SupabaseConfig.client.auth.currentUser?.id;
                    filteredPosts = posts.where((p) {
                      if (currentUid != null && p.authorId == currentUid) {
                        return true;
                      }
                      return followingIds.contains(p.authorId);
                    }).toList();
                  } else if (_filterMode == FeedFilterMode.media) {
                    filteredPosts = posts
                        .where(
                          (p) =>
                              p.imageUrl != null &&
                              p.imageUrl!.trim().isNotEmpty,
                        )
                        .toList();
                  }

                  if (filteredPosts.isEmpty) {
                    final emptyMsg = _filterMode == FeedFilterMode.following
                        ? 'No updates from followed brothers yet. Discover and follow brothers to see them here!'
                        : (_filterMode == FeedFilterMode.media
                              ? 'No photo or video clips posted yet. Post the first brotherhood clip!'
                              : 'Be the first brother to share a win or start an accountability topic.');

                    return ForgeEmptyView(
                      icon: Icons.forum_outlined,
                      title: _filterMode == FeedFilterMode.following
                          ? 'No Following Updates'
                          : (_filterMode == FeedFilterMode.media
                                ? 'No Media Clips Yet'
                                : 'No discussions yet'),
                      subtitle: emptyMsg,
                      actionLabel: _filterMode == FeedFilterMode.following
                          ? 'Show All Updates'
                          : 'Post First Update',
                      onAction: () {
                        if (_filterMode == FeedFilterMode.following) {
                          setState(() => _filterMode = FeedFilterMode.all);
                        } else {
                          _openCompose(context);
                        }
                      },
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredPosts.length,
                    separatorBuilder: (_, _) =>
                        Divider(height: 1, color: context.border, indent: 72),
                    itemBuilder: (context, idx) =>
                        PostCard(post: filteredPosts[idx]),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedFilterPill({
    required String label,
    required FeedFilterMode mode,
    required IconData icon,
  }) {
    final isSelected = _filterMode == mode;
    final isDark = context.isDark;

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: InkWell(
        onTap: () {
          HapticService.selection();
          setState(() => _filterMode = mode);
        },
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: ForgeMotion.duration(context),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? Colors.white : Colors.black)
                : (isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6)),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? (isDark ? Colors.white : Colors.black)
                  : context.border,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? (isDark ? Colors.black : Colors.white)
                    : context.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? (isDark ? Colors.black : Colors.white)
                      : context.textSecondary,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ultra-Clean Pulse Pill for Quick Nav
class _PulsePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String count;
  final VoidCallback onTap;

  const _PulsePill({
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primaryColor = context.textPrimary;

    return ForgeTapScale(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: context.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.border, width: 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: primaryColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: context.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                count,
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact 1-Line Upcoming Event Banner
class _CompactEventBanner extends StatelessWidget {
  final UpcomingEvent event;
  final VoidCallback onTap;

  const _CompactEventBanner({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dateStr = DateFormat('EEE, MMM d').format(event.date);
    final primaryColor = context.textPrimary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: context.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.border, width: 0.8),
        ),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: primaryColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Upcoming Call · $dateStr',
                        style: TextStyle(
                          color: primaryColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        event.timeRange,
                        style: TextStyle(
                          color: context.textMuted,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${event.title} with ${event.mentorName}',
                    style: TextStyle(
                      color: primaryColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: event.isJoined
                    ? (context.isDark ? Colors.white24 : Colors.black12)
                    : context.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: event.isJoined ? primaryColor : context.border,
                  width: 0.8,
                ),
              ),
              child: Text(
                event.isJoined ? 'Joined' : 'RSVP',
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
