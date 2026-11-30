import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/forge_motion.dart';
import '../../core/theme/forge_theme.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/vault_provider.dart';
import '../../services/haptic_service.dart';
import '../../widgets/compose_sheet.dart';
import '../../widgets/audio_voice_player.dart';
import '../../widgets/forge_state_views.dart';
import '../paywall_screen.dart';

class VaultScreen extends ConsumerWidget {
  const VaultScreen({super.key});

  void _openCompose(BuildContext context) {
    HapticService.selection();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      sheetAnimationStyle: ForgeMotion.sheetAnimation(context),
      builder: (_) => const ComposeSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(vaultProvider);
    final isPro = ref.watch(isProProvider);
    final primary = context.textPrimary;

    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        title: Text(
          'The Vault',
          style: TextStyle(
            color: primary,
            fontWeight: FontWeight.w800,
            fontSize: 19,
          ),
        ),
        backgroundColor: context.bg,
        foregroundColor: primary,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: TextButton.icon(
                onPressed: () => _openCompose(context),
                icon: Icon(Icons.edit_outlined, size: 18, color: primary),
                label: Text(
                  'Share',
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: context.border),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: InkWell(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PaywallScreen(featureName: 'Unlimited Vault'),
                ),
              ),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: context.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.border),
                ),
                child: Row(
                  children: [
                    SvgPicture.asset(
                      isPro ? 'assets/icons/crown.svg' : 'assets/icons/lock.svg',
                      width: 18,
                      height: 18,
                      colorFilter: ColorFilter.mode(primary, BlendMode.srcIn),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        isPro
                            ? 'FORGE Pro Active · Unlimited Vault Sharing'
                            : 'Vault limit: 3 shares/month · Tap to unlock Pro',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: primary,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 18, color: context.textMuted),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Text(
              'Share openly. Your identity is kept out of the community feed and represented by a pseudonym used only in each thread.',
              style: TextStyle(color: context.textSecondary, fontSize: 13, height: 1.45),
            ),
          ),
          Expanded(
            child: posts.when(
              loading: () => const ForgeLoadingView(message: 'Opening The Vault…'),
              error: (error, _) => ForgeErrorView(
                title: 'Could not load Vault',
                message: '$error',
                onRetry: () => ref.read(vaultProvider.notifier).refresh(),
              ),
              data: (items) => RefreshIndicator(
                color: primary,
                backgroundColor: context.surfaceElevated,
                onRefresh: () {
                  HapticService.light();
                  return ref.read(vaultProvider.notifier).refresh();
                },
                child: items.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.only(bottom: 110),
                        children: [
                          const SizedBox(height: 32),
                          ForgeEmptyView(
                            icon: Icons.lock_outline_rounded,
                            title: 'The Vault is quiet',
                            subtitle:
                                'Share what is on your mind anonymously. Brothers can support you without knowing your name.',
                            actionLabel: 'Share Anonymously',
                            onAction: () => _openCompose(context),
                          ),
                        ],
                      )
                    : ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 16),
                        itemBuilder: (context, index) {
                          final post = items[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: context.surface,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: context.border, width: 1),
                            ),
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.visibility_off_outlined,
                                      size: 16,
                                      color: context.textMuted,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Brother ${post.authorAlias}',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: primary,
                                        ),
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        post.threadTitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: context.textMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                if (post.body.startsWith('voice-note-'))
                                  AudioVoicePlayer(
                                    audioUrl: post.body,
                                    isVaultDisguised: true,
                                  )
                                else
                                  Text(
                                    post.body,
                                    style: TextStyle(
                                      color: context.textSecondary,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
