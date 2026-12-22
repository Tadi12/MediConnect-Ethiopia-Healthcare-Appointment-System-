import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';

import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../data/appointment_actions_api_client.dart';
import '../data/booking_api_client.dart';
import '../domain/booking_models.dart';
import '../../../core/utils/error_message.dart';
import '../../../core/utils/ethiopian_calendar.dart';

class ConsultationCompletionScreen extends StatefulWidget {
  const ConsultationCompletionScreen({
    super.key,
    required this.accessToken,
    required this.api,
    this.consultationApi,
    required this.appointment,
  });

  final String accessToken;
  final BookingGateway api;
  final DoctorConsultationGateway? consultationApi;
  final AppointmentItem appointment;

  @override
  State<ConsultationCompletionScreen> createState() =>
      _ConsultationCompletionScreenState();
}

class _ConsultationCompletionScreenState
    extends State<ConsultationCompletionScreen> {
  late final TextEditingController _summaryController;
  String _followUp = 'NONE';
  String? _busyAction;
  bool get _busy => _busyAction != null;
  String? _error;

  @override
  void initState() {
    super.initState();
    _summaryController = TextEditingController(
      text: widget.appointment.consultationSummary ?? '',
    );
    _followUp = widget.appointment.followUpRecommendation ?? 'NONE';
  }

  @override
  void dispose() {
    _summaryController.dispose();
    super.dispose();
  }

  String _time(String raw) => formatEthiopianTime(raw);

  String get _patientMeta {
    final bits = <String>[];
    final gender = widget.appointment.patientGender;
    final age = widget.appointment.patientAge;
    if (gender != null && gender.isNotEmpty) bits.add(gender);
    if (age != null) bits.add('$age yrs');
    if (widget.appointment.patientPhone?.isNotEmpty == true) {
      bits.add(widget.appointment.patientPhone!);
    }
    return bits.isEmpty ? 'Appointment patient' : bits.join(' · ');
  }

  Future<void> _completeConsultation() async {
    final summary = _summaryController.text.trim();
    if (summary.length < 3) {
      setState(() => _error = 'Add a consultation summary before completing.');
      return;
    }
    setState(() {
      _busyAction = 'complete';
      _error = null;
    });
    try {
      if (widget.consultationApi != null) {
        await widget.consultationApi!.completeDoctorConsultation(
          accessToken: widget.accessToken,
          appointmentId: widget.appointment.appointmentId,
          consultationSummary: summary,
          followUpRecommendation: _followUp,
        );
      } else {
        await widget.api.updateStatus(
          accessToken: widget.accessToken,
          appointmentId: widget.appointment.appointmentId,
          status: 'Completed',
          consultationSummary: summary,
          followUpRecommendation: _followUp,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyAction = null;
        _error = errorMessageOf(error);
      });
    }
  }

  Future<void> _markNoShow() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mark patient as no-show?'),
        content: const Text('This will close the appointment as missed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep appointment'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Mark no-show'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busyAction = 'noShow';
      _error = null;
    });
    try {
      await widget.api.updateStatus(
        accessToken: widget.accessToken,
        appointmentId: widget.appointment.appointmentId,
        status: 'Missed',
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busyAction = null;
        _error = errorMessageOf(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    final appointment = widget.appointment;

    return Scaffold(
      body: SafeArea(
        top: false,
        child: MediConnectTealPage(
          header: MediConnectTealHeader(
            centerTitle: true,
            title: 'Consultation',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s16,
                  Space.s20,
                  Space.s16,
                  Space.s24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
            StitchCard(
              child: Row(
                children: [
                  StitchAvatar(
                    name: appointment.patientName ?? 'Patient',
                    size: 52,
                  ),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          appointment.patientName ?? 'Patient',
                          style: text.titleLarge,
                        ),
                        const SizedBox(height: Space.s4),
                        Text(
                          _patientMeta,
                          style: text.bodySmall?.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
                  StitchStatusBadge.forStatus(appointment.status),
                ],
              ),
            ),
            const SizedBox(height: Space.s16),
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Scheduled Slot', style: text.titleMedium),
                  const SizedBox(height: Space.s8),
                  _InfoLine(
                    icon: Icons.calendar_today_outlined,
                    label: 'Today · ${_time(appointment.startTime)}',
                  ),
                  const SizedBox(height: Space.s8),
                  _InfoLine(
                    icon: Icons.confirmation_number_outlined,
                    label: appointment.referenceCode,
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s16),
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Reported Reason', style: text.titleMedium),
                  const SizedBox(height: Space.s8),
                  Text(
                    appointment.reasonForVisit?.isNotEmpty == true
                        ? appointment.reasonForVisit!
                        : 'No reason was provided when the appointment was booked.',
                    style: text.bodyMedium?.copyWith(color: colors.text2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s16),
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Consultation Summary', style: text.titleMedium),
                  const SizedBox(height: Space.s8),
                  TextField(
                    controller: _summaryController,
                    enabled: !_busy,
                    minLines: 5,
                    maxLines: 8,
                    maxLength: 5000,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText:
                          'Document findings, care provided, and next steps',
                      alignLabelWithHint: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s16),
            StitchCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Follow-up Recommendation', style: text.titleMedium),
                  const SizedBox(height: Space.s8),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _followUp,
                    decoration: InputDecoration(
                      labelText: appStringsOf(context).t('Recommended follow-up'),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'NONE', child: Text('None')),
                      DropdownMenuItem(
                        value: '2_WEEKS',
                        child: Text('2 Weeks'),
                      ),
                      DropdownMenuItem(
                        value: '1_MONTH',
                        child: Text('1 Month'),
                      ),
                    ],
                    onChanged: _busy
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _followUp = value);
                            }
                          },
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: Space.s12),
              AuthFeedbackBanner(message: _error!, isSuccess: false),
            ],
            const SizedBox(height: Space.s20),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _busy ? null : _completeConsultation,
                icon: _busyAction == 'complete'
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.task_alt_rounded),
                label: const Text('Complete Consultation'),
              ),
            ),
            const SizedBox(height: Space.s8),
            OutlinedButton(
              onPressed: _busy ? null : _markNoShow,
              child: _busyAction == 'noShow'
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Mark No-Show'),
            ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Icon(icon, size: 18, color: colors.brand),
        const SizedBox(width: Space.s8),
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
