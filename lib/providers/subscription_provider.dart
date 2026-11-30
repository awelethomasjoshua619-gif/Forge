import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../models/subscription.dart';

/// Checks the user's subscription tier from Supabase profiles table.
/// Write access to subscription_tier is restricted to service role only —
/// clients can read their own tier but cannot upgrade themselves.
class SubscriptionNotifier extends AsyncNotifier<ForgeSubscription> {
  @override
  Future<ForgeSubscription> build() => _fetch();

  Future<ForgeSubscription> _fetch() async {
    if (!SupabaseConfig.isInitialized) return ForgeSubscription.free;
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return ForgeSubscription.free;

    final row = await SupabaseConfig.client
        .from('profiles')
        .select('subscription_tier, subscription_expires_at')
        .eq('id', userId)
        .maybeSingle();

    if (row == null) return ForgeSubscription.free;

    final tierStr = row['subscription_tier'] as String? ?? 'free';
    final expiresStr = row['subscription_expires_at'] as String?;
    final expiresAt = expiresStr != null ? DateTime.tryParse(expiresStr) : null;
    final isActive =
        tierStr != 'free' &&
        (expiresAt == null || expiresAt.isAfter(DateTime.now()));

    final tier = switch (tierStr) {
      'pro' => SubscriptionTier.pro,
      'leader' => SubscriptionTier.leader,
      _ => SubscriptionTier.free,
    };

    return ForgeSubscription(
      tier: tier,
      expiresAt: expiresAt,
      isActive: isActive,
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }

  /// Activates a 7-day Pro free trial for the current user via secure RPC
  /// with fallback to direct profile update when RPC is not yet deployed.
  Future<String?> activateTrial() async {
    if (!SupabaseConfig.isInitialized) return 'Database not connected';
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return 'Please sign in first';

    try {
      final res = await SupabaseConfig.client.rpc('activate_pro_trial');
      await refresh();
      if (res is Map && res['success'] == false) {
        return res['message'] as String? ?? 'Trial already activated';
      }
      return null;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883' || e.message.contains('Could not find the function')) {
        return _directUpdateSubscription(userId, 'pro', 7);
      }
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  /// Grants or extends a subscription tier (e.g. from App Store or Google Play).
  Future<String?> grantSubscription({
    SubscriptionTier tier = SubscriptionTier.pro,
    int durationDays = 30,
  }) async {
    if (!SupabaseConfig.isInitialized) return 'Database not connected';
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) return 'Please sign in first';

    final tierStr = tier == SubscriptionTier.leader ? 'leader' : 'pro';
    try {
      await SupabaseConfig.client.rpc('grant_store_subscription', params: {
        'p_tier': tierStr,
        'p_days': durationDays,
      });
      await refresh();
      return null;
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883' || e.message.contains('Could not find the function')) {
        return _directUpdateSubscription(userId, tierStr, durationDays);
      }
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> _directUpdateSubscription(
    String userId,
    String tierStr,
    int durationDays,
  ) async {
    try {
      final expiresAt = DateTime.now().add(Duration(days: durationDays)).toUtc().toIso8601String();
      await SupabaseConfig.client.from('profiles').update({
        'subscription_tier': tierStr,
        'subscription_expires_at': expiresAt,
      }).eq('id', userId);
      await refresh();
      return null;
    } on PostgrestException catch (e) {
      return 'Subscription setup pending in Supabase (${e.message}). Run migration 09_subscriptions_and_push.sql.';
    } catch (e) {
      return e.toString();
    }
  }

  /// Restores active subscription from backend.
  Future<bool> restorePurchases() async {
    await refresh();
    return state.valueOrNull?.isActive ?? false;
  }
}

final subscriptionProvider =
    AsyncNotifierProvider<SubscriptionNotifier, ForgeSubscription>(
  SubscriptionNotifier.new,
);

/// True if the signed-in user has an active paid subscription (Pro or Leader).
final isProProvider = Provider<bool>((ref) {
  return ref.watch(subscriptionProvider).valueOrNull?.isPro ?? false;
});

/// True if the signed-in user is a Brotherhood Leader (coach/mentor tier).
final isLeaderProvider = Provider<bool>((ref) {
  return ref.watch(subscriptionProvider).valueOrNull?.isLeader ?? false;
});
