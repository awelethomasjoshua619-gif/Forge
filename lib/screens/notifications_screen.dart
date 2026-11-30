import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../core/theme/forge_theme.dart';
import '../models/app_notification.dart';
import '../providers/notification_provider.dart';
import '../widgets/avatar_widget.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsAsync = ref.watch(notificationsProvider);

    return Scaffold(
      backgroundColor: ForgeTheme.background,
      appBar: AppBar(
        backgroundColor: ForgeTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'NOTIFICATIONS',
          style: ForgeTheme.brandFont(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: ForgeTheme.textPrimary,
            letterSpacing: 1.1,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => ref.read(notificationsProvider.notifier).markAllAsRead(),
            child: const Text(
              'Mark all read',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: notificationsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: ForgeTheme.bronze),
        ),
        error: (err, _) => Center(
          child: Text(
            'Unable to load notifications',
            style: TextStyle(color: ForgeTheme.textMuted),
          ),
        ),
        data: (notifications) {
          if (notifications.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.notifications_off_outlined,
                    size: 48,
                    color: ForgeTheme.textMuted,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No notifications yet',
                    style: TextStyle(
                      color: ForgeTheme.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Activity from the brotherhood will appear here.',
                    style: TextStyle(
                      color: ForgeTheme.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            color: Colors.white,
            backgroundColor: ForgeTheme.surface,
            onRefresh: () => ref.refresh(notificationsProvider.future),
            child: ListView.separated(
              itemCount: notifications.length,
              separatorBuilder: (_, _) => const Divider(
                color: ForgeTheme.border,
                height: 1,
              ),
              itemBuilder: (context, index) {
                final notif = notifications[index];
                return _NotificationTile(
                  notification: notif,
                  onTap: () {
                    ref.read(notificationsProvider.notifier).markAsRead(notif.id);
                    if (notif.type == NotificationType.follow &&
                        notif.actorId != null &&
                        notif.actorId!.isNotEmpty) {
                      context.push('/profile/${notif.actorId}');
                    } else if (notif.type == NotificationType.challenge) {
                      context.push('/feed');
                    } else if (notif.resourceId != null && notif.resourceId!.isNotEmpty) {
                      context.push('/feed');
                    }
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  IconData _iconForType(NotificationType type) {
    switch (type) {
      case NotificationType.like:
        return Icons.favorite_rounded;
      case NotificationType.comment:
        return Icons.chat_bubble_rounded;
      case NotificationType.mention:
        return Icons.alternate_email_rounded;
      case NotificationType.follow:
        return Icons.person_add_rounded;
      case NotificationType.challenge:
        return Icons.shield_rounded;
      case NotificationType.system:
        return Icons.info_rounded;
    }
  }

  Color _iconColorForType(NotificationType type) {
    switch (type) {
      case NotificationType.like:
        return Colors.white;
      case NotificationType.challenge:
        return Colors.white;
      case NotificationType.follow:
        return Colors.white;
      default:
        return ForgeTheme.textSecondary;
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: notification.isRead
            ? Colors.transparent
            : const Color(0xFF111111),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: () {
                if (notification.actorId != null && notification.actorId!.isNotEmpty) {
                  context.push('/profile/${notification.actorId}');
                }
              },
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  AvatarWidget(
                    name: notification.actorName ?? 'Brother',
                    avatarUrl: notification.actorAvatarUrl,
                    size: 42,
                  ),
                  Positioned(
                    bottom: -2,
                    right: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: ForgeTheme.background,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _iconForType(notification.type),
                        size: 14,
                        color: _iconColorForType(notification.type),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        color: ForgeTheme.textPrimary,
                        fontSize: 14,
                        height: 1.3,
                      ),
                      children: [
                        if (notification.actorName != null)
                          TextSpan(
                            text: '${notification.actorName!} ',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        TextSpan(text: notification.body),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    timeago.format(notification.createdAt),
                    style: const TextStyle(
                      color: ForgeTheme.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            if (!notification.isRead) ...[
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
