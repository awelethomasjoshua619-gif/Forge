import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/supabase/supabase_config.dart';
import '../../core/theme/forge_theme.dart';
import '../../models/user_profile.dart';
import '../../models/post.dart';
import '../../models/rank.dart';
import '../../providers/auth_provider.dart';
import '../../services/brotherhood_realtime_service.dart';
import '../../services/storage_service.dart';
import '../../services/haptic_service.dart';
import 'package:image_picker/image_picker.dart';
import '../../widgets/avatar_widget.dart';
import '../../widgets/follow_button.dart';
import '../../widgets/forge_image_editor.dart';
import '../../widgets/forge_state_views.dart';
import '../../widgets/post_card.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  final String? userId;
  final UserProfile? userProfile;

  const ProfileScreen({
    super.key,
    this.userId,
    this.userProfile,
  });

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  UserProfile? _profile;
  bool _isLoading = false;
  String? _error;
  List<Post> _userPosts = [];
  bool _isLoadingPosts = false;
  int _activeTabIndex = 0; // 0: Discussions, 1: Journey & Badges

  // Availability / Booking state (if mentor)
  int _selectedMonthIndex = 2; // June
  int _selectedDay = 12;
  bool _showAvailability = false;

  final List<String> _months = const [
    'April',
    'May',
    'June',
    'July',
    'August',
    'Sept',
  ];

  final List<String> _weekdays = const [
    'Su',
    'Mo',
    'Tu',
    'We',
    'Th',
    'Fr',
    'Sa',
  ];

  @override
  void initState() {
    super.initState();
    _profile = widget.userProfile;
    _loadProfileAndContent();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userId != oldWidget.userId || widget.userProfile != oldWidget.userProfile) {
      _profile = widget.userProfile;
      _loadProfileAndContent();
    }
  }

  String? get _resolvedUserId {
    if (widget.userId != null && widget.userId!.isNotEmpty) {
      return widget.userId;
    }
    if (_profile != null && _profile!.id.isNotEmpty) {
      return _profile!.id;
    }
    final currentAuthUser = SupabaseConfig.isInitialized
        ? SupabaseConfig.client.auth.currentUser
        : null;
    return currentAuthUser?.id;
  }

  bool get _isCurrentUser {
    final currentUid = SupabaseConfig.isInitialized
        ? SupabaseConfig.client.auth.currentUser?.id
        : null;
    if (currentUid == null || _profile == null) return false;
    return currentUid == _profile!.id;
  }

  Future<void> _loadProfileAndContent() async {
    final targetId = _resolvedUserId;
    if (targetId == null) {
      setState(() {
        _profile = BrotherhoodRealtimeService.instance.mentorProfile;
        _isLoading = false;
      });
      return;
    }

    if (_profile == null) {
      setState(() => _isLoading = true);
    }

    try {
      if (SupabaseConfig.isInitialized) {
        final row = await SupabaseConfig.client
            .from('profiles')
            .select()
            .eq('id', targetId)
            .maybeSingle();

        if (row != null && mounted) {
          setState(() {
            _profile = UserProfile.fromMap(row);
            _isLoading = false;
            _error = null;
          });
        }
      }
    } catch (e) {
      if (mounted && _profile == null) {
        setState(() {
          _error = 'Unable to load profile: $e';
          _isLoading = false;
        });
      }
    }

    if (_profile == null && mounted) {
      final loggedInProfile = ref.read(profileProvider);
      if (loggedInProfile != null) {
        setState(() {
          _profile = loggedInProfile;
          _isLoading = false;
        });
      }
    }

    // Fetch user posts
    _fetchUserPosts(targetId);
  }

  Future<void> _fetchUserPosts(String targetId) async {
    if (!SupabaseConfig.isInitialized) return;
    setState(() => _isLoadingPosts = true);

    try {
      final rows = await SupabaseConfig.client
          .from('posts')
          .select('*, author:profiles!author_id(id, display_name, username, avatar_url, is_verified)')
          .eq('author_id', targetId)
          .order('created_at', ascending: false)
          .limit(30);

      if (mounted) {
        setState(() {
          _userPosts = (rows as List)
              .map((r) => Post.fromMap(r as Map<String, dynamic>))
              .toList();
          _isLoadingPosts = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingPosts = false);
      }
    }
  }

  Future<void> _updateAvatar() async {
    if (!_isCurrentUser) return;
    await _showImageOptionsSheet(isAvatar: true);
  }

  Future<void> _updateCover() async {
    if (!_isCurrentUser) return;
    await _showImageOptionsSheet(isAvatar: false);
  }

  Future<void> _showImageOptionsSheet({
    required bool isAvatar,
    String? currentUrlOverride,
    void Function(String? updatedUrl)? onChanged,
  }) async {
    if (!_isCurrentUser || !mounted) return;
    final hasImage = (currentUrlOverride ??
            (isAvatar ? _profile?.avatarUrl : _profile?.coverUrl))
        ?.isNotEmpty ==
        true;

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                isAvatar ? 'Profile Avatar' : 'Profile Banner',
                style: ForgeTheme.brandFont(
                  fontSize: 14,
                  letterSpacing: 1.0,
                  color: ctx.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Icon(Icons.photo_library_outlined, color: ctx.textPrimary),
                title: Text(
                  hasImage ? 'Change from Gallery' : 'Add from Gallery',
                  style: TextStyle(color: ctx.textPrimary, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Crop, adjust proportion & angle',
                  style: TextStyle(color: ctx.textMuted, fontSize: 12),
                ),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: ctx.textPrimary),
                title: Text(
                  'Take Photo',
                  style: TextStyle(color: ctx.textPrimary, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Capture & adjust proportion & angle',
                  style: TextStyle(color: ctx.textMuted, fontSize: 12),
                ),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              if (hasImage)
                ListTile(
                  leading: const Icon(Icons.delete_outline, color: Color(0xFFFF6B6B)),
                  title: Text(
                    isAvatar ? 'Remove Avatar' : 'Remove Banner',
                    style: const TextStyle(
                      color: Color(0xFFFF6B6B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );

    if (action == null || !mounted) return;

    if (action == 'remove') {
      try {
        if (isAvatar) {
          await StorageService.instance.removeAvatar();
          if (!mounted) return;
          setState(() {
            _profile = _profile?.copyWith(avatarUrl: '');
          });
        } else {
          await StorageService.instance.removeCover();
          if (!mounted) return;
          setState(() {
            _profile = _profile?.copyWith(coverUrl: '');
          });
        }
        onChanged?.call('');
        await ref.read(authStateProvider.notifier).reloadProfile();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAvatar ? 'Avatar removed.' : 'Banner removed.'),
            backgroundColor: ForgeTheme.accentGreen,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not remove image: $e'),
            backgroundColor: const Color(0xFFFF6B6B),
          ),
        );
      }
      return;
    }

    final source = action == 'camera' ? ImageSource.camera : ImageSource.gallery;
    final file = await StorageService.instance.pickImage(source: source);
    if (file == null || !mounted) return;

    final editedBytes = await ForgeImageEditor.edit(
      context,
      imageFile: file,
      isAvatar: isAvatar,
    );
    if (editedBytes == null || !mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isAvatar ? 'Uploading avatar…' : 'Uploading banner…'),
        duration: const Duration(seconds: 1),
      ),
    );

    try {
      final url = isAvatar
          ? await StorageService.instance.uploadAvatarBytes(editedBytes)
          : await StorageService.instance.uploadCoverBytes(editedBytes);
      if (url != null && mounted) {
        setState(() {
          _profile = isAvatar
              ? _profile?.copyWith(avatarUrl: url)
              : _profile?.copyWith(coverUrl: url);
        });
        onChanged?.call(url);
        await ref.read(authStateProvider.notifier).reloadProfile();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isAvatar
                ? 'Avatar updated successfully.'
                : 'Banner updated successfully.'),
            backgroundColor: ForgeTheme.accentGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: $e'),
            backgroundColor: const Color(0xFFFF6B6B),
          ),
        );
      }
    }
  }

  void _showEditProfileSheet() {
    if (_profile == null) return;
    final nameCtrl = TextEditingController(text: _profile!.displayName ?? _profile!.name);
    final bioCtrl = TextEditingController(text: _profile!.bio ?? '');
    String? currentAvatar = _profile!.avatarUrl;
    String? currentCover = _profile!.coverUrl;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'EDIT PROFILE',
                style: ForgeTheme.brandFont(
                  fontSize: 16,
                  letterSpacing: 1.1,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              // Interactive Banner Photo Picker
              GestureDetector(
                onTap: () => _showImageOptionsSheet(
                  isAvatar: false,
                  currentUrlOverride: currentCover,
                  onChanged: (url) {
                    setSheetState(() => currentCover = url);
                  },
                ),
                child: Container(
                  height: 76,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: context.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (currentCover != null && currentCover!.isNotEmpty)
                        _buildCoverImage(currentCover!),
                      Container(
                        color: Colors.black.withValues(alpha: 0.35),
                        child: const Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.photo_library_outlined, color: Colors.white, size: 16),
                              SizedBox(width: 6),
                              Text(
                                'Tap to change banner',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // Interactive Avatar Photo Picker
              Center(
                child: GestureDetector(
                  onTap: () => _showImageOptionsSheet(
                    isAvatar: true,
                    currentUrlOverride: currentAvatar,
                    onChanged: (url) {
                      setSheetState(() => currentAvatar = url);
                    },
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      AvatarWidget(
                        name: nameCtrl.text.isNotEmpty ? nameCtrl.text : 'Me',
                        avatarUrl: currentAvatar,
                        size: 76,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: context.isDark ? Colors.white : Colors.black,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.camera_alt,
                            color: context.isDark ? Colors.black : Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Tap avatar to choose or update photo',
                  style: TextStyle(color: context.textMuted, fontSize: 12),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Display Name',
                  labelStyle: TextStyle(color: context.textSecondary, fontSize: 13),
                ),
                style: TextStyle(color: context.textPrimary),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: bioCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Bio',
                  labelStyle: TextStyle(color: context.textSecondary, fontSize: 13),
                  hintText: 'Share your mission with the brotherhood…',
                  hintStyle: TextStyle(color: context.textMuted),
                ),
                style: TextStyle(color: context.textPrimary),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () async {
                  final newName = nameCtrl.text.trim();
                  final newBio = bioCtrl.text.trim();
                  if (SupabaseConfig.isInitialized && _profile != null) {
                    await SupabaseConfig.client.from('profiles').update({
                      'display_name': newName,
                      'bio': newBio,
                      'avatar_url': currentAvatar?.isEmpty == true ? null : currentAvatar,
                      'cover_url': currentCover?.isEmpty == true ? null : currentCover,
                    }).eq('id', _profile!.id);
                  }
                        await ref.read(authStateProvider.notifier).reloadProfile();
                        if (mounted) {
                          setState(() {
                            _profile = _profile?.copyWith(
                              displayName: newName,
                              bio: newBio,
                              avatarUrl: currentAvatar ?? _profile?.avatarUrl,
                              coverUrl: currentCover ?? _profile?.coverUrl,
                            );
                          });
                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                          }
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Profile updated successfully, brother.'),
                              behavior: SnackBarBehavior.floating,
                            ),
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: context.bg,
        appBar: AppBar(
          backgroundColor: context.bg,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new, size: 18, color: context.textPrimary),
            onPressed: () => context.canPop() ? context.pop() : context.go('/feed'),
          ),
        ),
        body: const ForgeLoadingView(message: 'Loading profile…'),
      );
    }

    if (_error != null && _profile == null) {
      return Scaffold(
        backgroundColor: context.bg,
        appBar: AppBar(
          backgroundColor: context.bg,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new, size: 18, color: context.textPrimary),
            onPressed: () => context.canPop() ? context.pop() : context.go('/feed'),
          ),
        ),
        body: ForgeErrorView(
          title: 'Unable to load profile',
          message: _error!,
          onRetry: _loadProfileAndContent,
        ),
      );
    }

    final profile = _profile ?? BrotherhoodRealtimeService.instance.mentorProfile;
    final isOwner = _isCurrentUser;
    final availabilityAsync = ref.watch(brotherhoodAvailabilityProvider);

    return Scaffold(
      backgroundColor: context.bg,
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 110),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Sleek Minimalist Hero Banner with Avatar
            _buildHeroHeader(context, profile, isOwner),

            const SizedBox(height: 20),

            // 2. Identity, Actions & Bio
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name & Tier Badge
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    profile.name,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: ForgeTheme.textPrimary,
                                      letterSpacing: -0.4,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (profile.isVerified) ...[
                                  const SizedBox(width: 4),
                                  const Icon(Icons.verified, color: Colors.white, size: 18),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  '@${profile.username}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: ForgeTheme.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: ForgeTheme.surfaceElevated,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: ForgeTheme.border, width: 0.7),
                                  ),
                                  child: Text(
                                    profile.tier.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Actions
                      if (isOwner)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _showEditProfileSheet,
                              icon: const Icon(Icons.edit_outlined, size: 14),
                              label: const Text('Edit'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: context.textPrimary,
                                side: BorderSide(color: context.border),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                minimumSize: const Size(0, 40),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                              icon: Icon(Icons.settings_outlined, color: context.textPrimary, size: 22),
                              tooltip: 'Settings',
                              onPressed: () => context.push('/settings'),
                            ),
                          ],
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FollowButton(userId: profile.id),
                            const SizedBox(width: 6),
                            IconButton(
                              tooltip: 'Direct Message',
                              icon: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 20),
                              onPressed: () async {
                                HapticService.selection();
                                final convId = await BrotherhoodRealtimeService.instance
                                    .getOrCreateDirectConversation(profile.id);
                                if (convId != null && context.mounted) {
                                  context.push('/chat/$convId');
                                }
                              },
                            ),
                            if (profile.tier == 'mentor' || profile.tier == 'elder') ...[
                              const SizedBox(width: 6),
                              ElevatedButton(
                                onPressed: () {
                                  setState(() => _showAvailability = true);
                                  _showBookingConfirmationSheet(context, profile.name, profile.avatarUrl);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: ForgeTheme.background,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                  minimumSize: const Size(0, 34),
                                ),
                                child: const Text(
                                  'Book Call',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),

                  // Bio
                  if (profile.bio != null && profile.bio!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      profile.bio!,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: ForgeTheme.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],

                  const SizedBox(height: 22),

                  // 3. Segmented Minimalist Stats Card
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                    decoration: BoxDecoration(
                      color: ForgeTheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: ForgeTheme.border, width: 0.8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatCol('STREAK', '${profile.streak}d', Icons.local_fire_department, Colors.white),
                        _buildDivider(),
                        _buildStatCol('XP', '${profile.xp}', Icons.bolt, ForgeTheme.starGold),
                        _buildDivider(),
                        _buildStatCol('FOLLOWERS', '${profile.followerCount}', Icons.people_outline, ForgeTheme.textPrimary),
                        _buildDivider(),
                        _buildStatCol('FOLLOWING', '${profile.followingCount}', Icons.person_add_alt_1_outlined, ForgeTheme.textPrimary),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 3b. Brotherhood Rank Progression & Discipline Badges
                  _buildRankProgressionAndBadges(context, profile),
                ],
              ),
            ),

            const SizedBox(height: 28),

            // 4. Section Tabs: Discussions vs Journey
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: ForgeTheme.border, width: 0.8)),
              ),
              child: Row(
                children: [
                  _buildTabHeader('DISCUSSIONS (${_userPosts.length})', 0),
                  const SizedBox(width: 24),
                  _buildTabHeader('BROTHERHOOD JOURNEY', 1),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Tab Content
            if (_activeTabIndex == 0)
              _buildDiscussionsTab()
            else
              _buildJourneyTab(profile),

            // Optional Mentor Availability
            if (_showAvailability) ...[
              const SizedBox(height: 20),
              availabilityAsync.when(
                loading: () => const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (availMap) => _buildAvailabilitySection(context, availMap),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatCol(String label, String value, IconData icon, Color iconColor) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: iconColor),
            const SizedBox(width: 3),
            Text(
              value,
              style: const TextStyle(
                color: ForgeTheme.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          label,
          style: const TextStyle(
            color: ForgeTheme.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 24,
      color: ForgeTheme.border,
    );
  }

  Widget _buildRankProgressionAndBadges(BuildContext context, UserProfile profile) {
    final rank = BrotherhoodRank.fromTierOrXp(profile.tier, profile.xp);
    final next = rank.nextRank;
    final progress = rank.progressInRank(profile.xp);
    final isDark = context.isDark;

    final badges = [
      {'days': 7, 'title': 'Iron Initiate', 'asset': 'assets/icons/shield.svg', 'desc': '7-Day discipline streak locked in'},
      {'days': 30, 'title': 'Brotherhood Stand', 'asset': 'assets/icons/swords.svg', 'desc': '30-Day streak held with brothers'},
      {'days': 100, 'title': 'Centurion Iron', 'asset': 'assets/icons/fist.svg', 'desc': '100-Day unbreakable standard'},
      {'days': 365, 'title': 'Spartan Elder', 'asset': 'assets/icons/crown.svg', 'desc': '365-Day master of discipline'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── 1. Interactive Rank Progression Card ─────────────────────
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: ForgeTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ForgeTheme.border, width: 0.8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFE5E7EB),
                      shape: BoxShape.circle,
                    ),
                    child: SvgPicture.asset(
                      rank.svgAsset,
                      colorFilter: ColorFilter.mode(
                        isDark ? Colors.white : Colors.black,
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'RANK: ${rank.code}',
                              style: ForgeTheme.brandFont(
                                fontSize: 13,
                                letterSpacing: 1.0,
                                color: context.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${profile.xp} XP',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: context.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          next != null
                              ? '${next.minXp - profile.xp} XP to ${next.code}'
                              : 'Maximum Rank Achieved',
                          style: TextStyle(
                            fontSize: 11,
                            color: context.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFE5E7EB),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    isDark ? Colors.white : Colors.black,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // ── 2. Brotherhood Badges Carousel ───────────────────────────
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'DISCIPLINE BADGES',
              style: ForgeTheme.brandFont(
                fontSize: 11,
                letterSpacing: 1.1,
                color: ForgeTheme.textSecondary,
              ),
            ),
            GestureDetector(
              onTap: () => _showAllBadgesSheet(context, profile, badges),
              child: Text(
                'View All',
                style: TextStyle(
                  color: context.textPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: badges.map((m) {
              final targetDays = m['days'] as int;
              final isUnlocked = profile.streak >= targetDays;
              final title = m['title'] as String;
              final asset = m['asset'] as String;

              return InkWell(
                onTap: () => _showAllBadgesSheet(context, profile, badges),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isUnlocked
                        ? (isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF3F4F6))
                        : (isDark ? const Color(0xFF101010) : const Color(0xFFFAFAFA)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isUnlocked
                          ? (isDark ? Colors.white70 : Colors.black87)
                          : context.border,
                      width: isUnlocked ? 1.0 : 0.6,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? (isDark ? Colors.white12 : Colors.black12)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                        child: SvgPicture.asset(
                          asset,
                          colorFilter: ColorFilter.mode(
                            isUnlocked ? context.textPrimary : context.textMuted,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: isUnlocked ? context.textPrimary : context.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            isUnlocked ? 'UNLOCKED' : '${profile.streak}/${targetDays}d',
                            style: TextStyle(
                              color: isUnlocked ? context.textSecondary : context.textMuted,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  void _showAllBadgesSheet(
    BuildContext context,
    UserProfile profile,
    List<Map<String, dynamic>> badges,
  ) {
    HapticService.selection();
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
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
                'BROTHERHOOD DISCIPLINE BADGES',
                style: ForgeTheme.brandFont(
                  fontSize: 14,
                  letterSpacing: 1.1,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Badges are earned through relentless consistency. They cannot be purchased.',
                style: TextStyle(color: context.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 16),
              ...badges.map((b) {
                final targetDays = b['days'] as int;
                final isUnlocked = profile.streak >= targetDays;
                final title = b['title'] as String;
                final desc = b['desc'] as String;
                final asset = b['asset'] as String;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? (context.isDark ? const Color(0xFF222222) : const Color(0xFFE5E7EB))
                              : (context.isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6)),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isUnlocked ? context.textPrimary : context.border,
                            width: isUnlocked ? 1.0 : 0.6,
                          ),
                        ),
                        child: SvgPicture.asset(
                          asset,
                          colorFilter: ColorFilter.mode(
                            isUnlocked ? context.textPrimary : context.textMuted,
                            BlendMode.srcIn,
                          ),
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
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isUnlocked ? context.textPrimary : context.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              desc,
                              style: TextStyle(
                                fontSize: 11,
                                color: context.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isUnlocked
                              ? (context.isDark ? Colors.white12 : Colors.black12)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isUnlocked ? context.textPrimary : context.border,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          isUnlocked ? 'EARNED' : '${profile.streak}/${targetDays}d',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isUnlocked ? context.textPrimary : context.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabHeader(String title, int index) {
    final isSelected = _activeTabIndex == index;
    return GestureDetector(
      onTap: () {
        HapticService.selection();
        setState(() => _activeTabIndex = index);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected ? Colors.white : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            color: isSelected ? ForgeTheme.textPrimary : ForgeTheme.textMuted,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }

  Widget _buildDiscussionsTab() {
    if (_isLoadingPosts) {
      return const ForgeLoadingView(message: 'Loading discussions…');
    }

    if (_userPosts.isEmpty) {
      return const ForgeEmptyView(
        icon: Icons.forum_outlined,
        title: 'No discussions yet',
        subtitle: 'Posts and thoughts shared by this brother will appear here.',
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _userPosts.length,
      separatorBuilder: (_, _) => const Divider(color: ForgeTheme.borderSubtle, height: 1),
      itemBuilder: (context, index) {
        return PostCard(post: _userPosts[index]);
      },
    );
  }

  Widget _buildJourneyTab(UserProfile profile) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rank Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ForgeTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ForgeTheme.border, width: 0.8),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: ForgeTheme.surfaceElevated,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.2),
                  ),
                  child: const Icon(Icons.shield, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${profile.tier.toUpperCase()} RANK',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Total XP: ${profile.xp}',
                        style: const TextStyle(
                          color: ForgeTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Forged in iron discipline and mutual accountability.',
                        style: TextStyle(color: ForgeTheme.textMuted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          Text(
            'BROTHERHOOD BADGES',
            style: ForgeTheme.brandFont(
              fontSize: 13,
              letterSpacing: 1.0,
              color: ForgeTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 10),

          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.3,
            children: [
              _buildAchievementItem(
                'Iron Will',
                'Committed to Forge',
                Icons.security,
                Colors.white,
              ),
              _buildAchievementItem(
                'Unbroken',
                profile.streak > 0 ? '${profile.streak}-day streak' : 'Ready to Lock-In',
                Icons.local_fire_department,
                Colors.deepOrange,
              ),
              _buildAchievementItem(
                'Pioneer',
                'Brotherhood Member',
                Icons.star,
                ForgeTheme.starGold,
              ),
              _buildAchievementItem(
                'Vocal Brother',
                '${_userPosts.length} discussions',
                Icons.chat_bubble_outline,
                ForgeTheme.textSecondary,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAchievementItem(String title, String desc, IconData icon, Color iconColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: ForgeTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ForgeTheme.border, width: 0.8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: ForgeTheme.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  desc,
                  style: const TextStyle(color: ForgeTheme.textMuted, fontSize: 10),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCoverImage(String url) {
    if (url.startsWith('data:')) {
      final comma = url.indexOf(',');
      final b64 = comma != -1 ? url.substring(comma + 1) : url;
      try {
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      } catch (_) {
        return const SizedBox.shrink();
      }
    }
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      errorWidget: (_, _, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildHeroHeader(
    BuildContext context,
    UserProfile profile,
    bool isOwner,
  ) {
    return SizedBox(
      height: 200,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Banner (tappable for owner to upload/replace)
          GestureDetector(
            onTap: isOwner ? _updateCover : null,
            child: Container(
              height: 155,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: context.isDark
                      ? const [Color(0xFF181A20), Color(0xFF000000)]
                      : const [Color(0xFFE5E7EB), Color(0xFFF3F4F6)],
                ),
                border: Border(
                  bottom: BorderSide(color: context.border, width: 0.8),
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (profile.coverUrl != null && profile.coverUrl!.isNotEmpty)
                    _buildCoverImage(profile.coverUrl!),
                  if (isOwner)
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 8,
                      right: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24, width: 0.8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.camera_alt_outlined, color: Colors.white, size: 14),
                            SizedBox(width: 5),
                            Text(
                              'Banner',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Glassmorphic Back button
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 12,
            child: Container(
              decoration: BoxDecoration(
                color: context.surface.withValues(alpha: 0.85),
                shape: BoxShape.circle,
                border: Border.all(color: context.border, width: 0.8),
              ),
              child: IconButton(
                icon: Icon(Icons.arrow_back_ios_new, color: context.textPrimary, size: 16),
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/feed');
                  }
                },
              ),
            ),
          ),

          // Profile Avatar with Double-Rim
          Positioned(
            left: 20,
            bottom: 0,
            child: GestureDetector(
              onTap: isOwner ? _updateAvatar : null,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: context.bg, width: 4),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: context.isDark ? 0.5 : 0.12),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white12, width: 1.5),
                      ),
                      child: AvatarWidget(
                        name: profile.name,
                        avatarUrl: profile.avatarUrl,
                        size: 76,
                      ),
                    ),
                  ),
                  if (isOwner)
                    Positioned(
                      bottom: 2,
                      right: 2,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          color: ForgeTheme.background,
                          size: 13,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailabilitySection(
    BuildContext context,
    Map<int, bool> availMap,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ForgeTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ForgeTheme.border, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Mentorship Availability',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: ForgeTheme.textPrimary,
                ),
              ),
              InkWell(
                onTap: () => setState(() => _showAvailability = false),
                borderRadius: BorderRadius.circular(16),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 18, color: ForgeTheme.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _months.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, index) {
                final isSelected = _selectedMonthIndex == index;
                return GestureDetector(
                  onTap: () => setState(() => _selectedMonthIndex = index),
                  child: Center(
                    child: Text(
                      _months[index],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                        color: isSelected ? Colors.white : ForgeTheme.textMuted,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _weekdays
                .map(
                  (day) => Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: ForgeTheme.surfaceElevated,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      day,
                      style: const TextStyle(
                        color: ForgeTheme.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: 35,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.0,
            ),
            itemBuilder: (context, index) {
              final dayNum = index + 1;
              final isCurrentMonth = dayNum <= 30;
              final displayDay = isCurrentMonth ? dayNum : (dayNum - 30);
              final isSelected = dayNum == _selectedDay && isCurrentMonth;
              final isAvailable = isCurrentMonth ? availMap[dayNum] : null;

              return InkWell(
                onTap: !isCurrentMonth
                    ? null
                    : () => setState(() => _selectedDay = dayNum),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: isSelected
                        ? Border.all(color: Colors.white, width: 1.2)
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$displayDay',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isCurrentMonth
                              ? ForgeTheme.textPrimary
                              : ForgeTheme.textMuted.withValues(alpha: 0.4),
                        ),
                      ),
                      const SizedBox(height: 2),
                      if (isAvailable != null)
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isAvailable
                                ? ForgeTheme.accentGreen
                                : Colors.red.shade400,
                          ),
                        )
                      else
                        const SizedBox(height: 4),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showBookingConfirmationSheet(
    BuildContext context,
    String mentorName,
    String? mentorAvatar,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: ForgeTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 30),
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
            const SizedBox(height: 20),
            Text(
              'CONFIRM 1-ON-1 CALL',
              style: ForgeTheme.brandFont(
                fontSize: 16,
                letterSpacing: 1.0,
                color: ForgeTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Session with $mentorName on June $_selectedDay at 09:00 AM.',
              style: const TextStyle(
                fontSize: 14,
                color: ForgeTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                BrotherhoodRealtimeService.instance.bookCall(
                  date: DateTime(2026, 6, _selectedDay),
                  timeRange: '09:00 - 11:30 AM',
                  mentorName: mentorName,
                  mentorAvatar: mentorAvatar,
                );
                BrotherhoodRealtimeService.instance.markDayBooked(_selectedDay);

                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Call booked with $mentorName for June $_selectedDay.'),
                    backgroundColor: ForgeTheme.surfaceElevated,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: const Text('Confirm Booking'),
            ),
          ],
        ),
      ),
    );
  }
}

