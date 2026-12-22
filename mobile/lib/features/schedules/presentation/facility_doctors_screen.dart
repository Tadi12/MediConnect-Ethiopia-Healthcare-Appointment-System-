import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../data/doctor_management_api_client.dart';
import '../data/schedule_api_client.dart';
import 'doctor_schedule_screen.dart';
import '../../../../core/utils/error_message.dart';

class FacilityDoctorsScreen extends StatefulWidget {
  const FacilityDoctorsScreen({
    super.key,
    required this.accessToken,
    required this.facilityId,
    required this.api,
    this.scheduleApi,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final String facilityId;
  final DoctorManagementGateway api;
  final ScheduleGateway? scheduleApi;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<FacilityDoctorsScreen> createState() => _FacilityDoctorsScreenState();
}

class _FacilityDoctorsScreenState extends State<FacilityDoctorsScreen> {
  List<FacilityStaffItem> _staff = [];
  List<SpecializationItem> _specializations = [];
  final _searchController = TextEditingController();
  bool _loading = true;
  final Set<String> _updatingIds = <String>{};
  String? _feedback;
  bool _feedbackSuccess = false;
  String _roleFilter = 'ALL';

  List<FacilityStaffItem> get _filteredStaff {
    if (_roleFilter == 'ALL') return _staff;
    return _staff.where((member) => member.role == _roleFilter).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      final results = await Future.wait([
        widget.api.listFacilityStaff(
          accessToken: widget.accessToken,
          query: _searchController.text,
        ),
        widget.api.listSpecializations(),
      ]);
      if (!mounted) return;
      setState(() {
        _staff = results[0] as List<FacilityStaffItem>;
        _specializations = results[1] as List<SpecializationItem>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = errorMessageOf(e);
        _feedbackSuccess = false;
      });
    }
  }

  void _openCreateDoctorSheet() {
    if (_specializations.isEmpty) {
      setState(() {
        _feedback = 'Specializations could not be loaded. Refresh first.';
        _feedbackSuccess = false;
      });
      return;
    }

    final nameController = TextEditingController();
    final emailController = TextEditingController();
    final phoneController = TextEditingController();
    final passwordController = TextEditingController();
    final qualController = TextEditingController();
    final licenseController = TextEditingController();
    final feeController = TextEditingController(text: '500');
    String selectedSpecId = _specializations.first.specializationId;
    bool submitting = false;
    String? sheetError;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = Theme.of(ctx).textTheme;
          final c = ctx.colors;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              0,
              Space.s16,
              Space.s16 +
                  MediaQuery.viewPaddingOf(ctx).bottom +
                  MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Add doctor account', style: t.titleLarge),
                  const SizedBox(height: Space.s4),
                  Text(
                    'Create login credentials and assign specialty.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                  if (sheetError != null) ...[
                    const SizedBox(height: Space.s12),
                    AuthFeedbackBanner(message: sheetError!),
                  ],
                  const SizedBox(height: Space.s16),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Doctor full name'),
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedSpecId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: appStringsOf(context).t('Speciality')),
                    items: _specializations
                        .map(
                          (sp) => DropdownMenuItem(
                            value: sp.specializationId,
                            child: Text(sp.nameEn),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setSheetState(() => selectedSpecId = v);
                    },
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Login email'),
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Ethiopian phone (+251... or 09...)'),
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Initial password (min 8 chars)'),
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: licenseController,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Medical license number'),
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: qualController,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Qualification (optional)'),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: feeController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Consultation fee (ETB)'),
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setSheetState(() {
                              submitting = true;
                              sheetError = null;
                            });
                            try {
                              await widget.api.createDoctorAccount(
                                accessToken: widget.accessToken,
                                facilityId: widget.facilityId,
                                specializationId: selectedSpecId,
                                fullName: nameController.text.trim(),
                                email: emailController.text.trim(),
                                phone: phoneController.text.trim(),
                                password: passwordController.text,
                                licenseNumber: licenseController.text.trim(),
                                qualification: qualController.text.trim(),
                                consultationFeeEtb:
                                    double.tryParse(
                                      feeController.text.trim(),
                                    ) ??
                                    0,
                              );
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              setState(() {
                                _feedback =
                                    'Created doctor account for ${nameController.text.trim()}.';
                                _feedbackSuccess = true;
                              });
                              _load();
                            } catch (e) {
                              setSheetState(() {
                                submitting = false;
                                sheetError = errorMessageOf(e);
                              });
                            }
                          },
                    child: submitting
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.onBrand,
                            ),
                          )
                        : const Text('Create doctor & credentials'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      for (final controller in [
        nameController,
        emailController,
        phoneController,
        passwordController,
        qualController,
        licenseController,
        feeController,
      ]) {
        controller.dispose();
      }
    });
  }

  void _openCreateReceptionistSheet() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool submitting = false;
    String? sheetError;

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = Theme.of(ctx).textTheme;
          final c = ctx.colors;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              0,
              Space.s16,
              Space.s16 +
                  MediaQuery.viewPaddingOf(ctx).bottom +
                  MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Add receptionist account', style: t.titleLarge),
                  const SizedBox(height: Space.s4),
                  Text(
                    'Create check-in desk credentials for your facility.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                  if (sheetError != null) ...[
                    const SizedBox(height: Space.s12),
                    AuthFeedbackBanner(message: sheetError!),
                  ],
                  const SizedBox(height: Space.s16),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Full name'),
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Login email'),
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Ethiopian phone (+251... or 09...)'),
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Initial password (min 8 chars)'),
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: submitting
                        ? null
                        : () async {
                            setSheetState(() {
                              submitting = true;
                              sheetError = null;
                            });
                            try {
                              await widget.api.createReceptionistAccount(
                                accessToken: widget.accessToken,
                                facilityId: widget.facilityId,
                                fullName: nameCtrl.text.trim(),
                                email: emailCtrl.text.trim(),
                                phone: phoneCtrl.text.trim(),
                                password: passCtrl.text,
                              );
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              setState(() {
                                _feedback =
                                    'Created receptionist account for ${nameCtrl.text.trim()}.';
                                _feedbackSuccess = true;
                              });
                              _load();
                            } catch (e) {
                              setSheetState(() {
                                submitting = false;
                                sheetError = errorMessageOf(e);
                              });
                            }
                          },
                    child: submitting
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.onBrand,
                            ),
                          )
                        : const Text('Create receptionist'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(() {
      for (final controller in [nameCtrl, emailCtrl, phoneCtrl, passCtrl]) {
        controller.dispose();
      }
    });
  }

  Future<void> _toggleActive(FacilityStaffItem member) async {
    if (_updatingIds.contains(member.userId)) return;
    setState(() => _updatingIds.add(member.userId));
    try {
      await widget.api.setStaffActive(
        accessToken: widget.accessToken,
        userId: member.userId,
        isActive: !member.isActive,
      );
      if (!mounted) return;
      setState(() {
        _updatingIds.remove(member.userId);
        _feedback =
            '${member.fullName} is now ${!member.isActive ? "active" : "inactive"}.';
        _feedbackSuccess = true;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _updatingIds.remove(member.userId);
        _feedback = errorMessageOf(e);
        _feedbackSuccess = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 800;
        final edge = wide ? Space.s24 : Space.s16;
        final doctors = _staff
            .where((member) => member.role == 'DOCTOR')
            .length;
        final receptionists = _staff
            .where((member) => member.role == 'CHECK_IN_STAFF')
            .length;
        final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
        final active = _staff.where((member) => member.isActive).length;
        final members = _filteredStaff;
        return MediConnectTealPage(
          header: MediConnectTealHeader(
            title: s.t('Staff management'),
            subtitle: s.pick(
              en: 'Manage doctor and front-desk accounts for your facility.',
              am: 'ለተቋምዎ የዶክተሮች እና የአቀባበል አካውንቶችን ያስተዳድሩ።',
              om: 'Herrega doktoraa fi simannaa dhaabbata keessanii bulchaa.',
              ti: 'ኣካውንታት ሓኪምን ኣቀባበላን ትካልኩም ኣመሓድሩ።',
            ),
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
            actions: [
              StitchIconButton(
                tooltip: s.t('Refresh'),
                onPressed: _loading ? null : _load,
                icon: Icons.refresh_outlined,
                onTeal: true,
                visualSize: 40,
                iconSize: 20,
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Padding(
                padding: EdgeInsets.all(edge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                const SizedBox(height: Space.s20),
                LayoutBuilder(
                  builder: (context, metricBox) {
                    final cols = metricBox.maxWidth >= 600
                        ? 4
                        : metricBox.maxWidth >= 260
                        ? 2
                        : 1;
                    final itemWidth =
                        (metricBox.maxWidth - Space.s12 * (cols - 1)) / cols;
                    return Wrap(
                      spacing: Space.s12,
                      runSpacing: Space.s12,
                      children: [
                        SizedBox(
                          width: itemWidth,
                          child: _metric(
                            context,
                            'Team members',
                            _staff.length.toString(),
                            Icons.groups_outlined,
                          ),
                        ),
                        SizedBox(
                          width: itemWidth,
                          child: _metric(
                            context,
                            'Doctors',
                            doctors.toString(),
                            Icons.medical_services_outlined,
                          ),
                        ),
                        SizedBox(
                          width: itemWidth,
                          child: _metric(
                            context,
                            'Receptionists',
                            receptionists.toString(),
                            Icons.badge_outlined,
                          ),
                        ),
                        SizedBox(
                          width: itemWidth,
                          child: _metric(
                            context,
                            'Active accounts',
                            '$active / ${_staff.length}',
                            Icons.verified_user_outlined,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: Space.s20),
                Wrap(
                  spacing: Space.s8,
                  runSpacing: Space.s8,
                  children: [
                    FilledButton.icon(
                      onPressed: _openCreateDoctorSheet,
                      icon: const Icon(Icons.person_add_outlined),
                      label: const Text('Add doctor'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _openCreateReceptionistSheet,
                      icon: const Icon(Icons.badge_outlined),
                      label: const Text('Add receptionist'),
                    ),
                  ],
                ),
                AnimatedSwitcher(
                  duration: AppMotion.fast,
                  switchInCurve: AppMotion.ease,
                  switchOutCurve: AppMotion.ease,
                  child:
                      _feedback != null &&
                          (_feedbackSuccess || _staff.isNotEmpty)
                      ? Padding(
                          key: ValueKey(_feedback),
                          padding: const EdgeInsets.only(top: Space.s12),
                          child: AuthFeedbackBanner(
                            message: _feedback!,
                            isSuccess: _feedbackSuccess,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                const SizedBox(height: Space.s20),
                Row(
                  children: [
                    Expanded(child: Text('Facility team', style: t.titleLarge)),
                    Text(
                      '${members.length} shown',
                      style: t.bodySmall?.copyWith(
                        color: c.text2,
                        fontFeatures: AppType.tabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s12),
                if (wide)
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onSubmitted: (_) => _load(),
                          decoration: InputDecoration(
                            labelText: appStringsOf(context).t('Search by name or email'),
                            prefixIcon: Icon(Icons.search_outlined),
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.s16),
                      _roleFilters(context),
                    ],
                  )
                else ...[
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _load(),
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Search by name or email'),
                      prefixIcon: Icon(Icons.search_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  _roleFilters(context),
                ],
                const SizedBox(height: Space.s12),
                if (_loading)
                  const Column(
                    children: [
                      StitchSkeletonCard(height: 132),
                      SizedBox(height: Space.s12),
                      StitchSkeletonCard(height: 132),
                      SizedBox(height: Space.s12),
                      StitchSkeletonCard(height: 132),
                    ],
                  )
                else if (_feedback != null && _staff.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.s20),
                      child: Column(
                        children: [
                          Text(
                            'Staff list could not be loaded',
                            style: t.titleMedium,
                          ),
                          const SizedBox(height: Space.s4),
                          Text(
                            _feedback!,
                            textAlign: TextAlign.center,
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          const SizedBox(height: Space.s12),
                          OutlinedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh_outlined),
                            label: const Text('Try again'),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (members.isEmpty)
                  StitchEmptyState(
                    icon: _staff.isEmpty
                        ? Icons.groups_outlined
                        : Icons.search_off_outlined,
                    title: _staff.isEmpty
                        ? s.pick(
                            en: 'No staff accounts yet',
                            am: 'እስካሁን ምንም የሰራተኛ አካውንት የለም',
                            om: 'Hanga ammaatti herregni hojjetaa hin jiru',
                            ti: 'ክሳብ ሕጂ ኣካውንት ሰራሕተኛ የለን',
                          )
                        : s.pick(
                            en: 'No matching team members',
                            am: 'የሚመሳሰል የቡድን አባል የለም',
                            om: 'Miseensi garee walsimu hin jiru',
                            ti: 'ዝሰማማዕ ኣባል ጋንታ የለን',
                          ),
                    subtitle: _staff.isEmpty
                        ? s.pick(
                            en: 'Add a doctor or receptionist to get started.',
                            am: 'ለመጀመር ዶክተር ወይም አቀባበል ያክሉ።',
                            om: 'Jalqabuuf doktora ykn simataa dabalaa.',
                            ti: 'ንምጅማር ሓኪም ወይ ኣቀባበላ ወስኹ።',
                          )
                        : s.pick(
                            en: 'Try a different search or role filter.',
                            am: 'ሌላ ፍለጋ ወይም የሥራ ድርሻ ማጣሪያ ይሞክሩ።',
                            om: 'Barbaacha ykn calaltuu gahee biraa yaalaa.',
                            ti: 'ካልእ ምድላይ ወይ መጽረዪ ተራ ፈትኑ።',
                          ),
                  )
                else if (wide)
                  _staffTable(context, members)
                else
                  for (final member in members) ...[
                    _staffCard(context, member),
                    const SizedBox(height: Space.s8),
                  ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _metric(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: Radii.md,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s12,
          vertical: Space.s12,
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: c.brand),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: t.titleMedium?.copyWith(
                      fontFeatures: AppType.tabular,
                    ),
                  ),
                  Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _roleFilters(BuildContext context) {
    final c = context.colors;
    final options = <(String, String)>[
      ('ALL', 'All'),
      ('DOCTOR', 'Doctors'),
      ('CHECK_IN_STAFF', 'Receptionists'),
      if (_staff.any((member) => member.role == 'FACILITY_ADMIN'))
        ('FACILITY_ADMIN', 'Admins'),
    ];
    return Wrap(
      spacing: Space.s8,
      children: [
        for (final item in options)
          ChoiceChip(
            label: Text(item.$2),
            selected: _roleFilter == item.$1,
            onSelected: (_) => setState(() => _roleFilter = item.$1),
            selectedColor: c.brand,
            backgroundColor: c.surface1,
            showCheckmark: false,
            shape: const StadiumBorder(),
            side: BorderSide(
              color: _roleFilter == item.$1 ? c.brand : c.borderSubtle,
            ),
            labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: _roleFilter == item.$1 ? c.onBrand : c.text1,
            ),
          ),
      ],
    );
  }

  Widget _staffCard(BuildContext context, FacilityStaffItem member) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StitchAvatar(
                  name: member.fullName.isNotEmpty
                      ? member.fullName
                      : member.email,
                  size: 44,
                ),
                const SizedBox(width: Space.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.fullName.isNotEmpty
                            ? member.fullName
                            : member.email,
                        style: t.titleMedium,
                      ),
                      const SizedBox(height: Space.s4),
                      Text(
                        _roleLabel(member.role),
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s8),
                _activeLabel(context, member.isActive),
              ],
            ),
            const SizedBox(height: Space.s12),
            Text(allowBreaks(member.email), style: t.bodyMedium),
            if (member.phoneE164.isNotEmpty) ...[
              const SizedBox(height: Space.s4),
              Text(
                member.phoneE164,
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
            ],
            if (member.qualification != null ||
                member.licenseNumber != null) ...[
              const SizedBox(height: Space.s4),
              Text(
                [member.qualification, member.licenseNumber]
                    .whereType<String>()
                    .where((value) => value.isNotEmpty)
                    .join(' · '),
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
            ],
            const SizedBox(height: Space.s12),
            _memberActions(context, member),
          ],
        ),
      ),
    );
  }

  Widget _staffTable(BuildContext context, List<FacilityStaffItem> members) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 22,
          columns: const [
            DataColumn(label: Text('TEAM MEMBER')),
            DataColumn(label: Text('ROLE')),
            DataColumn(label: Text('CONTACT')),
            DataColumn(label: Text('CREDENTIALS')),
            DataColumn(label: Text('STATUS')),
            DataColumn(label: Text('ACTIONS')),
          ],
          rows: members
              .map(
                (member) => DataRow(
                  cells: [
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StitchAvatar(
                            name: member.fullName.isNotEmpty
                                ? member.fullName
                                : member.email,
                            size: 36,
                          ),
                          const SizedBox(width: Space.s8),
                          Text(
                            member.fullName.isNotEmpty
                                ? member.fullName
                                : member.email,
                            style: t.titleSmall,
                          ),
                        ],
                      ),
                    ),
                    DataCell(Text(_roleLabel(member.role))),
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(member.email),
                          if (member.phoneE164.isNotEmpty)
                            Text(
                              member.phoneE164,
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                        ],
                      ),
                    ),
                    DataCell(
                      Text(
                        [member.qualification, member.licenseNumber]
                            .whereType<String>()
                            .where((value) => value.isNotEmpty)
                            .join(' · '),
                        style: t.bodySmall,
                      ),
                    ),
                    DataCell(_activeLabel(context, member.isActive)),
                    DataCell(_memberActions(context, member)),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Widget _activeLabel(BuildContext context, bool active) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          active ? Icons.circle : Icons.circle_outlined,
          size: 9,
          color: active ? c.success : c.text3,
        ),
        const SizedBox(width: Space.s4),
        Text(
          active ? 'Active' : 'Inactive',
          style: t.bodySmall?.copyWith(color: active ? c.success : c.text2),
        ),
      ],
    );
  }

  Widget _memberActions(BuildContext context, FacilityStaffItem member) {
    if (member.role == 'FACILITY_ADMIN') {
      return const Text('Admin account');
    }
    final updating = _updatingIds.contains(member.userId);
    return Wrap(
      spacing: Space.s4,
      runSpacing: Space.s4,
      children: [
        OutlinedButton(
          onPressed: updating ? null : () => _toggleActive(member),
          child: updating
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(member.isActive ? 'Deactivate' : 'Activate'),
        ),
        if (member.role == 'DOCTOR' && member.doctorId != null)
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: SafeArea(
                    top: false,
                    child: DoctorScheduleScreen(
                      accessToken: widget.accessToken,
                      doctorId: member.doctorId!,
                      api: widget.scheduleApi ?? ScheduleApiClient(),
                      managementApi: widget.api,
                      loadOwnProfile: false,
                      allowSlotToggle: false,
                      title: member.fullName.isNotEmpty
                          ? '${member.fullName} schedule'
                          : 'Doctor schedule',
                      onBack: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
              ),
            ),
            icon: const Icon(Icons.schedule_outlined),
            label: const Text('Schedule'),
          ),
      ],
    );
  }

  String _roleLabel(String role) => switch (role) {
    'DOCTOR' => 'Doctor',
    'CHECK_IN_STAFF' => 'Receptionist',
    'FACILITY_ADMIN' => 'Facility admin',
    _ => 'Staff member',
  };
}
