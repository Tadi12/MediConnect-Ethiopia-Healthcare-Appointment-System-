import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../domain/booking_models.dart';
import 'booking_bloc.dart';

class BookingsScreen extends StatelessWidget {
  const BookingsScreen({
    super.key,
    required this.onOpenTicket,
    required this.onCancelAppointment,
    required this.onRefresh,
  });

  final void Function(AppointmentItem appointment) onOpenTicket;
  final void Function(AppointmentItem appointment) onCancelAppointment;
  final VoidCallback onRefresh;

  Color _dotColor(AppColors c, String status) {
    switch (status) {
      case 'Confirmed':
      case 'Checked-In':
      case 'Completed':
        return c.success;
      case 'Pending':
      case 'Approved':
        return c.warning;
      default:
        return c.danger;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAm = context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final state = context.watch<BookingBloc>().state;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isAm ? 'የእኔ ቀጠሮዎች' : 'My appointments',
                    style: t.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: isAm ? 'አድስ' : 'Refresh',
                  onPressed: onRefresh,
                  icon: const Icon(Icons.refresh_outlined),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            if (state is BookingLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state is BookingFailure)
              AuthFeedbackBanner(message: state.message)
            else if (state is BookingLoaded) ...[
              if (state.feedback != null) ...[
                AuthFeedbackBanner(message: state.feedback!, isSuccess: true),
                const SizedBox(height: Space.s12),
              ],
              if (state.appointments.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(Space.s16),
                    child: Text(
                      isAm
                          ? 'እስካሁን ምንም ቀጠሮ የለም።'
                          : 'No appointments booked yet.',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ),
                )
              else
                ...state.appointments.map(
                  (appt) => Padding(
                    padding: const EdgeInsets.only(bottom: Space.s12),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.s16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _dotColor(c, appt.status),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: Space.s8),
                                Expanded(
                                  child: Text(
                                    appt.status,
                                    style: t.titleSmall,
                                  ),
                                ),
                                Text(
                                  appt.referenceCode,
                                  style: t.bodySmall?.copyWith(
                                    color: c.text3,
                                    fontFeatures: AppType.tabular,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: Space.s8),
                            Text(
                              '${appt.appointmentDate} · ${appt.startTime} - ${appt.endTime}',
                              style: t.bodyLarge?.copyWith(
                                fontFeatures: AppType.tabular,
                              ),
                            ),
                            if (appt.reasonForVisit != null) ...[
                              const SizedBox(height: Space.s4),
                              Text(
                                appt.reasonForVisit!,
                                style: t.bodyMedium?.copyWith(color: c.text2),
                              ),
                            ],
                            const SizedBox(height: Space.s12),
                            Wrap(
                              spacing: Space.s8,
                              runSpacing: Space.s8,
                              children: [
                                if (appt.status == 'Confirmed')
                                  FilledButton.icon(
                                    onPressed: () => onOpenTicket(appt),
                                    icon: const Icon(Icons.qr_code_outlined),
                                    label: Text(
                                      isAm ? 'QR ቲኬት' : 'View QR ticket',
                                    ),
                                  ),
                                if (appt.status == 'Pending' ||
                                    appt.status == 'Confirmed')
                                  OutlinedButton(
                                    onPressed: () => onCancelAppointment(appt),
                                    child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}
