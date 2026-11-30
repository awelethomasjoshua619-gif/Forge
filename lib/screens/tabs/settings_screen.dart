import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/supabase/supabase_config.dart';
import '../../core/theme/forge_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/subscription_provider.dart';
import '../../providers/language_provider.dart';
import '../../models/subscription.dart';
import '../../widgets/forge_app_bar.dart';
import '../../widgets/avatar_widget.dart';
import '../analytics_screen.dart';
import '../paywall_screen.dart';
import '../../providers/accountability_settings_provider.dart';
import '../../providers/app_preferences_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/biometric_service.dart';
import '../../services/storage_service.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sub = ref.watch(subscriptionProvider).valueOrNull ?? ForgeSubscription.free;
    final user = ref.watch(currentUserProvider);
    final accSettings = ref.watch(accountabilitySettingsProvider);
    final accNotifier = ref.read(accountabilitySettingsProvider.notifier);

    return Scaffold(
      backgroundColor: context.bg,
      appBar: const ForgeAppBar(title: 'Settings'),
      body: ListView(
        children: [
          // ── User Identity Card ─────────────────────────────────────
          if (user != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 20, 16, 12),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: context.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: context.border),
              ),
              child: Row(
                children: [
                  AvatarWidget(
                    name: user.displayName.isNotEmpty ? user.displayName : user.username,
                    avatarUrl: user.avatarUrl,
                    size: 52,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              user.displayName.isNotEmpty ? user.displayName : user.username,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                              ),
                            ),
                            if (sub.isPro) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: context.isDark ? Colors.white.withAlpha(20) : Colors.black.withAlpha(15),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: context.textPrimary, width: 0.8),
                                ),
                                child: Text(
                                  sub.isLeader ? 'LEADER' : 'PRO',
                                  style: TextStyle(
                                    color: context.textPrimary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '@${user.username}',
                          style: TextStyle(color: context.textSecondary, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.email,
                          style: TextStyle(color: context.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // ── Membership Section ─────────────────────────────────────
          const _SectionHeader(title: 'Membership & Pro'),
          ListTile(
            leading: Icon(Icons.workspace_premium, color: context.textPrimary),
            title: Text(
              sub.isPro ? 'FORGE Pro Active' : 'Upgrade to FORGE Pro',
              style: TextStyle(
                color: context.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            subtitle: Text(
              sub.isPro
                  ? (sub.isLeader ? 'Leader Tier' : 'Pro Tier · Unlimited Vault')
                  : 'Unlimited Vault, mentors & streak shield',
              style: const TextStyle(color: ForgeTheme.textSecondary, fontSize: 13),
            ),
            trailing: const Icon(Icons.chevron_right, color: ForgeTheme.textMuted),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PaywallScreen()),
              );
            },
          ),
          ListTile(
            leading: const Icon(Icons.analytics_outlined, color: Colors.white),
            title: const Text(
              'Brotherhood Analytics',
              style: TextStyle(
                color: ForgeTheme.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
            subtitle: const Text(
              'Leader insights, post reach & brotherhood impact',
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13),
            ),
            trailing: const Icon(Icons.chevron_right, color: ForgeTheme.textMuted),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AnalyticsScreen()),
              );
            },
          ),

          // ── Brotherhood Protocols & Stakes ─────────────────────────
          const _SectionHeader(title: 'Brotherhood Protocols & Stakes'),
          _SettingsTile(
            icon: Icons.people_outline,
            title: 'Wingman Protocol',
            subtitle: accSettings.wingmanRequired
                ? 'Active · Linked with ${accSettings.wingmanName}'
                : 'Disabled · Standups are solo',
            onTap: () => _showWingmanDialog(context, ref),
          ),
          _SettingsTile(
            icon: Icons.monetization_on_outlined,
            title: 'Accountability Stake',
            subtitle: accSettings.stakeAmount > 0
                ? '\$${accSettings.stakeAmount} staked per missed standup'
                : 'Zero financial stake (Free)',
            onTap: () => _showStakeDialog(context, ref),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            secondary: const Icon(Icons.shield_outlined, color: Colors.white),
            title: const Text(
              'Field / Off-Grid Mode',
              style: TextStyle(
                color: ForgeTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: const Text(
              'Pauses daily standup penalties during active travel or field duty',
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 12),
            ),
            value: accSettings.offGridMode,
            activeThumbColor: Colors.white,
            onChanged: (val) => accNotifier.setOffGridMode(val),
          ),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            secondary: const Icon(Icons.radar_outlined, color: Colors.white),
            title: const Text(
              '48h Inactivity Distress Ping',
              style: TextStyle(
                color: ForgeTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: const Text(
              'Alerts your inner circle if no check-in is logged for 48 hours',
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 12),
            ),
            value: accSettings.inactivityPing,
            activeThumbColor: Colors.white,
            onChanged: (val) => accNotifier.setInactivityPing(val),
          ),

          // ── Account Section ────────────────────────────────────────
          const _SectionHeader(title: 'Account'),
          _SettingsTile(
            icon: Icons.person_outline,
            title: 'Edit profile',
            onTap: () => _showEditProfileDialog(context, ref, user),
          ),
          _SettingsTile(
            icon: Icons.notifications_outlined,
            title: 'Notifications & Alerts',
            onTap: () => _showNotificationsDialog(context, ref),
          ),
          _SettingsTile(
            icon: Icons.privacy_tip_outlined,
            title: 'Privacy & Security',
            subtitle: 'Hardware shield, biometric lock & auto-destruct',
            onTap: () => _showPrivacySecuritySheet(context, ref),
          ),

          // ── Preferences Section ────────────────────────────────────
          const _SectionHeader(title: 'Preferences'),
          _SettingsTile(
            icon: Icons.palette_outlined,
            title: 'Appearance',
            subtitle: switch (ref.watch(themeModeProvider)) {
              ThemeMode.system => 'System Default',
              ThemeMode.light => 'Light Mode',
              ThemeMode.dark => 'Dark Mode (AMOLED)',
            },
            onTap: () => _showAppearanceDialog(context, ref),
          ),
          _SettingsTile(
            icon: Icons.language_outlined,
            title: 'Language & Translation',
            subtitle: '${ref.watch(languageProvider).flag} ${ref.watch(languageProvider).name}',
            onTap: () => _showLanguageDialog(context, ref),
          ),
          Consumer(
            builder: (ctx, r, _) {
              final autoTranslate = r.watch(autoTranslateProvider);
              return SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                secondary: Icon(Icons.translate_outlined, color: ctx.textPrimary),
                title: Text(
                  'Auto-Translate Messages',
                  style: TextStyle(
                    color: ctx.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  'Automatically translate incoming chat messages to your language',
                  style: TextStyle(color: ctx.textSecondary, fontSize: 12),
                ),
                value: autoTranslate,
                activeThumbColor: ctx.textPrimary,
                onChanged: (_) => r.read(autoTranslateProvider.notifier).toggle(),
              );
            },
          ),
          _SettingsTile(
            icon: Icons.text_fields_outlined,
            title: 'Text Size',
            subtitle: ref.watch(appPreferencesProvider).textScaleLabel,
            onTap: () => _showTextSizeDialog(context, ref),
          ),
          _SettingsTile(
            icon: Icons.notifications_active_outlined,
            title: 'Sound & Vibration',
            subtitle: 'Control notification sounds and haptics',
            onTap: () => _showSoundVibrationDialog(context, ref),
          ),
          _SettingsTile(
            icon: Icons.access_time_outlined,
            title: 'Daily Check-in Time',
            subtitle: ref.watch(appPreferencesProvider).checkInTime.format(context),
            onTap: () => _showCheckInTimeDialog(context, ref),
          ),
          _SettingsTile(
            icon: Icons.image_outlined,
            title: 'Media Auto-Download',
            subtitle: ref.watch(appPreferencesProvider).mediaAutoDownload,
            onTap: () => _showMediaDownloadDialog(context, ref),
          ),

          // ── Support Section ────────────────────────────────────────
          const _SectionHeader(title: 'Support'),
          _SettingsTile(
            icon: Icons.gavel_outlined,
            title: 'Community Guidelines & EULA',
            onTap: () => _showCommunityGuidelines(context),
          ),
          _SettingsTile(
            icon: Icons.help_outline,
            title: 'Help & FAQ',
            onTap: () => _showHelpFaq(context),
          ),
          _SettingsTile(
            icon: Icons.info_outline,
            title: 'About Brotherhood',
            onTap: () => _showAbout(context),
          ),

          const SizedBox(height: 24),

          // ── Sign out Button ────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: ForgeTheme.textPrimary,
                side: const BorderSide(color: ForgeTheme.border),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              onPressed: () => _confirmSignOut(context, ref),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign out'),
            ),
          ),

          const SizedBox(height: 12),

          // ── Delete Account Button (Apple App Store Guideline 5.1.1(v)) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onPressed: () => _confirmDeleteAccount(context, ref),
              icon: const Icon(Icons.delete_forever_outlined, size: 18),
              label: const Text(
                'Delete Account',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _showEditProfileDialog(BuildContext context, WidgetRef ref, BrotherUser? user) {
    if (user == null) return;
    final nameCtrl = TextEditingController(text: user.displayName);
    final bioCtrl = TextEditingController();
    String? currentAvatar = user.avatarUrl;
    bool isUploading = false;

    // Fetch existing bio from Supabase
    if (SupabaseConfig.isInitialized) {
      SupabaseConfig.client
          .from('profiles')
          .select('bio, avatar_url')
          .eq('id', user.id)
          .maybeSingle()
          .then((row) {
        if (row != null) {
          if (row['bio'] != null) bioCtrl.text = row['bio'] as String;
          if (row['avatar_url'] != null) currentAvatar = row['avatar_url'] as String;
        }
      });
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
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
                'Edit Profile',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ForgeTheme.textPrimary),
              ),
              const SizedBox(height: 16),

              // Interactive Avatar Photo Picker
              Center(
                child: GestureDetector(
                  onTap: isUploading
                      ? null
                      : () async {
                          final file = await StorageService.instance.pickImage();
                          if (file == null) return;
                          setModalState(() => isUploading = true);
                          try {
                            final uploadedUrl = await StorageService.instance.uploadAvatar(file);
                            if (uploadedUrl != null) {
                              setModalState(() {
                                currentAvatar = uploadedUrl;
                                isUploading = false;
                              });
                            } else {
                              setModalState(() => isUploading = false);
                            }
                          } catch (e) {
                            setModalState(() => isUploading = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(content: Text('Avatar upload notice: $e')),
                              );
                            }
                          }
                        },
                  child: Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white70, width: 2),
                        ),
                        child: isUploading
                            ? const SizedBox(
                                width: 72,
                                height: 72,
                                child: Center(
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                ),
                              )
                            : AvatarWidget(
                                name: nameCtrl.text.isNotEmpty ? nameCtrl.text : user.username,
                                avatarUrl: currentAvatar,
                                size: 72,
                              ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.camera_alt, color: Colors.black, size: 16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              const Center(
                child: Text(
                  'Tap avatar to choose profile photo',
                  style: TextStyle(fontSize: 11, color: ForgeTheme.textSecondary),
                ),
              ),

              const SizedBox(height: 18),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Display Name',
                  hintText: 'Enter your name',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                maxLength: 160,
                decoration: const InputDecoration(
                  labelText: 'Bio / Focus',
                  hintText: 'What is your current mission or focus?',
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: isUploading
                    ? null
                    : () async {
                        final navigator = Navigator.of(ctx);
                        final messenger = ScaffoldMessenger.of(context);
                        try {
                          if (SupabaseConfig.isInitialized) {
                            await SupabaseConfig.client.from('profiles').update({
                              'display_name': nameCtrl.text.trim(),
                              'bio': bioCtrl.text.trim(),
                              ...?currentAvatar != null ? {'avatar_url': currentAvatar} : null,
                              'updated_at': DateTime.now().toIso8601String(),
                            }).eq('id', user.id);
                          }
                          // Refresh auth state so the whole app displays the new profile instantly
                          await ref.read(authStateProvider.notifier).reloadProfile();

                          navigator.pop();
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Profile updated successfully, brother.'),
                              backgroundColor: ForgeTheme.slateDark,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        } catch (e) {
                          messenger.showSnackBar(
                            SnackBar(content: Text('Could not update profile: $e')),
                          );
                        }
                      },
                child: const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showNotificationsDialog(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: ForgeTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          bool pushEnabled = true;
          bool chatAlerts = true;
          bool challengeReminders = true;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
                  'Notification Preferences',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ForgeTheme.textPrimary),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: Colors.white,
                  title: const Text('Push Notifications', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Receive alerts on your device for responses & DMs'),
                  value: pushEnabled,
                  onChanged: (val) {
                    setState(() => pushEnabled = val);
                    final uid = ref.read(currentUserProvider)?.id;
                    if (uid != null && SupabaseConfig.isInitialized) {
                      SupabaseConfig.client
                          .from('profiles')
                          .update({'push_enabled': val})
                          .eq('id', uid);
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: Colors.white,
                  title: const Text('Chat Direct Messages', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Alerts when a brother sends you a DM'),
                  value: chatAlerts,
                  onChanged: (val) => setState(() => chatAlerts = val),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: Colors.white,
                  title: const Text('Daily Challenge Reminders', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Morning reminder to log brotherhood progress'),
                  value: challengeReminders,
                  onChanged: (val) => setState(() => challengeReminders = val),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAppearanceDialog(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, refWatch, _) {
          final currentMode = refWatch.watch(themeModeProvider);
          final notifier = refWatch.read(themeModeProvider.notifier);
          final primary = ctx.textPrimary;
          final secondary = ctx.textSecondary;

          return SimpleDialog(
            backgroundColor: ctx.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: ctx.border, width: 0.8),
            ),
            title: Text(
              'Appearance',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: primary,
              ),
            ),
            children: [
              ListTile(
                leading: Icon(Icons.brightness_auto, color: primary),
                title: Text('System Default', style: TextStyle(color: primary)),
                subtitle: Text('Follows your device system theme', style: TextStyle(fontSize: 12, color: secondary)),
                trailing: currentMode == ThemeMode.system ? Icon(Icons.check, color: primary, size: 20) : null,
                onTap: () {
                  notifier.setThemeMode(ThemeMode.system);
                  Navigator.pop(ctx);
                },
              ),
              ListTile(
                leading: Icon(Icons.light_mode_outlined, color: primary),
                title: Text('Light Mode (White Canvas)', style: TextStyle(color: primary)),
                subtitle: Text('Pure crisp white background with black text', style: TextStyle(fontSize: 12, color: secondary)),
                trailing: currentMode == ThemeMode.light ? Icon(Icons.check, color: primary, size: 20) : null,
                onTap: () {
                  notifier.setThemeMode(ThemeMode.light);
                  Navigator.pop(ctx);
                },
              ),
              ListTile(
                leading: Icon(Icons.dark_mode_outlined, color: primary),
                title: Text('Dark Mode (AMOLED Black)', style: TextStyle(color: primary)),
                subtitle: Text('Pure AMOLED stealth black with white text', style: TextStyle(fontSize: 12, color: secondary)),
                trailing: currentMode == ThemeMode.dark ? Icon(Icons.check, color: primary, size: 20) : null,
                onTap: () {
                  notifier.setThemeMode(ThemeMode.dark);
                  Navigator.pop(ctx);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _showLanguageDialog(BuildContext context, WidgetRef ref) {
    final searchCtrl = TextEditingController();
    String query = '';
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final current = ref.read(languageProvider);
          final shown = kAllLanguages
              .where((l) =>
                  query.isEmpty ||
                  l.name.toLowerCase().contains(query) ||
                  l.native.toLowerCase().contains(query) ||
                  l.code.toLowerCase().contains(query))
              .toList();

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.85,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            builder: (_, scrollController) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                children: [
                  Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: ctx.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Text(
                    'LANGUAGE',
                    style: ForgeTheme.brandFont(
                      fontSize: 14,
                      letterSpacing: 1.2,
                      color: ctx.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${kAllLanguages.length} languages available',
                    style: TextStyle(color: ctx.textMuted, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search languages…',
                      prefixIcon: Icon(Icons.search, size: 20, color: ctx.textMuted),
                      filled: true,
                      fillColor: ctx.surfaceElevated,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    style: TextStyle(color: ctx.textPrimary, fontSize: 14),
                    onChanged: (val) => setSheet(() => query = val.trim().toLowerCase()),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final lang = shown[i];
                        final isSelected = lang.code == current.code;
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(vertical: 2),
                          leading: Text(
                            lang.flag,
                            style: const TextStyle(fontSize: 24),
                          ),
                          title: Text(
                            lang.native,
                            style: TextStyle(
                              color: ctx.textPrimary,
                              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            lang.name,
                            style: TextStyle(color: ctx.textMuted, fontSize: 12),
                          ),
                          trailing: isSelected
                              ? Icon(Icons.check_circle_rounded, color: ctx.textPrimary, size: 20)
                              : null,
                          onTap: () {
                            ref.read(languageProvider.notifier).setLanguage(lang);
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '${lang.flag} Language set to ${lang.name}',
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
                  SizedBox(height: MediaQuery.of(ctx).padding.bottom + 8),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showTextSizeDialog(BuildContext context, WidgetRef ref) {
    final sizes = [
      ('Small', 0.85, 12.0),
      ('Default', 1.0, 14.0),
      ('Large', 1.15, 16.0),
      ('Extra Large', 1.30, 18.0),
    ];
    final currentScale = ref.read(appPreferencesProvider).textScale;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: ctx.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(
                'TEXT SIZE',
                style: ForgeTheme.brandFont(fontSize: 14, letterSpacing: 1.2, color: ctx.textPrimary),
              ),
              const SizedBox(height: 8),
              ...sizes.map((s) {
                final isSelected = (currentScale - s.$2).abs() < 0.05;
                return ListTile(
                  leading: Icon(Icons.text_fields_outlined, color: ctx.textPrimary, size: s.$3 + 4),
                  title: Text(
                    s.$1,
                    style: TextStyle(
                      color: ctx.textPrimary,
                      fontSize: s.$3,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Sample: Brotherhood builds strength.',
                    style: TextStyle(color: ctx.textMuted, fontSize: s.$3 - 2),
                  ),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded, color: ctx.textPrimary, size: 20)
                      : null,
                  onTap: () {
                    ref.read(appPreferencesProvider.notifier).setTextScale(s.$2);
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Text size set to ${s.$1}')),
                    );
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _showSoundVibrationDialog(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, refWatch, _) {
          final prefs = refWatch.watch(appPreferencesProvider);
          final notifier = refWatch.read(appPreferencesProvider.notifier);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(color: ctx.border, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  Center(
                    child: Text(
                      'SOUND & VIBRATION',
                      style: ForgeTheme.brandFont(fontSize: 14, letterSpacing: 1.2, color: ctx.textPrimary),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Message Sounds', style: TextStyle(color: ctx.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                    value: prefs.messageSounds,
                    activeThumbColor: ctx.textPrimary,
                    onChanged: (v) => notifier.setMessageSounds(v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Notification Vibration', style: TextStyle(color: ctx.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                    value: prefs.notificationVibration,
                    activeThumbColor: ctx.textPrimary,
                    onChanged: (v) => notifier.setNotificationVibration(v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Achievement Haptics', style: TextStyle(color: ctx.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                    value: prefs.achievementHaptics,
                    activeThumbColor: ctx.textPrimary,
                    onChanged: (v) => notifier.setAchievementHaptics(v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Streak Reminder Sound', style: TextStyle(color: ctx.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
                    value: prefs.streakReminderSound,
                    activeThumbColor: ctx.textPrimary,
                    onChanged: (v) => notifier.setStreakReminderSound(v),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showCheckInTimeDialog(BuildContext context, WidgetRef ref) async {
    final current = ref.read(appPreferencesProvider).checkInTime;
    final picked = await showTimePicker(
      context: context,
      initialTime: current,
      helpText: 'SET DAILY CHECK-IN REMINDER',
    );
    if (picked != null && context.mounted) {
      await ref.read(appPreferencesProvider.notifier).setCheckInTime(picked);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Daily reminder set for ${picked.format(context)}'),
            backgroundColor: ForgeTheme.accentGreen,
          ),
        );
      }
    }
  }

  void _showMediaDownloadDialog(BuildContext context, WidgetRef ref) {
    final current = ref.read(appPreferencesProvider).mediaAutoDownload;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Media Auto-Download', style: TextStyle(color: ctx.textPrimary, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ['Wi-Fi only', 'Wi-Fi + Mobile Data', 'Never']
              .map((opt) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      opt == 'Wi-Fi only' ? Icons.wifi : opt == 'Never' ? Icons.block_outlined : Icons.signal_cellular_alt,
                      color: ctx.textPrimary,
                      size: 20,
                    ),
                    title: Text(opt, style: TextStyle(color: ctx.textPrimary, fontSize: 14)),
                    trailing: opt == current
                        ? Icon(Icons.check_circle_rounded, color: ctx.textPrimary, size: 20)
                        : null,
                    onTap: () {
                      ref.read(appPreferencesProvider.notifier).setMediaAutoDownload(opt);
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Media auto-download: $opt')),
                      );
                    },
                  ))
              .toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close', style: TextStyle(color: ctx.textPrimary)),
          ),
        ],
      ),
    );
  }

  void _showWingmanDialog(BuildContext context, WidgetRef ref) {
    final accSettings = ref.read(accountabilitySettingsProvider);
    final accNotifier = ref.read(accountabilitySettingsProvider.notifier);
    final controller = TextEditingController(
        text: accSettings.wingmanName == 'Not assigned' ? '' : accSettings.wingmanName);
    bool required = accSettings.wingmanRequired;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: ForgeTheme.surfaceWhite,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Wingman Protocol', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Link with an accountability brother. When enabled, your daily standup requires mutual confirmation from your Wingman.',
                  style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  style: const TextStyle(color: ForgeTheme.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    labelText: 'Brother Username or Name',
                    hintText: 'e.g. Jackson S. or @brother_ray',
                    prefixIcon: const Icon(Icons.person_outline, size: 20),
                    filled: true,
                    fillColor: ForgeTheme.background,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Require Mutual Confirmation', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  subtitle: const Text('You cannot lock in until your wingman validates your check-in', style: TextStyle(fontSize: 11, color: ForgeTheme.textSecondary)),
                  value: required,
                  activeThumbColor: Colors.white,
                  onChanged: (val) => setDialogState(() => required = val),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = controller.text.trim().isEmpty ? 'Not assigned' : controller.text.trim();
                accNotifier.setWingman(name);
                accNotifier.setWingmanRequired(required);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Wingman Protocol settings updated.'),
                    backgroundColor: ForgeTheme.slateDark,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
              ),
              child: const Text('Save Protocol'),
            ),
          ],
        ),
      ),
    );
  }

  void _showStakeDialog(BuildContext context, WidgetRef ref) {
    final accSettings = ref.read(accountabilitySettingsProvider);
    final accNotifier = ref.read(accountabilitySettingsProvider.notifier);
    int selected = accSettings.stakeAmount;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: ForgeTheme.surfaceWhite,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Accountability Stake', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Put skin in the game. If you miss 3 consecutive daily standups, your staked amount is deducted from your FORGE Wallet and deposited to the Brotherhood Treasury.',
                style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 16),
              ...[0, 5, 10, 25].map((amt) {
                final isSel = selected == amt;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isSel ? const Color(0xFF1E1E1E) : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isSel ? Colors.white : const Color(0xFF282828)),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    title: Text(amt == 0 ? 'Zero Stake (Free)' : '\$$amt per missed cycle',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: isSel ? Colors.white : ForgeTheme.textSecondary)),
                    trailing: isSel ? const Icon(Icons.check_circle, color: Colors.white, size: 20) : null,
                    onTap: () => setDialogState(() => selected = amt),
                  ),
                );
              }),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                accNotifier.setStakeAmount(selected);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(selected > 0
                        ? '\$$selected stake active on your daily standups.'
                        : 'Accountability stake removed.'),
                    backgroundColor: ForgeTheme.slateDark,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
              ),
              child: const Text('Confirm Stake'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPrivacySecuritySheet(BuildContext context, WidgetRef ref) {
    final accNotifier = ref.read(accountabilitySettingsProvider.notifier);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: ForgeTheme.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, refWatch, _) {
          final current = refWatch.watch(accountabilitySettingsProvider);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            child: SingleChildScrollView(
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
                  const Text('Privacy & Stealth Security',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ForgeTheme.textPrimary)),
                  const SizedBox(height: 4),
                  const Text('Hardware-enforced encryption & stealth protection for the Brotherhood.',
                      style: TextStyle(fontSize: 12, color: ForgeTheme.textSecondary)),
                  const SizedBox(height: 16),

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: Icon(Icons.fingerprint, color: ctx.textPrimary),
                    title: Text('Biometric App Lock',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ctx.textPrimary)),
                    subtitle: Text('Require fingerprint or face unlock each time FORGE opens',
                        style: TextStyle(fontSize: 11, color: ctx.textSecondary)),
                    value: current.biometricLock,
                    activeThumbColor: ctx.textPrimary,
                    onChanged: (val) async {
                      final result = await BiometricService.instance.authenticate(
                        reason: val
                            ? 'Verify your identity to enable Biometric App Lock'
                            : 'Verify your identity to disable Biometric App Lock',
                      );
                      if (!ctx.mounted) return;
                      if (result == BiometricResult.success) {
                        await accNotifier.setBiometricLock(val);
                        if (!ctx.mounted) return;
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                            content: Text(val
                                ? 'Biometric App Lock enabled'
                                : 'Biometric App Lock disabled'),
                          ),
                        );
                      } else if (result == BiometricResult.notAvailable) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text('No biometrics or device PIN enrolled on this device.'),
                          ),
                        );
                      } else if (result == BiometricResult.lockedOut) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(
                            content: Text('Biometrics locked out. Try again later.'),
                          ),
                        );
                      }
                    },
                  ),

                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.visibility_off_outlined, color: Colors.white),
                    title: const Text('Stealth Decoy Mode', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    subtitle: const Text('Camouflage app appearance as Notes on your home screen',
                        style: TextStyle(fontSize: 11, color: ForgeTheme.textSecondary)),
                    value: current.decoyMode,
                    activeThumbColor: Colors.white,
                    onChanged: (val) => accNotifier.setDecoyMode(val),
                  ),

                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.timer_outlined, color: Colors.white),
                    title: const Text('Vault Auto-Destruct Timer', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                    subtitle: Text(
                      current.vaultAutoDestructHours == 0
                          ? 'Disabled · Threads persist permanently'
                          : 'Auto-purge questions after ${current.vaultAutoDestructHours} hours',
                      style: const TextStyle(fontSize: 11, color: ForgeTheme.textSecondary),
                    ),
                    trailing: DropdownButton<int>(
                      value: current.vaultAutoDestructHours,
                      dropdownColor: ForgeTheme.surface,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('Never', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 24, child: Text('24 Hours', style: TextStyle(fontSize: 12))),
                        DropdownMenuItem(value: 72, child: Text('72 Hours', style: TextStyle(fontSize: 12))),
                      ],
                      onChanged: (val) {
                        if (val != null) accNotifier.setVaultAutoDestruct(val);
                      },
                    ),
                  ),

                  const SizedBox(height: 16),

                  Center(
                    child: TextButton.icon(
                      icon: const Icon(Icons.open_in_new, size: 14),
                      label: const Text('Read Brotherhood Data Policy', style: TextStyle(fontSize: 12)),
                      onPressed: () async {
                        final uri = Uri.parse('https://forgebrotherhood.app/privacy');
                        if (await canLaunchUrl(uri)) launchUrl(uri, mode: LaunchMode.externalApplication);
                      },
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

  void _showCommunityGuidelines(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: ForgeTheme.surfaceWhite,
        title: const Text('Community Guidelines & Terms (EULA)'),
        content: const SingleChildScrollView(
          child: Text(
            'Welcome to FORGE. By using this app, you agree to our standard terms and community safety standards.\n\n'
            'Zero Tolerance for Objectionable Content:\n'
            '• Harassment, bullying, or hate speech is strictly prohibited.\n'
            '• Sexually explicit content, pornography, and violence are prohibited.\n'
            '• Scams, spam, and predatory behavior will result in an immediate permanent ban.\n\n'
            'Enforcement & Moderation:\n'
            'Any user can flag inappropriate content or block abusive users using the 3-dot (⋯) menu on any post or comment.\n\n'
            'Reported content is reviewed by moderators, and objectionable content or offending accounts will be removed within 24 hours.',
            style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13, height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('I Understand'),
          ),
        ],
      ),
    );
  }

  void _showHelpFaq(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: ForgeTheme.surfaceWhite,
        title: const Text('Help & FAQ'),
        content: const SingleChildScrollView(
          child: Text(
            'Q: How does the Brotherhood Leaderboard work?\n'
            'A: You earn XP and build streaks by completing daily challenges, sharing updates, and supporting fellow brothers.\n\n'
            'Q: What is The Vault?\n'
            'A: The Vault is a safe, pseudonymous space to ask hard questions and share real struggles without judgment.\n\n'
            'Q: How do I become a Brotherhood Leader?\n'
            'A: Consistent veterans and mentors can upgrade to Leader status to unlock analytics and mentor bookings.',
            style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13, height: 1.5),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: ForgeTheme.surfaceWhite,
        title: const Text('About FORGE'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('FORGE — Stronger Together.', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            SizedBox(height: 8),
            Text('Version 1.0.0 (Production Build)', style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13)),
            SizedBox(height: 8),
            Text(
              'A private brotherhood network centered on personal growth, accountability, mentorship, and high-trust peer support.',
              style: TextStyle(color: ForgeTheme.textSecondary, fontSize: 13, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: ForgeTheme.surfaceWhite,
        title: const Text('Sign out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Sign out',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      await ref.read(authServiceProvider).signOut();
      if (context.mounted) context.go('/sign-in');
    }
  }

  Future<void> _confirmDeleteAccount(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: ForgeTheme.surfaceWhite,
        title: const Text(
          'Delete Account?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'This action is irreversible. All your posts, progress, streaks, and brotherhood connections will be permanently deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Permanently Delete',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      try {
        final userId = ref.read(currentUserProvider)?.id;
        if (userId != null && SupabaseConfig.isInitialized) {
          await SupabaseConfig.client.from('profiles').delete().eq('id', userId);
        }
        await ref.read(authServiceProvider).signOut();
        if (context.mounted) {
          context.go('/sign-in');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Your account has been deleted.')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not delete account: $e')),
          );
        }
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: context.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: context.textPrimary),
      title: Text(
        title,
        style: TextStyle(
          color: context.textPrimary,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: TextStyle(color: context.textSecondary, fontSize: 12),
            )
          : null,
      trailing: Icon(Icons.chevron_right, color: context.textMuted),
      onTap: onTap,
    );
  }
}


