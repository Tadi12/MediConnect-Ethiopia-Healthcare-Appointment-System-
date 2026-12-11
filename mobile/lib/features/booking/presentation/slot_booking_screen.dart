import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/mediconnect_logo.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../discovery/domain/discovery_models.dart';
import '../domain/booking_models.dart';

class SlotBookingScreen extends StatefulWidget {
  const SlotBookingScreen({
    super.key,
    required this.facility,
    required this.doctor,
    required this.slots,
    required this.onConfirmBooking,
    this.onLoadSlots,
    this.onVisitTypeChanged,
    this.showVisitTypeSelector = true,
    this.initialDateYmd,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final FacilitySummary facility;
  final DoctorSummary doctor;
  final List<TimeSlotItem> slots;
  final FutureOr<void> Function(TimeSlotItem slot, String reason) onConfirmBooking;
  final Future<List<TimeSlotItem>> Function(String dateYmd)? onLoadSlots;
  final ValueChanged<String>? onVisitTypeChanged;
  final bool showVisitTypeSelector;
  final String? initialDateYmd;
  final bool isSubmitting;
  final String? errorMessage;

  @override
  State<SlotBookingScreen> createState() => _SlotBookingScreenState();
}

class _SlotBookingScreenState extends State<SlotBookingScreen> {
  TimeSlotItem? _selected;
  final _reasonController = TextEditingController();
  late List<TimeSlotItem> _slots;
  late DateTime _selectedDate;
  late DateTime _focusedMonth;
  bool _loadingSlots = false;
  bool _localSubmitting = false;
  String? _localError;
  String _visitType = 'INITIAL';

  @override
  void initState() {
    super.initState();
    _slots = widget.slots;
    final tomorrow =
        toEatTime(DateTime.now().toUtc()).add(const Duration(days: 1));
    _selectedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    if (widget.initialDateYmd != null) {
      final parsed = DateTime.tryParse(widget.initialDateYmd!);
      if (parsed != null) _selectedDate = parsed;
    }
    _focusedMonth = DateTime(_selectedDate.year, _selectedDate.month);
    _localError = widget.errorMessage;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _selectDate(DateTime date) async {
    setState(() {
      _selectedDate = date;
      _selected = null;
      _localError = null;
      if (widget.onLoadSlots != null) _loadingSlots = true;
    });
    if (widget.onLoadSlots == null) return;
    try {
      final loaded = await widget.onLoadSlots!(_ymd(date));
      if (!mounted) return;
      setState(() {
        _slots = loaded;
        _loadingSlots = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _slots = const [];
        _loadingSlots = false;
        _localError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _submitBooking() async {
    if (_selected == null) return;
    setState(() {
      _localSubmitting = true;
      _localError = null;
    });
    try {
      await widget.onConfirmBooking(
        _selected!,
        _reasonController.text.trim(),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _localError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _localSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = settings.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final todayEat = toEatTime(DateTime.now().toUtc());
    final baseDay = DateTime(todayEat.year, todayEat.month, todayEat.day);
    final busy = widget.isSubmitting || _localSubmitting;
    final errorMsg = _localError ?? widget.errorMessage;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const MediConnectLogo(size: 24),
            const SizedBox(width: Space.s8),
            Expanded(
              child: Text(isAm ? 'ሰዓት ይምረጡ' : 'Select appointment slot'),
            ),
          ],
        ),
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
                      LinearProgressIndicator(
                        value: 4 / 6,
                        backgroundColor: c.surface2,
                        color: c.brand,
                      ),
                      const SizedBox(height: Space.s8),
                      Text(
                        isAm
                            ? 'ደረጃ 4 ከ 6 · ቀን እና ሰዓት'
                            : 'Step 4 of 6 · Date & time',
                        style: t.labelSmall?.copyWith(color: c.text3),
                      ),
                      const SizedBox(height: Space.s12),
                      StitchCard(
                        child: Row(
                          children: [
                            StitchAvatar(
                              name: widget.doctor.fullName,
                              size: 48,
                            ),
                            const SizedBox(width: Space.s12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          widget.doctor.fullName,
                                          style: t.titleSmall,
                                        ),
                                      ),
                                      Icon(
                                        Icons.verified_outlined,
                                        size: 18,
                                        color: c.brand,
                                      ),
                                    ],
                                  ),
                                  if (widget.doctor.qualification != null &&
                                      widget.doctor.qualification!
                                          .isNotEmpty) ...[
                                    const SizedBox(height: Space.s2),
                                    Text(
                                      widget.doctor.qualification!,
                                      style:
                                          t.bodySmall?.copyWith(color: c.text2),
                                    ),
                                  ],
                                  const SizedBox(height: Space.s2),
                                  Text(
                                    widget.facility.name,
                                    style:
                                        t.bodySmall?.copyWith(color: c.text2),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: Space.s16),
                        AuthFeedbackBanner(message: errorMsg),
                      ],
                      const SizedBox(height: Space.s20),
                      _MonthCalendarCard(
                        focusedMonth: _focusedMonth,
                        selectedDate: _selectedDate,
                        minDate: baseDay,
                        onMonthChanged: (next) =>
                            setState(() => _focusedMonth = next),
                        onSelectDate: (d) {
                          setState(
                            () => _focusedMonth = DateTime(d.year, d.month),
                          );
                          _selectDate(d);
                        },
                      ),
                      const SizedBox(height: Space.s20),
                      Text(
                        isAm ? 'ክፍት ሰዓታት (EAT)' : 'Available times (EAT)',
                        style: t.titleSmall,
                      ),
                      const SizedBox(height: Space.s12),
                      if (_loadingSlots)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: Space.s24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (_slots.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(Space.s16),
                            child: Text(
                              'No slots available for this date.',
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                          ),
                        )
                      else
                        Wrap(
                          spacing: Space.s8,
                          runSpacing: Space.s8,
                          children: _slots.map((slot) {
                            final isSelected = _selected?.slotId == slot.slotId;
                            return Semantics(
                              selected: isSelected,
                              button: true,
                              enabled: slot.isAvailable,
                              label: '${slot.startTimeEat} to ${slot.endTimeEat}',
                              child: InkWell(
                                borderRadius: Radii.md,
                                onTap: slot.isAvailable
                                    ? () => setState(() => _selected = slot)
                                    : null,
                                child: AnimatedContainer(
                                  duration: AppMotion.fast,
                                  curve: AppMotion.ease,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Space.s16,
                                    vertical: Space.s12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? c.selected
                                        : (slot.isAvailable
                                            ? c.surface1
                                            : c.surface2),
                                    borderRadius: Radii.md,
                                    border: Border.all(
                                      color: isSelected
                                          ? c.brand
                                          : c.borderSubtle,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Text(
                                    '${slot.startTimeEat} - ${slot.endTimeEat}',
                                    style: t.bodyMedium?.copyWith(
                                      color:
                                          slot.isAvailable ? c.text1 : c.text3,
                                      fontFeatures: AppType.tabular,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: Space.s20),
                      Container(
                        padding: const EdgeInsets.all(Space.s12),
                        decoration: BoxDecoration(
                          color: c.primaryContainer,
                          borderRadius: Radii.md,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: c.onPrimaryContainer,
                            ),
                            const SizedBox(width: Space.s8),
                            Expanded(
                              child: Text(
                                widget.facility.approvalPolicy == 'AUTO_CONFIRM'
                                    ? (isAm
                                        ? 'ይህ ተቋም ቀጠሮዎችን ወዲያውኑ ያረጋግጣል። ከተረጋገጠ በኋላ የQR ቲኬትዎን ያገኛሉ።'
                                        : 'This facility confirms bookings immediately. Your QR ticket will be ready right after submitting.')
                                    : (isAm
                                        ? 'ጥያቄዎ ለ ${widget.doctor.fullName} ይላካል። ሐኪሙ እስኪያረጋግጥ ድረስ በመጠባበቅ ላይ ይቆያል።'
                                        : 'Your appointment request will be sent to ${widget.doctor.fullName}. Initial status is Pending until the doctor approves.'),
                                style: t.bodySmall
                                    ?.copyWith(color: c.onPrimaryContainer),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.showVisitTypeSelector) ...[
                        const SizedBox(height: Space.s16),
                        Text(
                          isAm ? 'የጉብኝት አይነት' : 'Visit type',
                          style: t.titleSmall,
                        ),
                        const SizedBox(height: Space.s8),
                        Wrap(
                          spacing: Space.s8,
                          runSpacing: Space.s8,
                          children: [
                            for (final opt in const [
                              ('INITIAL', 'Initial visit'),
                              ('FOLLOW_UP', 'Follow-up'),
                            ])
                              ChoiceChip(
                                label: Text(opt.$2),
                                selected: _visitType == opt.$1,
                                onSelected: (_) {
                                  setState(() => _visitType = opt.$1);
                                  widget.onVisitTypeChanged?.call(opt.$1);
                                },
                                selectedColor: c.brand,
                                backgroundColor: c.surface1,
                                labelStyle: t.labelMedium?.copyWith(
                                  color: _visitType == opt.$1
                                      ? c.onBrand
                                      : c.text1,
                                ),
                                shape: const StadiumBorder(),
                                side: BorderSide(
                                  color: _visitType == opt.$1
                                      ? c.brand
                                      : c.borderSubtle,
                                ),
                                showCheckmark: false,
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: Space.s12),
                      TextField(
                        controller: _reasonController,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: isAm
                              ? 'የጉብኝት ምክንያት (አማራጭ)'
                              : 'Reason for visit (optional)',
                        ),
                      ),
                      if (_selected != null) ...[
                        const SizedBox(height: Space.s16),
                        StitchCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isAm ? 'የቀጠሮ ማጠቃለያ' : 'Booking summary',
                                style: t.titleSmall,
                              ),
                              const SizedBox(height: Space.s8),
                              Text(
                                settings.calendar == CalendarPreference.ec
                                    ? '${EthiopianDate.fromGregorian(_selectedDate).format()} · ${_selected!.startTimeEat} - ${_selected!.endTimeEat}'
                                    : '${_ymd(_selectedDate)} · ${_selected!.startTimeEat} - ${_selected!.endTimeEat}',
                                style: t.bodyMedium?.copyWith(
                                  fontFeatures: AppType.tabular,
                                ),
                              ),
                              const SizedBox(height: Space.s4),
                              Text(
                                '${_visitType == 'FOLLOW_UP' ? 'Follow-up' : 'Initial visit'} · ${widget.doctor.consultationFeeEtb.toStringAsFixed(0)} ETB',
                                style: t.bodySmall?.copyWith(
                                  color: c.text2,
                                  fontFeatures: AppType.tabular,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(Space.s16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (errorMsg != null) ...[
                AuthFeedbackBanner(message: errorMsg),
                const SizedBox(height: Space.s8),
              ],
              FilledButton(
                onPressed: (_selected == null || busy) ? null : _submitBooking,
                child: busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.onBrand,
                        ),
                      )
                    : Text(isAm ? 'ቀጠሮ ያረጋግጡ' : 'Confirm booking'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthCalendarCard extends StatelessWidget {
  const _MonthCalendarCard({
    required this.focusedMonth,
    required this.selectedDate,
    required this.minDate,
    required this.onMonthChanged,
    required this.onSelectDate,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;
  final DateTime minDate;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onSelectDate;

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final firstOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final daysInMonth =
        DateTime(focusedMonth.year, focusedMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday - 1;
    final minDayOnly = DateTime(minDate.year, minDate.month, minDate.day);
    final selectedOnly =
        DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_months[focusedMonth.month - 1]} ${focusedMonth.year}',
                    style: t.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => onMonthChanged(
                    DateTime(focusedMonth.year, focusedMonth.month - 1),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: () => onMonthChanged(
                    DateTime(focusedMonth.year, focusedMonth.month + 1),
                  ),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            Row(
              children: [
                for (final wd in const ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'])
                  Expanded(
                    child: Text(
                      wd,
                      textAlign: TextAlign.center,
                      style: t.labelSmall?.copyWith(color: c.text3),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: Space.s8),
            for (int row = 0; row < totalCells ~/ 7; row++)
              Padding(
                padding: const EdgeInsets.only(bottom: Space.s4),
                child: Row(
                  children: List.generate(7, (col) {
                    final cellIndex = row * 7 + col;
                    final dayNum = cellIndex - leadingBlanks + 1;
                    if (dayNum < 1 || dayNum > daysInMonth) {
                      return const Expanded(child: SizedBox.shrink());
                    }
                    final day = DateTime(
                      focusedMonth.year,
                      focusedMonth.month,
                      dayNum,
                    );
                    final isPast = day.isBefore(minDayOnly);
                    final isSelected = day == selectedOnly;
                    return Expanded(
                      child: Semantics(
                        selected: isSelected,
                        enabled: !isPast,
                        button: true,
                        label: '${day.year}-${day.month}-${day.day}',
                        child: InkWell(
                          borderRadius: Radii.md,
                          onTap: isPast ? null : () => onSelectDate(day),
                          child: AnimatedContainer(
                            duration: AppMotion.fast,
                            curve: AppMotion.ease,
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.s8,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? c.brand
                                  : c.surface1,
                              borderRadius: Radii.md,
                              border: Border.all(
                                color: isSelected
                                    ? c.brand
                                    : c.surface1,
                              ),
                            ),
                            child: Text(
                              '$dayNum',
                              textAlign: TextAlign.center,
                              style: t.bodySmall?.copyWith(
                                fontFeatures: AppType.tabular,
                                color: isSelected
                                    ? c.onBrand
                                    : isPast
                                        ? c.text3
                                        : c.text1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
