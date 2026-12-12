import 'package:material_ui/material_ui.dart';
import 'package:rive/rive.dart';

import '../tokens.dart';
import 'app_motion.dart';

/// Five-star control backed by Rive.
///
/// The rating is still owned by the parent: taps update [onChanged] and push
/// the same value into the Rive number input. If the runtime or asset cannot
/// load (including widget tests), an icon-row fallback keeps the control fully
/// usable and accessible.
class RiveRatingStars extends StatefulWidget {
  const RiveRatingStars({
    super.key,
    required this.rating,
    required this.onChanged,
  });

  final int rating;
  final ValueChanged<int> onChanged;

  @override
  State<RiveRatingStars> createState() => _RiveRatingStarsState();
}

class _RiveRatingStarsState extends State<RiveRatingStars> {
  late final FileLoader _loader = FileLoader.fromAsset(
    'assets/rive/rating.riv',
    riveFactory: Factory.rive,
  );
  RiveWidgetController? _controller;
  bool _failed = false;

  @override
  void didUpdateWidget(covariant RiveRatingStars oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rating != widget.rating) {
      _controller?.stateMachine.number('rating')?.value = widget.rating
          .toDouble();
    }
  }

  void _select(int value) {
    widget.onChanged(value);
    _controller?.stateMachine.number('rating')?.value = value.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    if (appAnimationsDisabled(context) || _failed) {
      return _FallbackStars(rating: widget.rating, onChanged: _select);
    }

    return SizedBox(
      height: 56,
      child: RiveWidgetBuilder(
        fileLoader: _loader,
        stateMachineSelector: const StateMachineNamed('State Machine 1'),
        onLoaded: (state) {
          _controller = state.controller;
          state.controller.stateMachine.number('rating')?.value = widget.rating
              .toDouble();
        },
        onFailed: (error, stackTrace) {
          if (!mounted || _failed) return;
          setState(() => _failed = true);
        },
        builder: (context, state) {
          return switch (state) {
            RiveLoaded(:final controller) => Stack(
              fit: StackFit.expand,
              children: [
                RiveWidget(controller: controller, fit: Fit.contain),
                Row(
                  children: [
                    for (var star = 1; star <= 5; star++)
                      Expanded(
                        child: Semantics(
                          label: '$star stars',
                          button: true,
                          selected: star == widget.rating,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _select(star),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            RiveFailed() => _FallbackStars(
              rating: widget.rating,
              onChanged: _select,
            ),
            RiveLoading() => const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          };
        },
      ),
    );
  }
}

class _FallbackStars extends StatelessWidget {
  const _FallbackStars({required this.rating, required this.onChanged});

  final int rating;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          IconButton(
            tooltip: '$star stars',
            onPressed: () => onChanged(star),
            icon: Icon(
              star <= rating ? Icons.star_outlined : Icons.star_outline,
              color: star <= rating ? c.brand : c.text3,
            ),
          ),
      ],
    );
  }
}
