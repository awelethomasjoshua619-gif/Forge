import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../core/theme/forge_theme.dart';
import '../providers/feed_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/subscription_provider.dart';
import '../providers/vault_provider.dart';
import '../core/supabase/supabase_config.dart';
import '../screens/paywall_screen.dart';
import '../services/storage_service.dart';
import 'avatar_widget.dart';

class ComposeSheet extends ConsumerStatefulWidget {
  const ComposeSheet({super.key});

  @override
  ConsumerState<ComposeSheet> createState() => _ComposeSheetState();
}

class _ComposeSheetState extends ConsumerState<ComposeSheet> {
  final _controller = TextEditingController();
  String _category = 'general';
  bool _anon = false;
  bool _loading = false;
  XFile? _selectedMedia;
  Uint8List? _mediaBytes;
  bool _isVideo = false;

  static const _categories = [
    'general',
    'career',
    'finance',
    'mental',
    'fitness',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final file = await StorageService.instance.pickImage();
    if (file != null) {
      final bytes = await file.readAsBytes();
      setState(() {
        _selectedMedia = file;
        _mediaBytes = bytes;
        _isVideo = false;
      });
    }
  }

  Future<void> _pickVideo() async {
    final file = await StorageService.instance.pickVideo();
    if (file != null) {
      final bytes = await file.readAsBytes();
      setState(() {
        _selectedMedia = file;
        _mediaBytes = bytes;
        _isVideo = true;
      });
    }
  }

  Future<void> _post() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _loading) return;
    setState(() => _loading = true);
    try {
      if (_anon) {
        // Vault Pro gating: free users get 3 posts/month
        final isPro = ref.read(isProProvider);
        if (!isPro && SupabaseConfig.isInitialized) {
          final userId = SupabaseConfig.client.auth.currentUser?.id;
          if (userId != null) {
            final now = DateTime.now();
            final startOfMonth = DateTime(now.year, now.month, 1).toIso8601String();
            final existing = await SupabaseConfig.client
                .from('vault_posts')
                .select('id')
                .eq('author_id', userId)
                .gte('created_at', startOfMonth);

            if (existing.length >= 3) {
              if (mounted) {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PaywallScreen(
                      featureName: 'Unlimited Vault Sharing',
                    ),
                  ),
                );
              }
              return;
            }
          }
        }

        await ref
            .read(vaultProvider.notifier)
            .createPost(body: text, threadSlug: _category);
      } else {
        final mediaPath = _selectedMedia == null
            ? null
            : await StorageService.instance.uploadPostMedia(
                _selectedMedia!,
                isVideo: _isVideo,
              );
        await ref
            .read(feedProvider.notifier)
            .createPost(
              content: text,
              category: _category,
              mediaPath: mediaPath,
            );
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not publish: $error')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final canPost = _controller.text.trim().isNotEmpty;
    final isDark = context.isDark;

    return Container(
      decoration: BoxDecoration(
        color: context.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: context.border, width: 0.8),
        ),
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: context.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Toolbar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: context.textMuted),
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: (canPost && !_loading) ? _post : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isDark ? Colors.white : Colors.black,
                      foregroundColor: isDark ? Colors.black : Colors.white,
                      minimumSize: const Size(80, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                    ),
                    child: _loading
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: isDark ? Colors.black : Colors.white,
                            ),
                          )
                        : const Text('Post'),
                  ),
                ],
              ),
            ),

            Divider(color: context.border, height: 0),

            // Compose area
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarWidget(
                    name: _anon ? '?' : (profile?.name ?? 'Me'),
                    avatarUrl: _anon ? null : profile?.avatarUrl,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _controller,
                          autofocus: true,
                          maxLines: null,
                          maxLength: 500,
                          style: TextStyle(
                            color: context.textPrimary,
                            fontSize: 16,
                            height: 1.5,
                          ),
                          decoration: InputDecoration(
                            hintText: "What's on your mind, brother?",
                            hintStyle: TextStyle(
                              color: context.textMuted,
                              fontSize: 16,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            counterStyle: TextStyle(
                              color: context.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Category chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: _categories.map((cat) {
                  final selected = _category == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(
                        cat == 'general'
                            ? 'General'
                            : cat[0].toUpperCase() + cat.substring(1),
                        style: TextStyle(
                          color: selected
                              ? (isDark ? Colors.black : Colors.white)
                              : context.textPrimary,
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      selected: selected,
                      selectedColor: isDark ? Colors.white : Colors.black,
                      backgroundColor: context.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(
                          color: selected
                              ? (isDark ? Colors.white : Colors.black)
                              : context.border,
                          width: 0.8,
                        ),
                      ),
                      onSelected: (_) => setState(() => _category = cat),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 12),

            // Media Preview if selected (Photo or Video)
            if (_selectedMedia != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 140,
                        width: double.infinity,
                        color: isDark ? const Color(0xFF141414) : const Color(0xFFF3F4F6),
                        child: _isVideo
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: isDark ? Colors.white24 : Colors.black12,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.videocam_rounded,
                                        size: 36,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Video clip ready to upload',
                                      style: TextStyle(
                                        color: context.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${(_mediaBytes?.lengthInBytes ?? 0) ~/ 1024} KB',
                                      style: TextStyle(
                                        color: context.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : (_mediaBytes != null
                                ? Image.memory(
                                    _mediaBytes!,
                                    height: 140,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  )
                                : const SizedBox.shrink()),
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: GestureDetector(
                        onTap: () => setState(() {
                          _selectedMedia = null;
                          _mediaBytes = null;
                          _isVideo = false;
                        }),
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: const BoxDecoration(
                            color: Colors.black87,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Options row (Photo, Video, Anonymous)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  TextButton.icon(
                    icon: Icon(
                      (!_isVideo && _selectedMedia != null)
                          ? Icons.image
                          : Icons.image_outlined,
                      size: 18,
                    ),
                    label: Text(
                      (!_isVideo && _selectedMedia != null) ? 'Photo' : 'Photo',
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: (!_isVideo && _selectedMedia != null)
                          ? (isDark ? Colors.white : Colors.black)
                          : context.textSecondary,
                    ),
                    onPressed: _anon ? null : _pickImage,
                  ),
                  const SizedBox(width: 4),
                  TextButton.icon(
                    icon: Icon(
                      (_isVideo && _selectedMedia != null)
                          ? Icons.videocam
                          : Icons.videocam_outlined,
                      size: 19,
                    ),
                    label: Text(
                      (_isVideo && _selectedMedia != null) ? 'Video' : 'Video',
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: (_isVideo && _selectedMedia != null)
                          ? (isDark ? Colors.white : Colors.black)
                          : context.textSecondary,
                    ),
                    onPressed: _anon ? null : _pickVideo,
                  ),
                  const Spacer(),
                  TextButton.icon(
                    icon: Icon(
                      _anon
                          ? Icons.visibility_off
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    label: Text(_anon ? 'Anonymous' : 'Public'),
                    style: TextButton.styleFrom(
                      foregroundColor: _anon
                          ? (isDark ? Colors.white : Colors.black)
                          : context.textSecondary,
                    ),
                    onPressed: () => setState(() {
                      _anon = !_anon;
                      if (_anon) {
                        _selectedMedia = null;
                        _mediaBytes = null;
                        _isVideo = false;
                      }
                    }),
                  ),
                ],
              ),
            ),
            if (_anon)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Text(
                  'Posted in the Vault with a thread-only pseudonym. Media is disabled to protect your identity.',
                  style: TextStyle(color: context.textMuted, fontSize: 12),
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

