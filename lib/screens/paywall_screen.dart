import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/theme/forge_motion.dart';
import '../core/theme/forge_theme.dart';
import '../models/subscription.dart';
import '../providers/subscription_provider.dart';
import '../services/haptic_service.dart';

/// Premium paywall shown when a user tries to access a Pro-only feature.
class PaywallScreen extends ConsumerStatefulWidget {
  final String? featureName;

  const PaywallScreen({super.key, this.featureName});

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  String _selectedPlan = 'annual';
  bool _isLoading = false;

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    final isDark = context.isDark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(
            color: isError
                ? Colors.white
                : (isDark ? Colors.black : Colors.white),
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: isError
            ? Colors.red.shade700
            : (isDark ? Colors.white : Colors.black),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleSubscribe() async {
    HapticService.medium();
    setState(() => _isLoading = true);
    try {
      final notifier = ref.read(subscriptionProvider.notifier);

      if (_selectedPlan == 'annual') {
        final trialErr = await notifier.activateTrial();
        if (!mounted) return;
        if (trialErr == null) {
          _showSnack('Welcome to FORGE Pro, Brother. 7-day trial activated.');
          Navigator.pop(context, true);
          return;
        }
      }

      final duration = _selectedPlan == 'annual' ? 365 : 30;
      final subErr = await notifier.grantSubscription(
        tier: SubscriptionTier.pro,
        durationDays: duration,
      );

      if (!mounted) return;
      if (subErr == null) {
        _showSnack(
          'FORGE Pro ${_selectedPlan == "annual" ? "Annual" : "Monthly"} activated.',
        );
        Navigator.pop(context, true);
      } else {
        _showSnack(subErr, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleRestore() async {
    HapticService.selection();
    setState(() => _isLoading = true);
    try {
      final restored =
          await ref.read(subscriptionProvider.notifier).restorePurchases();
      if (!mounted) return;
      if (restored) {
        _showSnack('Purchases restored successfully. FORGE Pro is active.');
        Navigator.pop(context, true);
      } else {
        _showSnack('No active subscription found to restore.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final primary = context.textPrimary;
    final secondary = context.textSecondary;

    return Scaffold(
      backgroundColor: context.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Close button (>=48dp target)
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  color: secondary,
                  onPressed: () => Navigator.pop(context),
                ),
              ),

              const SizedBox(height: 8),

              // Crown Badge
              Container(
                width: 56,
                height: 56,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: primary.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: primary.withValues(alpha: 0.16),
                    width: 1.5,
                  ),
                ),
                child: SvgPicture.asset(
                  'assets/icons/crown.svg',
                  colorFilter: ColorFilter.mode(primary, BlendMode.srcIn),
                ),
              ),

              const SizedBox(height: 12),

              // "FORGE PRO" heading
              Text(
                'FORGE PRO',
                style: ForgeTheme.brandFont(
                  fontSize: 36,
                  color: primary,
                  letterSpacing: 2.0,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Stronger. Together. Unlimited.',
                style: TextStyle(
                  fontSize: 15,
                  color: secondary,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 28),

              // Benefit rows
              const _BenefitRow(
                svgAsset: 'assets/icons/shield.svg',
                title: 'Unlimited Vault',
                description: 'Share openly without monthly limits',
              ),
              const _BenefitRow(
                svgAsset: 'assets/icons/fist.svg',
                title: 'Mentor Matching',
                description: 'Connect with verified Brotherhood Leaders',
              ),
              const _BenefitRow(
                svgAsset: 'assets/icons/flame.svg',
                title: 'Streak Shield',
                description: 'One save per month when life gets hard',
              ),
              const _BenefitRow(
                svgAsset: 'assets/icons/swords.svg',
                title: 'Elite Challenges',
                description: 'Advanced 30, 60 & 90-day programmes',
              ),

              const SizedBox(height: 28),

              // Equal-height Plan cards
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _PlanCard(
                        label: 'Monthly',
                        price: '\$9.99',
                        period: '/mo',
                        badge: null,
                        subtitle: 'Billed monthly',
                        isSelected: _selectedPlan == 'monthly',
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selectedPlan = 'monthly');
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _PlanCard(
                        label: 'Annual',
                        price: '\$79.99',
                        period: '/yr',
                        badge: 'BEST VALUE',
                        subtitle: 'Saves 33% (\$6.67/mo)',
                        isSelected: _selectedPlan == 'annual',
                        onTap: () {
                          HapticService.selection();
                          setState(() => _selectedPlan = 'annual');
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // CTA button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: isDark ? Colors.black : Colors.white,
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                    elevation: 0,
                  ),
                  onPressed: _isLoading ? null : _handleSubscribe,
                  child: _isLoading
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: isDark ? Colors.black : Colors.white,
                          ),
                        )
                      : Text(
                          _selectedPlan == 'annual'
                              ? 'Start 7-Day Free Trial (\$79.99/yr)'
                              : 'Subscribe Monthly (\$9.99/mo)',
                        ),
                ),
              ),

              const SizedBox(height: 12),

              // Restore purchases
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: TextButton(
                  onPressed: _isLoading ? null : _handleRestore,
                  child: Text(
                    'Restore purchases',
                    style: TextStyle(
                      color: secondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 4),

              Text(
                'Cancel anytime · Billed via App Store',
                style: TextStyle(
                  color: context.textMuted,
                  fontSize: 12,
                ),
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  final String svgAsset;
  final String title;
  final String description;

  const _BenefitRow({
    required this.svgAsset,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final primary = context.textPrimary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: SvgPicture.asset(
              svgAsset,
              colorFilter: ColorFilter.mode(primary, BlendMode.srcIn),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String label;
  final String price;
  final String period;
  final String? badge;
  final String? subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  const _PlanCard({
    required this.label,
    required this.price,
    required this.period,
    required this.badge,
    this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final primary = context.textPrimary;

    return Semantics(
      button: true,
      selected: isSelected,
      label: '$label plan, $price$period',
      child: ForgeTapScale(
        onTap: onTap,
        child: AnimatedContainer(
          duration: ForgeMotion.duration(context),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? context.surfaceElevated : context.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? primary : context.border,
              width: isSelected ? 2.0 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badge!,
                        style: TextStyle(
                          color: isDark ? Colors.black : Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 20),
                  Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: isSelected ? primary : context.textMuted,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? primary : context.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    price,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: primary,
                    ),
                  ),
                  Text(
                    period,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textMuted,
                    ),
                  ),
                ],
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 11,
                    color: isSelected ? primary : context.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
