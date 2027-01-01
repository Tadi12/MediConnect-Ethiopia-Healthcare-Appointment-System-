import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/skeletons.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../../discovery/domain/discovery_models.dart';
import '../domain/booking_models.dart';
import '../../../core/utils/error_message.dart';

class SlotBookingScreen extends StatefulWidget {
  const SlotBookingScreen({
    super.key,
    required this.facility,
    required this.doctor,
    required this.slots,
    required this.onConfirmBooking,
    this.onLoadSlots,
    this.onJoinWaitlist,
    this.onVisitTypeChanged,
    this.onConsultationModeChanged,
    this.dependents = const [],
    this.onAddDependent,
    this.onDependentChanged,
    this.showVisitTypeSelector = true,
    this.initialDateYmd,
    this.initialVisitType = 'INITIAL',
    this.initialDependentId,
    this.initialSlotId,
    this.isSubmitting = false,
    this.errorMessage,
    this.isReschedule = false,
    this.rescheduleAlreadyPaid = false,
    this.rescheduleIsInstant = false,
  });

  final FacilitySummary facility;
  final DoctorSummary doctor;
  final List<TimeSlotItem> slots;
  final FutureOr<void> Function(TimeSlotItem slot, String reason)
  onConfirmBooking;
  final Future<List<TimeSlotItem>> Function(String dateYmd)? onLoadSlots;
  final FutureOr<void> Function(String reason)? onJoinWaitlist;
  final ValueChanged<String>? onVisitTypeChanged;
  final ValueChanged<String>? onConsultationModeChanged;
  final List<DependentItem> dependents;
  final Future<DependentItem> Function({
    required String fullName,
    required String dateOfBirth,
    required String relationship,
    String? gender,
  })?
  onAddDependent;
  final ValueChanged<String?>? onDependentChanged;
  final bool showVisitTypeSelector;
  final String? initialDateYmd;
  final String initialVisitType;
  final String? initialDependentId;
  final String? initialSlotId;
  final bool isSubmitting;
  final String? errorMessage;
  final bool isReschedule;
  final bool rescheduleAlreadyPaid;
  final bool rescheduleIsInstant;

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
  bool _joiningWaitlist = false;
  bool _joinedWaitlist = false;

  /// Refreshed in [build]; read after `await` in [_submitBooking], where an
  /// inherited-widget lookup (dependOn) would be illegal.
  bool _reduceMotion = false;

  /// Captured in [build] for the same reason: the success Timer must pop
  /// without performing an inherited-widget lookup outside build.
  NavigatorState? _navigator;
  bool _success = false;
  Timer? _successTimer;
  String? _localError;
  String _visitType = 'INITIAL';
  String _consultationMode = 'IN_PERSON';
  late List<DependentItem> _dependents;
  String? _selectedDependentId;

  @override
  void initState() {
    super.initState();
    _slots = widget.slots;
    _visitType = widget.initialVisitType;
    if (widget.initialSlotId != null) {
      for (final slot in _slots) {
        if (slot.slotId == widget.initialSlotId && slot.isAvailable) {
          _selected = slot;
          break;
        }
      }
    }
    final tomorrow = toEatTime(DateTime.now().toUtc())
        .add(const Duration(days: 1));
    _selectedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    if (widget.initialDateYmd != null) {
      final parsed = DateTime.tryParse(widget.initialDateYmd!);
      if (parsed != null) _selectedDate = parsed;
    }
    _focusedMonth = DateTime(_selectedDate.year, _selectedDate.month);
    _localError = widget.errorMessage;
    _dependents = List<DependentItem>.of(widget.dependents);
    if (widget.initialDependentId != null &&
        _dependents.any((d) => d.dependentId == widget.initialDependentId)) {
      _selectedDependentId = widget.initialDependentId;
    }
  }

  @override
  void dispose() {
    _successTimer?.cancel();
    _reasonController.dispose();
    super.dispose();
  }

