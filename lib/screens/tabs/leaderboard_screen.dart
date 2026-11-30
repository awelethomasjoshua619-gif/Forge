import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/forge_theme.dart';
import '../../models/user_profile.dart';
import '../../providers/leaderboard_provider.dart';
import '../../widgets/forge_app_bar.dart';
import '../../widgets/avatar_widget.dart';

class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leaderAsync = ref.watch(leaderboardProvider);

    return Scaffold(
      appBar: const ForgeAppBar(title: 'Brotherhood ranks'),
      body: leaderAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (profiles) {
          if (profiles.isEmpty) {
            return const Center(
              child: Text('No data yet', style: TextStyle(color: ForgeTheme.textMuted)),
            );
          }

          return RefreshIndicator(
            color: Colors.white,
            onRefresh: () => ref.read(leaderboardProvider.notifier).refresh(),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              children: [
                // Top 3 podium
                if (profiles.length >= 3)
                  _Podium(profiles: profiles.take(3).toList()),
                const SizedBox(height: 24),
                // Rest of the list
                ...profiles.skip(3).toList().asMap().entries.map(
                  (e) => _LeaderRow(rank: e.key + 4, profile: e.value),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  final List<UserProfile> profiles;
  const _Podium({required this.profiles});

  @override
  Widget build(BuildContext context) {
    final second = profiles[1];
    final first = profiles[0];
    final third = profiles[2];

    return SizedBox(
      height: 180,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // 2nd
          Expanded(child: _PodiumPlace(rank: 2, profile: second, height: 120)),
          const SizedBox(width: 8),
          // 1st — tallest
          Expanded(child: _PodiumPlace(rank: 1, profile: first, height: 160)),
          const SizedBox(width: 8),
          // 3rd
          Expanded(child: _PodiumPlace(rank: 3, profile: third, height: 100)),
        ],
      ),
    );
  }
}

class _PodiumPlace extends StatelessWidget {
  final int rank;
  final UserProfile profile;
  final double height;

  const _PodiumPlace({
    required this.rank,
    required this.profile,
    required this.height,
  });

  Color get _medalColor => switch (rank) {
    1 => const Color(0xFFFFD700),
    2 => const Color(0xFFC0C0C0),
    _ => const Color(0xFFCD7F32),
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/profile/${profile.id}', extra: profile),
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          AvatarWidget(
            name: profile.name,
            avatarUrl: profile.avatarUrl,
            size: rank == 1 ? 56 : 44,
          ),
          const SizedBox(height: 4),
          Text(
            profile.username,
            style: const TextStyle(
              color: ForgeTheme.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 2),
          Text(
            '${profile.xp} XP',
            style: const TextStyle(color: ForgeTheme.textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 4),
          Container(
            height: height,
            decoration: BoxDecoration(
              color: _medalColor.withValues(alpha: 0.15),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(
                top: BorderSide(color: _medalColor.withValues(alpha: 0.5), width: 1.5),
                left: BorderSide(color: _medalColor.withValues(alpha: 0.3), width: 0.5),
                right: BorderSide(color: _medalColor.withValues(alpha: 0.3), width: 0.5),
              ),
            ),
            child: Center(
              child: Text(
                '#$rank',
                style: TextStyle(
                  color: _medalColor,
                  fontSize: rank == 1 ? 20 : 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaderRow extends StatelessWidget {
  final int rank;
  final UserProfile profile;

  const _LeaderRow({required this.rank, required this.profile});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/profile/${profile.id}', extra: profile),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: ForgeTheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ForgeTheme.border, width: 0.5),
        ),
        child: Row(
          children: [
          SizedBox(
            width: 28,
            child: Text(
              '#$rank',
              style: const TextStyle(
                color: ForgeTheme.textSecondary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
          AvatarWidget(
            name: profile.name,
            avatarUrl: profile.avatarUrl,
            size: 36,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: const TextStyle(
                    color: ForgeTheme.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '@${profile.username}',
                  style: const TextStyle(color: ForgeTheme.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${profile.xp} XP',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.local_fire_department, color: Color(0xFFF7931A), size: 12),
                  Text(
                    '${profile.streak}d',
                    style: const TextStyle(color: ForgeTheme.textMuted, fontSize: 11),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
}

