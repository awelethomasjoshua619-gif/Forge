import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/supabase/supabase_config.dart';
import '../core/theme/forge_theme.dart';
import '../models/user_profile.dart';
import '../models/post.dart';
import '../widgets/avatar_widget.dart';
import '../widgets/follow_button.dart';
import '../widgets/post_card.dart';

enum SearchTab { brothers, posts, challenges }

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  SearchTab _currentTab = SearchTab.brothers;
  bool _isLoading = false;
  List<UserProfile> _brotherResults = [];
  List<Post> _postResults = [];
  List<Map<String, dynamic>> _challengeResults = [];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _performSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _brotherResults = [];
        _postResults = [];
        _challengeResults = [];
        _isLoading = false;
      });
      return;
    }

    final cleanUsername = trimmed.startsWith('@') ? trimmed.substring(1) : trimmed;

    setState(() => _isLoading = true);

    try {
      if (!SupabaseConfig.isInitialized) {
        setState(() => _isLoading = false);
        return;
      }

      final client = SupabaseConfig.client;

      // 1. Search Brothers by display name or @username
      final profileRows = await client
          .from('profiles')
          .select()
          .or('display_name.ilike.%$trimmed%,username.ilike.%$cleanUsername%')
          .limit(25);

      // 2. Search Posts by body
      final postRows = await client
          .from('posts')
          .select('*, author:profiles!author_id(id, display_name, username, avatar_url, is_verified)')
          .ilike('body', '%$trimmed%')
          .order('created_at', ascending: false)
          .limit(20);

      // 3. Search Challenges
      final challengeRows = await client
          .from('challenges')
          .select()
          .ilike('title', '%$trimmed%')
          .limit(20);

      if (mounted) {
        setState(() {
          _brotherResults = (profileRows as List)
              .map((r) => UserProfile.fromMap(r as Map<String, dynamic>))
              .toList();

          _postResults = (postRows as List)
              .map((r) => Post.fromMap(r as Map<String, dynamic>))
              .toList();

          _challengeResults = (challengeRows as List).cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ForgeTheme.background,
      appBar: AppBar(
        backgroundColor: ForgeTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Container(
            height: 40,
            decoration: BoxDecoration(
              color: ForgeTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: ForgeTheme.border),
            ),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
              onChanged: (val) => _performSearch(val),
              decoration: const InputDecoration(
                hintText: 'Search brothers, discussions, challenges…',
                hintStyle: TextStyle(color: ForgeTheme.textMuted, fontSize: 13),
                prefixIcon: Icon(Icons.search, color: ForgeTheme.textMuted, size: 20),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Filter Tabs
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: ForgeTheme.border)),
            ),
            child: Row(
              children: [
                _buildFilterChip('Brothers', SearchTab.brothers),
                const SizedBox(width: 8),
                _buildFilterChip('Discussions', SearchTab.posts),
                const SizedBox(width: 8),
                _buildFilterChip('Challenges', SearchTab.challenges),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                : _buildContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, SearchTab tab) {
    final isSelected = _currentTab == tab;
    return GestureDetector(
      onTap: () => setState(() => _currentTab = tab),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : ForgeTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? Colors.white : ForgeTheme.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : ForgeTheme.textSecondary,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_searchController.text.trim().isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(Icons.search_rounded, size: 48, color: ForgeTheme.textMuted),
            SizedBox(height: 12),
            Text(
              'Discover the Brotherhood',
              style: TextStyle(
                color: ForgeTheme.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Search brothers by name, topics, or active challenges.',
              style: TextStyle(color: ForgeTheme.textMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    switch (_currentTab) {
      case SearchTab.brothers:
        if (_brotherResults.isEmpty) {
          return const Center(
            child: Text('No brothers found', style: TextStyle(color: ForgeTheme.textMuted)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: _brotherResults.length,
          separatorBuilder: (_, _) => const Divider(color: ForgeTheme.border, height: 1),
          itemBuilder: (context, index) {
            final brother = _brotherResults[index];
            return ListTile(
              leading: AvatarWidget(
                name: brother.name,
                avatarUrl: brother.avatarUrl,
                size: 44,
              ),
              title: Text(
                brother.name,
                style: const TextStyle(
                  color: ForgeTheme.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(
                '@${brother.username}',
                style: const TextStyle(color: ForgeTheme.textMuted, fontSize: 12),
              ),
              trailing: FollowButton(userId: brother.id),
              onTap: () => context.push('/profile/${brother.id}', extra: brother),
            );
          },
        );

      case SearchTab.posts:
        if (_postResults.isEmpty) {
          return const Center(
            child: Text('No discussions found', style: TextStyle(color: ForgeTheme.textMuted)),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: _postResults.length,
          separatorBuilder: (_, _) => const Divider(color: ForgeTheme.border, height: 1),
          itemBuilder: (context, index) {
            return PostCard(post: _postResults[index]);
          },
        );

      case SearchTab.challenges:
        if (_challengeResults.isEmpty) {
          return const Center(
            child: Text('No challenges found', style: TextStyle(color: ForgeTheme.textMuted)),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _challengeResults.length,
          itemBuilder: (context, index) {
            final c = _challengeResults[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ForgeTheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ForgeTheme.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c['title'] as String? ?? 'Challenge',
                    style: const TextStyle(
                      color: ForgeTheme.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    c['description'] as String? ?? '',
                    style: const TextStyle(color: ForgeTheme.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            );
          },
        );
    }
  }
}

