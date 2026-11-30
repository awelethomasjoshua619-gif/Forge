import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../core/theme/forge_theme.dart';
import '../providers/checkin_provider.dart';
import '../providers/accountability_settings_provider.dart';
import '../services/haptic_service.dart';
import '../services/brotherhood_realtime_service.dart';

class DailyLockInCard extends ConsumerStatefulWidget {
  const DailyLockInCard({super.key});

  @override
  ConsumerState<DailyLockInCard> createState() => _DailyLockInCardState();
}

class _DailyLockInCardState extends ConsumerState<DailyLockInCard> {
  bool _trained = true;
  bool _learned = true;
  bool _disciplined = true;

  @override
  Widget build(BuildContext context) {
    final checkin = ref.watch(dailyCheckinProvider);
    final accSettings = ref.watch(accountabilitySettingsProvider);

    if (checkin.isLockedIn) {
      return Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          color: ForgeTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF282828), width: 1.0),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: const BoxDecoration(
                color: Color(0xFF1C1C1C),
                shape: BoxShape.circle,
              ),
              child: SvgPicture.asset(
                'assets/icons/flame.svg',
                width: 20,
                height: 20,
                colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'TODAY IS LOCKED IN',
                        style: ForgeTheme.brandFont(
                          fontSize: 13,
                          color: ForgeTheme.textPrimary,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.check_circle, color: Colors.white, size: 14),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${checkin.streak}-Day Brotherhood Streak Active (+25 XP)',
                    style: const TextStyle(
                      color: ForgeTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (accSettings.wingmanRequired) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Wingman: ${accSettings.wingmanName} · Verified',
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ForgeTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ForgeTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (accSettings.offGridMode)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white24, width: 0.8),
              ),
              child: Row(
                children: const [
                  Icon(Icons.shield_outlined, size: 13, color: Colors.white),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'FIELD DUTY MODE ACTIVE · STREAKS FROZEN & PROTECTED',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          Row(
            children: [
              Text(
                'DAILY STANDUP',
                style: ForgeTheme.brandFont(
                  fontSize: 14,
                  color: Colors.white,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  SvgPicture.asset(
                    'assets/icons/flame.svg',
                    width: 14,
                    height: 14,
                    colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${checkin.streak}d streak',
                    style: const TextStyle(
                      color: ForgeTheme.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Did you hold the standard today, brother?',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: ForgeTheme.textPrimary,
            ),
          ),
          if (accSettings.wingmanRequired) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.people_outline, size: 14, color: Colors.white70),
                const SizedBox(width: 4),
                Text(
                  'Wingman: ${accSettings.wingmanName} · Awaiting Lock-In',
                  style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),

          // 3 Standup Toggles
          Row(
            children: [
              Expanded(
                child: _PillToggle(
                  label: 'Trained',
                  svgAsset: 'assets/icons/dumbbell.svg',
                  isSelected: _trained,
                  onTap: () {
                    HapticService.light();
                    setState(() => _trained = !_trained);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PillToggle(
                  label: 'Learned',
                  svgAsset: 'assets/icons/book.svg',
                  isSelected: _learned,
                  onTap: () {
                    HapticService.light();
                    setState(() => _learned = !_learned);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _PillToggle(
                  label: 'Disciplined',
                  svgAsset: 'assets/icons/brain.svg',
                  isSelected: _disciplined,
                  onTap: () {
                    HapticService.light();
                    setState(() => _disciplined = !_disciplined);
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Action Row: Lock in Button + 60s Voice Standup Button
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: checkin.isLoading
                        ? null
                        : () async {
                            await ref.read(dailyCheckinProvider.notifier).lockIn(
                                  trained: _trained,
                                  learned: _learned,
                                  disciplined: _disciplined,
                                );
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: checkin.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Text(
                            'LOCK IN TODAY (+25 XP)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                width: 48,
                child: OutlinedButton(
                  onPressed: () => _openVoiceDispatch(context),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF333333), width: 1.0),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  child: const Tooltip(
                    message: 'Record 60s Morning Voice Dispatch',
                    child: Icon(Icons.mic_none_rounded, color: Colors.white, size: 20),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openVoiceDispatch(BuildContext context) {
    HapticService.selection();
    final textController = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          24 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF333333),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '60-Second Brotherhood Voice Dispatch',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: ForgeTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Broadcast your morning focus, workout report, or high-stakes win directly to the Brotherhood.',
              style: TextStyle(fontSize: 12, color: ForgeTheme.textSecondary),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: textController,
              decoration: InputDecoration(
                hintText: 'Dispatch headline (e.g. 5 AM 10K Run + Deep Work focus)',
                filled: true,
                fillColor: ForgeTheme.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF141414),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2A2A2A)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.mic, color: Colors.black, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Ready to record (0:60 max)',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Encrypted brotherhood audio channel',
                          style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () {
                  final text = textController.text.trim();
                  BrotherhoodRealtimeService.instance.addStory(
                    text.isNotEmpty ? text : '60s Brotherhood Audio Dispatch',
                  );
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Morning Voice Dispatch published to Brotherhood.'),
                      backgroundColor: ForgeTheme.slateDark,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'PUBLISH DISPATCH (+15 XP)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PillToggle extends StatelessWidget {
  final String label;
  final String svgAsset;
  final bool isSelected;
  final VoidCallback onTap;

  const _PillToggle({
    required this.label,
    required this.svgAsset,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF1E1E1E) : ForgeTheme.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? Colors.white : ForgeTheme.border,
            width: isSelected ? 1.2 : 0.8,
          ),
        ),
        child: Column(
          children: [
            SvgPicture.asset(
              svgAsset,
              width: 18,
              height: 18,
              colorFilter: ColorFilter.mode(
                isSelected ? Colors.white : ForgeTheme.textMuted,
                BlendMode.srcIn,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? Colors.white : ForgeTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}


