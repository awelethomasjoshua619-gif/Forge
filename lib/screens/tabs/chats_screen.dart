import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/forge_theme.dart';
import '../../widgets/avatar_widget.dart';
import '../../widgets/forge_state_views.dart';
import '../../models/chat.dart';
import '../../models/user_profile.dart';
import '../../core/supabase/supabase_config.dart';
import '../../services/brotherhood_realtime_service.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notification_provider.dart';
import '../../services/haptic_service.dart';

enum ChatFilterTab { all, direct, squads, unread }

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _searchController = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';
  ChatFilterTab _activeTab = ChatFilterTab.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final roomsAsync = ref.watch(brotherhoodRoomsProvider);
    final unreadNotifs = ref.watch(unreadNotificationsCountProvider);
    final currentUserId = ref.watch(currentUserProvider)?.id ?? '';
    final currentUser = ref.watch(currentUserProvider);
    final primaryColor = context.textPrimary;
    final mutedColor = context.textMuted;

    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        backgroundColor: context.bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: GestureDetector(
              onTap: () => context.go('/profile'),
              child: AvatarWidget(
                name: currentUser?.name ?? 'Me',
                avatarUrl: currentUser?.avatarUrl,
                size: 34,
              ),
            ),
          ),
        ),
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(color: primaryColor, fontSize: 16),
                decoration: InputDecoration(
                  hintText: 'Search chats or brothers…',
                  hintStyle: TextStyle(color: mutedColor, fontSize: 14),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  suffixIcon: IconButton(
                    icon: Icon(Icons.close, color: mutedColor, size: 20),
                    onPressed: () {
                      setState(() {
                        _isSearching = false;
                        _searchQuery = '';
                        _searchController.clear();
                      });
                    },
                  ),
                ),
                onChanged: (val) {
                  setState(() => _searchQuery = val.trim().toLowerCase());
                },
              )
            : Text(
                'FORGE Chats',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: primaryColor,
                  letterSpacing: -0.2,
                ),
              ),
        actions: [
          if (!_isSearching) ...[
            IconButton(
              icon: Icon(Icons.search_rounded, color: primaryColor, size: 22),
              splashRadius: 20,
              onPressed: () {
                setState(() => _isSearching = true);
              },
            ),
            IconButton(
              icon: Icon(Icons.edit_square, color: primaryColor, size: 22),
              tooltip: 'New Chat',
              splashRadius: 20,
              onPressed: () => _showNewChatDialog(context),
            ),
          ],
          IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(Icons.notifications_none_rounded, color: primaryColor, size: 22),
                if (unreadNotifs > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: primaryColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            splashRadius: 20,
            onPressed: () => context.push('/notifications'),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: primaryColor, size: 22),
            color: context.surfaceElevated,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (val) {
              if (val == 'new_chat') _showNewChatDialog(context);
              if (val == 'mark_read') {
                BrotherhoodRealtimeService.instance.markAllRoomsRead();
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'new_chat',
                child: Row(
                  children: [
                    Icon(Icons.person_add_outlined, size: 18, color: context.textSecondary),
                    const SizedBox(width: 10),
                    Text('New Direct Chat', style: TextStyle(color: primaryColor, fontSize: 14)),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'mark_read',
                child: Row(
                  children: [
                    Icon(Icons.done_all_rounded, size: 18, color: context.textSecondary),
                    const SizedBox(width: 10),
                    Text('Mark All Read', style: TextStyle(color: primaryColor, fontSize: 14)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // ── Telegram-Style Filter Pill Tabs ───────────────────────
          Container(
            color: context.bg,
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildFilterPill(
                    label: 'All Chats',
                    tab: ChatFilterTab.all,
                    countBadge: roomsAsync.value != null ? '${roomsAsync.value!.length}' : null,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterPill(
                    label: 'Direct',
                    tab: ChatFilterTab.direct,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterPill(
                    label: 'Squads',
                    tab: ChatFilterTab.squads,
                  ),
                  const SizedBox(width: 8),
                  _buildFilterPill(
                    label: 'Unread',
                    tab: ChatFilterTab.unread,
                  ),
                ],
              ),
            ),
          ),

          Divider(height: 1, color: context.border),

          // ── Chat List ───────────────────────────────────────────────
          Expanded(
            child: roomsAsync.when(
              loading: () => const ForgeLoadingView(message: 'Loading brotherhood chats…'),
              error: (e, _) => ForgeErrorView(
                title: 'Unable to load chats',
                message: '$e',
                onRetry: () => ref.invalidate(brotherhoodRoomsProvider),
              ),
              data: (rooms) {
                // Apply Tab Filters
                var filtered = rooms;
                if (_activeTab == ChatFilterTab.direct) {
                  filtered = filtered.where((r) => r.isDirect).toList();
                } else if (_activeTab == ChatFilterTab.squads) {
                  filtered = filtered.where((r) => !r.isDirect).toList();
                } else if (_activeTab == ChatFilterTab.unread) {
                  filtered = filtered.where((r) => r.unreadCount > 0).toList();
                }

                // Apply Search Query
                if (_searchQuery.isNotEmpty) {
                  filtered = filtered.where((r) {
                    final name = r.displayName(currentUserId).toLowerCase();
                    final lastMsg = r.lastMessage?.content.toLowerCase() ?? '';
                    return name.contains(_searchQuery) || lastMsg.contains(_searchQuery);
                  }).toList();
                }

                if (filtered.isEmpty) {
                  return RefreshIndicator(
                    color: primaryColor,
                    backgroundColor: context.surfaceElevated,
                    onRefresh: () async {
                      HapticService.light();
                      ref.invalidate(brotherhoodRoomsProvider);
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      padding: const EdgeInsets.only(bottom: 110),
                      children: [
                        const SizedBox(height: 32),
                        ForgeEmptyView(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: _searchQuery.isEmpty
                              ? 'No messages here yet'
                              : 'No chats matching "$_searchQuery"',
                          subtitle: 'Start a direct chat or squad thread with any brother in the network.',
                          actionLabel: 'Start a Chat',
                          onAction: () => _showNewChatDialog(context),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  color: primaryColor,
                  backgroundColor: context.surfaceElevated,
                  onRefresh: () async {
                    HapticService.light();
                    ref.invalidate(brotherhoodRoomsProvider);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.only(top: 4, bottom: 110),
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      indent: 74,
                      color: context.border,
                    ),
                    itemBuilder: (context, index) {
                      final room = filtered[index];
                      return _buildTelegramChatRow(context, room, currentUserId);
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill({
    required String label,
    required ChatFilterTab tab,
    String? countBadge,
  }) {
    final isSelected = _activeTab == tab;
    final isDark = context.isDark;

    final pillBg = isSelected
        ? (isDark ? const Color(0xFF202020) : Colors.black)
        : (isDark ? const Color(0xFF0C0C0C) : const Color(0xFFF3F4F6));
    final pillBorder = isSelected
        ? (isDark ? Colors.white : Colors.black)
        : (isDark ? const Color(0xFF1E1E1E) : const Color(0xFFE5E7EB));
    final pillTextColor = isSelected
        ? (isDark ? Colors.white : Colors.white)
        : (isDark ? const Color(0xFFA5A5A5) : const Color(0xFF4B5563));

    return GestureDetector(
      onTap: () {
        HapticService.selection();
        setState(() => _activeTab = tab);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: pillBorder,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: pillTextColor,
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (countBadge != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected ? (isDark ? Colors.white : Colors.white) : (isDark ? const Color(0xFF222222) : const Color(0xFFE5E7EB)),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  countBadge,
                  style: TextStyle(
                    color: isSelected ? (isDark ? Colors.black : Colors.black) : (isDark ? Colors.white : Colors.black),
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTelegramChatRow(BuildContext context, ChatRoom room, String currentUserId) {
    final name = room.displayName(currentUserId);
    final avatar = room.displayAvatar(currentUserId);
    final timeStr = room.updatedAt != null
        ? DateFormat('hh:mm a').format(room.updatedAt!)
        : 'Active';

    final hasUnread = room.unreadCount > 0;
    final isDark = context.isDark;

    return InkWell(
      onTap: () {
        BrotherhoodRealtimeService.instance.markRoomAsRead(room.id);
        context.push('/chat/${room.id}');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            // Circular Avatar (50px) with Online Dot
            AvatarWidget(
              name: name,
              avatarUrl: avatar,
              size: 50,
              isGroup: !room.isDirect,
              isOnline: room.isOnline,
            ),
            const SizedBox(width: 12),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Contact Name + Timestamp
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: TextStyle(
                            color: context.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        timeStr,
                        style: TextStyle(
                          color: context.textMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),

                  // Row 2: Status/Message Preview + Unread Badge
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          room.lastMessage?.content ?? 'Tap to chat with brother',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: hasUnread
                                ? context.textPrimary
                                : context.textSecondary,
                            fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w400,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (hasUnread)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white : Colors.black,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          constraints: const BoxConstraints(minWidth: 20),
                          child: Text(
                            '${room.unreadCount}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark ? Colors.black : Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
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

  void _showNewChatDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => const _NewBrotherChatSheet(),
    );
  }
}

class _NewBrotherChatSheet extends StatefulWidget {
  const _NewBrotherChatSheet();

  @override
  State<_NewBrotherChatSheet> createState() => _NewBrotherChatSheetState();
}

class _NewBrotherChatSheetState extends State<_NewBrotherChatSheet> {
  final _searchCtrl = TextEditingController();
  List<UserProfile> _brothers = [];
  bool _loading = true;
  String _query = '';
  String? _openingBrotherId;

  @override
  void initState() {
    super.initState();
    _fetchBrothers();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchBrothers() async {
    if (!SupabaseConfig.isInitialized) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final myId = SupabaseConfig.client.auth.currentUser?.id;
    try {
      final rows = await SupabaseConfig.client
          .from('profiles')
          .select()
          .neq('id', myId ?? '')
          .order('display_name', ascending: true)
          .limit(30);

      if (mounted) {
        setState(() {
          _brothers = (rows as List)
              .map((r) => UserProfile.fromMap(r as Map<String, dynamic>))
              .toList();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? _brothers
        : _brothers.where((b) {
            final name = b.name.toLowerCase();
            final username = b.username.toLowerCase();
            return name.contains(_query) || username.contains(_query);
          }).toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: ForgeTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'New Direct Conversation',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: ForgeTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            onChanged: (val) => setState(() => _query = val.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search by brother name or @username…',
              prefixIcon: const Icon(Icons.search, size: 20, color: ForgeTheme.textMuted),
              filled: true,
              fillColor: ForgeTheme.surfaceElevated,
            ),
            style: const TextStyle(color: ForgeTheme.textPrimary),
          ),
          const SizedBox(height: 14),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              ),
            )
          else if (filtered.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No brothers found', style: TextStyle(color: ForgeTheme.textMuted)),
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const Divider(height: 1, color: ForgeTheme.borderSubtle),
                itemBuilder: (ctx, idx) {
                  final brother = filtered[idx];
                  final isOpening = _openingBrotherId == brother.id;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    enabled: _openingBrotherId == null,
                    leading: AvatarWidget(
                      name: brother.name,
                      avatarUrl: brother.avatarUrl,
                      size: 40,
                    ),
                    title: Text(
                      brother.name,
                      style: TextStyle(color: context.textPrimary, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '@${brother.username}',
                      style: TextStyle(color: context.textMuted, fontSize: 12),
                    ),
                    trailing: isOpening
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: context.textPrimary,
                            ),
                          )
                        : Icon(Icons.chat_bubble_outline_rounded, color: context.textPrimary, size: 18),
                    onTap: () async {
                      if (_openingBrotherId != null) return;
                      HapticService.selection();
                      final router = GoRouter.of(context);
                      final navigator = Navigator.of(context);
                      final messenger = ScaffoldMessenger.of(context);
                      setState(() => _openingBrotherId = brother.id);
                      final convId = await BrotherhoodRealtimeService.instance
                          .getOrCreateDirectConversation(brother.id);
                      if (!mounted) return;
                      if (convId != null) {
                        navigator.pop();
                        router.push('/chat/$convId');
                      } else {
                        setState(() => _openingBrotherId = null);
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('Could not open conversation. Please try again.'),
                            backgroundColor: Color(0xFFFF6B6B),
                          ),
                        );
                      }
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

