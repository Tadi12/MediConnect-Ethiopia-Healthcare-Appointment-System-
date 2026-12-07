import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../data/report_api_client.dart';

class FacilityReportsScreen extends StatefulWidget {
  const FacilityReportsScreen({
    super.key,
    required this.accessToken,
    required this.facilityId,
    required this.api,
    this.initialSummary,
  });

  final String accessToken;
  final String facilityId;
  final ReportGateway api;
  final FacilityReportSummary? initialSummary;

  @override
  State<FacilityReportsScreen> createState() => _FacilityReportsScreenState();
}

class _FacilityReportsScreenState extends State<FacilityReportsScreen> {
  FacilityReportSummary? _summary;
  bool _loading = true;
  String? _feedback;
  bool _feedbackSuccess = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialSummary != null) {
      _summary = widget.initialSummary;
      _loading = false;
    } else {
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
        facilityId: widget.facilityId,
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
        facilityId: widget.facilityId,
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
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Facility analytics', style: t.headlineSmall),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_outlined),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            if (_feedback != null) ...[
              AuthFeedbackBanner(
                message: _feedback!,
                isSuccess: _feedbackSuccess,
              ),
              const SizedBox(height: Space.s12),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: Space.s32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_summary != null) ...[
              _metricCard(
                context,
                label: 'Total bookings',
                value: '${_summary!.totalBookings}',
              ),
              const SizedBox(height: Space.s12),
              _metricCard(
                context,
                label: 'Approval rate',
                value: '${_summary!.approvalRatePct.toStringAsFixed(1)}%',
              ),
              const SizedBox(height: Space.s12),
              _metricCard(
                context,
                label: 'Check-in rate',
                value: '${_summary!.checkInRatePct.toStringAsFixed(1)}%',
              ),
              const SizedBox(height: Space.s12),
              _metricCard(
                context,
                label: 'No-show rate',
                value: '${_summary!.noShowRatePct.toStringAsFixed(1)}%',
              ),
              const SizedBox(height: Space.s20),
              Text('Export operational report', style: t.titleSmall),
              const SizedBox(height: Space.s12),
              Wrap(
                spacing: Space.s8,
                runSpacing: Space.s8,
                children: [
                  FilledButton.icon(
                    onPressed: () => _export('csv'),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: const Text('Export CSV'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _export('pdf'),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Export PDF'),
                  ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
