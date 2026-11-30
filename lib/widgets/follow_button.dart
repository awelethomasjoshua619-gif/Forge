import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../providers/follow_provider.dart';

class FollowButton extends ConsumerWidget {
  final String userId;
  const FollowButton({super.key, required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider)?.id;
    if (me == null || me == userId) return const SizedBox.shrink();

    final isFollowing = ref.watch(followProvider).contains(userId);

    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: isFollowing ? Colors.black : Colors.white,
        backgroundColor: isFollowing ? Colors.white : Colors.transparent,
        side: const BorderSide(color: Colors.white, width: 1.0),
        minimumSize: const Size(100, 36),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      onPressed: () {
        if (isFollowing) {
          ref.read(followProvider.notifier).unfollow(userId);
        } else {
          ref.read(followProvider.notifier).follow(userId);
        }
      },
      child: Text(isFollowing ? 'Following' : 'Follow'),
    );
  }
}
