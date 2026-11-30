import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/forge_motion.dart';
import '../../providers/auth_provider.dart';
import '../../providers/connectivity_provider.dart';
import '../../providers/notification_provider.dart';
import '../../services/haptic_service.dart';
import '../../widgets/avatar_widget.dart';

class AppShell extends ConsumerStatefulWidget {
  final Widget child;
  const AppShell({super.key, required this.child});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell>
    with SingleTickerProviderStateMixin {
  static const _paths = [
    '/feed',
    '/vault',
    '/chats',
    '/wallet',
    '/profile',
  ];

  late AnimationController _dockController;
  late Animation<Offset> _dockSlide;

  // Scroll tracking
  double _lastScrollOffset = 0;
  bool _dockVisible = true;
  static const double _scrollThreshold = 10.0;

  int _locationToIndex(String location) {
    for (var i = 0; i < _paths.length; i++) {
      if (location.startsWith(_paths[i])) return i;
    }
    return 0;
  }

  @override
  void initState() {
    super.initState();
    _dockController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _dockSlide = Tween<Offset>(
      begin: Offset.zero,       // visible
      end: const Offset(0, 1.5), // hidden below screen
    ).animate(CurvedAnimation(
      parent: _dockController,
      curve: Curves.easeInOutCubic,
    ));
  }

  @override
  void dispose() {
    _dockController.dispose();
    super.dispose();
  }

  void _onScroll(ScrollNotification notification) {
    final reduced = ForgeMotion.isReduced(context);
    _dockController.duration =
        reduced ? Duration.zero : const Duration(milliseconds: 240);

    if (notification is ScrollUpdateNotification) {
      final delta = notification.scrollDelta ?? 0;
      final currentOffset = notification.metrics.pixels;

      // Only react to meaningful scroll movements
      if ((currentOffset - _lastScrollOffset).abs() < _scrollThreshold) return;

      // Scrolling DOWN (deeper into content) → hide dock
      if (delta > 0 && _dockVisible) {
        setState(() => _dockVisible = false);
        _dockController.forward(); // slides dock out
      }
      // Scrolling UP (back toward top) → show dock
      else if (delta < 0 && !_dockVisible) {
        setState(() => _dockVisible = true);
        _dockController.reverse(); // slides dock back in
      }

      _lastScrollOffset = currentOffset;
    }

    // Always show dock when scroll ends at the top
    if (notification is ScrollEndNotification) {
      if (notification.metrics.pixels <= 0 && !_dockVisible) {
        setState(() => _dockVisible = true);
        _dockController.reverse();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    final selectedIndex = _locationToIndex(location);
    final connectivityAsync = ref.watch(connectivityProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final currentUser = ref.watch(currentUserProvider);

    final isOffline = connectivityAsync.when(
      data: (online) => !online,
      error: (_, _) => true,
      loading: () => false,
    );

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (selectedIndex != 0) {
          context.go(_paths[0]);
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        extendBody: true,
        body: Column(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: isOffline
                  ? Container(
                      key: const ValueKey('offline_banner'),
                      color: Colors.red.shade900,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      width: double.infinity,
                      child: const SafeArea(
                        bottom: false,
                        child: Text(
                          'No internet connection',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey('online_empty')),
            ),
            Expanded(
              // NotificationListener intercepts scroll events from ANY child
              // scroll view — no changes needed in individual screens
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  _onScroll(notification);
                  return false; // let the notification bubble up
                },
                child: widget.child,
              ),
            ),
          ],
        ),
        bottomNavigationBar: SlideTransition(
          position: _dockSlide,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xDC0D0D0D)
                          : const Color(0xE8FFFFFF),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF282828)
                            : const Color(0xFFE5E7EB),
                        width: 0.9,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isDark
                              ? Colors.black.withValues(alpha: 0.55)
                              : Colors.black.withValues(alpha: 0.08),
                          blurRadius: 20,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _DockItem(
                    icon: Icons.chat_bubble_outline_rounded,
                    activeIcon: Icons.chat_bubble_rounded,
                    label: 'Chats',
                    isSelected: selectedIndex == 2,
                    badgeCount: unreadCount > 0 ? '$unreadCount' : null,
                    onTap: () {
                      HapticService.selection();
                      _showDock(); // always show dock on tab switch
                      context.go('/chats');
                    },
                  ),
                  _DockItem(
                    icon: Icons.dynamic_feed_outlined,
                    activeIcon: Icons.dynamic_feed_rounded,
                    label: 'Feed',
                    isSelected: selectedIndex == 0,
                    onTap: () {
                      HapticService.selection();
                      _showDock();
                      context.go('/feed');
                    },
                  ),
                  _DockItem(
                    icon: Icons.lock_outline_rounded,
                    activeIcon: Icons.lock_rounded,
                    label: 'Vault',
                    isSelected: selectedIndex == 1,
                    onTap: () {
                      HapticService.selection();
                      _showDock();
                      context.go('/vault');
                    },
                  ),
                  _DockItem(
                    icon: Icons.account_balance_wallet_outlined,
                    activeIcon: Icons.account_balance_wallet_rounded,
                    label: 'Wallet',
                    isSelected: selectedIndex == 3,
                    onTap: () {
                      HapticService.selection();
                      _showDock();
                      context.go('/wallet');
                    },
                  ),
                  _DockItem(
                    isAvatar: true,
                    avatarName: currentUser?.name ?? 'Me',
                    avatarUrl: currentUser?.avatarUrl,
                    label: 'Profile',
                    isSelected: selectedIndex == 4,
                    onTap: () {
                      HapticService.selection();
                      _showDock();
                      context.go('/profile');
                    },
                  ),
                ],
              ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Force the dock visible — called on tab switch so it's always shown
  void _showDock() {
    if (!_dockVisible) {
      setState(() => _dockVisible = true);
      _dockController.reverse();
    }
    _lastScrollOffset = 0;
  }
}

// ─────────────────────────────────────────────
// Dock Item Widget
// ─────────────────────────────────────────────

class _DockItem extends StatelessWidget {
  final IconData? icon;
  final IconData? activeIcon;
  final String label;
  final bool isSelected;
  final bool isAvatar;
  final String avatarName;
  final String? avatarUrl;
  final String? badgeCount;
  final VoidCallback onTap;

  const _DockItem({
    this.icon,
    this.activeIcon,
    required this.label,
    required this.isSelected,
    this.isAvatar = false,
    this.avatarName = 'Me',
    this.avatarUrl,
    this.badgeCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? Colors.white : Colors.black;
    final inactiveColor =
        isDark ? const Color(0xFF9A9A9A) : const Color(0xFF525866);
    final activeBg = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.09);
    final animDuration = ForgeMotion.duration(context);

    return Semantics(
      button: true,
      selected: isSelected,
      label: badgeCount != null ? '$label, $badgeCount unread' : label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: animDuration,
                      curve: Curves.easeOutCubic,
                      padding: EdgeInsets.symmetric(
                        horizontal: isSelected ? 14 : 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? activeBg : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: isAvatar
                          ? Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? activeColor
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: AvatarWidget(
                                name: avatarName,
                                avatarUrl: avatarUrl,
                                size: 22,
                              ),
                            )
                          : Icon(
                              isSelected ? (activeIcon ?? icon) : icon,
                              size: 22,
                              color: isSelected ? activeColor : inactiveColor,
                            ),
                    ),
                    if (badgeCount != null)
                      Positioned(
                        top: -2,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: activeColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(minWidth: 16),
                          child: Text(
                            badgeCount!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark ? Colors.black : Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                    color: isSelected ? activeColor : inactiveColor,
                  ),
                ),
                const SizedBox(height: 2),
                AnimatedContainer(
                  duration: animDuration,
                  width: isSelected ? 14 : 0,
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: isSelected ? activeColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
