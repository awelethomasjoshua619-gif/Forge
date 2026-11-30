import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../core/theme/forge_theme.dart';

class BrotherhoodAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showActions;
  final bool showNotificationBadge;
  final VoidCallback? onSearchTap;
  final VoidCallback? onNotificationTap;
  final Widget? leading;
  final PreferredSizeWidget? bottom;

  const BrotherhoodAppBar({
    super.key,
    this.title = 'BROTHERHOOD',
    this.showActions = true,
    this.showNotificationBadge = true,
    this.onSearchTap,
    this.onNotificationTap,
    this.leading,
    this.bottom,
  });

  @override
  Size get preferredSize => Size.fromHeight(
    56.0 + (bottom?.preferredSize.height ?? 0),
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? Colors.white : const Color(0xFF191B1E);

    return AppBar(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      leading: leading,
      titleSpacing: leading != null ? 0 : 20,
      title: Text(
        title,
        style: ForgeTheme.brandFont(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: primaryColor,
          letterSpacing: 1.2,
        ),
      ),
      toolbarHeight: 60,
      shape: Border(
        bottom: BorderSide(
          color: isDark ? const Color(0xFF282828) : const Color(0xFFE5E7EB),
          width: 0.7,
        ),
      ),
      actions: showActions
          ? [
              IconButton(
                icon: Icon(Icons.search, color: primaryColor, size: 24),
                splashRadius: 20,
                onPressed: onSearchTap ?? () => context.push('/search'),
              ),
              Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: Icon(
                      Icons.notifications_none_rounded,
                      color: primaryColor,
                      size: 24,
                    ),
                    splashRadius: 20,
                    onPressed: onNotificationTap ?? () => context.push('/notifications'),
                  ),
                  if (showNotificationBadge)
                    Positioned(
                      top: 14,
                      right: 14,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: primaryColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 8),
            ]
          : null,
      bottom: bottom,
    );
  }
}

// Kept for backward compatibility
typedef ForgeAppBar = BrotherhoodAppBar;
