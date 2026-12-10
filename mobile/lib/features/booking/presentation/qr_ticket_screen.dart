import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import '../domain/booking_models.dart';

class QrTicketScreen extends StatelessWidget {
  const QrTicketScreen({
    super.key,
    required this.appointment,
    this.qrToken,
  });

  final AppointmentItem appointment;
  final String? qrToken;

  @override
  Widget build(BuildContext context) {
    bool isAm = false;
    try {
      isAm = context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
    } catch (_) {
      isAm = false;
    }
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final shortRef = appointment.referenceCode;
    final resolvedToken =
        qrToken ?? appointment.qrTokenHash ?? appointment.referenceCode;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAm ? 'የQR ቀጠሮ ቲኬት' : 'QR Appointment Ticket'),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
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
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(Space.s20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const MediConnectLogo(
                                    size: 32,
                                    borderRadius: Radii.sm,
                                  ),
                                  const SizedBox(width: Space.s8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'MediConnect Ethiopia',
                                          style: t.titleSmall,
                                        ),
                                        Text(
                                          appointment.facilityName ?? 'Facility',
                                          style: t.bodySmall
                                              ?.copyWith(color: c.text2),
                                        ),
                                        const SizedBox(height: Space.s8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: Space.s8,
                                            vertical: Space.s4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.surface1,
                                            borderRadius: Radii.sm,
                                            border: Border.all(color: c.success),
                                          ),
                                          child: Text(
                                            appointment.status,
                                            style: t.labelSmall
                                                ?.copyWith(color: c.success),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: Space.s20),
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.all(Space.s16),
                                  decoration: BoxDecoration(
                                    color: c.bg,
                                    borderRadius: Radii.lg,
                                    border: Border.all(color: c.borderSubtle),
                                  ),
                                  child: QrImageView(
                                    data: resolvedToken,
                                    version: QrVersions.auto,
                                    size: 200,
                                    backgroundColor: c.bg,
                                  ),
                                ),
                              ),
                              const SizedBox(height: Space.s12),
                              Text(
                                isAm
                                    ? 'በመቀበያ ክፍል ይህን ኮድ ያሳዩ'
                                    : 'Show this code at reception',
                                style: t.bodySmall?.copyWith(color: c.text2),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                shortRef,
                                style: t.titleSmall?.copyWith(
                                  fontFeatures: AppType.tabular,
                                  color: c.brand,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: Space.s16),
                              Divider(color: c.borderSubtle),
                              const SizedBox(height: Space.s12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _TicketField(
                                      label: isAm ? 'ዶክተር' : 'Doctor',
                                      value: appointment.doctorName ?? 'Assigned doctor',
                                    ),
                                  ),
                                  const SizedBox(width: Space.s12),
                                  Expanded(
                                    child: _TicketField(
                                      label: isAm ? 'ቀን' : 'Date',
                                      value: appointment.appointmentDate,
                                      tabular: true,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: Space.s12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _TicketField(
                                      label: isAm ? 'ሰዓት' : 'Time',
                                      value:
                                          '${appointment.startTime} - ${appointment.endTime}',
                                      tabular: true,
                                    ),
                                  ),
                                  const SizedBox(width: Space.s12),
                                  Expanded(
                                    child: _TicketField(
                                      label: isAm ? 'ተቋም' : 'Facility',
                                      value: appointment.facilityName ?? 'Facility',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s16),
                      OutlinedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isAm
                                    ? 'ቲኬቱ ለመግቢያ ዝግጁ ነው ($shortRef)'
                                    : 'Ticket ready for check-in ($shortRef)',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.bookmark_added_outlined),
                        label: Text(
                          isAm ? 'ቲኬት አስቀምጥ' : 'Save ticket offline',
                        ),
                      ),
                    ],
                  ),
                ),
              );
          },
        ),
      ),
    );
  }
}

class _TicketField extends StatelessWidget {
  const _TicketField({
    required this.label,
    required this.value,
    this.tabular = false,
  });

  final String label;
  final String value;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.labelSmall?.copyWith(color: c.text3)),
        const SizedBox(height: Space.s2),
        Text(
          value,
          style: t.bodyMedium?.copyWith(
            fontFeatures: tabular ? AppType.tabular : null,
          ),
        ),
      ],
    );
  }
}
