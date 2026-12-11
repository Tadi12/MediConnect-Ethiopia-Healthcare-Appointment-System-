import 'package:material_ui/material_ui.dart';
import 'tokens.dart';

class MediConnectLogo extends StatelessWidget {
  const MediConnectLogo({
    super.key,
    this.size = 32,
    this.borderRadius = Radii.sm,
  });

  final double size;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.asset(
        'assets/images/mediconnect_logo.png',
        width: size,
        height: size,
        filterQuality: FilterQuality.high,
        semanticLabel: 'MediConnect logo',
      ),
    );
  }
}
