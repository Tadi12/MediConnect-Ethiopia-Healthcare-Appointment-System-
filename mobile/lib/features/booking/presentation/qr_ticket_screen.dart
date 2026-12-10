import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/tokens.dart';
import '../domain/booking_models.dart';

class QrTicketScreen extends StatelessWidget {
  const QrTicketScreen({super.key, required this.appointment});

  final AppointmentItem appointment;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final qrPayload = jsonEncode(
      appointment.qrPayload ??
          {
            'appointmentId': appointment.appointmentId,
            'referenceCode': appointment.referenceCode,
            'facilityId': appointment.facilityId,
            'hmac': appointment.qrTokenHash ?? '',
          },
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Appointment QR ticket')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Space.s16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const MediConnectLogo(size: 36, borderRadius: Radii.sm),
                      const SizedBox(height: Space.s12),
                      Text(
                        appointment.referenceCode,
                        style: t.headlineSmall?.copyWith(
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                      const SizedBox(height: Space.s8),
                      Text(
                        '${appointment.appointmentDate} · ${appointment.startTime} - ${appointment.endTime}',
                        style: t.bodyLarge?.copyWith(
                          color: c.text2,
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                      const SizedBox(height: Space.s24),
                      Semantics(
                        label:
                            'Appointment QR code for ${appointment.referenceCode}',
                        image: true,
                        child: Hero(
                          tag: 'qr-ticket-${appointment.appointmentId}',
                          child: Container(
                            padding: const EdgeInsets.all(Space.s16),
                            decoration: BoxDecoration(
                              color: c.bg,
                              borderRadius: Radii.md,
                              border: Border.all(color: c.borderSubtle),
                            ),
                            child: QrImageView(
                              data: qrPayload,
                              version: QrVersions.auto,
                              size: 200,
                              eyeStyle: QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: c.text1,
                              ),
                              dataModuleStyle: QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: c.text1,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: Space.s20),
                      Text(
                        'Present this code at clinic reception for check-in.',
                        textAlign: TextAlign.center,
                        style: t.bodyMedium?.copyWith(color: c.text2),
                      ),
                      const SizedBox(height: Space.s12),
                      OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: qrPayload));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('QR payload copied to clipboard.'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.copy_outlined),
                        label: const Text('Copy QR payload'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
