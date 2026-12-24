import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/l10n/app_strings.dart';
import 'mediconnect_logo.dart';
import 'tokens.dart';

/// Shared theme control for every MediConnect app bar.
///
/// Flips the theme that is actually on screen, so a single tap always changes
/// the appearance even when the saved preference is still `system`.
class MediConnectThemeToggle extends StatelessWidget {
  const MediConnectThemeToggle({super.key, this.onTeal = false});

  final bool onTeal;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return StitchIconButton(
      icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      tooltip: isDark ? 'Switch to light theme' : 'Switch to dark theme',
      visualSize: onTeal ? 38 : 34,
      iconSize: onTeal ? 20 : 18,
      onTeal: onTeal,
      onPressed: () {
        final cubit = context.read<AppSettingsCubit>();
        if (cubit.state.contrastMode != ContrastMode.standard) {
          cubit.setContrastMode(
            isDark
                ? ContrastMode.highContrastLight
                : ContrastMode.highContrastDark,
          );
          return;
        }
        cubit.setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
      },
    );
  }
}

/// Allows line breaks after punctuation in long unspaced tokens (emails,
/// reference codes) so they wrap at `.`/`@`/`-`/`_` instead of being split
/// mid-word with a hyphen. The inserted zero-width spaces are invisible.
String allowBreaks(String text) =>
    text.replaceAllMapped(RegExp(r'([.@_\-])'), (m) => '${m[1]}\u200B');

/// Single-line text that scales down instead of breaking mid-word or
/// truncating when its width is constrained (app-bar titles, headlines in
/// rows at large text scales). At normal scales it renders identically to
/// [Text]; give it a flex-bound width (Expanded/Flexible) to engage.
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.alignment = Alignment.centerLeft,
  });

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(text, style: style, textAlign: textAlign, maxLines: 1),
    );
  }
}

/// Centers [child] when it fits the viewport, and scrolls instead of
/// overflowing when it does not (landscape phones, large text scales).
/// Use for full-screen error/loading states that would otherwise be
/// squeezed by a plain [Center] in short viewports.
class ScrollCenter extends StatelessWidget {
  const ScrollCenter({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Space.s24),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final verticalPadding = padding.vertical;
        final minHeight = (constraints.maxHeight - verticalPadding).clamp(
          0.0,
          double.infinity,
        );
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(child: child),
          ),
        );
      },
    );
  }
}

/// Semantic tonal status badge matching Stitch `badge-status-*` components.
enum StitchBadgeTone { success, warning, error, info, neutral, teal }

class StitchStatusBadge extends StatelessWidget {
  const StitchStatusBadge({
    super.key,
    required this.label,
    required this.tone,
    this.showDot = true,
  });

  final String label;
  final StitchBadgeTone tone;
  final bool showDot;

  factory StitchStatusBadge.forStatus(String status) {
    switch (status.toUpperCase()) {
      case 'CONFIRMED':
      case 'VERIFIED':
      case 'ACTIVE':
      case 'APPROVED':
        return StitchStatusBadge(
          label: _prettyStatus(status),
          tone: StitchBadgeTone.success,
        );
      case 'CHECKED_IN':
      case 'IN_CONSULTATION':
      case 'COMPLETED':
        return StitchStatusBadge(
          label: _prettyStatus(status),
          tone: StitchBadgeTone.teal,
        );
      case 'PENDING':
      case 'REQUESTED':
        return StitchStatusBadge(
          label: _prettyStatus(status),
          tone: StitchBadgeTone.warning,
        );
      case 'CANCELLED':
      case 'REJECTED':
      case 'EXPIRED':
      case 'NO_SHOW':
      case 'SUSPENDED':
      case 'INACTIVE':
        return StitchStatusBadge(
          label: _prettyStatus(status),
          tone: StitchBadgeTone.error,
        );
      default:
        return StitchStatusBadge(
          label: _prettyStatus(status),
          tone: StitchBadgeTone.info,
        );
    }
  }

