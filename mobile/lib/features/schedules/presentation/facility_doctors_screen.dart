import 'package:material_ui/material_ui.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../data/doctor_management_api_client.dart';
import '../data/schedule_api_client.dart';
import 'doctor_schedule_screen.dart';

class FacilityDoctorsScreen extends StatefulWidget {
  const FacilityDoctorsScreen({
    super.key,
    required this.accessToken,
    required this.facilityId,
    required this.api,
    this.scheduleApi,
  });

  final String accessToken;
  final String facilityId;
  final DoctorManagementGateway api;
  final ScheduleGateway? scheduleApi;

  @override
  State<FacilityDoctorsScreen> createState() => _FacilityDoctorsScreenState();
}

class _FacilityDoctorsScreenState extends State<FacilityDoctorsScreen> {
  List<FacilityStaffItem> _staff = [];
  List<SpecializationItem> _specializations = [];
  final _searchController = TextEditingController();
  bool _loading = true;
  String? _feedback;
  bool _feedbackSuccess = false;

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
        _feedback = e.toString().replaceFirst('Exception: ', '');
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
                    decoration: const InputDecoration(
                      labelText: 'Doctor full name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedSpecId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Speciality'),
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
                    decoration: const InputDecoration(
                      labelText: 'Login email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Ethiopian phone (+251... or 09...)',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Initial password (min 8 chars)',
                      prefixIcon: Icon(Icons.lock_outline),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: licenseController,
                    decoration: const InputDecoration(
                      labelText: 'Medical license number',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: qualController,
                    decoration: const InputDecoration(
                      labelText: 'Qualification (optional)',
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: feeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Consultation fee (ETB)',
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
                                    double.tryParse(feeController.text.trim()) ??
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
                                sheetError =
                                    e.toString().replaceFirst('Exception: ', '');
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
    );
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
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Login email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Ethiopian phone (+251... or 09...)',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Initial password (min 8 chars)',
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
                                sheetError =
                                    e.toString().replaceFirst('Exception: ', '');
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
    );
  }

  Future<void> _toggleActive(FacilityStaffItem member) async {
    try {
      await widget.api.setStaffActive(
        accessToken: widget.accessToken,
        userId: member.userId,
        isActive: !member.isActive,
      );
      if (!mounted) return;
      setState(() {
        _feedback =
            '${member.fullName} is now ${!member.isActive ? "active" : "inactive"}.';
        _feedbackSuccess = true;
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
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
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Facility staff', style: t.headlineSmall),
                ),
                Semantics(
                  label: 'Refresh staff',
                  button: true,
                  child: IconButton(
                    tooltip: 'Refresh',
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: const InputDecoration(
                labelText: 'Search staff by name or email',
                prefixIcon: Icon(Icons.search_outlined),
              ),
            ),
            const SizedBox(height: Space.s12),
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
              child: _feedback != null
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
            const SizedBox(height: Space.s16),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_staff.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s16),
                  child: Text(
                    'No staff members registered in this facility yet.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ),
              )
            else
              for (final member in _staff)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.s12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(Space.s16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  member.fullName.isNotEmpty
                                      ? member.fullName
                                      : member.email,
                                  style: t.titleMedium,
                                ),
                              ),
                              Text(
                                member.isActive ? 'Active' : 'Inactive',
                                style: t.bodySmall?.copyWith(
                                  color: member.isActive ? c.success : c.text3,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: Space.s4),
                          Text(
                            '${member.role == "DOCTOR" ? "Doctor" : member.role == "CHECK_IN_STAFF" ? "Receptionist" : "Facility Admin"} · ${member.email}',
                            style: t.bodyMedium?.copyWith(color: c.text2),
                          ),
                          if (member.qualification != null) ...[
                            const SizedBox(height: Space.s4),
                            Text(
                              member.qualification!,
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                          ],
                          const SizedBox(height: Space.s12),
                          Wrap(
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              OutlinedButton(
                                onPressed: () => _toggleActive(member),
                                child: Text(
                                  member.isActive ? 'Deactivate' : 'Activate',
                                ),
                              ),
                              if (member.role == 'DOCTOR' &&
                                  member.doctorId != null)
                                OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => Scaffold(
                                          appBar: AppBar(
                                            title: Text(
                                              member.fullName.isNotEmpty
                                                  ? '${member.fullName} schedule'
                                                  : 'Doctor schedule',
                                            ),
                                          ),
                                          body: SafeArea(
                                            child: DoctorScheduleScreen(
                                              accessToken: widget.accessToken,
                                              doctorId: member.doctorId!,
                                              api: widget.scheduleApi ??
                                                  ScheduleApiClient(),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.schedule_outlined),
                                  label: const Text('Schedule'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