  String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Returns 0 for morning, 1 for afternoon, 2 for evening.
  int _slotPeriodIndex(String startTimeEat) {
    final hour = int.tryParse(startTimeEat.trim().split(':').first);
    if (hour == null) return 0;
    if (hour >= 6 && hour < 12) return 0;
    if (hour >= 12 && hour < 18) return 1;
    return 2;
  }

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
        _localError = errorMessageOf(e);
      });
    }
  }

  Future<void> _refreshSlots() async {
    if (widget.onLoadSlots == null) return;
    setState(() {
      _loadingSlots = true;
      _localError = null;
    });
    try {
      final loaded = await widget.onLoadSlots!(_ymd(_selectedDate));
      if (!mounted) return;
      setState(() {
        _slots = loaded;
        _loadingSlots = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingSlots = false;
        _localError = errorMessageOf(e);
      });
    }
  }

  Future<void> _joinWaitlist() async {
    if (widget.onJoinWaitlist == null || _joiningWaitlist || _joinedWaitlist) {
      return;
    }
    setState(() {
      _joiningWaitlist = true;
      _localError = null;
    });
    try {
      await widget.onJoinWaitlist!(_reasonController.text.trim());
      if (!mounted) return;
      setState(() {
        _joiningWaitlist = false;
        _joinedWaitlist = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _joiningWaitlist = false;
        _localError = errorMessageOf(e);
      });
    }
  }

  String _selectedPatientLabel(AppStrings s) {
    if (_selectedDependentId == null) {
      return s.t('Myself');
    }
    for (final d in _dependents) {
      if (d.dependentId == _selectedDependentId) {
        return '${d.fullName} (${d.relationshipLabel})';
      }
    }
    return s.t('Myself');
  }

  Future<void> _openAddDependentSheet(AppStrings s) async {
    if (widget.onAddDependent == null) return;
    final nameCtrl = TextEditingController();
    final dobCtrl = TextEditingController();
    var relationship = 'CHILD';
    var saving = false;
    String? sheetError;

    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: context.colors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Radii.lgValue),
        ),
      ),
      builder: (sheetCtx) {
        final t = Theme.of(sheetCtx).textTheme;
        final c = sheetCtx.colors;
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Space.s16,
                Space.s16,
                Space.s16,
                Space.s16 +
                    MediaQuery.viewPaddingOf(ctx).bottom +
                    MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.t('Add family member'), style: t.titleMedium),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(labelText: s.t('Full name')),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: dobCtrl,
                    decoration: InputDecoration(
                      labelText: s.pick(
                        en: 'Date of birth (YYYY-MM-DD)',
                        am: 'የትውልድ ቀን (YYYY-MM-DD)',
                        om: 'Guyyaa dhalootaa (YYYY-MM-DD)',
                        ti: 'ዕለት ልደት (YYYY-MM-DD)',
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  Text(
                    s.pick(
                      en: 'Relationship',
                      am: 'ዝምድና',
                      om: 'Firooma',
                      ti: 'ዝምድና',
                    ),
                    style: t.labelMedium?.copyWith(color: c.text2),
                  ),
                  const SizedBox(height: Space.s8),
                  Wrap(
                    spacing: Space.s8,
                    runSpacing: Space.s8,
                    children: [
                      for (final opt in const [
                        ('CHILD', 'Child'),
                        ('PARENT', 'Parent'),
                        ('SPOUSE', 'Spouse'),
                        ('OTHER', 'Other'),
                      ])
                        InkWell(
                          borderRadius: Radii.md,
                          onTap: () =>
                              setSheetState(() => relationship = opt.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.s12,
                              vertical: Space.s8,
                            ),
                            decoration: BoxDecoration(
                              color: relationship == opt.$1
                                  ? c.selected
                                  : c.surface1,
                              borderRadius: Radii.md,
                              border: Border.all(
                                color: relationship == opt.$1
                                    ? c.brand
                                    : c.borderSubtle,
                              ),
                            ),
                            child: Text(opt.$2, style: t.bodySmall),
                          ),
                        ),
                    ],
                  ),
                  if (sheetError != null) ...[
                    const SizedBox(height: Space.s12),
                    AuthFeedbackBanner(message: sheetError!),
                  ],
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: saving
                        ? null
                        : () async {
                            final name = nameCtrl.text.trim();
                            final dob = dobCtrl.text.trim();
                            if (name.length < 2 ||
                                !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(dob)) {
                              setSheetState(() {
                                sheetError = 'Enter full name and date of birth as YYYY-MM-DD.';
                              });
                              return;
                            }
                            setSheetState(() {
                              saving = true;
                              sheetError = null;
                            });
                            try {
                              final created = await widget.onAddDependent!(
                                fullName: name,
                                dateOfBirth: dob,
                                relationship: relationship,
                              );
                              if (!mounted) return;
                              setState(() {
                                _dependents = [..._dependents, created];
                                _selectedDependentId = created.dependentId;
                              });
                              widget.onDependentChanged?.call(
                                created.dependentId,
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop();
                            } catch (e) {
                              setSheetState(() {
                                saving = false;
                                sheetError = errorMessageOf(e);
                              });
                            }
                          },
                    child: saving
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(s.t('Save family member')),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      nameCtrl.dispose();
      dobCtrl.dispose();
    });
  }

  Future<void> _submitBooking() async {
    if (_selected == null) return;
    setState(() {
      _localSubmitting = true;
      _localError = null;
    });
    try {
      await widget.onConfirmBooking(_selected!, _reasonController.text.trim());
      if (!mounted) return;
      AppHaptics.impact(context);
      setState(() {
        _success = true;
        _localSubmitting = false;
      });
      _successTimer = Timer(
        Duration(milliseconds: _reduceMotion ? 450 : 950),
        () {
          if (!mounted) return;
          final navigator = _navigator;
          if (navigator != null && navigator.canPop()) navigator.pop();
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _localSubmitting = false;
        _localError = errorMessageOf(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final s = AppStrings(settings.language);
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _navigator = Navigator.of(context);

    final todayEat = toEatTime(DateTime.now().toUtc());
    final baseDay = DateTime(todayEat.year, todayEat.month, todayEat.day);
    final busy = widget.isSubmitting || _localSubmitting;
    final errorMsg = _localError ?? widget.errorMessage;

    if (_success) {
      final title = widget.isReschedule
          ? (widget.rescheduleIsInstant
                ? s.t('Appointment rescheduled')
                : s.pick(
                    en: 'Reschedule request sent',
                    am: 'የቀጠሮ ቀይር ጥያቄ ተልኳል',
                    om: 'Gaaffiin yeroo jijjiiruu ergameera',
                    ti: 'ሕቶ ምቕያር ቆጸራ ተላኢኹ አሎ',
                  ))
          : s.t('Appointment booked');
      final message = widget.isReschedule
          ? (widget.rescheduleIsInstant
                ? (widget.rescheduleAlreadyPaid
                      ? s.pick(
                          en: 'Your new time is confirmed. You do not need to pay again.',
                          am: 'አዲሱ የቀጠሮ ሰዓትዎ ተረጋግጧል። እንደገና መክፈል አያስፈልግም።',
                          om: 'Yeroon haaraan keessan mirkanaa\'eera. Irra deebi\'anii kaffaluu hin barbaachisu.',
                          ti: 'ሓድሽ ሰዓትኩም ተረጋጊጹ ኣሎ። እንደገና ክትከፍሉ ኣይግባእን።',
                        )
                      : s.pick(
                          en: 'Your new time is confirmed. You can find it in your appointments.',
                          am: 'አዲሱ የቀጠሮ ሰዓትዎ ተረጋግጧል። ከቀጠሮዎችዎ ውስጥ ማየት ይችላሉ።',
                          om: 'Yeroon haaraan keessan mirkanaa\'eera. Beellamoota keessan keessatti arguu dandeessu.',
                          ti: 'ሓድሽ ሰዓትኩም ተረጋጊጹ ኣሎ። ኣብ ቆጸራታትኩም ክትረኽብዎ ትኽእሉ።',
                        ))
                : (widget.rescheduleAlreadyPaid
                      ? s.pick(
                          en: 'Reception will approve or reject your new time. You do not need to pay again.',
                          am: 'የመቀበያ ክፍል አዲሱን ሰዓትዎን ይፈቅዳል ወይም ይክዳል። እንደገና መክፈል አያስፈልግም።',
                          om: 'Kutaan simannaa yeroo haaraa keessan ni hayyama ykn ni dida. Irra deebi\'anii kaffaluu hin barbaachisu.',
                          ti: 'ክፍሊ ቅቡልነት ሓድሽ ሰዓትኩም ይፈቕድ ወይ ይኽይድ። እንደገና ክትከፍሉ ኣይግባእን።',
                        )
                      : s.pick(
                          en: 'Reception will approve or reject your new time. You can track it in Bookings.',
                          am: 'የመቀበያ ክፍል አዲሱን ሰዓትዎን ይፈቅዳል ወይም ይክዳል። ከቀጠሮዎች ገጽ ይከታተሉ።',
                          om: 'Kutaan simannaa yeroo haaraa keessan ni hayyama ykn ni dida. Beellamoota keessatti hordofuu dandeessu.',
                          ti: 'ክፍሊ ቅቡልነት ሓድሽ ሰዓትኩም ይፈቕድ ወይ ይኽይድ። ኣብ ቆጸራታት ተኸታተሉ።',
                        )))
          : widget.facility.approvalPolicy == 'AUTO_CONFIRM'
          ? s.pick(
              en: 'Your appointment was booked. Complete the deposit payment in Bookings to confirm it.',
              am: 'ቀጠሮዎ ተመዝግቧል። ለማረጋገጥ ከቀጠሮዎች ገጽ የቅድመ ክፍያ ይክፈሉ።',
              om: 'Beellamni keessan olkaa\'ameera. Mirkaneessuuf Beellamoota keessatti kaffaltii duraa xumuraa.',
              ti: 'ቆጸራኹም ተመዝጊቡ ኣሎ። ንምርግጋጽ ኣብ ቆጸራታት መቐደም ክፍሊት ዛዚምኩም።',
            )
          : s.pick(
              en: 'Your request was sent to the doctor. Track its status in Bookings.',
              am: 'ጥያቄዎ ወደ ሐኪሙ ተልኳል። ሁኔታውን ከቀጠሮዎች ገጽ ይከታተሉ።',
              om: 'Gaaffiin keessan gara doktoraa ergameera. Haala isaa Beellamoota keessatti hordofaa.',
              ti: 'ሕቶኹም ናብ ሓኪም ተላኢኹ ኣሎ። ኩነታቱ ኣብ ቆጸራታት ተኸታተሉ።',
            );
      return Scaffold(
        body: SafeArea(
          top: false,
          child: MediConnectTealPage(
            header: MediConnectTealHeader(
              centerTitle: true,
              title: widget.isReschedule
                  ? s.t('Reschedule appointment')
                  : s.t('Book appointment'),
              onBack: () => Navigator.of(context).maybePop(),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.s24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 72,
                        color: c.success,
                      ),
                      const SizedBox(height: Space.s16),
                      Text(
                        title,
                        style: t.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: Space.s8),
                      Text(
                        message,
                        style: t.bodyMedium?.copyWith(color: c.text2),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
            return MediConnectTealPage(
              header: MediConnectTealHeader(
                centerTitle: true,
                title: s.t('Select appointment slot'),
                onBack: () => Navigator.of(context).maybePop(),
              ),
              onRefresh: _refreshSlots,
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      edge,
                      Space.s20,
                      edge,
                      Space.s32,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _BookingStepTracker(
                          s: s,
                          isReschedule: widget.isReschedule,
                          hasSlot: _selected != null,
                          hasReason: _reasonController.text.trim().isNotEmpty,
                          completed: _success,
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
                                        widget
                                            .doctor
                                            .qualification!
                                            .isNotEmpty) ...[
                                      const SizedBox(height: Space.s2),
                                      Text(
                                        widget.doctor.qualification!,
                                        style: t.bodySmall?.copyWith(
                                          color: c.text2,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: Space.s2),
                                    Text(
                                      widget.facility.name,
                                      style: t.bodySmall?.copyWith(
                                        color: c.text2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: AppMotion.medium,
                          switchInCurve: AppMotion.ease,
                          switchOutCurve: AppMotion.ease,
                          child: errorMsg == null
                              ? const SizedBox.shrink()
                              : Padding(
                                  key: ValueKey(errorMsg),
                                  padding: const EdgeInsets.only(
                                    top: Space.s16,
                                  ),
                                  child: AuthFeedbackBanner(message: errorMsg),
                                ),
                        ),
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
                          s.t('Available times (Ethiopian time)'),
                          style: t.titleSmall,
                        ),
                        const SizedBox(height: Space.s12),
                        AnimatedSwitcher(
                          duration: AppMotion.medium,
                          switchInCurve: AppMotion.ease,
                          switchOutCurve: AppMotion.ease,
                          child: _loadingSlots
                              ? const SlotBookingSkeleton(
                                  key: ValueKey('slots-loading'),
                                )
                              : !_slots.any((s) => s.isAvailable)
                              ? Column(
                                  key: const ValueKey('slots-empty'),
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    StitchEmptyState(
                                      icon: Icons.event_busy_outlined,
                                      title: s.t('No slots available'),
                                      subtitle: s.t(
                                        'Choose another date or join the waitlist to be notified if a slot opens.',
                                      ),
                                    ),
                                    if (!widget.isReschedule &&
                                        widget.onJoinWaitlist != null) ...[
                                      const SizedBox(height: Space.s12),
                                      if (_joinedWaitlist)
                                        Container(
                                          padding: const EdgeInsets.all(
                                            Space.s12,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.surface1,
                                            borderRadius: Radii.md,
                                            border: Border.all(
                                              color: c.success,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons
                                                    .check_circle_outline_rounded,
                                                size: 20,
                                                color: c.success,
                                              ),
                                              const SizedBox(width: Space.s8),
                                              Expanded(
                                                child: Text(
                                                  s.t(
                                                    'You are on the waitlist. We will notify you when a slot opens.',
                                                  ),
                                                  style: t.bodySmall?.copyWith(
                                                    color: c.text1,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        OutlinedButton.icon(
                                          onPressed: _joiningWaitlist
                                              ? null
                                              : _joinWaitlist,
                                          icon: _joiningWaitlist
                                              ? const SizedBox.square(
                                                  dimension: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                      ),
                                                )
                                              : const Icon(
                                                  Icons.hourglass_top_outlined,
                                                  size: 20,
                                                ),
                                          label: Text(s.t('Join Waitlist')),
                                        ),
                                    ],
                                  ],
                                )
                              : LayoutBuilder(
                                  key: ValueKey('slots-${_ymd(_selectedDate)}'),
                                  builder: (context, outerConstraints) {
                                    final groups = <int, List<TimeSlotItem>>{};
                                    for (final slot in _slots) {
                                      groups
                                          .putIfAbsent(
                                            _slotPeriodIndex(slot.startTimeEat),
                                            () => [],
                                          )
                                          .add(slot);
                                    }
                                    final titles = [
                                      s.pick(
                                        en: 'Morning',
                                        am: 'ጠዋት',
                                        om: 'Ganama',
                                        ti: 'ቅድሚ ቀትሪ',
                                      ),
                                      s.pick(
                                        en: 'Afternoon',
                                        am: 'ከሰዓት',
                                        om: 'Waaree',
                                        ti: 'ድሕሪ ቀትሪ',
                                      ),
                                      s.pick(
                                        en: 'Evening',
                                        am: 'ምሽት',
                                        om: 'Galgala',
                                        ti: 'ምሸት',
                                      ),
                                    ];
                                    final orderedKeys = groups.keys.toList()
                                      ..sort();
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        for (
                                          var i = 0;
                                          i < orderedKeys.length;
                                          i++
                                        ) ...[
                                          if (i > 0)
                                            const SizedBox(height: Space.s8),
                                          _SlotAccordion(
                                            title:
                                                '${titles[orderedKeys[i]]} (${groups[orderedKeys[i]]!.length})',
                                            initiallyExpanded: true,
                                            child: LayoutBuilder(
                                              builder: (context, slotConstraints) {
                                                final width =
                                                    slotConstraints.maxWidth;
                                                final columns = width >= 560
                                                    ? 4
                                                    : width >= 400
                                                    ? 3
                                                    : 2;
                                                final cardWidth =
                                                    (width -
                                                        Space.s8 *
                                                            (columns - 1)) /
                                                    columns;
                                                return Wrap(
                                                  spacing: Space.s8,
                                                  runSpacing: Space.s8,
                                                  children: groups[orderedKeys[i]]!.map((
                                                    slot,
                                                  ) {
                                                    final isSelected =
                                                        _selected?.slotId ==
                                                        slot.slotId;
                                                    final label =
                                                        formatEthiopianTimeRange(
                                                          slot.startTimeEat,
                                                          slot.endTimeEat,
                                                          languageCode:
                                                              s.lang.name,
                                                        );
                                                    return SizedBox(
                                                      width: cardWidth,
                                                      height: 48,
                                                      child: Semantics(
                                                        selected: isSelected,
                                                        button: true,
                                                        enabled:
                                                            slot.isAvailable,
                                                        label: label,
                                                        child: InkWell(
                                                          borderRadius:
                                                              Radii.md,
                                                          onTap:
                                                              slot.isAvailable
                                                              ? () => setState(
                                                                  () =>
                                                                      _selected =
                                                                          slot,
                                                                )
                                                              : null,
                                                          child: AnimatedContainer(
                                                            duration:
                                                                AppMotion.fast,
                                                            curve:
                                                                AppMotion.ease,
                                                            alignment: Alignment
                                                                .center,
                                                            padding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      Space.s8,
                                                                  vertical:
                                                                      Space.s4,
                                                                ),
                                                            decoration: BoxDecoration(
                                                              color: isSelected
                                                                  ? c.selected
                                                                  : (slot.isAvailable
                                                                        ? c.surface1
                                                                        : c.surface2),
                                                              borderRadius:
                                                                  Radii.md,
                                                              border: Border.all(
                                                                color:
                                                                    isSelected
                                                                    ? c.brand
                                                                    : c.borderSubtle,
                                                                width:
                                                                    isSelected
                                                                    ? 1.5
                                                                    : 1,
                                                              ),
                                                            ),
                                                            child: FittedBox(
                                                              fit: BoxFit
                                                                  .scaleDown,
                                                              child: Text(
                                                                label,
                                                                style: t.bodyMedium?.copyWith(
                                                                  color:
                                                                      slot.isAvailable
                                                                      ? c.text1
                                                                      : c.text3,
                                                                  fontFeatures:
                                                                      AppType
                                                                          .tabular,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    );
                                                  }).toList(),
                                                );
                                              },
                                            ),
                                          ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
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
                                  widget.isReschedule
                                      ? (widget.rescheduleIsInstant
                                            ? (widget.rescheduleAlreadyPaid
                                                  ? s.pick(
                                                      en: 'Your new time is confirmed instantly. Your payment and QR ticket are kept, so you do not need to pay again.',
                                                      am: 'አዲሱ የቀጠሮ ሰዓትዎ ወዲያውኑ ተረጋግጧል። ክፍያዎና የQR ቲኬትዎ ይቆያሉ፤ እንደገና መክፈል አያስፈልግም።',
                                                      om: 'Yeroon haaraan keessan battalumatti mirkanaa\'eera. Kaffaltiin fi tikkeetiin QR keessan ni turu, kanaaf irra deebi\'anii kaffaluu hin barbaachisu.',
                                                      ti: 'ሓድሽ ሰዓትኩም ብቕልጡፍ ተረጋጊጹ ኣሎ። ክፍሊትኩምን ትኬት QR ኩምን ይቕጽሉ፣ እንደገና ክትከፍሉ ኣይግባእን።',
                                                    )
                                                  : s.pick(
                                                      en: 'Your new time is confirmed instantly. Any required deposit stays on the same appointment.',
                                                      am: 'አዲሱ የቀጠሮ ሰዓትዎ ወዲያውኑ ተረጋግጧል። የሚያስፈልገው ቅድመ ክፍያ በዚያው ቀጠሮ ላይ ይቆያል።',
                                                      om: 'Yeroon haaraan keessan battalumatti mirkanaa\'eera. Kaffaltiin duraa barbaachisu beellama kana irratti ni turu.',
                                                      ti: 'ሓድሽ ሰዓትኩም ብቕልጡፍ ተረጋጊጹ ኣሎ። ዚድለ መቐደም ክፍሊት ኣብቲ ቆጸራ ይቕጽል።',
                                                    ))
                                            : (widget.rescheduleAlreadyPaid
                                                  ? s.pick(
                                                      en: 'Reception will approve or reject your new time. Your payment and QR ticket are kept, so you do not need to pay again.',
                                                      am: 'የመቀበያ ክፍል አዲሱን ሰዓትዎን ይፈቅዳል ወይም ይክዳል። ክፍያዎና የQR ቲኬትዎ ይቆያሉ፤ እንደገና መክፈል አያስፈልግም።',
                                                      om: 'Kutaan simannaa yeroo haaraa keessan ni hayyama ykn ni dida. Kaffaltiin fi tikkeetiin QR keessan ni turu, kanaaf irra deebi\'anii kaffaluu hin barbaachisu.',
                                                      ti: 'ክፍሊ ቅቡልነት ሓድሽ ሰዓትኩም ይፈቕድ ወይ ይኽይድ። ክፍሊትኩምን ትኬት QR ኩምን ይቕጽሉ፣ እንደገና ክትከፍሉ ኣይግባእን።',
                                                    )
                                                  : s.pick(
                                                      en: 'Reception will approve or reject your new time. Any required deposit stays on the same appointment.',
                                                      am: 'የመቀበያ ክፍል አዲሱን ሰዓትዎን ይፈቅዳል ወይም ይክዳል። የሚያስፈልገው ቅድመ ክፍያ በዚያው ቀጠሮ ላይ ይቆያል።',
                                                      om: 'Kutaan simannaa yeroo haaraa keessan ni hayyama ykn ni dida. Kaffaltiin duraa barbaachisu beellama kana irratti ni turu.',
                                                      ti: 'ክፍሊ ቅቡልነት ሓድሽ ሰዓትኩም ይፈቕድ ወይ ይኽይድ። ዚድለ መቐደም ክፍሊት ኣብቲ ቆጸራ ይቕጽል።',
                                                    )))
                                      : widget.facility.approvalPolicy ==
                                            'MANUAL'
                                      ? s.pick(
                                          en: 'Your request will be sent to reception for review. Your QR ticket unlocks once approved.',
                                          am: 'ጥያቄዎ ወደ መቀበያ ክፍል ለግምገማ ይላካል። ከተፈቀደ በኋላ የQR ቲኬትዎ ይከፈታል።',
                                          om: 'Gaaffiin keessan gara kutaa simannaa gamaaggamaaf ergama. Erga hayyamamee booda tikkeetiin QR keessan banama.',
                                          ti: 'ሕቶኹም ናብ ክፍሊ ቅቡልነት ንግምገማ ክልኣኽ እዩ። ምስ ተፈቕደ ትኬት QR ክኽፈት እዩ።',
                                        )
                                      : s.pick(
                                          en: 'Your appointment request will be sent to ${widget.doctor.fullName}. Initial status is Pending until the doctor approves.',
                                          am: 'ጥያቄዎ ለ ${widget.doctor.fullName} ይላካል። ሐኪሙ እስኪያረጋግጥ ድረስ በመጠባበቅ ላይ ይቆያል።',
                                          om: 'Gaaffiin beellama keessanii gara ${widget.doctor.fullName} ergama. Hanga doktorri hayyamutti haalli jalqabaa Eegaa dha.',
                                          ti: 'ሕቶ ቆጸራኹም ናብ ${widget.doctor.fullName} ክልኣኽ እዩ። ክሳብ ሓኪም ዘፍቅድ ኣብ ምጽባይ ይጸንሕ።',
                                        ),
                                  style: t.bodySmall?.copyWith(
                                    color: c.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!widget.isReschedule &&
                            (_dependents.isNotEmpty ||
                                widget.onAddDependent != null)) ...[
                          const SizedBox(height: Space.s16),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  s.t('Booking for'),
                                  style: t.titleSmall,
                                ),
                              ),
                              if (widget.onAddDependent != null)
                                TextButton.icon(
                                  onPressed: () => _openAddDependentSheet(s),
                                  icon: const Icon(
                                    Icons.person_add_outlined,
                                    size: 18,
                                  ),
                                  label: Text(s.t('Add family member')),
                                ),
                            ],
                          ),
                          const SizedBox(height: Space.s8),
                          Wrap(
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              InkWell(
                                borderRadius: Radii.md,
                                onTap: () {
                                  setState(() => _selectedDependentId = null);
                                  widget.onDependentChanged?.call(null);
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: Space.s12,
                                    vertical: Space.s8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selectedDependentId == null
                                        ? c.selected
                                        : c.surface1,
                                    borderRadius: Radii.md,
                                    border: Border.all(
                                      color: _selectedDependentId == null
                                          ? c.brand
                                          : c.borderSubtle,
                                    ),
                                  ),
                                  child: Text(
                                    s.t('Myself'),
                                    style: t.bodyMedium,
                                  ),
                                ),
                              ),
                              for (final dep in _dependents)
                                InkWell(
                                  borderRadius: Radii.md,
                                  onTap: () {
                                    setState(
                                      () => _selectedDependentId =
                                          dep.dependentId,
                                    );
                                    widget.onDependentChanged?.call(
                                      dep.dependentId,
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: Space.s12,
                                      vertical: Space.s8,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          _selectedDependentId ==
                                              dep.dependentId
                                          ? c.selected
                                          : c.surface1,
                                      borderRadius: Radii.md,
                                      border: Border.all(
                                        color:
                                            _selectedDependentId ==
                                                dep.dependentId
                                            ? c.brand
                                            : c.borderSubtle,
                                      ),
                                    ),
                                    child: Text(
                                      '${dep.fullName} · ${dep.relationshipLabel}',
                                      style: t.bodyMedium,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (widget.showVisitTypeSelector) ...[
                          const SizedBox(height: Space.s16),
                          Text(s.t('Visit type'), style: t.titleSmall),
                          const SizedBox(height: Space.s8),
                          Wrap(
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              for (final opt in [
                                ('INITIAL', s.t('Initial visit')),
                                ('FOLLOW_UP', s.t('Follow-up')),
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
                        if (widget.showVisitTypeSelector &&
                            !widget.isReschedule) ...[
                          const SizedBox(height: Space.s16),
                          Text(
                            s.t('Consultation type'),
                            style: t.titleSmall,
                          ),
                          const SizedBox(height: Space.s8),
                          Wrap(
                            spacing: Space.s8,
                            runSpacing: Space.s8,
                            children: [
                              for (final opt in [
                                ('IN_PERSON', Icons.local_hospital_outlined, s.t('In person')),
                                ('VIDEO', Icons.videocam_outlined, s.t('Video call')),
                              ])
                                ChoiceChip(
                                  avatar: Icon(
                                    opt.$2,
                                    size: 18,
                                    color: _consultationMode == opt.$1
                                        ? c.onBrand
                                        : c.text2,
                                  ),
                                  label: Text(opt.$3),
                                  selected: _consultationMode == opt.$1,
                                  onSelected: (_) {
                                    setState(
                                      () => _consultationMode = opt.$1,
                                    );
                                    widget.onConsultationModeChanged?.call(
                                      opt.$1,
                                    );
                                  },
                                  selectedColor: c.brand,
                                  backgroundColor: c.surface1,
                                  labelStyle: t.labelMedium?.copyWith(
                                    color: _consultationMode == opt.$1
                                        ? c.onBrand
                                        : c.text1,
                                  ),
                                  shape: const StadiumBorder(),
                                  side: BorderSide(
                                    color: _consultationMode == opt.$1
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
                            labelText: s.t('Reason for visit (optional)'),
                          ),
                        ),
                        if (_selected != null) ...[
                          const SizedBox(height: Space.s16),
                          StitchCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.t('Booking summary'),
                                  style: t.titleSmall,
                                ),
                                const SizedBox(height: Space.s8),
                                Text(
                                  settings.calendar == CalendarPreference.ec
                                      ? '${EthiopianDate.fromGregorian(_selectedDate).format()} · ${formatEthiopianTimeRange(_selected!.startTimeEat, _selected!.endTimeEat, languageCode: s.lang.name)}'
                                      : '${_ymd(_selectedDate)} · ${formatEthiopianTimeRange(_selected!.startTimeEat, _selected!.endTimeEat, languageCode: s.lang.name)}',
                                  style: t.bodyMedium?.copyWith(
                                    fontFeatures: AppType.tabular,
                                  ),
                                ),
                                const SizedBox(height: Space.s4),
                                Text(
                                  '${_selectedPatientLabel(s)} · ${_visitType == 'FOLLOW_UP' ? s.t('Follow-up') : s.t('Initial visit')} · ${_consultationMode == 'VIDEO' ? s.t('Video call') : s.t('In person')} · ${widget.doctor.consultationFeeEtb.toStringAsFixed(0)} ETB',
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
              AnimatedSwitcher(
                duration: AppMotion.medium,
                switchInCurve: AppMotion.ease,
                switchOutCurve: AppMotion.ease,
                child: errorMsg == null
                    ? const SizedBox.shrink()
                    : Padding(
                        key: ValueKey('bottom-$errorMsg'),
                        padding: const EdgeInsets.only(bottom: Space.s8),
                        child: AuthFeedbackBanner(message: errorMsg),
                      ),
              ),
              FilledButton(
                onPressed: (_selected == null || busy) ? null : _submitBooking,
                child: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(s.t('Confirm booking')),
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
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    final leadingBlanks = firstOfMonth.weekday - 1;
    final minDayOnly = DateTime(minDate.year, minDate.month, minDate.day);
    final selectedOnly = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );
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
                  tooltip: appStringsOf(context).t('Previous month'),
                  onPressed: () => onMonthChanged(
                    DateTime(focusedMonth.year, focusedMonth.month - 1),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: appStringsOf(context).t('Next month'),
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
                for (final wd in const [
                  'Mo',
                  'Tu',
                  'We',
                  'Th',
                  'Fr',
                  'Sa',
                  'Su',
                ])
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
                              color: isSelected ? c.brand : c.surface1,
                              borderRadius: Radii.md,
                              border: Border.all(
                                color: isSelected ? c.brand : c.surface1,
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

class _BookingStepTracker extends StatelessWidget {
  const _BookingStepTracker({
    required this.s,
    required this.isReschedule,
    required this.hasSlot,
    required this.hasReason,
    required this.completed,
  });

  final AppStrings s;
  final bool isReschedule;
  final bool hasSlot;
  final bool hasReason;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final steps = isReschedule
        ? <(String, String)>[
            (s.t('New date'), '1'),
            (s.t('New time'), '2'),
            (s.t('Confirm'), '3'),
          ]
        : <(String, String)>[
            (s.t('Date'), '1'),
            (s.t('Time slot'), '2'),
            (s.t('Visit details'), '3'),
            (s.t('Confirm'), '4'),
          ];

    final activeIndex = completed
        ? steps.length - 1
        : !hasSlot
        ? 1
        : hasReason
        ? steps.length - 1
        : 2;

    return Semantics(
      label: s.pick(
        en: 'Step ${activeIndex + 1} of ${steps.length} · ${steps[activeIndex].$1}',
        am: 'ደረጃ ${activeIndex + 1} ከ ${steps.length} · ${steps[activeIndex].$1}',
        om: 'Tarkaanfii ${activeIndex + 1} / ${steps.length} · ${steps[activeIndex].$1}',
        ti: 'ደረጃ ${activeIndex + 1} ካብ ${steps.length} · ${steps[activeIndex].$1}',
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < steps.length; i++)
            Expanded(
              child: _BookingStepItem(
                number: steps[i].$2,
                label: steps[i].$1,
                done: completed || i < activeIndex,
                active: !completed && i == activeIndex,
                isFirst: i == 0,
                isLast: i == steps.length - 1,
              ),
            ),
        ],
      ),
    );
  }
}

class _BookingStepItem extends StatelessWidget {
  const _BookingStepItem({
    required this.number,
    required this.label,
    required this.done,
    required this.active,
    required this.isFirst,
    required this.isLast,
  });

  final String number;
  final String label;
  final bool done;
  final bool active;
  final bool isFirst;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final bg = done
        ? c.success
        : active
        ? c.brand
        : c.surface2;
    final fg = done || active ? c.onBrand : c.text2;
    final labelColor = done
        ? c.success
        : active
        ? c.text1
        : c.text2;

    Widget connector() => Container(height: 3, color: c.borderSubtle);

    return Column(
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              Expanded(child: isFirst ? const SizedBox.shrink() : connector()),
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: done
                    ? Icon(
                        Icons.check_circle_outline_rounded,
                        size: 26,
                        color: fg,
                      )
                    : Text(
                        number,
                        style: t.titleMedium?.copyWith(
                          color: fg,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
              Expanded(child: isLast ? const SizedBox.shrink() : connector()),
            ],
          ),
        ),
        const SizedBox(height: Space.s8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s2),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.labelLarge?.copyWith(
              color: labelColor,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _SlotAccordion extends StatelessWidget {
  const _SlotAccordion({
    required this.title,
    required this.initiallyExpanded,
    required this.child,
  });

  final String title;
  final bool initiallyExpanded;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Material(
      color: c.surface1,
      shape: RoundedRectangleBorder(
        borderRadius: Radii.md,
        side: BorderSide(color: c.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: Space.s12),
          childrenPadding: const EdgeInsets.fromLTRB(
            Space.s12,
            0,
            Space.s12,
            Space.s12,
          ),
          title: Text(title, style: t.titleSmall),
          iconColor: c.brand,
          collapsedIconColor: c.text2,
          children: [child],
        ),
      ),
    );
  }
}