  static String _prettyStatus(String raw) {
    final lower = raw.replaceAll('_', ' ').toLowerCase();
    if (lower.isEmpty) return raw;
    return lower
        .split(' ')
        .map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final (Color bg, Color fg, Color dot) = switch (tone) {
      StitchBadgeTone.success => (
        c.successContainer,
        c.onSuccessContainer,
        c.success,
      ),
      StitchBadgeTone.warning => (
        c.warningContainer,
        c.onWarningContainer,
        c.warning,
      ),
      StitchBadgeTone.error => (c.errorContainer, c.onErrorContainer, c.danger),
      StitchBadgeTone.teal => (
        c.secondaryContainer,
        c.onSecondaryContainer,
        c.secondary,
      ),
      StitchBadgeTone.info => (
        c.primaryContainer,
        c.onPrimaryContainer,
        c.brand,
      ),
      StitchBadgeTone.neutral => (c.surface2, c.text2, c.text3),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s12,
        vertical: Space.s4,
      ),
      decoration: BoxDecoration(color: bg, borderRadius: Radii.full),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            // Scale down instead of ellipsizing when a row squeezes the
            // badge (large text scales): the label stays fully readable.
            child: FitText(label, style: t.labelMedium?.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

/// Monospace reference/ID pill matching Stitch `typography-mono` (`MC-2026-8492`).
class StitchMonoBadge extends StatelessWidget {
  const StitchMonoBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s8,
        vertical: Space.s4,
      ),
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: Radii.sm,
      ),
      child: Text(text, style: AppType.mono(context)),
    );
  }
}

/// Elevated white surface card matching Stitch `card-elevated` / `card-action`.
class StitchCard extends StatelessWidget {
  const StitchCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Space.s16),
    this.onTap,
    this.color,
    this.borderColor,
    this.borderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = borderRadius ?? Radii.lg;
    final box = Container(
      decoration: BoxDecoration(
        color: color ?? c.surface1,
        borderRadius: radius,
        border: Border.all(color: borderColor ?? c.borderSubtle),
        boxShadow: AppShadow.s1,
      ),
      // Material sits inside the decorated box so interactive children
      // (ListTile/InkWell rows) find their ink surface immediately above
      // the card background instead of a distant ancestor.
      child: Material(
        color: Colors.transparent,
        child: Padding(padding: padding, child: child),
      ),
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        mouseCursor: SystemMouseCursors.click,
        child: box,
      ),
    );
  }
}

/// Circular initials avatar matching Stitch header & doctor/patient cards.
class StitchAvatar extends StatelessWidget {
  const StitchAvatar({
    super.key,
    required this.name,
    this.size = 44,
    this.backgroundColor,
    this.foregroundColor,
  });

  final String name;
  final double size;
  final Color? backgroundColor;
  final Color? foregroundColor;

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? c.primaryContainer,
        shape: BoxShape.circle,
        border: Border.all(color: c.borderSubtle),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: t.labelLarge?.copyWith(
          color: foregroundColor ?? c.onPrimaryContainer,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}

/// Circular icon button (`44x44`) matching Stitch `button-icon`.
class StitchIconButton extends StatelessWidget {
  const StitchIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.showUnreadDot = false,
    this.visualSize = 44,
    this.iconSize = 22,
    this.onTeal = false,
    this.filledWhite = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool showUnreadDot;

