import 'package:material_ui/material_ui.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../data/doctor_management_api_client.dart';
import '../data/schedule_api_client.dart';

class DoctorScheduleScreen extends StatefulWidget {
  const DoctorScheduleScreen({
    super.key,
    required this.accessToken,
    required this.doctorId,
    required this.api,
    this.managementApi,
  });

  final String accessToken;
  final String doctorId;
  final ScheduleGateway api;
  final DoctorManagementGateway? managementApi;

  @override
  State<DoctorScheduleScreen> createState() => _DoctorScheduleScreenState();
}

class _DoctorScheduleScreenState extends State<DoctorScheduleScreen> {
  int _dayOfWeek = 1;
  int _slotDurationMin = 30;
  final _startController = TextEditingController(text: '09:00');
  final _endController = TextEditingController(text: '17:00');
  final _exceptionDateController = TextEditingController(text: '2026-12-15');
  final _reasonController = TextEditingController();
  bool _busy = false;
  String? _resolvedDoctorId;
  List<DoctorScheduleBlock> _existingBlocks = const [];
  String? _feedback;
  bool _feedbackSuccess = false;

  @override
  void initState() {
    super.initState();
    _resolvedDoctorId = widget.doctorId;
    if (widget.managementApi != null) {
      _loadDoctorProfile();
    }
  }

  Future<void> _loadDoctorProfile() async {
    try {
      final profile = await widget.managementApi!
          .getMyProfile(accessToken: widget.accessToken);
      if (!mounted) return;
      setState(() {
        _resolvedDoctorId = profile.doctorId;
        _existingBlocks = profile.schedules;
      });
    } catch (_) {}
  }

  static const _dayNames = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  @override
  void dispose() {
    _startController.dispose();
    _endController.dispose();
    _exceptionDateController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _saveSchedule() async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      await widget.api.saveWeeklySchedule(
        accessToken: widget.accessToken,
        doctorId: _resolvedDoctorId ?? widget.doctorId,
        dayOfWeek: _dayOfWeek,
        startTime: _startController.text.trim(),
        endTime: _endController.text.trim(),
        slotDurationMin: _slotDurationMin,
      );
      if (!mounted) return;
      setState(() {
        _feedback = 'Weekly schedule saved for ${_dayNames[_dayOfWeek]}.';
        _feedbackSuccess = true;
      });
      if (widget.managementApi != null) {
        _loadDoctorProfile();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addException() async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    try {
      final triage = await widget.api.addScheduleException(
        accessToken: widget.accessToken,
        doctorId: _resolvedDoctorId ?? widget.doctorId,
        exceptionDate: _exceptionDateController.text.trim(),
        isAvailable: false,
        reason: _reasonController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _feedback = triage
            ? 'Leave recorded. Existing bookings on this date need rescheduling.'
            : 'Leave exception recorded.';
        _feedbackSuccess = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = e.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 600;
        final edge = isWide ? Space.s24 : Space.s16;
        return SingleChildScrollView(
          padding: EdgeInsets.all(edge),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - edge * 2)
                  .clamp(0.0, double.infinity),
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Schedule & leave exceptions', style: t.headlineSmall),
                  if (_existingBlocks.isNotEmpty) ...[
                    const SizedBox(height: Space.s12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.s16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Saved weekly free slots', style: t.titleSmall),
                            const SizedBox(height: Space.s8),
                            for (final block in _existingBlocks)
                              Padding(
                                padding: const EdgeInsets.only(bottom: Space.s4),
                                child: Text(
                                  '${_dayNames[block.dayOfWeek]}: ${block.startTime} - ${block.endTime} (${block.slotDurationMin} min)',
                                  style: t.bodyMedium?.copyWith(
                                    fontFeatures: AppType.tabular,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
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
                  const SizedBox(height: Space.s20),
                  Text('Add weekly working block', style: t.titleMedium),
                  const SizedBox(height: Space.s12),
                  DropdownButtonFormField<int>(
                    initialValue: _dayOfWeek,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Day of week'),
                    items: List.generate(
                      7,
                      (i) =>
                          DropdownMenuItem(value: i, child: Text(_dayNames[i])),
                    ),
                    onChanged: (v) {
                      if (v != null) setState(() => _dayOfWeek = v);
                    },
                  ),
                  const SizedBox(height: Space.s12),
                  if (isWide)
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _startController,
                            decoration: const InputDecoration(
                                labelText: 'Start time (HH:MM)'),
                          ),
                        ),
                        const SizedBox(width: Space.s12),
                        Expanded(
                          child: TextField(
                            controller: _endController,
                            decoration: const InputDecoration(
                                labelText: 'End time (HH:MM)'),
                          ),
                        ),
                      ],
                    )
                  else ...[
                    TextField(
                      controller: _startController,
                      decoration: const InputDecoration(
                          labelText: 'Start time (HH:MM)'),
                    ),
                    const SizedBox(height: Space.s12),
                    TextField(
                      controller: _endController,
                      decoration:
                          const InputDecoration(labelText: 'End time (HH:MM)'),
                    ),
                  ],
                  const SizedBox(height: Space.s12),
                  DropdownButtonFormField<int>(
                    initialValue: _slotDurationMin,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Slot duration'),
                    items: const [
                      DropdownMenuItem(value: 15, child: Text('15 minutes')),
                      DropdownMenuItem(value: 20, child: Text('20 minutes')),
                      DropdownMenuItem(value: 30, child: Text('30 minutes')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _slotDurationMin = v);
                    },
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: _busy ? null : _saveSchedule,
                    child: _busy
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: c.onBrand,
                            ),
                          )
                        : const Text('Save weekly schedule'),
                  ),
                  const SizedBox(height: Space.s24),
                  Text('Log leave or holiday exception', style: t.titleMedium),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: _exceptionDateController,
                    decoration: const InputDecoration(
                      labelText: 'Exception date (YYYY-MM-DD)',
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: _reasonController,
                    decoration:
                        const InputDecoration(labelText: 'Reason (optional)'),
                  ),
                  const SizedBox(height: Space.s16),
                  OutlinedButton(
                    onPressed: _busy ? null : _addException,
                    child: const Text('Record unavailable date'),
                  ),
                ],
              ),
            ),
          );
      },
    );
  }
}
