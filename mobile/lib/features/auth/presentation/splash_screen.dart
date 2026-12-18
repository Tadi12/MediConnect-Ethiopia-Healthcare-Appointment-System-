import 'dart:async';

import 'package:lottie/lottie.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';

/// Branded Lottie launch screen displayed while startup initialization runs.
class MediConnectSplashScreen extends StatefulWidget {
  const MediConnectSplashScreen({
    super.key,
    required this.onComplete,
    this.assetPath = 'assets/animations/mediconnect_splash.json',
    this.fallbackTimeout = const Duration(milliseconds: 3200),
  });

  final VoidCallback onComplete;
  final String assetPath;
  final Duration fallbackTimeout;

  @override
  State<MediConnectSplashScreen> createState() =>
      _MediConnectSplashScreenState();
}

class _MediConnectSplashScreenState extends State<MediConnectSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2500),
  );
  late final Animation<double> _textFade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.15, 0.55, curve: Curves.easeOut),
  );

  Timer? _fallbackTimer;
  bool _completed = false;
  bool _reducedMotionHandled = false;

  @override
  void initState() {
    super.initState();
    _fallbackTimer = Timer(widget.fallbackTimeout, _finish);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_reducedMotionHandled &&
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _reducedMotionHandled = true;
      _controller.value = 1.0;
      _fallbackTimer?.cancel();
      _fallbackTimer = Timer(const Duration(milliseconds: 450), _finish);
    }
  }

  void _finish() {
    if (_completed || !mounted) return;
    _completed = true;
    _fallbackTimer?.cancel();
    widget.onComplete();
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? c.brandNavy : c.brand;
    final fg = isDark ? c.text1 : c.onBrand;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 220,
                  height: 220,
                  child: Lottie.asset(
                    widget.assetPath,
                    controller: _controller,
                    fit: BoxFit.contain,
                    repeat: false,
                    onLoaded: (composition) {
                      if (!mounted || _completed) return;
                      if (MediaQuery.maybeDisableAnimationsOf(context) ??
                          false) {
                        return;
                      }
                      _controller.duration = composition.duration;
                      _controller.forward().whenComplete(_finish);
                    },
                    errorBuilder: (context, error, stackTrace) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted || _completed) return;
                        _controller.value = 1.0;
                        _fallbackTimer?.cancel();
                        _fallbackTimer = Timer(
                          const Duration(milliseconds: 500),
                          _finish,
                        );
                      });
                      return const Center(
                        child: MediConnectLogo(
                          size: 96,
                          borderRadius: Radii.xl,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: Space.s16),
                FadeTransition(
                  opacity: _textFade,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'MediConnect Ethiopia',
                        style: t.headlineMedium?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: Space.s4),
                      Text(
                        'Healthcare, connected.',
                        style: t.bodyMedium?.copyWith(
                          color: fg.withValues(alpha: 0.85),
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
