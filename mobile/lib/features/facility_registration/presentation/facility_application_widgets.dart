import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/services/app_services.dart';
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
    this.isAm = false,
    this.lang,
  });

  final FacilityApplicationStatus status;
  final bool isAm;
  final AppLanguage? lang;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    AppLanguage resolved = lang ?? (isAm ? AppLanguage.am : AppLanguage.en);
    if (lang == null && !isAm) {
      try {
        resolved = context.watch<AppSettingsCubit>().state.language;
      } catch (_) {}
    }
    return Text(
      facilityApplicationStatusLabel(status, resolved),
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
    this.isAm = false,
    this.lang,
  });

  final DocumentVerificationStatus status;
  final bool isAm;
  final AppLanguage? lang;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    AppLanguage resolved = lang ?? (isAm ? AppLanguage.am : AppLanguage.en);
    if (lang == null && !isAm) {
      try {
        resolved = context.watch<AppSettingsCubit>().state.language;
      } catch (_) {}
    }
    return Text(
      documentVerificationStatusLabel(status, resolved),
      style: t.labelMedium?.copyWith(color: c.text2),
    );
  }
}

String facilityApplicationVerificationProgress(
  FacilityApplication application,
  Object langOrBool,
) {
  final requiredCount = application.requiredDocumentCount;
  final verifiedCount = application.verifiedDocumentCount;
  if (requiredCount == null || verifiedCount == null) return '';
  final s = langOrBool is AppStrings
      ? langOrBool
      : langOrBool is AppLanguage
      ? AppStrings(langOrBool)
      : AppStrings(langOrBool == true ? AppLanguage.am : AppLanguage.en);
  return s.pick(
    en: '$verifiedCount of $requiredCount required documents verified',
    am: 'የተረጋገጡ ሰነዶች $verifiedCount/$requiredCount',
    om: 'Sanadoota barbaachisan $requiredCount keessaa $verifiedCount mirkanaa\'aniiru',
    ti: 'ካብ $requiredCount ዘድልዩ ሰነዳት $verifiedCount ተረጋጊጾም',
  );
}