  /// Diameter of the visible circle. The tap target stays 44×44.
  final double visualSize;
  final double iconSize;
  final bool onTeal;
  final bool filledWhite;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerBg = isDark ? c.brandNavy : c.brand;
    final headerFg = isDark ? c.text1 : c.onBrand;
    final bg = filledWhite
        ? c.surface1
        : onTeal
        ? headerFg.withValues(alpha: 0.16)
        : c.surface1;
    final border = filledWhite
        ? c.surface1
        : onTeal
        ? headerFg.withValues(alpha: 0.24)
        : c.borderSubtle;
    final fg = filledWhite
        ? c.brand
        : onTeal
        ? headerFg
        : c.text1;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        mouseCursor: onPressed == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        borderRadius: Radii.full,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: visualSize,
              height: visualSize,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(color: border),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, size: iconSize, color: fg),
                  if (showUnreadDot)
                    Positioned(
                      top: visualSize * 0.2,
                      right: visualSize * 0.2,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: onTeal ? c.warning : c.secondary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: onTeal ? headerBg : c.surface1,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Empty state card matching Stitch `empty_states_mediconnect_ethiopia`.
class StitchEmptyState extends StatelessWidget {
  const StitchEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return StitchCard(
      padding: const EdgeInsets.all(Space.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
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
    );
  }
}

/// Error / offline state card matching Stitch `error_offline_states`.
class StitchErrorState extends StatelessWidget {
  const StitchErrorState({
    super.key,
    required this.title,
    required this.message,
    this.retryLabel = 'Try Again',
    this.onRetry,
    this.icon = Icons.error_outline_rounded,
    this.codeLabel,
    this.secondaryActionLabel,
    this.onSecondaryAction,
  });

  final String title;
  final String message;
  final String retryLabel;
  final VoidCallback? onRetry;
  final IconData icon;
  final String? codeLabel;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return StitchCard(
      borderColor: c.danger.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(Space.s24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: c.errorContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 28, color: c.danger),
          ),
          const SizedBox(height: Space.s16),
          Text(title, style: t.titleSmall, textAlign: TextAlign.center),
          const SizedBox(height: Space.s8),
          Text(
            message,
            style: t.bodyMedium?.copyWith(color: c.text2),
            textAlign: TextAlign.center,
          ),
          if (codeLabel != null) ...[
            const SizedBox(height: Space.s8),
            Text(
              codeLabel!,
              style: t.labelSmall?.copyWith(color: c.text2),
              textAlign: TextAlign.center,
            ),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: Space.s16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(retryLabel),
            ),
          ],
          if (onSecondaryAction != null && secondaryActionLabel != null) ...[
            const SizedBox(height: Space.s8),
            TextButton.icon(
              onPressed: onSecondaryAction,
              icon: const Icon(Icons.confirmation_number_outlined, size: 18),
              label: Text(secondaryActionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Loading skeleton card matching Stitch `loading_skeleton_state`.
class StitchSkeletonCard extends StatelessWidget {
  const StitchSkeletonCard({super.key, this.height = 112});

  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: height,
      padding: const EdgeInsets.all(Space.s16),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: Radii.lg,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: c.surface2,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 14,
                      width: 150,
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: Radii.sm,
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    Container(
                      height: 12,
                      width: 100,
                      decoration: BoxDecoration(
                        color: c.surface2,
                        borderRadius: Radii.sm,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Container(
            height: 14,
            width: double.infinity,
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: Radii.sm,
            ),
          ),
        ],
      ),
    );
  }
}

/// Static loading placeholder card for discovery, booking, and notification
/// screens.
///
/// Motion stays off: it presents a stable placeholder shape instead of an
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

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}

/// Reusable branded teal header shared across top-level and secondary screens.
class MediConnectTealHeader extends StatelessWidget {
  const MediConnectTealHeader({
    super.key,
    required this.title,
    this.greeting,
    this.subtitle,
    this.actions = const [],
    this.showBrandBar = true,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
    this.centerTitle = false,
    this.onBack,
    this.backTooltip = 'Back',
    this.trailing,
  });

  final String title;
  final String? greeting;
  final String? subtitle;
  final List<Widget> actions;
  final bool showBrandBar;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;
  final bool centerTitle;
  final VoidCallback? onBack;
  final String backTooltip;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? c.brandNavy : c.brand;
    final fg = isDark ? c.text1 : c.onBrand;
    final mutedFg = fg.withValues(alpha: 0.85);

