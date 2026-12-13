import 'package:material_ui/material_ui.dart';

import '../../../../design/stitch_widgets.dart';
import '../../../../design/tokens.dart';

class AuthFeedbackBanner extends StatelessWidget {
  const AuthFeedbackBanner({
    super.key,
    required this.message,
    this.isSuccess = false,
  });

  final String message;
  final bool isSuccess;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final stateColor = isSuccess ? c.success : c.danger;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.s12),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: Radii.md,
        border: Border.all(color: stateColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isSuccess ? Icons.check_circle_outline : Icons.info_outline,
            size: 20,
            color: stateColor,
          ),
          const SizedBox(width: Space.s8),
          Expanded(
            child: Text(
              // Break long emails/codes at punctuation, not mid-word.
              allowBreaks(message),
              style: t.bodyMedium?.copyWith(color: c.text1),
            ),
          ),
        ],
      ),
    );
  }
}
