import 'package:curved_navigation_bar/curved_navigation_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'app_motion.dart';

/// Subtle press feedback for cards and custom buttons.
///
/// Uses a [Listener] so the child keeps ownership of taps, gestures, and
/// semantics. The scale never goes below 0.98 and is disabled with reduced
/// motion.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: appMotionDuration(context, AppMotion.fast),
        curve: AppMotion.ease,
        child: widget.child,
      ),
    );
  }
}

/// Primary button with a press response, icon support, and a cross-faded
/// loading indicator that never changes the button height.
class AnimatedButton extends StatelessWidget {
  const AnimatedButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.style,
    this.loadingColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final ButtonStyle? style;
  final Color? loadingColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final duration = appMotionDuration(context, AppMotion.fast);

    final idle = Row(
      key: const ValueKey('button-idle'),
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18),
          const SizedBox(width: Space.s8),
        ],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );

    final loading = SizedBox(
      key: const ValueKey('button-loading'),
      width: 20,
      height: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: loadingColor ?? c.onBrand,
      ),
    );

    return PressScale(
      enabled: !isLoading && onPressed != null,
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: style,
        child: AnimatedSwitcher(
          duration: duration,
          switchInCurve: AppMotion.ease,
          switchOutCurve: AppMotion.ease,
          child: isLoading ? loading : idle,
        ),
      ),
    );
  }
}

/// Wraps cards with a one-shot entrance and press feedback.
class AnimatedCard extends StatelessWidget {
  const AnimatedCard({
    super.key,
    required this.child,
    this.index = 0,
    this.animateEntrance = true,
    this.interactive = true,
  });

  final Widget child;
  final int index;
  final bool animateEntrance;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final pressed = PressScale(enabled: interactive, child: child);
    if (!animateEntrance) return pressed;
    return StaggeredEntrance(index: index, child: pressed);
  }
}

/// One bottom-navigation destination.
class AnimatedNavDestination {
  const AnimatedNavDestination({required this.icon, required this.label});

  final Widget icon;
  final String label;
}

/// Bottom navigation with an animated selection bubble, icon scale, and
/// color tween. Mirrors the existing CurvedNavigationBar styling.
class AnimatedBottomNavigation extends StatelessWidget {
  const AnimatedBottomNavigation({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onTap,
  });

  final List<AnimatedNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduce = appAnimationsDisabled(context);
    final duration = reduce ? Duration.zero : AppMotion.medium;

    return CurvedNavigationBar(
      index: selectedIndex,
      height: 60,
      color: c.surface1,
      buttonBackgroundColor: c.brand,
      backgroundColor: Colors.transparent,
      animationCurve: AppMotion.ease,
      animationDuration: duration,
      items: [
        for (var i = 0; i < destinations.length; i++)
          Semantics(
            label: destinations[i].label,
            button: true,
            selected: i == selectedIndex,
            child: Tooltip(
              message: destinations[i].label,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: i == selectedIndex ? 1 : 0),
                duration: duration,
                curve: AppMotion.ease,
                builder: (context, selected, child) {
                  return AnimatedScale(
                    scale: 1 + (selected * 0.08),
                    duration: duration,
                    curve: AppMotion.ease,
                    child: IconTheme(
                      data: IconThemeData(
                        color:
                            Color.lerp(c.text2, c.onBrand, selected) ?? c.text2,
                        size: 24,
                      ),
                      child: destinations[i].icon,
                    ),
                  );
                },
              ),
            ),
          ),
      ],
      onTap: onTap,
    );
  }
}
