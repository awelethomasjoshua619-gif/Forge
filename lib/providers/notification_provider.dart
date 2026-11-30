import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/supabase/supabase_config.dart';
import '../models/app_notification.dart';
import '../services/push_notification_service.dart';

class NotificationsNotifier extends AsyncNotifier<List<AppNotification>> {
  StreamSubscription<List<Map<String, dynamic>>>? _realtimeSub;

  @override
  Future<List<AppNotification>> build() async {
    // Subscribe to realtime inserts for this user's notifications
    _subscribeRealtime();
    // Cleanup when provider is disposed
    ref.onDispose(() => _realtimeSub?.cancel());
    return _fetch();
  }

  void _subscribeRealtime() {
    if (!SupabaseConfig.isInitialized) return;
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;

    _realtimeSub?.cancel();
    _realtimeSub = SupabaseConfig.client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50)
        .listen((rows) {
      final notifications = rows
          .map((r) => AppNotification.fromJson(r))
          .toList();

      // Show in-app alert for any new unread notification
      final current = state.valueOrNull ?? [];
      final currentIds = {for (final n in current) n.id};
      for (final n in notifications) {
        if (!currentIds.contains(n.id) && !n.isRead) {
          PushNotificationService.instance.showLocal(
            title: n.title,
            body: n.body,
            id: n.id.hashCode,
          );
        }
      }

      state = AsyncData(notifications);
    }, onError: (err) {
      // Gracefully handle if realtime replication is not enabled on remote table
    });
  }

  Future<List<AppNotification>> _fetch() async {
    if (!SupabaseConfig.isInitialized) return const [];
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return const [];

    try {
      final rows = await SupabaseConfig.client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(50);

      return (rows as List)
          .map((r) => AppNotification.fromJson(r as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> markAsRead(String id) async {
    if (!SupabaseConfig.isInitialized) return;
    try {
      await SupabaseConfig.client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', id);

      state = AsyncData(
        state.value?.map((n) => n.id == id
            ? AppNotification(
                id: n.id,
                userId: n.userId,
                title: n.title,
                body: n.body,
                type: n.type,
                actorId: n.actorId,
                actorName: n.actorName,
                actorAvatarUrl: n.actorAvatarUrl,
                resourceId: n.resourceId,
                isRead: true,
                createdAt: n.createdAt,
              )
            : n).toList() ?? [],
      );
    } catch (_) {}
  }

  Future<void> markAllAsRead() async {
    if (!SupabaseConfig.isInitialized) return;
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return;

    try {
      await SupabaseConfig.client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', userId);

      state = AsyncData(
        state.value?.map((n) => AppNotification(
          id: n.id,
          userId: n.userId,
          title: n.title,
          body: n.body,
          type: n.type,
          actorId: n.actorId,
          actorName: n.actorName,
          actorAvatarUrl: n.actorAvatarUrl,
          resourceId: n.resourceId,
          isRead: true,
          createdAt: n.createdAt,
        )).toList() ?? [],
      );
    } catch (_) {}
  }
}

final notificationsProvider =
    AsyncNotifierProvider<NotificationsNotifier, List<AppNotification>>(
  NotificationsNotifier.new,
);

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifs = ref.watch(notificationsProvider).value ?? [];
  return notifs.where((n) => !n.isRead).length;
});
