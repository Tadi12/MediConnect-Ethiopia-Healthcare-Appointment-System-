import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../domain/booking_models.dart';

class FacilityMonitorScreen extends StatefulWidget {
  const FacilityMonitorScreen({
    super.key,
    required this.accessToken,
    this.client,
    this.baseUrl,
  });

  final String accessToken;
  final http.Client? client;
  final String? baseUrl;

  @override
  State<FacilityMonitorScreen> createState() => _FacilityMonitorScreenState();
}

class _FacilityMonitorScreenState extends State<FacilityMonitorScreen> {
  Map<String, int> _counts = const {};
  List<AppointmentItem> _items = const [];
  String _statusFilter = 'All';
  bool _loading = true;
  String? _error;

  static const _filters = [
    'All',
    'Pending',
    'Confirmed',
    'Checked-In',
    'Completed',
    'Cancelled',
    'Expired',
    'Missed',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final client = widget.client ?? http.Client();
      final base = widget.baseUrl ?? ApiConfig.baseUrl;
      final uri = Uri.parse('$base/appointments/facility-monitor').replace(
        queryParameters: {
          if (_statusFilter != 'All') 'status': _statusFilter,
        },
      );
      final res = await client.get(
        uri,
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
            (data['error'] as String?) ?? 'Could not load facility monitor.');
      }
      final rawCounts = (data['counts'] as Map<String, dynamic>?) ?? const {};
      final rawItems = (data['items'] as List<dynamic>?) ?? const [];
      if (!mounted) return;
      setState(() {
        _counts = rawCounts.map((k, v) => MapEntry(k, (v as num).toInt()));
        _items = rawItems
            .whereType<Map<String, dynamic>>()
            .map(AppointmentItem.fromJson)
            .toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString().replaceFirst('Exception: ', '');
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Facility monitor', style: t.headlineSmall),
                      const SizedBox(height: Space.s2),
                      Text(
                        'Facility Administrator · Read-only overview',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: 'Refresh monitor',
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
            Container(
              padding: const EdgeInsets.all(Space.s12),
              decoration: BoxDecoration(
                color: c.surface1,
                borderRadius: Radii.md,
                border: Border.all(color: c.borderSubtle),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: c.brand),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: Text(
                      'Monitoring only. Requests are approved or rejected by the assigned doctor.',
                      style: t.bodySmall?.copyWith(color: c.text2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s12),
            if (_counts.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Appointments by status',
                              style: t.titleSmall,
                            ),
                          ),
                          Text(
                            '${_counts['total'] ?? 0} total',
                            style: t.labelSmall?.copyWith(
                              color: c.text3,
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.s12),
                      ClipRRect(
                        borderRadius: Radii.sm,
                        child: LinearProgressIndicator(
                          value: (_counts['total'] ?? 0) > 0
                              ? (((_counts['confirmed'] ?? 0) +
                                          (_counts['checkedIn'] ?? 0) +
                                          (_counts['completed'] ?? 0)) /
                                      (_counts['total'] ?? 1))
                                  .clamp(0.0, 1.0)
                              : 0.0,
                          minHeight: 8,
                          backgroundColor: c.surface2,
                          color: c.brand,
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                      Wrap(
                        spacing: Space.s8,
                        runSpacing: Space.s8,
                        children: [
                          _CountTile(
                              label: 'Pending', value: _counts['pending'] ?? 0),
                          _CountTile(
                              label: 'Confirmed',
                              value: _counts['confirmed'] ?? 0),
                          _CountTile(
                              label: 'Checked-In',
                              value: _counts['checkedIn'] ?? 0),
                          _CountTile(
                              label: 'Completed',
                              value: _counts['completed'] ?? 0),
                          _CountTile(
                              label: 'Cancelled',
                              value: _counts['cancelled'] ?? 0),
                          _CountTile(
                              label: 'Expired', value: _counts['expired'] ?? 0),
                          _CountTile(
                              label: 'Missed', value: _counts['missed'] ?? 0),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: Space.s12),
            ],
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((f) {
                  final active = _statusFilter == f;
                  return Padding(
                    padding: const EdgeInsets.only(right: Space.s8),
                    child: InkWell(
                      borderRadius: Radii.md,
                      onTap: () {
                        setState(() => _statusFilter = f);
                        _load();
                      },
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        curve: AppMotion.ease,
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s12,
                          vertical: Space.s8,
                        ),
                        decoration: BoxDecoration(
                          color: active ? c.selected : c.surface1,
                          borderRadius: Radii.md,
                          border: Border.all(
                            color: active ? c.brand : c.borderSubtle,
                            width: active ? 1.5 : 1,
                          ),
                        ),
                        child: Text(f, style: t.bodySmall),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: Space.s12),
            if (_error != null)
              AuthFeedbackBanner(message: _error!)
            else if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_items.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(Space.s16),
                  child: Text(
                    'No facility appointments match this filter.',
                    style: t.bodyMedium?.copyWith(color: c.text2),
                  ),
                ),
              )
            else
              for (final appt in _items)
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
                                child: Text(appt.status, style: t.titleSmall),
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
                          const SizedBox(height: Space.s4),
                          Text(
                            '${appt.appointmentDate} · ${appt.startTime} - ${appt.endTime} · ${appt.visitType}',
                            style: t.bodyMedium?.copyWith(
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                          if (appt.doctorName != null) ...[
                            const SizedBox(height: Space.s4),
                            Text(
                              'Doctor: ${appt.doctorName}',
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                          ],
                          if (appt.patientName != null) ...[
                            const SizedBox(height: Space.s2),
                            Text(
                              'Patient: ${appt.patientName}',
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                          ],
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

class _CountTile extends StatelessWidget {
  const _CountTile({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s12,
        vertical: Space.s8,
      ),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: Radii.md,
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
          Text(
            '$value',
            style: t.titleMedium?.copyWith(fontFeatures: AppType.tabular),
          ),
        ],
      ),
    );
  }
}
