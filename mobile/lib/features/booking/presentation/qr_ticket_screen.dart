import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../domain/booking_models.dart';

class QrTicketScreen extends StatelessWidget {
  const QrTicketScreen({super.key, required this.appointment, this.qrToken});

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
        qrToken ??
        (appointment.qrPayload != null
            ? jsonEncode(appointment.qrPayload)
            : appointment.qrTokenHash ?? appointment.referenceCode);

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            return SingleChildScrollView(
              padding: EdgeInsets.all(edge),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Top Contextual Header matching Stitch qr_appointment_ticket
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StitchIconButton(
                            icon: Icons.arrow_back,
                            tooltip: 'Go back',
                            visualSize: 36,
                            iconSize: 18,
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          Expanded(
                            child: FitText(
                              isAm ? 'የQR ቀጠሮ ቲኬት' : 'QR Appointment Ticket',
                              style: t.titleMedium,
                              textAlign: TextAlign.center,
                              alignment: Alignment.center,
                            ),
                          ),
                          const MediConnectThemeToggle(),
                        ],
                      ),
                      const SizedBox(height: Space.s20),

                      // Digital QR Ticket Card
                      Container(
                        decoration: BoxDecoration(
                          color: c.surface1,
                          borderRadius: Radii.xl,
                          border: Border.all(color: c.borderSubtle),
                          boxShadow: AppShadow.s2,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Ticket Brand Header
                            Container(
                              color: c.brand,
                              padding: const EdgeInsets.symmetric(
                                horizontal: Space.s16,
                                vertical: Space.s12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      children: [
                                        const MediConnectLogo(
                                          size: 28,
                                          borderRadius: Radii.full,
                                        ),
                                        const SizedBox(width: Space.s8),
                                        Flexible(
                                          child: FitText(
                                            'MediConnect Ethiopia',
                                            style: t.titleSmall?.copyWith(
                                              color: c.onBrand,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: Space.s8),
                                  // Flexed (not intrinsic) so the badge can
                                  // never push the row into overflow at large
                                  // text scales; its label scales down instead
                                  // of truncating (see StitchStatusBadge).
                                  Flexible(
                                    flex: 2,
                                    child: StitchStatusBadge.forStatus(
                                      appointment.status,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // QR Code Area
                            Padding(
                              padding: const EdgeInsets.all(Space.s24),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(Space.s12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: Radii.lg,
                                      border: Border.all(color: c.borderSubtle),
                                    ),
                                    child: QrImageView(
                                      data: resolvedToken,
                                      version: QrVersions.auto,
                                      size: 184,
                                      backgroundColor: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: Space.s16),
                                  Text(
                                    isAm ? 'የማጣቀሻ ቁጥር' : 'Reference Number',
                                    style: t.labelSmall?.copyWith(
                                      color: c.text2,
                                    ),
                                  ),
                                  const SizedBox(height: Space.s4),
                                  Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: Space.s8,
                                    children: [
                                      StitchMonoBadge(text: shortRef),
                                      IconButton(
                                        tooltip: isAm
                                            ? 'ኮድ ቅዳ'
                                            : 'Copy reference code',
                                        onPressed: () {
                                          Clipboard.setData(
                                            ClipboardData(text: shortRef),
                                          );
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                isAm
                                                    ? 'የማጣቀሻ ቁጥር ተቀድቷል'
                                                    : 'Reference code copied',
                                              ),
                                            ),
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.copy_outlined,
                                          size: 18,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            Divider(color: c.borderSubtle, height: 1),

                            // Appointment Ticket Metadata (2-column grid)
                            Padding(
                              padding: const EdgeInsets.all(Space.s16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: _TicketMetaItem(
                                          label: isAm ? 'ሐኪም' : 'Doctor',
                                          value:
                                              appointment.doctorName ??
                                              'Assigned Doctor',
                                        ),
                                      ),
                                      const SizedBox(width: Space.s12),
                                      Expanded(
                                        child: _TicketMetaItem(
                                          label: isAm ? 'ተቋም' : 'Facility',
                                          value:
                                              appointment.facilityName ??
                                              'Healthcare Facility',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Space.s16),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: _TicketMetaItem(
                                          label: isAm
                                              ? 'ቀን እና ሰዓት'
                                              : 'Date & Time',
                                          value:
                                              '${appointment.appointmentDate} · ${appointment.startTime} - ${appointment.endTime}',
                                        ),
                                      ),
                                      const SizedBox(width: Space.s12),
                                      Expanded(
                                        child: _TicketMetaItem(
                                          label: isAm
                                              ? 'የጉብኝት ዓይነት'
                                              : 'Visit Type',
                                          value: appointment.visitType,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: Space.s16),
                                  Container(
                                    padding: const EdgeInsets.all(Space.s12),
                                    decoration: BoxDecoration(
                                      color: c.primaryContainer,
                                      borderRadius: Radii.md,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          Icons.qr_code_scanner_rounded,
                                          size: 18,
                                          color: c.onPrimaryContainer,
                                        ),
                                        const SizedBox(width: Space.s8),
                                        Expanded(
                                          child: Text(
                                            isAm
                                                ? 'ሆስፒታሉ ሲደርሱ ይህን QR ኮድ በመቀበያ ክፍል ያሳዩ።'
                                                : 'Show this QR ticket at the facility reception desk upon arrival.',
                                            style: t.bodySmall?.copyWith(
                                              color: c.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TicketMetaItem extends StatelessWidget {
  const _TicketMetaItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.labelSmall?.copyWith(color: c.text2)),
        const SizedBox(height: Space.s2),
        Text(value, style: t.titleSmall),
      ],
    );
  }
}
