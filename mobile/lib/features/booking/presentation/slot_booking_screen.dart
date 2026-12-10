import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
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
    this.isSubmitting = false,
    this.errorMessage,
  });

  final FacilitySummary facility;
  final DoctorSummary doctor;
  final List<TimeSlotItem> slots;
  final void Function(TimeSlotItem slot, String reason) onConfirmBooking;
  final bool isSubmitting;
  final String? errorMessage;

  @override
  State<SlotBookingScreen> createState() => _SlotBookingScreenState();
}

class _SlotBookingScreenState extends State<SlotBookingScreen> {
  TimeSlotItem? _selected;
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsCubit>().state;
    final isAm = settings.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    final tomorrow = toEatTime(DateTime.now().toUtc())
        .add(const Duration(days: 1));
    final dateText = settings.calendar == CalendarPreference.ec
        ? EthiopianDate.fromGregorian(tomorrow).format(amharic: isAm)
        : '${tomorrow.year}-${tomorrow.month.toString().padLeft(2, '0')}-${tomorrow.day.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: Text(isAm ? 'ሰዓት ይምረጡ' : 'Select appointment slot'),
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
                      if (widget.errorMessage != null) ...[
                        const SizedBox(height: Space.s16),
                        AuthFeedbackBanner(message: widget.errorMessage!),
                      ],
                      const SizedBox(height: Space.s20),
                      Text(
                        isAm ? 'ክፍት ሰዓታት (EAT)' : 'Available times (EAT)',
                        style: t.titleSmall,
                      ),
                      const SizedBox(height: Space.s12),
                      if (widget.slots.isEmpty)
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
                          children: widget.slots.map((slot) {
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
          child: FilledButton(
            onPressed: (_selected == null || widget.isSubmitting)
                ? null
                : () => widget.onConfirmBooking(
                      _selected!,
                      _reasonController.text.trim(),
                    ),
            child: widget.isSubmitting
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
        ),
      ),
    );
  }
}
