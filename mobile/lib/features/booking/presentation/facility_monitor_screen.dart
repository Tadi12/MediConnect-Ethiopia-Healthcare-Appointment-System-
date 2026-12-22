import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../domain/booking_models.dart';
import '../../../core/utils/error_message.dart';

class FacilityMonitorScreen extends StatefulWidget {
  const FacilityMonitorScreen({
    super.key,
    required this.accessToken,
    this.client,
    this.baseUrl,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final http.Client? client;
  final String? baseUrl;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<FacilityMonitorScreen> createState() => _FacilityMonitorScreenState();
}

class _FacilityMonitorScreenState extends State<FacilityMonitorScreen> {
  Map<String, int> _counts = const {};
  List<AppointmentItem> _items = const [];
  List<Map<String, dynamic>> _departments = const [];
  final _searchController = TextEditingController();
  String _statusFilter = 'All';
  String? _departmentId;
  String? _dateYmd;
  bool _loading = true;
  String? _error;
  http.Client? _ownedClient;

  http.Client get _client => widget.client ?? (_ownedClient ??= http.Client());
  String get _baseUrl => widget.baseUrl ?? ApiConfig.baseUrl;

  static const _statusFilters = [
    'All',
    'Pending',
    'Approved',
    'Confirmed',
    'Checked-In',
    'In-Consultation',
    'Completed',
    'Cancelled',
    'Expired',
    'Missed',
  ];

  @override
  void initState() {
    super.initState();
    final eatNow = toEatTime(DateTime.now().toUtc());
    _dateYmd = _ymd(eatNow);
    _loadDepartments();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _ownedClient?.close();
    super.dispose();
  }

  String _ymd(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _loadDepartments() async {
    try {
      final res = await _client.get(
        Uri.parse('$_baseUrl/facilities/my-facility'),
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      if (res.statusCode < 200 || res.statusCode >= 300) return;
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final facility = (data['facility'] as Map<String, dynamic>?) ?? data;
      final raw =
          (data['departments'] as List<dynamic>?) ??
          (facility['departments'] as List<dynamic>?) ??
          const [];
      if (!mounted) return;
      setState(
        () => _departments = raw.whereType<Map<String, dynamic>>().toList(),
      );
    } catch (_) {
      // Appointment monitoring remains usable if department metadata is unavailable.
    }
  }

  Future<void> _chooseDate() async {
    final current = _dateYmd == null
        ? DateTime.now()
        : DateTime.tryParse(_dateYmd!) ?? DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
    );
    if (selected == null || !mounted) return;
    setState(() => _dateYmd = _ymd(selected));
    _load();
  }

  Future<void> _copyCsv() async {
    final rows = <List<String>>[
      [
        'Reference',
        'Patient',
        'Phone',
        'Doctor',
        'Department',
        'Date',
        'Start',
        'End',
        'Status',
        'Visit type',
      ],
      for (final item in _items)
        [
          item.referenceCode,
          item.patientName ?? '',
          item.patientPhone ?? '',
          item.doctorName ?? '',
          item.departmentName ?? '',
          item.appointmentDate,
          item.startTime,
          item.endTime,
          item.status,
          item.visitType,
        ],
    ];
    String escape(String value) => '"${value.replaceAll('"', '""')}"';
    final csv = rows.map((row) => row.map(escape).join(',')).join('\r\n');
    await Clipboard.setData(ClipboardData(text: csv));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Daily log copied as CSV. Paste it into a spreadsheet.'),
        duration: Duration(milliseconds: 1500),
      ),
    );
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final uri = Uri.parse('$_baseUrl/appointments/facility-monitor').replace(
        queryParameters: {
          if (_statusFilter != 'All') 'status': _statusFilter,
          'departmentId': ?_departmentId,
          'date': ?_dateYmd,
          if (_searchController.text.trim().isNotEmpty)
            'q': _searchController.text.trim(),
        },
      );
      final res = await _client.get(
        uri,
        headers: {'Authorization': 'Bearer ${widget.accessToken}'},
      );
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          (data['error'] as String?) ?? 'Could not load facility monitor.',
        );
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
        _error = errorMessageOf(e);
      });
    }
  }

  void _showDetails(AppointmentItem item) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (ctx) {
        final t = Theme.of(ctx).textTheme;
        return Padding(
          padding: const EdgeInsets.all(Space.s20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Appointment details', style: t.titleLarge),
              const SizedBox(height: Space.s16),
              _detail(ctx, 'Reference', item.referenceCode),
              _detail(ctx, 'Patient', item.patientName ?? 'Patient'),
              if (item.patientPhone != null)
                _detail(ctx, 'Phone', item.patientPhone!),
              _detail(ctx, 'Doctor', item.doctorName ?? 'Doctor'),
              _detail(ctx, 'Department', item.departmentName ?? 'Not assigned'),
              _detail(
                ctx,
                'Date & time',
                '${item.appointmentDate} · ${formatEthiopianTimeRange(item.startTime, item.endTime, languageCode: appStringsOf(ctx).lang.name)}',
              ),
              _detail(ctx, 'Status', _statusLabel(item.status)),
              if (item.reasonForVisit?.isNotEmpty == true) ...[
                const SizedBox(height: Space.s8),
                Text('Reason for visit', style: t.labelLarge),
                const SizedBox(height: Space.s4),
                Text(item.reasonForVisit!, style: t.bodyMedium),
              ],
              if (item.cancellationReason?.isNotEmpty == true) ...[
                const SizedBox(height: Space.s8),
                Text('Cancellation reason', style: t.labelLarge),
                const SizedBox(height: Space.s4),
                Text(item.cancellationReason!, style: t.bodyMedium),
              ],
              if (item.cancelledAt != null && item.cancelledAt!.isNotEmpty) ...[
                const SizedBox(height: Space.s4),
                Text(
                  'Cancelled at ${item.cancelledAt}',
                  style: t.bodySmall,
                ),
              ],
              const SizedBox(height: Space.s16),
              if (item.canModify) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _cancelAppointment(item);
                    },
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel appointment'),
                  ),
                ),
                const SizedBox(height: Space.s8),
              ],
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _cancelAppointment(AppointmentItem item) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel appointment?'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: appStringsOf(context).t('Cancellation reason'),
            hintText: 'Tell the patient why this appointment is cancelled',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Keep appointment'),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.length >= 3) Navigator.pop(dialogContext, value);
            },
            child: const Text('Cancel appointment'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.length < 3 || !mounted) return;
    try {
      final res = await _client.patch(
        Uri.parse('$_baseUrl/appointments/${item.appointmentId}/cancel'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${widget.accessToken}',
        },
        body: jsonEncode({'reason': reason}),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception(
          (_decodeMessage(res.body)) ?? 'Could not cancel appointment.',
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Appointment cancelled. The patient was notified.'),
          duration: Duration(milliseconds: 1800),
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(errorMessageOf(e))));
    }
  }

  String? _decodeMessage(String body) {
    try {
      final data = jsonDecode(body) as Map<String, dynamic>;
      return data['error'] as String?;
    } catch (_) {
      return null;
    }
  }

  Widget _detail(BuildContext context, String label, String value) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(label, style: t.bodySmall?.copyWith(color: c.text2)),
          ),
          Expanded(child: Text(value, style: t.bodyMedium)),
        ],
      ),
    );
  }

  String _statusLabel(String status) => switch (status) {
    'Pending' => 'Pending Reception Review',
    _ => status,
  };

  Color _statusColor(BuildContext context, String status) {
    final c = context.colors;
    return switch (status) {
      'Approved' || 'Confirmed' || 'Checked-In' || 'Completed' => c.success,
      'In-Consultation' => c.brand,
      'Pending' => c.warning,
      'Cancelled' || 'Rejected' || 'Expired' || 'Missed' => c.danger,
      _ => c.text2,
    };
  }

  Widget _filters(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final filter in _statusFilters)
            Padding(
              padding: const EdgeInsets.only(right: Space.s8),
              child: ChoiceChip(
                label: Text(filter),
                selected: _statusFilter == filter,
                onSelected: (_) {
                  setState(() => _statusFilter = filter);
                  _load();
                },
                selectedColor: c.brand,
                backgroundColor: c.surface1,
                showCheckmark: false,
                shape: const StadiumBorder(),
                side: BorderSide(
                  color: _statusFilter == filter ? c.brand : c.borderSubtle,
                ),
                labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: _statusFilter == filter ? c.onBrand : c.text1,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _appointmentCard(BuildContext context, AppointmentItem item) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    item.patientName ?? 'Patient',
                    style: t.titleMedium,
                  ),
                ),
                const SizedBox(width: Space.s8),
                Text(
                  _statusLabel(item.status),
                  style: t.bodySmall?.copyWith(
                    color: _statusColor(context, item.status),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s4),
            Text(
              allowBreaks(item.referenceCode),
              style: t.bodySmall?.copyWith(
                color: c.text2,
                fontFeatures: AppType.tabular,
              ),
            ),
            const SizedBox(height: Space.s12),
            Text(
              '${item.doctorName ?? 'Doctor'} · ${item.departmentName ?? 'Department not assigned'}',
              style: t.bodyMedium,
            ),
            const SizedBox(height: Space.s4),
            Text(
              '${item.appointmentDate} · ${formatEthiopianTimeRange(item.startTime, item.endTime, languageCode: appStringsOf(context).lang.name)} · ${item.visitType == 'FOLLOW_UP' ? 'Follow-up' : 'Initial visit'}',
              style: t.bodySmall?.copyWith(
                color: c.text2,
                fontFeatures: AppType.tabular,
              ),
            ),
            if (item.patientPhone != null) ...[
              const SizedBox(height: Space.s4),
              Text(
                item.patientPhone!,
                style: t.bodySmall?.copyWith(color: c.text2),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _showDetails(item),
                icon: const Icon(Icons.open_in_new_outlined),
                label: const Text('Details'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _appointmentTable(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columnSpacing: 20,
          columns: const [
            DataColumn(label: Text('REFERENCE')),
            DataColumn(label: Text('PATIENT')),
            DataColumn(label: Text('DOCTOR & DEPARTMENT')),
            DataColumn(label: Text('TIME SLOT')),
            DataColumn(label: Text('STATUS')),
            DataColumn(label: Text('ACTION')),
          ],
          rows: _items
              .map(
                (item) => DataRow(
                  cells: [
                    DataCell(
                      Text(
                        item.referenceCode,
                        style: t.bodySmall?.copyWith(
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                    ),
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.patientName ?? 'Patient',
                            style: t.titleSmall,
                          ),
                          if (item.patientPhone != null)
                            Text(
                              item.patientPhone!,
                              style: t.bodySmall?.copyWith(color: c.text2),
                            ),
                        ],
                      ),
                    ),
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.doctorName ?? 'Doctor'),
                          Text(
                            item.departmentName ?? 'Department not assigned',
                            style: t.bodySmall?.copyWith(color: c.text2),
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.appointmentDate, style: t.bodySmall),
                          Text(
                            formatEthiopianTimeRange(item.startTime, item.endTime, languageCode: appStringsOf(context).lang.name),
                            style: t.bodySmall?.copyWith(
                              color: c.text2,
                              fontFeatures: AppType.tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DataCell(
                      Text(
                        _statusLabel(item.status),
                        style: t.bodySmall?.copyWith(
                          color: _statusColor(context, item.status),
                        ),
                      ),
                    ),
                    DataCell(
                      TextButton(
                        onPressed: () => _showDetails(item),
                        child: const Text('Details'),
                      ),
                    ),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;
        final edge = wide ? Space.s24 : Space.s16;
        final departmentItems = <DropdownMenuItem<String>>[
          const DropdownMenuItem(value: '', child: Text('All departments')),
          for (final department in _departments)
            DropdownMenuItem(
              value: department['departmentId'] as String,
              child: Text((department['name'] as String?) ?? 'Department'),
            ),
        ];
        final search = TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _load(),
          decoration: InputDecoration(
            labelText: appStringsOf(context).t('Search patient or reference ID'),
            prefixIcon: Icon(Icons.search_outlined),
          ),
        );
        final department = DropdownButtonFormField<String>(
          initialValue: _departmentId ?? '',
          isExpanded: true,
          decoration: InputDecoration(labelText: appStringsOf(context).t('Department')),
          items: departmentItems,
          onChanged: (value) {
            setState(
              () => _departmentId = value?.isEmpty == true ? null : value,
            );
            _load();
          },
        );
        final dateButton = OutlinedButton.icon(
          onPressed: _chooseDate,
          icon: const Icon(Icons.calendar_today_outlined),
          label: Text(_dateYmd ?? 'All dates'),
        );
        final s = AppStrings(context.watch<AppSettingsCubit>().state.language);
        final clearDate = _dateYmd == null
            ? const SizedBox.shrink()
            : IconButton(
                tooltip: s.t('Clear date filter'),
                onPressed: () {
                  setState(() => _dateYmd = null);
                  _load();
                },
                icon: const Icon(Icons.close),
              );
        return MediConnectTealPage(
          header: MediConnectTealHeader(
            title: s.t('Appointment monitoring'),
            subtitle: s.pick(
              en: 'Track bookings, doctor approvals, and front-desk check-ins.',
              am: 'ቀጠሮዎችን፣ የዶክተሮች ማረጋገጫን እና የአቀባበል መግቢያን ይከታተሉ።',
              om: 'Beellamoota, mirkaneessa doktoraa fi galmee simannaa hordofaa.',
              ti: 'ቆጸራታት፣ ፍቓድ ሓኪምን ምዝገባ ኣቀባበላን ተኸታተሉ።',
            ),
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
            actions: [
              StitchIconButton(
                tooltip: s.t('Refresh'),
                onPressed: _loading ? null : _load,
                icon: Icons.refresh_rounded,
                onTeal: true,
                visualSize: 40,
                iconSize: 20,
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Padding(
                padding: EdgeInsets.all(edge),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (wide && !_loading && _items.isNotEmpty) ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: _copyCsv,
                          icon: const Icon(Icons.download_outlined),
                          label: const Text('Export daily log'),
                        ),
                      ),
                      const SizedBox(height: Space.s12),
                    ],
                if (!wide && !_loading && _items.isNotEmpty) ...[
                  const SizedBox(height: Space.s8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: _copyCsv,
                      icon: const Icon(Icons.download_outlined),
                      label: const Text('Export daily log'),
                    ),
                  ),
                ],
                const SizedBox(height: Space.s20),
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
                                  _dateYmd == null
                                      ? 'Appointments by status'
                                      : 'Scheduled on ${_dateYmd!}',
                                  style: t.titleMedium,
                                ),
                              ),
                              Text(
                                '${_counts['total'] ?? 0} total',
                                style: t.labelMedium?.copyWith(
                                  color: c.text2,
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
                                  : 0,
                              minHeight: 8,
                              backgroundColor: c.surface2,
                              color: c.brand,
                            ),
                          ),
                          const SizedBox(height: Space.s12),
                          LayoutBuilder(
                            builder: (context, countBox) {
                              final cols = countBox.maxWidth >= 600
                                  ? 4
                                  : countBox.maxWidth >= 240
                                  ? 2
                                  : 1;
                              final tileWidth =
                                  (countBox.maxWidth - Space.s8 * (cols - 1)) /
                                  cols;
                              final tiles = [
                                _CountTile(
                                  label: s.t('Pending review'),
                                  value: _counts['pending'] ?? 0,
                                ),
                                _CountTile(
                                  label: s.t('Confirmed'),
                                  value: _counts['confirmed'] ?? 0,
                                ),
                                _CountTile(
                                  label: s.t('Checked in'),
                                  value: _counts['checkedIn'] ?? 0,
                                ),
                                _CountTile(
                                  label: s.t('Completed'),
                                  value: _counts['completed'] ?? 0,
                                ),
                                _CountTile(
                                  label: s.t('Cancelled'),
                                  value: _counts['cancelled'] ?? 0,
                                ),
                                _CountTile(
                                  label: s.t('Expired'),
                                  value: _counts['expired'] ?? 0,
                                ),
                                _CountTile(
                                  label: s.t('Missed'),
                                  value: _counts['missed'] ?? 0,
                                ),
                              ];
                              return Wrap(
                                spacing: Space.s8,
                                runSpacing: Space.s8,
                                children: [
                                  for (var i = 0; i < tiles.length; i++)
                                    SizedBox(
                                      width:
                                          (i == tiles.length - 1 &&
                                              cols == 2 &&
                                              tiles.length.isOdd)
                                          ? countBox.maxWidth
                                          : tileWidth,
                                      child: tiles[i],
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s20),
                ],
                if (wide)
                  Row(
                    children: [
                      Expanded(flex: 4, child: search),
                      const SizedBox(width: Space.s12),
                      Expanded(flex: 2, child: department),
                      const SizedBox(width: Space.s8),
                      dateButton,
                      clearDate,
                    ],
                  )
                else ...[
                  search,
                  const SizedBox(height: Space.s8),
                  // Full-width rows: squeezing the department dropdown beside the
                  // date button truncated values like "All departments".
                  department,
                  const SizedBox(height: Space.s8),
                  Row(
                    children: [
                      Expanded(child: dateButton),
                      clearDate,
                    ],
                  ),
                ],
                const SizedBox(height: Space.s16),
                _filters(context),
                const SizedBox(height: Space.s12),
                if (_error != null)
                  StitchErrorState(
                    title: s.t('Could not load appointments'),
                    message: _error!,
                    icon: Icons.wifi_off_rounded,
                    retryLabel: s.t('Retry connection'),
                    onRetry: _load,
                    codeLabel: 'Appointments · facility monitor',
                  )
                else if (_loading)
                  const Column(
                    children: [
                      StitchSkeletonCard(height: 132),
                      SizedBox(height: Space.s12),
                      StitchSkeletonCard(height: 132),
                      SizedBox(height: Space.s12),
                      StitchSkeletonCard(height: 132),
                    ],
                  )
                else if (_items.isEmpty)
                  StitchEmptyState(
                    icon: Icons.event_busy_outlined,
                    title: s.pick(
                      en: 'No matching appointments',
                      am: 'የሚመሳሰል ቀጠሮ የለም',
                      om: 'Beellamni walsimu hin jiru',
                      ti: 'ዝሰማማዕ ቆጸራ የለን',
                    ),
                    subtitle: s.pick(
                      en: 'Change the filters or date range to see other visits.',
                      am: 'ሌሎች ጉብኝቶችን ለማየት ማጣሪያዎቹን ወይም ቀኑን ይቀይሩ።',
                      om: 'Daawwannaa biraa arguuf calaltuu ykn guyyaa jijjiiraa.',
                      ti: 'ካልእ ምብጻሓት ንምርኣይ መጽረዪ ወይ ዕለት ቀይሩ።',
                    ),
                    actionLabel: s.t('Clear filters'),
                    onAction: () {
                      setState(() {
                        _searchController.clear();
                        _departmentId = null;
                        _dateYmd = null;
                        _statusFilter = 'All';
                      });
                      _load();
                    },
                  )
                else if (wide)
                  _appointmentTable(context)
                else
                  for (final item in _items) ...[
                    _appointmentCard(context, item),
                    const SizedBox(height: Space.s8),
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
