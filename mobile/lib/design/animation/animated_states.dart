import 'package:flutter_animate/flutter_animate.dart';
import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../stitch_widgets.dart';
import '../tokens.dart';
import 'app_motion.dart';

/// Small, local Lottie player.
///
/// Plays once by default, exposes one semantics label, and falls back to a
/// static widget when the user enables reduced motion or the asset fails.
class LottieAnimationWidget extends StatelessWidget {
  const LottieAnimationWidget({
    super.key,
    required this.asset,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.repeat = false,
    this.semanticsLabel,
    this.fallback,
  });

  final String asset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool repeat;
  final String? semanticsLabel;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final reduce = appAnimationsDisabled(context);
    final staticFallback = fallback ?? SizedBox(width: width, height: height);

    final player = reduce && fallback != null
        ? staticFallback
        : Lottie.asset(
            asset,
            width: width,
            height: height,
            fit: fit,
            repeat: repeat,
            animate: !reduce,
            errorBuilder: (context, error, stackTrace) => staticFallback,
          );

    return Semantics(
      label: semanticsLabel,
      image: semanticsLabel != null,
      child: ExcludeSemantics(child: player),
    );
  }
}

/// Shared success state with a one-shot Lottie illustration.
class AnimatedSuccessWidget extends StatelessWidget {
  const AnimatedSuccessWidget({
    super.key,
    required this.title,
    required this.message,
    this.asset = 'assets/lottie/patient_successfully_added.json',
    this.action,
    this.illustrationSize = 132,
  });

  final String title;
  final String message;
  final String asset;
  final Widget? action;
  final double illustrationSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final illustration = LottieAnimationWidget(
      asset: asset,
      width: illustrationSize,
      height: illustrationSize,
      semanticsLabel: title,
      fallback: Icon(
        Icons.check_circle_outline_rounded,
        size: 56,
        color: c.success,
      ),
    );
    // No delay: flutter_animate schedules its start with Future.delayed, and
    // a zero delay keeps pumpAndSettle-based tests deterministic.
    final revealedIllustration = appAnimationsDisabled(context)
        ? illustration
        : illustration
              .animate()
              .fadeIn(duration: AppMotion.slow, curve: AppMotion.ease)
              .scale(
                begin: const Offset(0.92, 0.92),
                end: const Offset(1, 1),
                duration: AppMotion.slow,
                curve: AppMotion.ease,
              );

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.s24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: StaggeredEntrance(
            fromScale: 0.96,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                revealedIllustration,
                const SizedBox(height: Space.s8),
                Text(
                  title,
                  style: t.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: Space.s8),
                Text(
                  message,
                  style: t.bodyMedium?.copyWith(color: c.text2),
                  textAlign: TextAlign.center,
                ),
                if (action != null) ...[
                  const SizedBox(height: Space.s24),
                  action!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Empty state with an optional Lottie illustration and the same structure as
/// [StitchEmptyState] so spacing and actions stay consistent.
class AnimatedEmptyState extends StatelessWidget {
  const AnimatedEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.asset,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? asset;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;

    return StaggeredEntrance(
      child: StitchCard(
        padding: const EdgeInsets.all(Space.s24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (asset != null)
              // The bundled empty-state art carries generous transparent
              // padding, so it needs a larger box to read at a sane size.
              LottieAnimationWidget(
                asset: asset!,
                width: 120,
                height: 120,
                semanticsLabel: title,
                fallback: Icon(icon, size: 40, color: c.brand),
              )
            else
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: c.primaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 28, color: c.brand),
              ),
            const SizedBox(height: Space.s16),
            Text(title, style: t.titleSmall, textAlign: TextAlign.center),
            const SizedBox(height: Space.s8),
            Text(
              subtitle,
              style: t.bodyMedium?.copyWith(color: c.text2),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: Space.s16),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
            if (secondaryActionLabel != null && onSecondaryAction != null) ...[
              const SizedBox(height: Space.s8),
              OutlinedButton(
                onPressed: onSecondaryAction,
                child: Text(secondaryActionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Static loading card for all discovery, booking, and notification screens.
///
/// Motion stays off: it presents stable placeholder shape instead of an
/// animated shimmer, so loading remains legible at every text scale.
class StaticLoadingCard extends StatelessWidget {
  /// Creates a static loading card.
  ///
  /// The [height] argument is required and specifies the height of the card.
  const StaticLoadingCard({super.key, this.width, required this.height});

  /// Creates a static loading card with a circular shape.
  ///
  /// The [size] argument is required and specifies the diameter of the circle.
  const StaticLoadingCard.circle({super.key, required double size})
    : width = size,
      height = size;

  final double? width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    Widget card = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
    );

    return card;
  }
}
