import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../design/tokens.dart';
import '../../../facility_registration/domain/facility_application.dart';

Color applierStatusColor(AppColors colors, FacilityApplicationStatus? status) {
  switch (status) {
    case FacilityApplicationStatus.approved:
      return colors.success;
    case FacilityApplicationStatus.rejected:
      return colors.danger;
    case FacilityApplicationStatus.additionalInfoRequired:
      return colors.warning;
    case FacilityApplicationStatus.underReview:
      return colors.brand;
    case FacilityApplicationStatus.submitted:
      return colors.text2;
    case FacilityApplicationStatus.draft:
    case null:
      return colors.text3;
  }
}

class ApplierStatusChip extends StatelessWidget {
  const ApplierStatusChip({
    super.key,
    required this.status,
    this.isAm = false,
    this.lang,
  });

  final FacilityApplicationStatus? status;
  final bool isAm;
  final AppLanguage? lang;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final color = applierStatusColor(c, status);
    final s = AppStrings(lang ?? (isAm ? AppLanguage.am : AppLanguage.en));
    final label = status == null
        ? s.pick(
            en: 'Not Applied',
            am: 'አላመለከቱም',
            om: 'Hin iyyatamne',
            ti: 'ኣይተመልከተን',
          )
        : facilityApplicationStatusLabel(status!, s);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s12,
        vertical: Space.s4,
      ),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: Radii.md,
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: Space.s8),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelMedium?.copyWith(color: c.text1),
            ),
          ),
        ],
      ),
    );
  }
}
