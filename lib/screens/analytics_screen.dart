import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/supabase/supabase_config.dart';
import '../core/theme/forge_theme.dart';
import '../providers/auth_provider.dart';

class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  bool _loading = true;
  int _postCount = 0;
  int _totalLikes = 0;
  int _totalComments = 0;
  int _followerCount = 0;
  int _activeChallenges = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    if (!SupabaseConfig.isInitialized) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      // 1. Posts stats (count, likes sum, comments sum)
      final postsData = await SupabaseConfig.client
          .from('posts')
          .select('like_count, comment_count')
          .eq('author_id', userId);

      int likes = 0;
      int comments = 0;
      for (final p in postsData) {
        likes += (p['like_count'] as int?) ?? 0;
        comments += (p['comment_count'] as int?) ?? 0;
      }

      // 2. Profile follower count
      final profile = await SupabaseConfig.client
          .from('profiles')
          .select('follower_count')
          .eq('id', userId)
          .maybeSingle();

      final followers = (profile?['follower_count'] as int?) ?? 0;

      // 3. Active challenges led (if challenges table has creator_id)
      int challenges = 0;
      try {
        final challengeRows = await SupabaseConfig.client
            .from('challenges')
            .select('id')
            .eq('creator_id', userId);
        challenges = challengeRows.length;
      } catch (_) {
        // Table or column might not have creator_id yet
      }

      if (mounted) {
        setState(() {
          _postCount = postsData.length;
          _totalLikes = likes;
          _totalComments = comments;
          _followerCount = followers;
          _activeChallenges = challenges;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeTheme.background,
      appBar: AppBar(
        title: const Text('Brotherhood Analytics'),
        backgroundColor: ForgeTheme.background,
        foregroundColor: ForgeTheme.textPrimary,
        elevation: 0,
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.white),
            )
          : RefreshIndicator(
              color: Colors.white,
              onRefresh: _loadStats,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  // Header badge
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E1E),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.verified, color: Colors.white, size: 24),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'BROTHERHOOD LEADER',
                                style: ForgeTheme.brandFont(
                                  fontSize: 14,
                                  color: Colors.white,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Your influence and reach across the brotherhood.',
                                style: TextStyle(
                                  color: ForgeTheme.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 2-column Stat Grid
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.3,
                    children: [
                      _StatCard(
                        value: '$_followerCount',
                        label: 'Brothers Following',
                        icon: Icons.people_outline,
                      ),
                      _StatCard(
                        value: '$_postCount',
                        label: 'Posts Shared',
                        icon: Icons.article_outlined,
                      ),
                      _StatCard(
                        value: '$_totalLikes',
                        label: 'Likes Received',
                        icon: Icons.favorite_border,
                      ),
                      _StatCard(
                        value: '$_totalComments',
                        label: 'Brother Responses',
                        icon: Icons.chat_bubble_outline,
                      ),
                      if (_activeChallenges > 0)
                        _StatCard(
                          value: '$_activeChallenges',
                          label: 'Challenges Led',
                          icon: Icons.shield_outlined,
                        ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;

  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ForgeTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ForgeTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: ForgeTheme.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Icon(icon, color: Colors.white, size: 20),
            ],
          ),
          Text(
            label,
            style: const TextStyle(
              color: ForgeTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
