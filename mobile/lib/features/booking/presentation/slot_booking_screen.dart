import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/mediconnect_logo.dart';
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
    this.initialDateYmd,
    this.isSubmitting = false,
    this.errorMessage,
  });

  final FacilitySummary facility;
  final DoctorSummary doctor;
  final List<TimeSlotItem> slots;
  final FutureOr<void> Function(TimeSlotItem slot, String reason) onConfirmBooking;
  final Future<List<TimeSlotItem>> Function(String dateYmd)? onLoadSlots;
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
  bool _loadingSlots = false;
  bool _localSubmitting = false;
  String? _localError;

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
    final dateOptions = List.generate(7, (i) => baseDay.add(Duration(days: i)));
    final dateText = settings.calendar == CalendarPreference.ec
        ? EthiopianDate.fromGregorian(_selectedDate).format(amharic: isAm)
        : _ymd(_selectedDate);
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
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(Space.s16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(widget.doctor.fullName, style: t.titleMedium),
                              if (widget.doctor.qualification != null &&
                                  widget.doctor.qualification!.isNotEmpty) ...[
                                const SizedBox(height: Space.s2),
                                Text(
                                  widget.doctor.qualification!,
                                  style: t.bodySmall?.copyWith(color: c.text2),
                                ),
                              ],
                              const SizedBox(height: Space.s4),
                              Text(
                                widget.facility.name,
                                style: t.bodyMedium?.copyWith(color: c.text2),
                              ),
                              const SizedBox(height: Space.s8),
                              Text(
                                dateText,
                                style: t.bodySmall?.copyWith(
                                  color: c.text3,
                                  fontFeatures: AppType.tabular,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: Space.s16),
                        AuthFeedbackBanner(message: errorMsg),
                      ],
                      const SizedBox(height: Space.s20),
                      Text(
                        isAm ? 'ቀን ይምረጡ' : 'Select date',
                        style: t.titleSmall,
                      ),
                      const SizedBox(height: Space.s8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: dateOptions.map((d) {
                            final isSelected = _ymd(d) == _ymd(_selectedDate);
                            final label = _ymd(d) == _ymd(baseDay)
                                ? (isAm ? 'ዛሬ' : 'Today')
                                : _ymd(d) ==
                                        _ymd(baseDay.add(const Duration(days: 1)))
                                    ? (isAm ? 'ነገ' : 'Tomorrow')
                                    : '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
                            return Padding(
                              padding: const EdgeInsets.only(right: Space.s8),
                              child: Semantics(
                                selected: isSelected,
                                button: true,
                                label: _ymd(d),
                                child: InkWell(
                                  borderRadius: Radii.md,
                                  onTap: () => _selectDate(d),
                                  child: AnimatedContainer(
                                    duration: AppMotion.fast,
                                    curve: AppMotion.ease,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Space.s12,
                                      vertical: Space.s8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? c.selected
                                          : c.surface1,
                                      borderRadius: Radii.md,
                                      border: Border.all(
                                        color: isSelected
                                            ? c.brand
                                            : c.borderSubtle,
                                        width: isSelected ? 1.5 : 1,
                                      ),
                                    ),
                                    child: Text(
                                      label,
                                      style: t.bodyMedium?.copyWith(
                                        fontFeatures: AppType.tabular,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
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
                      TextField(
                        controller: _reasonController,
                        maxLines: 2,
                        decoration: InputDecoration(
                          labelText: isAm
                              ? 'የጉብኝት ምክንያት (አማራጭ)'
                              : 'Reason for visit (optional)',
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
