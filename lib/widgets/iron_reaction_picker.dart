import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/theme/forge_theme.dart';
import '../models/iron_reaction.dart';
import '../services/haptic_service.dart';

class IronReactionPicker extends StatelessWidget {
  final IronReaction? currentReaction;
  final ValueChanged<IronReaction> onSelected;

  const IronReactionPicker({
    super.key,
    this.currentReaction,
    required this.onSelected,
  });

  static Future<IronReaction?> show(
    BuildContext context, {
    IronReaction? currentReaction,
  }) {
    HapticService.selection();
    return showModalBottomSheet<IronReaction>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => IronReactionPicker(
        currentReaction: currentReaction,
        onSelected: (reaction) {
          Navigator.of(ctx).pop(reaction);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xF2121212) : const Color(0xF2FFFFFF),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE5E7EB),
                  width: 0.9,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF333333) : const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'BROTHERHOOD IRON REACTIONS',
                    style: ForgeTheme.brandFont(
                      fontSize: 12,
                      letterSpacing: 1.2,
                      color: isDark ? Colors.white70 : const Color(0xFF4B5563),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: IronReaction.values.map((reaction) {
                      final isSelected = currentReaction == reaction;
                      return _ReactionItem(
                        reaction: reaction,
                        isSelected: isSelected,
                        onTap: () {
                          HapticService.medium();
                          onSelected(reaction);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReactionItem extends StatelessWidget {
  final IronReaction reaction;
  final bool isSelected;
  final VoidCallback onTap;

  const _ReactionItem({
    required this.reaction,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = isDark ? Colors.white : Colors.black;
    final activeFg = isDark ? Colors.black : Colors.white;
    final inactiveBg = isDark ? const Color(0xFF1C1C1C) : const Color(0xFFF3F4F6);
    final inactiveFg = isDark ? Colors.white : Colors.black;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutBack,
              width: 48,
              height: 48,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected ? activeBg : inactiveBg,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? activeBg : (isDark ? const Color(0xFF303030) : const Color(0xFFE5E7EB)),
                  width: isSelected ? 1.5 : 0.8,
                ),
              ),
              child: SvgPicture.asset(
                reaction.svgAsset,
                colorFilter: ColorFilter.mode(
                  isSelected ? activeFg : inactiveFg,
                  BlendMode.srcIn,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              reaction.label,
              style: TextStyle(
                color: isSelected
                    ? (isDark ? Colors.white : Colors.black)
                    : (isDark ? Colors.white70 : const Color(0xFF6B7280)),
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
