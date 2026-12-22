import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../discovery/domain/discovery_models.dart';
import '../data/report_api_client.dart';

enum _ReportPeriod { last30Days, thisQuarter, yearToDate }

class FacilityReportsScreen extends StatefulWidget {
  const FacilityReportsScreen({
    super.key,
    required this.accessToken,
    required this.facilityId,
    required this.api,
    this.facilities,
    this.initialSummary,
    this.onOpenExportedFile,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final String facilityId;
  final ReportGateway api;
  final List<FacilitySummary>? facilities;
  final FacilityReportSummary? initialSummary;
  final Future<void> Function(ReportExportFile file)? onOpenExportedFile;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<FacilityReportsScreen> createState() => _FacilityReportsScreenState();
}

class _FacilityReportsScreenState extends State<FacilityReportsScreen> {
  FacilityReportSummary? _summary;
  late String _selectedFacilityId;
  _ReportPeriod _period = _ReportPeriod.last30Days;
  bool _loading = true;
  String? _exportingFormat;
  bool get _exporting => _exportingFormat != null;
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

  // Use Addis Ababa's UTC+3 calendar date for the reporting window.
  DateTime get _today => DateTime.now().toUtc().add(const Duration(hours: 3));

  DateTime get _fromDate {
    final today = _today;
    switch (_period) {
      case _ReportPeriod.last30Days:
        return DateTime(
          today.year,
          today.month,
          today.day,
        ).subtract(const Duration(days: 29));
      case _ReportPeriod.thisQuarter:
        final firstMonth = ((today.month - 1) ~/ 3) * 3 + 1;
        return DateTime(today.year, firstMonth);
      case _ReportPeriod.yearToDate:
        return DateTime(today.year);
    }
  }

  DateTime get _toDate => DateTime(_today.year, _today.month, _today.day);

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _displayDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')} ${_month(date.month)} ${date.year}';

  String _month(int value) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][value - 1];

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _feedback = null;
    });
    try {
      final res = await widget.api.getFacilitySummary(
        accessToken: widget.accessToken,
        facilityId: _selectedFacilityId,
        fromDate: _isoDate(_fromDate),
        toDate: _isoDate(_toDate),
      );
      if (!mounted) return;
      setState(() {
        _summary = res;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _feedback = error.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _exportReport(String format) async {
    if (_exporting) return;
    setState(() {
      _exportingFormat = format;
      _feedback = null;
    });
    try {
      final file = await widget.api.exportReportFile(
        accessToken: widget.accessToken,
        facilityId: _selectedFacilityId,
        format: format,
        fromDate: _isoDate(_fromDate),
        toDate: _isoDate(_toDate),
      );
      if (format == 'csv') {
        await Clipboard.setData(
          ClipboardData(text: utf8.decode(file.bytes, allowMalformed: true)),
        );
      }
      if (widget.onOpenExportedFile != null) {
        await widget.onOpenExportedFile!(file);
      } else {
        final outFile = File(p.join(Directory.systemTemp.path, file.filename));
        await outFile.writeAsBytes(file.bytes, flush: true);
        await launchUrl(
          Uri.file(outFile.path),
          mode: LaunchMode.externalApplication,
        );
      }
      if (!mounted) return;
      setState(() {
        _exportingFormat = null;
        _feedback = format == 'csv'
            ? 'Saved ${file.filename} and copied CSV to clipboard.'
            : 'Saved ${file.filename} (${file.bytes.length} bytes).';
        _feedbackSuccess = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _exportingFormat = null;
        _feedback = error.toString().replaceFirst('Exception: ', '');
        _feedbackSuccess = false;
      });
    }
  }

  Widget _metricCard(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Text(
                    label,
                    style: t.bodySmall?.copyWith(color: c.text2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s12),
            Text(
              value,
              style: t.headlineSmall?.copyWith(
                color: color,
                fontFeatures: AppType.tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({required String title, required Widget child}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(Space.s20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: Space.s16),
          child,
        ],
      ),
    ),
  );

  Widget _outcomeRow(String label, int count, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.s8),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(
          '$count',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color),
        ),
      ],
    ),
  );

  Widget _departmentList(FacilityReportSummary summary) {
    if (summary.departmentBreakdown.isEmpty) {
      return const Text('No appointments in this reporting window.');
    }
    final maxCount = summary.departmentBreakdown
        .map((item) => item.appointmentCount)
        .reduce((a, b) => a > b ? a : b);
    return Column(
      children: summary.departmentBreakdown.take(8).map((item) {
        final fraction = maxCount == 0 ? 0.0 : item.appointmentCount / maxCount;
        final percent = summary.totalBookings == 0
            ? 0
            : (item.appointmentCount * 100 / summary.totalBookings).round();
        return Padding(
          padding: const EdgeInsets.only(bottom: Space.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text('${item.appointmentCount}  ·  $percent%'),
                ],
              ),
              const SizedBox(height: Space.s8),
              ClipRRect(
                borderRadius: Radii.full,
                child: LinearProgressIndicator(value: fraction, minHeight: 8),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _periodButton(String label, _ReportPeriod period) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final selected = _period == period;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (value) {
        if (!value || selected) return;
        setState(() => _period = period);
        _load();
      },
      selectedColor: c.brand,
      backgroundColor: c.surface1,
      showCheckmark: false,
      shape: const StadiumBorder(),
      side: BorderSide(color: selected ? c.brand : c.borderSubtle),
      labelStyle: t.labelMedium?.copyWith(color: selected ? c.onBrand : c.text1),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final medium = constraints.maxWidth >= 600;
        final edge = medium ? Space.s24 : Space.s16;
        final summary = _summary;
        final t = Theme.of(context).textTheme;
        final exportAction = Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            FilledButton.icon(
              onPressed: _exporting || summary == null
                  ? null
                  : () => _exportReport('pdf'),
              icon: _exportingFormat == 'pdf'
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: Text(
                _exportingFormat == 'pdf' ? 'Preparing…' : 'Export PDF',
              ),
            ),
            OutlinedButton.icon(
              onPressed: _exporting || summary == null
                  ? null
                  : () => _exportReport('csv'),
              icon: _exportingFormat == 'csv'
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.download_outlined, size: 18),
              label: Text(
                _exportingFormat == 'csv' ? 'Preparing…' : 'Export CSV',
              ),
            ),
          ],
        );
        final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
        return MediConnectTealPage(
          header: MediConnectTealHeader(
            title: s.t('Facility Reports & Analytics'),
            subtitle: s.pick(
              en: 'Appointment volume and visit outcomes for your facility.',
              am: 'ለተቋምዎ የቀጠሮ መጠን እና የጉብኝት ውጤቶች።',
              om: 'Baay\'ina beellamootaa fi bu\'aa daawwannaa dhaabbata keessanii.',
              ti: 'መጠን ቆጸራታትን ውጽኢት ምብጻሕን ትካልኩም።',
            ),
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
            actions: [
              StitchIconButton(
                icon: Icons.refresh_rounded,
                tooltip: s.t('Refresh'),
                onPressed: _load,
                onTeal: true,
                visualSize: 40,
                iconSize: 20,
              ),
            ],
          ),
          body: Padding(
            padding: EdgeInsets.all(edge),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(alignment: Alignment.centerLeft, child: exportAction),
                  if (widget.facilities != null &&
                      widget.facilities!.length > 1) ...[
                    const SizedBox(height: Space.s16),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue:
                          widget.facilities!.any(
                            (f) => f.facilityId == _selectedFacilityId,
                          )
                          ? _selectedFacilityId
                          : widget.facilities!.first.facilityId,
                      decoration: InputDecoration(labelText: s.t('Facility')),
                      items: widget.facilities!
                          .map(
                            (f) => DropdownMenuItem(
                              value: f.facilityId,
                              child: Text(f.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null || value == _selectedFacilityId) {
                          return;
                        }
                        setState(() => _selectedFacilityId = value);
                        _load();
                      },
                    ),
                  ],
                  const SizedBox(height: Space.s20),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _periodButton('Last 30 days', _ReportPeriod.last30Days),
                        const SizedBox(width: Space.s8),
                        _periodButton('This quarter', _ReportPeriod.thisQuarter),
                        const SizedBox(width: Space.s8),
                        _periodButton('Year to date', _ReportPeriod.yearToDate),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    'Reporting window: ${_displayDate(_fromDate)} – ${_displayDate(_toDate)}',
                    style: t.bodySmall?.copyWith(color: context.colors.text2),
                  ),
                  if (_feedback != null) ...[
                    const SizedBox(height: Space.s12),
                    AuthFeedbackBanner(
                      message: _feedback!,
                      isSuccess: _feedbackSuccess,
                    ),
                  ],
                  const SizedBox(height: Space.s12),
                  if (_loading)
                    const Column(
                      children: [
                        StitchSkeletonCard(height: 112),
                        SizedBox(height: Space.s12),
                        StitchSkeletonCard(height: 112),
                        SizedBox(height: Space.s12),
                        StitchSkeletonCard(height: 180),
                      ],
                    )
                  else if (summary == null)
                    StitchEmptyState(
                      icon: Icons.bar_chart_outlined,
                      title: s.pick(
                        en: 'No report data yet',
                        am: 'እስካሁን የሪፖርት መረጃ የለም',
                        om: 'Hanga ammaatti ragaan gabaasaa hin jiru',
                        ti: 'ክሳብ ሕጂ ሓበሬታ ጸብጻብ የለን',
                      ),
                      subtitle: s.pick(
                        en: 'Facility appointments will appear here when available.',
                        am: 'የተቋም ቀጠሮዎች ሲገኙ እዚህ ይታያሉ።',
                        om: 'Beellamoonni dhaabbataa yeroo argaman asitti mul\'atu.',
                        ti: 'ቆጸራታት ትካል ምስ ተረኽቡ ኣብዚ ክረኣዩ እዮም።',
                      ),
                      actionLabel: s.t('Retry'),
                      onAction: _load,
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, gridConstraints) {
                        final columns = wide
                            ? 4
                            : medium
                            ? 2
                            : 1;
                        final cardWidth =
                            (gridConstraints.maxWidth -
                                Space.s12 * (columns - 1)) /
                            columns;
                        return Wrap(
                          spacing: Space.s12,
                          runSpacing: Space.s12,
                          children: [
                            for (final card in [
                              _metricCard(
                                context,
                                label: s.t('Total appointments'),
                                value: '${summary.totalBookings}',
                                icon: Icons.event_available_outlined,
                                color: context.colors.brand,
                              ),
                              _metricCard(
                                context,
                                label: s.t('Approval rate'),
                                value:
                                    '${summary.approvalRatePct.toStringAsFixed(1)}%',
                                icon: Icons.task_alt_outlined,
                                color: context.colors.secondary,
                              ),
                              _metricCard(
                                context,
                                label: s.t('Check-in rate'),
                                value:
                                    '${summary.checkInRatePct.toStringAsFixed(1)}%',
                                icon: Icons.how_to_reg_outlined,
                                color: context.colors.brandNavy,
                              ),
                              _metricCard(
                                context,
                                label: s.t('No-show rate'),
                                value:
                                    '${summary.noShowRatePct.toStringAsFixed(1)}%',
                                icon: Icons.event_busy_outlined,
                                color: context.colors.warning,
                              ),
                            ])
                              SizedBox(width: cardWidth, child: card),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: Space.s16),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 7,
                            child: _sectionCard(
                              title: 'Appointments by department',
                              child: _departmentList(summary),
                            ),
                          ),
                          const SizedBox(width: Space.s16),
                          Expanded(
                            flex: 5,
                            child: _sectionCard(
                              title: 'Visit outcomes',
                              child: Column(
                                children: [
                                  _outcomeRow(
                                    'Completed consultations',
                                    summary.completedCount,
                                    context.colors.success,
                                  ),
                                  _outcomeRow(
                                    'Confirmed / checked in',
                                    summary.confirmedCount,
                                    context.colors.brand,
                                  ),
                                  _outcomeRow(
                                    'Cancelled',
                                    summary.cancelledCount,
                                    context.colors.text2,
                                  ),
                                  _outcomeRow(
                                    'No-show',
                                    summary.missedCount,
                                    context.colors.warning,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      _sectionCard(
                        title: 'Appointments by department',
                        child: _departmentList(summary),
                      ),
                      const SizedBox(height: Space.s12),
                      _sectionCard(
                        title: 'Visit outcomes',
                        child: Column(
                          children: [
                            _outcomeRow(
                              'Completed consultations',
                              summary.completedCount,
                              context.colors.success,
                            ),
                            _outcomeRow(
                              'Confirmed / checked in',
                              summary.confirmedCount,
                              context.colors.brand,
                            ),
                            _outcomeRow(
                              'Cancelled',
                              summary.cancelledCount,
                              context.colors.text2,
                            ),
                            _outcomeRow(
                              'No-show',
                              summary.missedCount,
                              context.colors.warning,
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: Space.s16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'CSV export is copied to your clipboard for pasting into a spreadsheet.',
                        style: t.bodySmall?.copyWith(
                          color: context.colors.text2,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        );
      },
    );
  }
}
