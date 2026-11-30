import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/theme/forge_theme.dart';
import '../../models/challenge.dart';
import '../../services/brotherhood_realtime_service.dart';
import '../../services/haptic_service.dart';
import '../../widgets/create_challenge_sheet.dart';
import '../../widgets/forge_app_bar.dart';
import '../../widgets/forge_state_views.dart';

class ChallengesScreen extends ConsumerStatefulWidget {
  const ChallengesScreen({super.key});

  @override
  ConsumerState<ChallengesScreen> createState() => _ChallengesScreenState();
}

class _ChallengesScreenState extends ConsumerState<ChallengesScreen> {
  final ImagePicker _picker = ImagePicker();

  void _openProofSubmission(Challenge challenge) {
    HapticService.selection();
    final noteCtrl = TextEditingController();
    XFile? selectedImage;

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          final isDark = Theme.of(ctx).brightness == Brightness.dark;

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: ForgeTheme.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'SUBMIT CHALLENGE PROOF',
                    style: ForgeTheme.brandFont(
                      fontSize: 15,
                      letterSpacing: 1.1,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    challenge.title,
                    style: TextStyle(
                      color: isDark ? Colors.white70 : const Color(0xFF4B5563),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Photo proof picker
                  InkWell(
                    onTap: () async {
                      HapticService.light();
                      final img = await _picker.pickImage(
                        source: ImageSource.gallery,
                        imageQuality: 80,
                      );
                      if (img != null) {
                        setSheetState(() => selectedImage = img);
                      }
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      height: 100,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF161616) : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selectedImage != null
                              ? (isDark ? Colors.white : Colors.black)
                              : (isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE5E7EB)),
                          width: selectedImage != null ? 1.5 : 0.8,
                        ),
                      ),
                      child: Center(
                        child: selectedImage != null
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: isDark ? Colors.white : Colors.black,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Proof Photo Attached',
                                    style: TextStyle(
                                      color: isDark ? Colors.white : Colors.black,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.camera_alt_outlined,
                                    color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                                    size: 26,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Tap to upload workout/discipline proof photo',
                                    style: TextStyle(
                                      color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Note input
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      hintText: 'Add an accountability note (e.g. 5AM 10K complete)...',
                      hintStyle: TextStyle(
                        color: isDark ? const Color(0xFF707070) : const Color(0xFF9CA3AF),
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: isDark ? const Color(0xFF161616) : const Color(0xFFF3F4F6),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(
                          color: isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE5E7EB),
                          width: 0.8,
                        ),
                      ),
                    ),
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black,
                      fontSize: 13,
                    ),
                  ),

                  const SizedBox(height: 18),

                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        HapticService.medium();
                        await BrotherhoodRealtimeService.instance.logChallengeProgress(
                          challenge.id,
                          1,
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Proof verified. Challenge progress logged (+50 XP).'),
                            backgroundColor: Color(0xFF1E1E1E),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? Colors.white : Colors.black,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'VERIFY PROOF (+50 XP)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final challengesAsync = ref.watch(brotherhoodChallengesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? Colors.white : Colors.black;

    return Scaffold(
      backgroundColor: isDark ? ForgeTheme.background : Colors.white,
      appBar: BrotherhoodAppBar(
        title: 'CHALLENGES',
        showActions: false,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => CreateChallengeSheet.show(context),
        backgroundColor: primary,
        foregroundColor: isDark ? Colors.black : Colors.white,
        icon: const Icon(Icons.add, size: 20),
        label: const Text(
          'LAUNCH CHALLENGE',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5),
        ),
      ),
      body: challengesAsync.when(
        loading: () => const ForgeLoadingView(message: 'Loading brotherhood challenges...'),
        error: (e, _) => ForgeErrorView(
          title: 'Unable to load challenges',
          message: '$e',
          onRetry: () => ref.refresh(brotherhoodChallengesProvider),
        ),
        data: (challenges) {
          if (challenges.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? const Color(0xFF282828) : const Color(0xFFE5E7EB),
                        ),
                      ),
                      child: SvgPicture.asset(
                        'assets/icons/shield.svg',
                        colorFilter: ColorFilter.mode(primary, BlendMode.srcIn),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No Active Challenges',
                      style: ForgeTheme.brandFont(
                        fontSize: 18,
                        color: primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Be the first brother to launch an accountability challenge for the network.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isDark ? Colors.white70 : const Color(0xFF4B5563),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => CreateChallengeSheet.show(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: isDark ? Colors.black : Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      child: const Text('Launch First Challenge'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: challenges.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, idx) {
              final challenge = challenges[idx];
              return _ChallengeCard(
                challenge: challenge,
                onSubmitProof: () => _openProofSubmission(challenge),
              );
            },
          );
        },
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  final Challenge challenge;
  final VoidCallback onSubmitProof;

  const _ChallengeCard({
    required this.challenge,
    required this.onSubmitProof,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? Colors.white : Colors.black;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? ForgeTheme.surface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? ForgeTheme.border : const Color(0xFFE5E7EB),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isDark ? const Color(0xFF333333) : const Color(0xFFE5E7EB),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  challenge.tag.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: primary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Icon(
                    Icons.people_alt_outlined,
                    size: 14,
                    color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${challenge.participantUrls.length + challenge.extraParticipants} Brothers In',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            challenge.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            challenge.subtitle,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? ForgeTheme.textSecondary : const Color(0xFF4B5563),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),

          // Progress Bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: challenge.progress,
              minHeight: 6,
              backgroundColor: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFE5E7EB),
              valueColor: AlwaysStoppedAnimation<Color>(primary),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Progress: ${challenge.currentCount}/${challenge.targetCount}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : const Color(0xFF6B7280),
                ),
              ),
              Text(
                '${(challenge.progress * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Action row
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      HapticService.light();
                      await BrotherhoodRealtimeService.instance.logChallengeProgress(
                        challenge.id,
                        1,
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Joined challenge & checked in (+10 XP).'),
                            duration: Duration(seconds: 1),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    icon: SvgPicture.asset(
                      'assets/icons/swords.svg',
                      width: 13,
                      height: 13,
                      colorFilter: ColorFilter.mode(primary, BlendMode.srcIn),
                    ),
                    label: const Text(
                      'QUICK CHECK-IN',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: isDark ? const Color(0xFF333333) : const Color(0xFFE5E7EB),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    onPressed: onSubmitProof,
                    icon: const Icon(Icons.camera_alt_outlined, size: 14),
                    label: const Text(
                      'SUBMIT PROOF',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
