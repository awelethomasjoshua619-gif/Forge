/// FORGE subscription tiers — checked server-side via Supabase profiles table.
enum SubscriptionTier { free, pro, leader }

class ForgeSubscription {
  final SubscriptionTier tier;
  final DateTime? expiresAt;
  final bool isActive;

  const ForgeSubscription({
    this.tier = SubscriptionTier.free,
    this.expiresAt,
    this.isActive = false,
  });

  bool get isPro =>
      isActive &&
      (tier == SubscriptionTier.pro || tier == SubscriptionTier.leader);
  bool get isLeader => isActive && tier == SubscriptionTier.leader;

  static const ForgeSubscription free = ForgeSubscription();
}
