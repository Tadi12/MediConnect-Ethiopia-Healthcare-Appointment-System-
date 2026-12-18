import 'package:material_ui/material_ui.dart';

import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../domain/facility_application.dart';

String facilityApplicationDateLabel(DateTime? value) {
  if (value == null) return '-';
  final local = value.toLocal();
  final month = local.month.toString().padLeft(2, '0');
  final day = local.day.toString().padLeft(2, '0');
  return '${local.year}-$month-$day';
}

String facilityDocumentSizeLabel(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
  return '${(kb / 1024).toStringAsFixed(1)} MB';
}

void showFacilityApplicationMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 1500),
      ),
    );
}

class FacilityApplicationSection extends StatelessWidget {
  const FacilityApplicationSection({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return StitchCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: t.titleSmall),
          const SizedBox(height: Space.s12),
          child,
        ],
      ),
    );
  }
}

class FacilityApplicationKeyValueRow extends StatelessWidget {
  const FacilityApplicationKeyValueRow({
    super.key,
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
          ),
          const SizedBox(width: Space.s12),
          Expanded(
            child: Text(
              value,
              style: t.bodySmall?.copyWith(
                color: c.text1,
                fontFeatures: AppType.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FacilityApplicationStatusText extends StatelessWidget {
  const FacilityApplicationStatusText({
    super.key,
    required this.status,
    required this.isAm,
  });

  final FacilityApplicationStatus status;
  final bool isAm;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Text(
      facilityApplicationStatusLabel(status, isAm),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: t.labelMedium?.copyWith(
        color: c.text1,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class FacilityDocumentStatusText extends StatelessWidget {
  const FacilityDocumentStatusText({
    super.key,
    required this.status,
    required this.isAm,
  });

  final DocumentVerificationStatus status;
  final bool isAm;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Text(
      documentVerificationStatusLabel(status, isAm),
      style: t.labelMedium?.copyWith(color: c.text2),
    );
  }
}

String facilityApplicationVerificationProgress(
  FacilityApplication application,
  bool isAm,
) {
  final requiredCount = application.requiredDocumentCount;
  final verifiedCount = application.verifiedDocumentCount;
  if (requiredCount == null || verifiedCount == null) return '';
  return isAm
      ? 'የተረጋገጡ ሰነዶች $verifiedCount/$requiredCount'
      : '$verifiedCount of $requiredCount required documents verified';
}
