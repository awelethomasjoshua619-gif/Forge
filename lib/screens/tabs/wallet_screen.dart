import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/forge_motion.dart';
import '../../core/theme/forge_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/wallet_provider.dart';
import '../../models/transaction.dart';
import '../../services/haptic_service.dart';
import '../../widgets/forge_app_bar.dart';
import '../../widgets/forge_state_views.dart';

class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wallet = ref.watch(walletProvider);

    final primary = context.textPrimary;

    return Scaffold(
      backgroundColor: context.bg,
      appBar: const ForgeAppBar(title: 'WALLET'),
      body: RefreshIndicator(
        color: primary,
        backgroundColor: context.surfaceElevated,
        onRefresh: () {
          HapticService.light();
          return ref.read(walletProvider.notifier).refresh();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 110),
          children: [
            // ── 1. Luxury Monochrome Titanium Black Card ─────────────────
            ForgeStaggeredEntrance(
              index: 0,
              child: _LuxuryBlackCard(
                balance: wallet.balance,
                isLoading: wallet.isLoading,
                onSend: () => _showSendDialog(context, ref),
                onReceive: () => _showReceiveDialog(context, ref),
                onTopUp: () => _showTopUpDialog(context),
              ),
            ),

            const SizedBox(height: 24),

            // ── 2. Monochrome Quick Insights Strip ────────────────────────
            ForgeStaggeredEntrance(
              index: 1,
              child: Row(
                children: [
                  Expanded(
                    child: _MetricBadge(
                      icon: Icons.shield_outlined,
                      label: 'VAULT STATUS',
                      value: 'Protected',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricBadge(
                      icon: Icons.bolt_outlined,
                      label: 'ACCOUNTABILITY',
                      value: '100% Active',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),

            // ── 3. Transaction Header ──────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 16,
                      decoration: BoxDecoration(
                        color: primary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'TRANSACTION HISTORY',
                      style: ForgeTheme.brandFont(
                        fontSize: 14,
                        letterSpacing: 1.1,
                        color: primary,
                      ),
                    ),
                  ],
                ),
                if (wallet.transactions.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: context.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.border, width: 0.8),
                    ),
                    child: Text(
                      '${wallet.transactions.length}',
                      style: TextStyle(
                        color: primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // ── 4. Transactions List ───────────────────────────────────────
            if (wallet.isLoading)
              const ForgeLoadingView(message: 'Loading wallet activity…')
            else if (wallet.error != null)
              ForgeErrorView(
                title: 'Unable to load wallet',
                message: wallet.error!,
                onRetry: () => ref.read(walletProvider.notifier).refresh(),
              )
            else if (wallet.transactions.isEmpty)
              ForgeEmptyView(
                icon: Icons.receipt_long_outlined,
                title: 'No transactions recorded',
                subtitle: 'Tokens sent, received, or earned will appear here.',
                actionLabel: 'Receive Tokens',
                onAction: () => _showReceiveDialog(context, ref),
              )
            else
              ...wallet.transactions.map((tx) => _TransactionTile(tx: tx)),
          ],
        ),
      ),
    );
  }

  void _showSendDialog(BuildContext context, WidgetRef ref) {
    HapticService.selection();
    final toCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: context.surface,
      sheetAnimationStyle: ForgeMotion.sheetAnimation(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: ForgeTheme.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Text(
                'Send FORGE Tokens',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ForgeTheme.textPrimary),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: toCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Recipient User ID or @Username',
                  hintText: 'Enter brother identifier',
                  prefixIcon: Icon(Icons.person_outline, color: Colors.white70),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Amount (\$)',
                  hintText: '0.00',
                  prefixIcon: Icon(Icons.attach_money, color: Colors.white70),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Note (Optional)',
                  hintText: 'Accountability bet, bounty, mentorship',
                  prefixIcon: Icon(Icons.note_alt_outlined, color: Colors.white70),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
                onPressed: isSubmitting
                    ? null
                    : () async {
                        final to = toCtrl.text.trim();
                        final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                        if (to.isEmpty || amt <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Please enter a valid recipient and amount.')),
                          );
                          return;
                        }
                        setState(() => isSubmitting = true);
                        try {
                          await ref.read(walletProvider.notifier).sendMoney(
                                toUserId: to,
                                amount: amt,
                                description: noteCtrl.text.trim(),
                              );
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Tokens sent successfully!')),
                            );
                          }
                        } catch (e) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Transfer failed: $e')),
                            );
                          }
                        } finally {
                          if (ctx.mounted) setState(() => isSubmitting = false);
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                      )
                    : const Text(
                        'Confirm Transfer',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReceiveDialog(BuildContext context, WidgetRef ref) {
    HapticService.selection();
    final user = ref.read(currentUserProvider);
    final username = user?.username ?? 'brother';

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: ForgeTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Text(
              'Receive Tokens',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ForgeTheme.textPrimary),
            ),
            const SizedBox(height: 20),
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF333333), width: 1.2),
              ),
              child: const Icon(Icons.qr_code_2_rounded, size: 54, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(
              '@$username',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ForgeTheme.textPrimary),
            ),
            const SizedBox(height: 8),
            const Text(
              'Share your handle with any brother to receive peer-to-peer accountability tokens and challenge bounties.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              icon: const Icon(Icons.copy_rounded, size: 18, color: Colors.white),
              label: const Text('Copy Username', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white, width: 1.0),
                minimumSize: const Size(double.infinity, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              ),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: '@$username'));
                HapticService.selection();
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Username copied to clipboard!')),
                );
              },
            ),
          ],
        ),
        ),
      ),
    );
  }

  void _showTopUpDialog(BuildContext context) {
    HapticService.selection();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: ForgeTheme.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Text(
              'Top Up Wallet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ForgeTheme.textPrimary),
            ),
            const SizedBox(height: 12),
            const Text(
              'FORGE tokens are used for challenge bounties, booking brotherhood mentorship sessions, and streak shields.',
              textAlign: TextAlign.center,
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 20),
            ListTile(
              tileColor: ForgeTheme.surfaceElevated,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: ForgeTheme.border),
              ),
              leading: const Icon(Icons.workspace_premium, color: Colors.white, size: 28),
              title: const Text('Upgrade to FORGE Pro', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
              subtitle: const Text('Includes monthly tokens, streak shield & unlimited Vault', style: TextStyle(color: ForgeTheme.textMuted, fontSize: 12)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/paywall');
              },
            ),
          ],
        ),
        ),
      ),
    );
  }
}

