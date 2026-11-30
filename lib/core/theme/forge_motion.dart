import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'forge_theme.dart';

/// Centralized motion utilities with built-in reduced-motion support.
class ForgeMotion {
  ForgeMotion._();

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 220);

  /// Returns true when the user has enabled "Remove animations" / Reduced Motion
  /// in OS accessibility settings.
  static bool isReduced(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Returns [duration] when motion is enabled, or [Duration.zero] when reduced.
  static Duration duration(BuildContext context, [Duration duration = fast]) {
    return isReduced(context) ? Duration.zero : duration;
  }

  /// Returns an [AnimationStyle] for modal bottom sheets that respects reduced motion.
  static AnimationStyle sheetAnimation(BuildContext context) {
    if (isReduced(context)) {
      return AnimationStyle.noAnimation;
    }
    return const AnimationStyle(
      duration: normal,
      reverseDuration: fast,
    );
  }

  /// Crisp fade + subtle 2.5% upward glide for bottom-nav tab switches,
  /// automatically falling back to an instant switch under reduced motion.
  static Page<T> tabPage<T>({
    required BuildContext context,
    required LocalKey key,
    required Widget child,
  }) {
    final reduced = isReduced(context);
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: reduced ? Duration.zero : const Duration(milliseconds: 190),
      reverseTransitionDuration: reduced ? Duration.zero : fast,
      transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
        if (reduced) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  /// Helper to open a modal bottom sheet with consistent styling and reduced-motion support.
  static Future<T?> showSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isScrollControlled = true,
    Color? backgroundColor,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: backgroundColor ?? context.surface,
      sheetAnimationStyle: sheetAnimation(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: builder,
    );
  }
}

/// Tactile press-down micro-interaction for pills, cards, and action buttons.
/// Automatically skips scaling when OS Reduced Motion is enabled.
class ForgeTapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const ForgeTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.965,
  });

  @override
  State<ForgeTapScale> createState() => _ForgeTapScaleState();
}

class _ForgeTapScaleState extends State<ForgeTapScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final duration = ForgeMotion.duration(
      context,
      const Duration(milliseconds: 110),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: widget.onTap != null ? (_) => _setPressed(false) : null,
      onTapCancel: widget.onTap != null ? () => _setPressed(false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: duration,
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Smooth staggered entrance for cards and sections on screen load.
/// Instantly renders at full opacity/position when OS Reduced Motion is enabled.
class ForgeStaggeredEntrance extends StatefulWidget {
  final Widget child;
  final int index;

  const ForgeStaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
  });

  @override
  State<ForgeStaggeredEntrance> createState() => _ForgeStaggeredEntranceState();
}

class _ForgeStaggeredEntranceState extends State<ForgeStaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _opacity;
  late Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _opacity = Tween<double>(begin: 0, end: 1).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.04),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (ForgeMotion.isReduced(context)) {
      _ctrl.value = 1.0;
    } else {
      final delayMs = (widget.index.clamp(0, 5)) * 30;
      if (delayMs == 0) {
        _ctrl.forward();
      } else {
        Future.delayed(Duration(milliseconds: delayMs), () {
          if (mounted) _ctrl.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(
        position: _slide,
        child: widget.child,
      ),
    );
  }
}