    return ColoredBox(
      color: bg,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            if (centerTitle) {
              return Padding(
                padding: EdgeInsets.fromLTRB(edge, Space.s12, edge, Space.s20),
                child: Row(
                  children: [
                    if (onBack != null)
                      StitchIconButton(
                        icon: Icons.chevron_left,
                        tooltip: backTooltip,
                        onPressed: onBack,
                        onTeal: true,
                        visualSize: 40,
                        iconSize: 22,
                      )
                    else
                      const SizedBox(width: 44),
                    Expanded(
                      child: Text(
                        title,
                        style: t.titleLarge?.copyWith(color: fg),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (trailing != null)
                      trailing!
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(edge, Space.s12, edge, Space.s24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showBrandBar) ...[
                    Row(
                      children: [
                        const MediConnectLogo(size: 28),
                        const SizedBox(width: Space.s8),
                        Expanded(
                          child: FitText(
                            'MediConnect',
                            style: t.titleMedium?.copyWith(color: fg),
                          ),
                        ),
                        if (onOpenNotifications != null) ...[
                          const SizedBox(width: Space.s4),
                          StitchIconButton(
                            icon: Icons.notifications_outlined,
                            tooltip: appStringsOf(context).t('Notifications'),
                            showUnreadDot: hasUnreadNotifications,
                            onPressed: onOpenNotifications,
                            onTeal: true,
                            visualSize: 38,
                            iconSize: 20,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: Space.s16),
                  ],
                  if (greeting != null && greeting!.trim().isNotEmpty) ...[
                    Text(
                      greeting!,
                      style: t.bodyMedium?.copyWith(color: mutedFg),
                    ),
                    const SizedBox(height: Space.s4),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: t.displaySmall?.copyWith(
                                color: fg,
                                height: 1.15,
                              ),
                            ),
                            if (subtitle != null &&
                                subtitle!.trim().isNotEmpty) ...[
                              const SizedBox(height: Space.s4),
                              Text(
                                subtitle!,
                                style: t.bodyMedium?.copyWith(color: mutedFg),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (actions.isNotEmpty) ...[
                        const SizedBox(width: Space.s12),
                        Wrap(
                          spacing: Space.s4,
                          runSpacing: Space.s4,
                          children: actions,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Curved content container creating the rounded transition below a teal header.
class MediConnectCurvedBody extends StatelessWidget {
  const MediConnectCurvedBody({
    super.key,
    required this.child,
    this.backgroundColor,
    this.padding,
  });

  final Widget child;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? c.bg,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.xxlValue),
        ),
      ),
      child: padding != null ? Padding(padding: padding!, child: child) : child,
    );
  }
}

/// Scroll-safe layout pairing [MediConnectTealHeader] with [MediConnectCurvedBody].
class MediConnectTealPage extends StatelessWidget {
  const MediConnectTealPage({
    super.key,
    required this.header,
    required this.body,
    this.bodyBackgroundColor,
    this.bodyPadding,
    this.onRefresh,
  });

  final Widget header;
  final Widget body;
  final Color? bodyBackgroundColor;
  final EdgeInsetsGeometry? bodyPadding;

  /// Pull-to-refresh callback. When set, dragging down the page calls it.
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headerBg = isDark ? c.brandNavy : c.brand;
    final bodyBg = bodyBackgroundColor ?? c.bg;
    final page = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: header),
        SliverToBoxAdapter(
          child: DecoratedBox(
            decoration: BoxDecoration(color: headerBg),
            child: MediConnectCurvedBody(
              backgroundColor: bodyBg,
              padding: bodyPadding,
              child: body,
            ),
          ),
        ),
      ],
    );
    return ColoredBox(
      color: bodyBg,
      child: onRefresh == null
          ? page
          : RefreshIndicator(onRefresh: onRefresh!, child: page),
    );
  }
}
