import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../booking/data/booking_api_client.dart';
import '../../booking/domain/booking_models.dart';
import '../data/doctor_management_api_client.dart';
import '../data/schedule_api_client.dart';
import '../../../core/utils/error_message.dart';

class DoctorScheduleScreen extends StatefulWidget {
  const DoctorScheduleScreen({
    super.key,
    required this.accessToken,
    required this.doctorId,
    required this.api,
    this.bookingApi,
    this.managementApi,
    this.loadOwnProfile = true,
    this.allowSlotToggle = true,
    this.title,
    this.onBack,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final String accessToken;
  final String doctorId;
  final ScheduleGateway api;
  final BookingGateway? bookingApi;
  final DoctorManagementGateway? managementApi;
  final bool loadOwnProfile;
  final bool allowSlotToggle;
  final String? title;
  final VoidCallback? onBack;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<DoctorScheduleScreen> createState() => _DoctorScheduleScreenState();
}

class _DoctorScheduleScreenState extends State<DoctorScheduleScreen> {
  static const _durations = [15, 20, 30];
  static const _dayNames = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];
  static const _shortDays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
  static const _slotWindowDays = 3;

  late final TextEditingController _startController;
  late final TextEditingController _endController;
  late final TextEditingController _reasonController;
  late final TextEditingController _exceptionDateController;

  int _slotDurationMin = 30;
  DateTime _selectedDate = _eatToday();
  Set<int> _workingDays = {1, 2, 3, 4, 5};
  String? _resolvedDoctorId;
  late final BookingGateway _bookingApi;
  DoctorProfileDetail? _profile;
  List<DoctorScheduleBlock> _existingBlocks = const [];
  List<TimeSlotItem> _slots = const [];
  bool _profileLoading = true;
  bool _slotsLoading = false;
  bool _savingAvailability = false;
  bool _addingException = false;
  final Set<String> _togglingSlotIds = <String>{};
  String? _feedback;
  bool _feedbackSuccess = false;

  static DateTime _eatToday() {
    final eat = toEatTime(DateTime.now().toUtc());
    return DateTime(eat.year, eat.month, eat.day);
  }

  @override
  void initState() {
    super.initState();
    _resolvedDoctorId = widget.doctorId;
    _bookingApi = widget.bookingApi ?? BookingApiClient();
    _startController = TextEditingController(text: '08:30');
    _endController = TextEditingController(text: '16:00');
    _reasonController = TextEditingController();
    _exceptionDateController = TextEditingController(
      text: _dateYmd(_selectedDate),
    );
    if (widget.managementApi != null) {
      _loadDoctorProfile();
    } else {
      _profileLoading = false;
      _loadSlots();
    }
  }

  @override
  void dispose() {
    _startController.dispose();
    _endController.dispose();
    _reasonController.dispose();
    _exceptionDateController.dispose();
    super.dispose();
  }

  static String _dateYmd(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  int get _selectedWeekday => _selectedDate.weekday % 7;

  Future<void> _loadDoctorProfile() async {
    try {
      final profile = widget.loadOwnProfile
          ? await widget.managementApi!.getMyProfile(
              accessToken: widget.accessToken,
            )
          : await widget.managementApi!.getDoctorProfile(
              doctorId: widget.doctorId,
            );
      if (!mounted) return;
      final blocks = [...profile.schedules]
        ..sort((a, b) {
          final day = a.dayOfWeek.compareTo(b.dayOfWeek);
          return day != 0 ? day : a.startTime.compareTo(b.startTime);
        });
      setState(() {
        _profile = profile;
        _resolvedDoctorId = profile.doctorId;
        _existingBlocks = blocks;
        if (blocks.isNotEmpty) {
          _workingDays = blocks.map((block) => block.dayOfWeek).toSet();
          final selectedBlock = blocks.firstWhere(
            (block) => block.dayOfWeek == _selectedWeekday,
            orElse: () => blocks.first,
          );
          _startController.text = selectedBlock.startTime;
          _endController.text = selectedBlock.endTime;
          _slotDurationMin = selectedBlock.slotDurationMin;
        }
        _profileLoading = false;
      });
      await _loadSlots();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _profileLoading = false;
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
      await _loadSlots();
    }
  }

  Future<void> _loadSlots() async {
    setState(() => _slotsLoading = true);
    try {
      final slots = await _bookingApi.getDoctorSlots(
        accessToken: widget.accessToken,
        doctorId: _resolvedDoctorId ?? widget.doctorId,
        dateYmd: _dateYmd(_selectedDate),
      );
      if (!mounted) return;
      setState(() {
        _slots = slots;
        _slotsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _slots = const [];
        _slotsLoading = false;
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    }
  }

  Future<void> _saveAvailability() async {
    if (_workingDays.isEmpty) {
      setState(() {
        _feedback = 'Select at least one working day.';
        _feedbackSuccess = false;
      });
      return;
    }
    final start = _startController.text.trim();
    final end = _endController.text.trim();
    final timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
    final startParts = start.split(':');
    final endParts = end.split(':');
    final startMinutes = startParts.length == 2
        ? (int.tryParse(startParts[0]) ?? 0) * 60 +
              (int.tryParse(startParts[1]) ?? 0)
        : 0;
    final endMinutes = endParts.length == 2
        ? (int.tryParse(endParts[0]) ?? 0) * 60 +
              (int.tryParse(endParts[1]) ?? 0)
        : 0;
    if (!timePattern.hasMatch(start) ||
        !timePattern.hasMatch(end) ||
        startMinutes >= endMinutes) {
      setState(() {
        _feedback = 'Enter a valid time range in 24-hour format.';
        _feedbackSuccess = false;
      });
      return;
    }

    setState(() {
      _savingAvailability = true;
      _feedback = null;
    });
    try {
      for (final day in _workingDays.toList()..sort()) {
        final savedBlocks = _existingBlocks
            .where((block) => block.dayOfWeek == day)
            .toList();
        await widget.api.saveWeeklySchedule(
          accessToken: widget.accessToken,
          doctorId: _resolvedDoctorId ?? widget.doctorId,
          scheduleId: savedBlocks.isEmpty ? null : savedBlocks.first.scheduleId,
          dayOfWeek: day,
          startTime: start,
          endTime: end,
          slotDurationMin: _slotDurationMin,
        );
      }
      final daysToRemove =
          _existingBlocks
              .map((block) => block.dayOfWeek)
              .toSet()
              .difference(_workingDays)
              .toList()
            ..sort();
      for (final day in daysToRemove) {
        await widget.api.removeWeeklySchedule(
          accessToken: widget.accessToken,
          doctorId: _resolvedDoctorId ?? widget.doctorId,
          dayOfWeek: day,
        );
      }
      if (!mounted) return;
      setState(() {
        _feedback =
            'Availability saved for ${_workingDays.length} working days.';
        _feedbackSuccess = true;
      });
      await _loadDoctorProfile();
      await _loadSlots();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _savingAvailability = false);
    }
  }

  Future<void> _toggleSlot(TimeSlotItem slot) async {
    if (!_canToggle(slot) || _togglingSlotIds.contains(slot.slotId)) return;
    final isBlocked = slot.status == 'AVAILABLE';
    setState(() {
      _togglingSlotIds.add(slot.slotId);
      _feedback = null;
    });
    try {
      await widget.api.setSlotBlocked(
        accessToken: widget.accessToken,
        doctorId: _resolvedDoctorId ?? widget.doctorId,
        slotId: slot.slotId,
        isBlocked: isBlocked,
      );
      await _loadSlots();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) {
        setState(() => _togglingSlotIds.remove(slot.slotId));
      }
    }
  }

  bool _canToggle(TimeSlotItem slot) {
    if (!widget.allowSlotToggle ||
        (slot.status != 'AVAILABLE' && slot.status != 'BLOCKED')) {
      return false;
    }
    final parts = slot.startTimeEat.split(':');
    if (parts.length < 2) return false;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return false;
    final slotEat = DateTime.utc(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      hour,
      minute,
    );
    final nowEat = toEatTime(DateTime.now().toUtc());
    return slotEat.isAfter(nowEat);
  }

  Future<void> _addException() async {
    if (_addingException) return;
    setState(() {
      _addingException = true;
      _feedback = null;
    });
    try {
      final triage = await widget.api.addScheduleException(
        accessToken: widget.accessToken,
        doctorId: _resolvedDoctorId ?? widget.doctorId,
        exceptionDate: _exceptionDateController.text.trim(),
        isAvailable: false,
        reason: _reasonController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _feedback = triage
            ? 'Leave recorded. Existing bookings on this date need rescheduling.'
            : 'Leave exception recorded.';
        _feedbackSuccess = true;
      });
      await _loadSlots();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _feedback = errorMessageOf(error);
        _feedbackSuccess = false;
      });
    } finally {
      if (mounted) setState(() => _addingException = false);
    }
  }

  String _formatTime(String raw, [String languageCode = 'en']) =>
      formatEthiopianTime(raw, languageCode: languageCode);

  String _dateLabel(DateTime date, int offset) {
    if (offset == 0) return 'Today';
    const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return '${weekdays[date.weekday % 7]}, ${_monthName(date.month)} ${date.day}';
  }

  String _monthName(int month) => const [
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
  ][month - 1];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = context.colors;
    final profile = _profile;
    final selectedDayBlock = _existingBlocks.where(
      (block) => block.dayOfWeek == _selectedWeekday,
    );
    final dayBlock = selectedDayBlock.isEmpty ? null : selectedDayBlock.first;

    return RefreshIndicator(
      onRefresh: () async {
        await _loadDoctorProfile();
        await _loadSlots();
      },
      child: MediConnectTealPage(
        header: MediConnectTealHeader(
          centerTitle: widget.onBack != null,
          title: widget.title ?? 'Schedule & Availability',
          subtitle: widget.onBack != null
              ? null
              : (profile?.qualification ?? 'Set your weekly appointment hours'),
          onBack: widget.onBack,
          onOpenNotifications: widget.onOpenNotifications,
          hasUnreadNotifications: widget.hasUnreadNotifications,
          actions: [
            StitchIconButton(
              icon: Icons.refresh_rounded,
              tooltip: appStringsOf(context).t('Refresh'),
              onPressed: _loadSlots,
              onTeal: true,
              visualSize: 40,
              iconSize: 20,
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.s16,
            Space.s20,
            Space.s16,
            Space.s24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  StitchAvatar(name: profile?.fullName ?? 'Doctor', size: 44),
                  const SizedBox(width: Space.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile?.fullName ?? 'Your availability',
                          style: text.titleMedium,
                        ),
                        Text(
                          profile?.qualification ??
                              'Set your weekly appointment hours',
                          style: text.bodySmall?.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
                  if (_profileLoading)
                    const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                ],
              ),
              if (_feedback != null) ...[
                const SizedBox(height: Space.s12),
                AuthFeedbackBanner(
                  message: _feedback!,
                  isSuccess: _feedbackSuccess,
                ),
              ],
              const SizedBox(height: Space.s20),
              Text('Working Days', style: text.titleMedium),
              const SizedBox(height: Space.s8),
              // One equal segment per day on a single row; a Wrap stranded the
              // seventh day (Sunday) alone on its own line at phone widths.
              Row(
                children: List.generate(7, (day) {
                  final active = _workingDays.contains(day);
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: day < 6 ? Space.s8 : 0),
                      child: Semantics(
                        button: true,
                        selected: active,
                        label: _dayNames[day],
                        child: ChoiceChip(
                          // shrinkWrap: the padded tap target (48) is wider than a
                          // 1/7-width segment on narrow phones and overflowed the row.
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(_shortDays[day]),
                          selected: active,
                          onSelected: _savingAvailability
                              ? null
                              : (selected) => setState(() {
                                  if (selected) {
                                    _workingDays.add(day);
                                  } else {
                                    _workingDays.remove(day);
                                  }
                                }),
                          showCheckmark: false,
                          selectedColor: colors.primaryContainer,
                          labelStyle: TextStyle(
                            color: active
                                ? colors.onPrimaryContainer
                                : colors.text2,
                            fontWeight: FontWeight.w700,
                          ),
                          side: BorderSide(
                            color: active ? colors.brand : colors.borderSubtle,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: Space.s4,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: Space.s16),
              Text('Working Hours', style: text.titleMedium),
              const SizedBox(height: Space.s8),
              Row(
                children: [
                  // Short labels + HH:MM hints: the long floating labels
                  // overflowed these half-width fields at large text scales.
                  Expanded(
                    child: TextField(
                      controller: _startController,
                      enabled: !_savingAvailability,
                      keyboardType: TextInputType.datetime,
                      decoration: InputDecoration(
                        labelText: appStringsOf(context).t('Start'),
                        hintText: 'HH:MM',
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.s8),
                  Text('–', style: text.titleLarge),
                  const SizedBox(width: Space.s8),
                  Expanded(
                    child: TextField(
                      controller: _endController,
                      enabled: !_savingAvailability,
                      keyboardType: TextInputType.datetime,
                      decoration: InputDecoration(
                        labelText: appStringsOf(context).t('End'),
                        hintText: 'HH:MM',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.s12),
              DropdownButtonFormField<int>(
                // isExpanded: without it the selected item sizes intrinsically
                // and overflows the decorator row at large text scales.
                isExpanded: true,
                initialValue: _durations.contains(_slotDurationMin)
                    ? _slotDurationMin
                    : 30,
                decoration: InputDecoration(labelText: appStringsOf(context).t('Slot duration')),
                items: const [
                  DropdownMenuItem(value: 15, child: Text('15 minutes')),
                  DropdownMenuItem(value: 20, child: Text('20 minutes')),
                  DropdownMenuItem(value: 30, child: Text('30 minutes')),
                ],
                onChanged: _savingAvailability
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _slotDurationMin = value);
                        }
                      },
              ),
              const SizedBox(height: Space.s12),
              FilledButton.icon(
                onPressed: _savingAvailability ? null : _saveAvailability,
                icon: _savingAvailability
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: const Text('Save Availability'),
              ),
              const SizedBox(height: Space.s24),
              Row(
                children: [
                  Expanded(
                    child: Text('Daily Time Slots', style: text.titleLarge),
                  ),
                  if (dayBlock != null)
                    Text(
                      formatEthiopianTimeRange(dayBlock.startTime, dayBlock.endTime, languageCode: appStringsOf(context).lang.name),
                      style: text.bodySmall?.copyWith(color: colors.text2),
                    ),
                ],
              ),
              const SizedBox(height: Space.s8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: List.generate(_slotWindowDays, (offset) {
                    final date = _eatToday().add(Duration(days: offset));
                    final selected = _dateYmd(date) == _dateYmd(_selectedDate);
                    return Padding(
                      padding: const EdgeInsets.only(right: Space.s8),
                      child: ChoiceChip(
                        label: Text(_dateLabel(date, offset)),
                        selected: selected,
                        onSelected: _slotsLoading
                            ? null
                            : (_) {
                                setState(() {
                                  _selectedDate = date;
                                  _exceptionDateController.text = _dateYmd(
                                    date,
                                  );
                                  final block = _existingBlocks.where(
                                    (item) =>
                                        item.dayOfWeek == date.weekday % 7,
                                  );
                                  if (block.isNotEmpty) {
                                    _startController.text =
                                        block.first.startTime;
                                    _endController.text = block.first.endTime;
                                    _slotDurationMin =
                                        block.first.slotDurationMin;
                                  }
                                });
                                _loadSlots();
                              },
                        showCheckmark: false,
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: Space.s12),
              if (_slotsLoading)
                const StitchSkeletonCard()
              else if (_slots.isEmpty)
                StitchEmptyState(
                  icon: Icons.event_busy_outlined,
                  title: 'No slots for this day',
                  subtitle: 'Add this day to your working days and save availability to create slots.',
                )
              else
                StitchCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < _slots.length; i++) ...[
                        _SlotRow(
                          slot: _slots[i],
                          time: _formatTime(_slots[i].startTimeEat, appStringsOf(context).lang.name),
                          busy: _togglingSlotIds.contains(_slots[i].slotId),
                          canToggle:
                              !_togglingSlotIds.contains(_slots[i].slotId) &&
                              _canToggle(_slots[i]),
                          onTap: () => _toggleSlot(_slots[i]),
                        ),
                        if (i != _slots.length - 1) const Divider(height: 1),
                      ],
                    ],
                  ),
                ),
              if (_existingBlocks.isNotEmpty) ...[
                const SizedBox(height: Space.s12),
                Text(
                  'Configured ${_existingBlocks.length} weekly working block${_existingBlocks.length == 1 ? '' : 's'}.',
                  style: text.bodySmall?.copyWith(color: colors.text2),
                ),
              ],
              const SizedBox(height: Space.s24),
              Material(
                type: MaterialType.transparency,
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Record leave or holiday'),
                  subtitle: const Text('Make a full date unavailable'),
                  childrenPadding: const EdgeInsets.only(bottom: Space.s12),
                  children: [
                    TextField(
                      controller: _exceptionDateController,
                      decoration: InputDecoration(
                        labelText: appStringsOf(context).t('Date (YYYY-MM-DD)'),
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    TextField(
                      controller: _reasonController,
                      maxLength: 500,
                      decoration: InputDecoration(
                        labelText: appStringsOf(context).t('Reason (optional)'),
                      ),
                    ),
                    const SizedBox(height: Space.s8),
                    OutlinedButton(
                      onPressed: _addingException ? null : _addException,
                      child: _addingException
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Record unavailable date'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    required this.slot,
    required this.time,
    required this.busy,
    required this.canToggle,
    required this.onTap,
  });

  final TimeSlotItem slot;
  final String time;
  final bool busy;
  final bool canToggle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final blocked = slot.status == 'BLOCKED';
    final booked = slot.status == 'BOOKED' || slot.status == 'RESERVED';
    final label = booked
        ? 'Booked'
        : blocked
        ? 'Blocked'
        : 'Open';
    final tone = booked
        ? StitchBadgeTone.neutral
        : blocked
        ? StitchBadgeTone.error
        : StitchBadgeTone.success;
    return Semantics(
      button: canToggle,
      label:
          '$time, $label${canToggle ? ', tap to ${blocked ? 'unblock' : 'block'}' : ''}',
      child: InkWell(
        onTap: canToggle ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s12,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  time,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              StitchStatusBadge(label: label, tone: tone),
              const SizedBox(width: Space.s8),
              if (busy)
                const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  canToggle
                      ? (blocked
                            ? Icons.lock_open_outlined
                            : Icons.block_outlined)
                      : Icons.lock_outline,
                  size: 20,
                  color: canToggle ? colors.brand : colors.text3,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
