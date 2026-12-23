import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Global Motion Design System untuk seluruh aplikasi MyPlan.
/// Menyatukan durasi, kurva, transisi halaman, dialog, bottom sheet,
/// dan micro-interaction, serta menghormati pengaturan Reduce Motion perangkat.
class AppMotion {
  AppMotion._();

  // ─── Standardized Durations ───
  static const Duration micro = Duration(milliseconds: 140);
  static const Duration dialog = Duration(milliseconds: 200);
  static const Duration bottomNav = Duration(milliseconds: 200);
  static const Duration page = Duration(milliseconds: 260);
  static const Duration detail = Duration(milliseconds: 310);

  // ─── Standardized Curves ───
  static const Curve enter = Curves.easeOutCubic;
  static const Curve exit = Curves.easeInCubic;
  static const Curve standard = Curves.easeInOutCubic;
  static const Curve material = Curves.fastOutSlowIn;

  static bool isReducedMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  static Duration effectiveDuration(BuildContext context, Duration base) {
    return isReducedMotion(context) ? Duration.zero : base;
  }

  // ─── A. Fade Through (Bottom Navigation & Top-Level Views) ───
  static CustomTransitionPage<T> fadeThroughPage<T>({
    required LocalKey key,
    required Widget child,
    Duration duration = bottomNav,
  }) {
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (isReducedMotion(context)) return child;

        final fadeIn = CurvedAnimation(
          parent: animation,
          curve: const Interval(0.15, 1.0, curve: enter),
        );
        final scaleIn = Tween<double>(begin: 0.985, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: material),
        );

        return FadeTransition(
          opacity: fadeIn,
          child: ScaleTransition(
            scale: scaleIn,
            child: child,
          ),
        );
      },
    );
  }

  // ─── B. Slide + Fade (Subpages & Reverse Back Navigation) ───
  static CustomTransitionPage<T> slideFadePage<T>({
    required LocalKey key,
    required Widget child,
    Duration duration = page,
  }) {
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (isReducedMotion(context)) return child;
        return _buildSlideFade(animation, child);
      },
    );
  }

  static Route<T> slideFadeRoute<T>(Widget pageWidget) {
    return PageRouteBuilder<T>(
      transitionDuration: page,
      reverseTransitionDuration: page,
      pageBuilder: (_, _, _) => pageWidget,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (isReducedMotion(context)) return child;
        return _buildSlideFade(animation, child);
      },
    );
  }

  static Widget _buildSlideFade(Animation<double> animation, Widget child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: material,
      reverseCurve: exit,
    );
    final slide = Tween<Offset>(
      begin: const Offset(0.08, 0),
      end: Offset.zero,
    ).animate(curved);
    final fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: animation, curve: enter, reverseCurve: exit),
    );
    return SlideTransition(
      position: slide,
      child: FadeTransition(opacity: fade, child: child),
    );
  }

  // ─── C. Shared-Axis / Container-style Detail Transition ───
  static CustomTransitionPage<T> sharedDetailPage<T>({
    required LocalKey key,
    required Widget child,
  }) {
    return CustomTransitionPage<T>(
      key: key,
      child: child,
      transitionDuration: detail,
      reverseTransitionDuration: page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (isReducedMotion(context)) return child;
        return _buildSharedDetail(animation, child);
      },
    );
  }

  static Route<T> sharedDetailRoute<T>(Widget pageWidget) {
    return PageRouteBuilder<T>(
      transitionDuration: detail,
      reverseTransitionDuration: page,
      pageBuilder: (_, _, _) => pageWidget,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (isReducedMotion(context)) return child;
        return _buildSharedDetail(animation, child);
      },
    );
  }

  static Widget _buildSharedDetail(Animation<double> animation, Widget child) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: material,
      reverseCurve: exit,
    );
    final scale = Tween<double>(begin: 0.95, end: 1.0).animate(curved);
    final slide = Tween<Offset>(
      begin: const Offset(0, 0.03),
      end: Offset.zero,
    ).animate(curved);
    final fade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: animation, curve: enter, reverseCurve: exit),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(
        position: slide,
        child: ScaleTransition(scale: scale, child: child),
      ),
    );
  }

  // ─── D. Global Dialog Transition (Scale + Fade, 200ms) ───
  static Future<T?> showAppDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    Color? barrierColor,
  }) {
    final reduced = isReducedMotion(context);
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.42),
      transitionDuration: reduced ? Duration.zero : dialog,
      pageBuilder: (ctx, _, _) => builder(ctx),
      transitionBuilder: (ctx, animation, _, child) {
        if (reduced) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: enter,
          reverseCurve: exit,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.93, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  // ─── E. Global Bottom Sheet Presenter ───
  static Future<T?> showAppBottomSheet<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool isScrollControlled = true,
    Color? backgroundColor = Colors.transparent,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: backgroundColor,
      sheetAnimationStyle: isReducedMotion(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: page,
              reverseDuration: dialog,
              curve: material,
            ),
      builder: builder,
    );
  }
}

/// Reusable press-scale micro-interaction (120ms, subtle 0.97 scale)
/// Memberikan feedback sentuh yang halus tanpa bounce berlebihan.
class PressScaleTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  const PressScaleTap({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  @override
  State<PressScaleTap> createState() => _PressScaleTapState();
}

class _PressScaleTapState extends State<PressScaleTap> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.isReducedMotion(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null || reduced
          ? null
          : (_) => setState(() => _isPressed = true),
      onTapUp: widget.onTap == null || reduced
          ? null
          : (_) => setState(() => _isPressed = false),
      onTapCancel: widget.onTap == null || reduced
          ? null
          : () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _isPressed ? widget.pressedScale : 1.0,
        duration: reduced ? Duration.zero : const Duration(milliseconds: 120),
        curve: AppMotion.enter,
        child: widget.child,
      ),
    );
  }
}
