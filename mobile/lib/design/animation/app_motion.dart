import 'package:animations/animations.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// True when the OS or the in-app accessibility setting asks for less motion.
///
/// The app pushes [AppSettingsState.reduceAnimations] into
/// `MediaQuery.disableAnimations`, so this single check covers both sources.
bool appAnimationsDisabled(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Returns [duration] or zero when the user has asked for reduced motion.
Duration appMotionDuration(BuildContext context, Duration duration) =>
    appAnimationsDisabled(context) ? Duration.zero : duration;

/// Fade + short vertical rise used for state changes.
Widget appFadeSlideTransition(Widget child, Animation<double> animation) {
  final curved = CurvedAnimation(
    parent: animation,
    curve: AppMotion.ease,
    reverseCurve: AppMotion.ease,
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
}

/// One-shot staggered entrance for cards, sections, and list items.
///
/// The effect runs once, never loops, and collapses to the plain child when
/// reduced motion is enabled. [index] is clamped so long lists stay under
/// roughly 700 ms total.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = AppMotion.slow,
    this.slide = 0.035,
    this.fromScale = 1,
  });

  final Widget child;
  final int index;
  final Duration duration;
  final double slide;
  final double fromScale;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _animation;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(covariant StaggeredEntrance oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index ||
        oldWidget.duration != widget.duration) {
      _controller?.dispose();
      _start();
    }
  }

  void _start() {
    final delay = Duration(milliseconds: widget.index.clamp(0, 8) * 40);
    final controller = AnimationController(
      vsync: this,
      duration: widget.duration + delay,
    );
    final start = delay.inMicroseconds / controller.duration!.inMicroseconds;
    _controller = controller;
    _animation = CurvedAnimation(
      parent: controller,
      curve: Interval(start.clamp(0, 1), 1, curve: AppMotion.ease),
    );
    controller.forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Stop (not value-assign) when reduced motion turns on: setting
    // value during dependency notification would synchronously fire
    // AnimatedBuilder listeners mid-build. build() already forces the
    // finished visual state, and the subtree structure never changes
    // shape, so toggling cannot reparent [child].
    if (appAnimationsDisabled(context)) {
      _controller?.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = appAnimationsDisabled(context);
    final animation = _animation;
    if (animation == null) return widget.child;

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = reduce ? 1.0 : animation.value;
        return Opacity(
          // Keep descendants discoverable by screen readers (and semantics
          // finders) while the entrance fade is still at opacity zero.
          alwaysIncludeSemantics: true,
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, widget.slide * 60 * (1 - t)),
            child: widget.fromScale == 1
                ? child
                : Transform.scale(
                    scale: widget.fromScale + (1 - widget.fromScale) * t,
                    child: child,
                  ),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Page routes with a fast fade-through transition.
///
/// Route duration is zero when reduced motion is enabled, so the destination
/// appears immediately instead of animating.
///
/// Callers pass [reduceMotion] captured during their own build. This factory
/// deliberately performs no inherited-widget lookup itself: it is invoked
/// from tap/async handlers, where `dependOnInheritedWidgetOfExactType`
/// (via `MediaQuery.*Of`) is illegal and corrupts dependency registration.
abstract final class AppPageTransition {
  static Route<T> route<T>({
    required bool reduceMotion,
    required WidgetBuilder builder,
    bool fullscreenDialog = false,
  }) {
    return PageRouteBuilder<T>(
      fullscreenDialog: fullscreenDialog,
      transitionDuration: reduceMotion ? Duration.zero : AppMotion.slow,
      reverseTransitionDuration: reduceMotion
          ? Duration.zero
          : AppMotion.medium,
      pageBuilder: (routeContext, animation, secondaryAnimation) =>
          builder(routeContext),
      transitionsBuilder: (routeContext, animation, secondaryAnimation, child) {
        // routeContext is a build context here, so this read is legal
        // and always reflects the current setting.
        if (MediaQuery.disableAnimationsOf(routeContext)) return child;
        return FadeThroughTransition(
          animation: animation,
          secondaryAnimation: secondaryAnimation,
          child: child,
        );
      },
    );
  }
}
