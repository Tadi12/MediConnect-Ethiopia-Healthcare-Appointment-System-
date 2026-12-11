import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../discovery/domain/discovery_models.dart';
import '../data/report_api_client.dart';

class FacilityReportsScreen extends StatefulWidget {
  const FacilityReportsScreen({
    super.key,
    required this.accessToken,
    required this.facilityId,
    required this.api,
    this.facilities,
    this.initialSummary,
  });

  final String accessToken;
  final String facilityId;
  final ReportGateway api;
  final List<FacilitySummary>? facilities;
  final FacilityReportSummary? initialSummary;

  @override
  State<FacilityReportsScreen> createState() => _FacilityReportsScreenState();
}

class _FacilityReportsScreenState extends State<FacilityReportsScreen> {
  FacilityReportSummary? _summary;
  late String _selectedFacilityId;
  bool _loading = true;
  String? _feedback;
  bool _feedbackSuccess = false;

  @override
  void initState() {
    super.initState();
    _selectedFacilityId = widget.facilityId;
    if (widget.initialSummary != null) {
      _summary = widget.initialSummary;
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant FacilityReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.facilityId != widget.facilityId &&
        widget.initialSummary == null) {
      _selectedFacilityId = widget.facilityId;
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      final res = await widget.api.getFacilitySummary(
        accessToken: widget.accessToken,
        facilityId: _selectedFacilityId,
      );
      if (!mounted) return;
      setState(() {
        _summary = res;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = 'Could not load facility analytics. Try again.';
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _export(String format) async {
    try {
      final content = await widget.api.exportReport(
        accessToken: widget.accessToken,
        facilityId: _selectedFacilityId,
        format: format,
      );
      await Clipboard.setData(ClipboardData(text: content));
      if (!mounted) return;
      setState(() {
        _feedback = 'Exported $format report and copied to clipboard.';
        _feedbackSuccess = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feedback = 'Could not export $format report.';
        _feedbackSuccess = false;
      });
    }
  }

  Widget _metricCard(
    BuildContext context, {
    required String label,
    required String value,
  }) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
            const SizedBox(height: Space.s4),
            Text(
              value,
              style: t.headlineSmall?.copyWith(fontFeatures: AppType.tabular),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;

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
                  Row(
                    children: [
                      Expanded(
                        child: Text('Facility analytics', style: t.headlineSmall),
                      ),
                      Semantics(
                        label: 'Refresh analytics',
                        button: true,
                        child: IconButton(
                          tooltip: 'Refresh',
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_outlined),
                        ),
                      ),
                    ],
                  ),
                  if (widget.facilities != null &&
                      widget.facilities!.length > 1) ...[
                    const SizedBox(height: Space.s12),
                    DropdownButtonFormField<String>(
                      initialValue: widget.facilities!.any(
                              (f) => f.facilityId == _selectedFacilityId)
                          ? _selectedFacilityId
                          : widget.facilities!.first.facilityId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Facility'),
                      items: widget.facilities!
                          .map(
                            (f) => DropdownMenuItem(
                              value: f.facilityId,
                              child: Text(f.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null && v != _selectedFacilityId) {
                          setState(() => _selectedFacilityId = v);
                          _load();
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: Space.s12),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    switchInCurve: AppMotion.ease,
                    switchOutCurve: AppMotion.ease,
                    child: _feedback != null
                        ? Padding(
                            key: ValueKey(_feedback),
                            padding: const EdgeInsets.only(bottom: Space.s12),
                            child: AuthFeedbackBanner(
                              message: _feedback!,
                              isSuccess: _feedbackSuccess,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    switchInCurve: AppMotion.ease,
                    switchOutCurve: AppMotion.ease,
                    child: _loading
                        ? const Padding(
                            key: ValueKey('loading'),
                            padding: EdgeInsets.symmetric(vertical: Space.s32),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : _summary != null
                            ? Column(
                                key: const ValueKey('summary'),
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (isWide) ...[
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _metricCard(
                                            context,
                                            label: 'Total bookings',
                                            value: '${_summary!.totalBookings}',
                                          ),
                                        ),
                                        const SizedBox(width: Space.s12),
                                        Expanded(
                                          child: _metricCard(
                                            context,
                                            label: 'Approval rate',
                                            value:
                                                '${_summary!.approvalRatePct.toStringAsFixed(1)}%',
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: Space.s12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _metricCard(
                                            context,
                                            label: 'Check-in rate',
                                            value:
                                                '${_summary!.checkInRatePct.toStringAsFixed(1)}%',
                                          ),
                                        ),
                                        const SizedBox(width: Space.s12),
                                        Expanded(
                                          child: _metricCard(
                                            context,
                                            label: 'No-show rate',
                                            value:
                                                '${_summary!.noShowRatePct.toStringAsFixed(1)}%',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ] else ...[
                                    _metricCard(
                                      context,
                                      label: 'Total bookings',
                                      value: '${_summary!.totalBookings}',
                                    ),
                                    const SizedBox(height: Space.s12),
                                    _metricCard(
                                      context,
                                      label: 'Approval rate',
                                      value:
                                          '${_summary!.approvalRatePct.toStringAsFixed(1)}%',
                                    ),
                                    const SizedBox(height: Space.s12),
                                    _metricCard(
                                      context,
                                      label: 'Check-in rate',
                                      value:
                                          '${_summary!.checkInRatePct.toStringAsFixed(1)}%',
                                    ),
                                    const SizedBox(height: Space.s12),
                                    _metricCard(
                                      context,
                                      label: 'No-show rate',
                                      value:
                                          '${_summary!.noShowRatePct.toStringAsFixed(1)}%',
                                    ),
                                  ],
                                  const SizedBox(height: Space.s20),
                                  Text('Export operational report',
                                      style: t.titleSmall),
                                  const SizedBox(height: Space.s12),
                                  Wrap(
                                    spacing: Space.s8,
                                    runSpacing: Space.s8,
                                    children: [
                                      FilledButton.icon(
                                        onPressed: () => _export('csv'),
                                        icon: const Icon(
                                            Icons.table_chart_outlined),
                                        label: const Text('Export CSV'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () => _export('pdf'),
                                        icon: const Icon(
                                            Icons.picture_as_pdf_outlined),
                                        label: const Text('Export PDF'),
                                      ),
                                    ],
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                  ),
                  ],
                ),
              ),
            );
      },
    );
  }
}