/// ── Luxury Monochrome Titanium Black Card ─────────────────────────────────
class _LuxuryBlackCard extends StatelessWidget {
  final double balance;
  final bool isLoading;
  final VoidCallback onSend;
  final VoidCallback onReceive;
  final VoidCallback onTopUp;

  const _LuxuryBlackCard({
    required this.balance,
    required this.isLoading,
    required this.onSend,
    required this.onReceive,
    required this.onTopUp,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF191919), Color(0xFF0D0D0D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF2E2E2E), width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.8),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Top Card Row: EMV Chip + Card Brand
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  // Metallic EMV Chip
                  Container(
                    width: 32,
                    height: 24,
                    decoration: BoxDecoration(
                      color: const Color(0xFF242424),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: const Color(0xFF444444), width: 0.8),
                    ),
                    child: Center(
                      child: Container(
                        width: 14,
                        height: 12,
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFF555555), width: 0.7),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.contactless_outlined, color: Color(0xFF888888), size: 18),
                ],
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F1F1F),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF333333), width: 0.8),
                    ),
                    child: const Text(
                      'BLACK TITANIUM',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 20),

          // 2. Total Balance
          const Text(
            'TOTAL VAULT BALANCE',
            style: TextStyle(
              color: Color(0xFF8E8E8E),
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          isLoading
              ? const SizedBox(
                  height: 48,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  ),
                )
              : Text(
                  '\$${balance.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 42,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.0,
                  ),
                ),

          const SizedBox(height: 4),

          // 3. Card Number Mask
          const Text(
            '••••  ••••  ••••  2048',
            style: TextStyle(
              color: Color(0xFF666666),
              fontSize: 12,
              fontFamily: 'monospace',
              letterSpacing: 2.0,
            ),
          ),

          const SizedBox(height: 22),

          // 4. Monochrome Action Pills (Send, Receive, Top Up)
          Row(
            children: [
              _BlackCardAction(
                icon: Icons.arrow_upward_rounded,
                label: 'Send',
                onTap: onSend,
              ),
              const SizedBox(width: 10),
              _BlackCardAction(
                icon: Icons.arrow_downward_rounded,
                label: 'Receive',
                onTap: onReceive,
              ),
              const SizedBox(width: 10),
              _BlackCardAction(
                icon: Icons.add_rounded,
                label: 'Top Up',
                onTap: onTopUp,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BlackCardAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _BlackCardAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: () {
          HapticService.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF222222),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF383838), width: 0.8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetricBadge({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final primary = context.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border, width: 1),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: context.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: primary, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: context.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    color: primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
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

/// ── Monochrome Transaction Tile ───────────────────────────────────────────
class _TransactionTile extends StatelessWidget {
  final Transaction tx;
  const _TransactionTile({required this.tx});

  @override
  Widget build(BuildContext context) {
    final isCredit = tx.isCredit;
    final fmt = NumberFormat.currency(symbol: '\$', decimalDigits: 2);
    final dateFmt = DateFormat('MMM d, y · h:mm a');
    final primary = context.textPrimary;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.border, width: 1),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: context.surfaceElevated,
              shape: BoxShape.circle,
              border: Border.all(color: context.border, width: 0.8),
            ),
            child: Icon(
              isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tx.description.isNotEmpty ? tx.description : tx.type,
                  style: TextStyle(
                    color: primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  dateFmt.format(tx.createdAt.toLocal()),
                  style: TextStyle(color: context.textMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            '${isCredit ? '+' : '-'}${fmt.format(tx.amount)}',
            style: TextStyle(
              color: primary,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
