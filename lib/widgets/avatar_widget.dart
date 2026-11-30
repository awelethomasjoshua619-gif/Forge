import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../core/theme/forge_theme.dart';

class AvatarWidget extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final double size;
  final bool isGroup;
  final bool hasRing;
  final bool showAddBadge;
  final bool isOnline;
  final VoidCallback? onTap;

  const AvatarWidget({
    super.key,
    required this.name,
    this.avatarUrl,
    this.size = 44,
    this.isGroup = false,
    this.hasRing = false,
    this.showAddBadge = false,
    this.isOnline = false,
    this.onTap,
  });

  String get _initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Color _colorFromName(String n) {
    const palette = [
      Color(0xFF181818),
      Color(0xFF222222),
      Color(0xFF1F1F1F),
      Color(0xFF282828),
      Color(0xFF1A1A1A),
    ];
    final hash = n.codeUnits.fold(0, (a, b) => a + b);
    return palette[hash % palette.length];
  }

  @override
  Widget build(BuildContext context) {
    final bg = _colorFromName(name);
    final coreAvatarSize = hasRing ? size - 6 : size;

    Widget avatarContent;

    if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      if (avatarUrl!.startsWith('data:')) {
        final comma = avatarUrl!.indexOf(',');
        final b64 = comma != -1 ? avatarUrl!.substring(comma + 1) : avatarUrl!;
        avatarContent = ClipOval(
          child: Image.memory(
            base64Decode(b64),
            width: coreAvatarSize,
            height: coreAvatarSize,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _Placeholder(
              initials: _initials,
              bg: bg,
              size: coreAvatarSize,
              isGroup: isGroup,
            ),
          ),
        );
      } else {
        avatarContent = ClipOval(
          child: CachedNetworkImage(
            imageUrl: avatarUrl!,
            width: coreAvatarSize,
            height: coreAvatarSize,
            fit: BoxFit.cover,
            placeholder: (_, _) => _Placeholder(
              initials: _initials,
              bg: bg,
              size: coreAvatarSize,
              isGroup: isGroup,
            ),
            errorWidget: (_, _, _) => _Placeholder(
              initials: _initials,
              bg: bg,
              size: coreAvatarSize,
              isGroup: isGroup,
            ),
          ),
        );
      }
    } else {
      avatarContent = _Placeholder(
        initials: _initials,
        bg: bg,
        size: coreAvatarSize,
        isGroup: isGroup,
      );
    }

    Widget content = Stack(
      clipBehavior: Clip.none,
      children: [
        if (hasRing)
          Container(
            width: size,
            height: size,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: ForgeTheme.border,
                width: 1.5,
              ),
            ),
            child: avatarContent,
          )
        else
          avatarContent,

        // Online status dot
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: size * 0.28,
              height: size * 0.28,
              decoration: BoxDecoration(
                color: ForgeTheme.accentGreen,
                shape: BoxShape.circle,
                border: Border.all(
                  color: ForgeTheme.surfaceWhite,
                  width: 2,
                ),
              ),
            ),
          ),

        // Plus badge on story
        if (showAddBadge)
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: ForgeTheme.background,
                  width: 2,
                ),
              ),
              child: Icon(
                Icons.add,
                color: Colors.black,
                size: size * 0.22,
              ),
            ),
          ),
      ],
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: content,
      );
    }

    return content;
  }
}

class _Placeholder extends StatelessWidget {
  final String initials;
  final Color bg;
  final double size;
  final bool isGroup;

  const _Placeholder({
    required this.initials,
    required this.bg,
    required this.size,
    required this.isGroup,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF2E2E2E), width: 0.8),
      ),
      child: Center(
        child: isGroup
            ? Icon(Icons.group, color: Colors.white, size: size * 0.45)
            : Text(
                initials,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: size * 0.38,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}
