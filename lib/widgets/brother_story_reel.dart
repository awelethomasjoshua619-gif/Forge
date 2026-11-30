import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/forge_theme.dart';
import '../services/brotherhood_realtime_service.dart';
import 'avatar_widget.dart';

class BrotherStoryReel extends ConsumerWidget {
  const BrotherStoryReel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storiesAsync = ref.watch(brotherhoodStoriesProvider);

    return SizedBox(
      height: 76,
      child: storiesAsync.when(
        loading: () => const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        error: (_, _) => const SizedBox.shrink(),
        data: (stories) {
          final hasFollowedStories = stories.length > 1;
          final itemCount = hasFollowedStories ? stories.length : (stories.isNotEmpty ? 2 : 0);

          return ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            scrollDirection: Axis.horizontal,
            itemCount: itemCount,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              if (!hasFollowedStories && index == 1) {
                // Sleek Discover Brothers shortcut when not following anyone yet
                return Center(
                  child: Tooltip(
                    message: 'Discover Brothers',
                    child: InkWell(
                      onTap: () => context.push('/search'),
                      borderRadius: BorderRadius.circular(27),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: const Color(0xFF141414),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF333333),
                            width: 1.2,
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.person_add_outlined,
                            color: Colors.white70,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }

              final story = stories[index];
              return Center(
                child: AvatarWidget(
                  name: story.name,
                  avatarUrl: story.avatarUrl,
                  size: 54,
                  hasRing: true,
                  showAddBadge: story.isUser,
                  onTap: () {
                    if (story.isUser) {
                      _showAddStoryDialog(context, ref);
                    } else {
                      context.push('/profile/${story.userId}');
                    }
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showAddStoryDialog(BuildContext context, WidgetRef ref) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ForgeTheme.surfaceWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Post Brotherhood Update',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'Share a win, workout or thought…',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                BrotherhoodRealtimeService.instance.addStory(controller.text.trim());
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Story update posted in real-time.'),
                    backgroundColor: ForgeTheme.slateDark,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(80, 36),
              backgroundColor: ForgeTheme.slateDark,
            ),
            child: const Text('Post'),
          ),
        ],
      ),
    );
  }
}
