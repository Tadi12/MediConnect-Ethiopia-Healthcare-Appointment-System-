import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/utils/ethiopian_calendar.dart';
import '../../../design/stitch_widgets.dart';
import '../../../design/tokens.dart';
import '../../auth/presentation/widgets/auth_feedback_banner.dart';
import '../domain/booking_models.dart';
import 'booking_bloc.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({
    super.key,
    required this.onOpenTicket,
    required this.onCancelAppointment,
    required this.onRefresh,
    this.onBookAppointment,
    this.onBrowseFacilities,
    this.onRescheduleAppointment,
    this.onSubmitReview,
    this.onPayDeposit,
    this.onAcceptWaitlistOffer,
    this.onDeclineWaitlistOffer,
    this.onLeaveWaitlist,
    this.onLoadQueueStatus,
    this.onOpenNotifications,
    this.hasUnreadNotifications = false,
  });

  final void Function(AppointmentItem appointment) onOpenTicket;
  final void Function(AppointmentItem appointment) onCancelAppointment;
  final VoidCallback onRefresh;
  final VoidCallback? onBookAppointment;
  final VoidCallback? onBrowseFacilities;
  final void Function(AppointmentItem appointment)? onRescheduleAppointment;
  final void Function(AppointmentItem appointment, int rating, String comment)?
  onSubmitReview;
  final void Function(AppointmentItem appointment)? onPayDeposit;
  final void Function(WaitlistEntryItem entry)? onAcceptWaitlistOffer;
  final void Function(WaitlistEntryItem entry)? onDeclineWaitlistOffer;
  final void Function(WaitlistEntryItem entry)? onLeaveWaitlist;
  final Future<QueueStatusItem> Function(AppointmentItem appointment)?
  onLoadQueueStatus;
  final VoidCallback? onOpenNotifications;
  final bool hasUnreadNotifications;

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  String _statusFilter = 'All';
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

  void _openDetailsSheet(BuildContext context, AppointmentItem appt) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final isConfirmed =
        appt.status == 'Confirmed' ||
        appt.status == 'Checked-In' ||
        appt.status == 'Completed';

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: c.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(Radii.xlValue),
        ),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.85,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (sheetCtx, controller) => ListView(
            controller: controller,
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              Space.s16,
              Space.s16,
              Space.s16 + MediaQuery.viewPaddingOf(sheetCtx).bottom,
            ),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  StitchIconButton(
                    icon: Icons.close,
                    tooltip: 'Close',
                    visualSize: 36,
                    iconSize: 18,
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                  Expanded(
                    child: Text(
                      'Appointment Details',
                      style: t.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
              const SizedBox(height: Space.s16),

              // Status & Reference Card
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: Space.s8,
                      runSpacing: Space.s4,
                      children: [
                        StitchStatusBadge.forStatus(appt.status),
                        StitchMonoBadge(text: appt.referenceCode),
                      ],
                    ),
                    const SizedBox(height: Space.s12),
                    Text(
                      appt.status == 'Pending'
                          ? 'Your appointment request has been sent to ${appt.doctorName ?? 'the doctor'}. You will receive a notification and QR ticket once reviewed.'
                          : appt.status == 'Confirmed'
                          ? 'Your appointment is confirmed. Show your QR ticket at the facility reception desk.'
                          : 'Status: ${appt.status}.',
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s12),

              // Doctor & Facility Card
              StitchCard(
                child: Row(
                  children: [
                    StitchAvatar(name: appt.doctorName ?? 'Doctor', size: 48),
                    const SizedBox(width: Space.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appt.doctorName ?? 'Assigned doctor',
                            style: t.titleSmall,
                          ),
                          if (appt.facilityName != null) ...[
                            const SizedBox(height: Space.s2),
                            Text(
                              appt.facilityName!,
                              style: t.bodyMedium?.copyWith(color: c.text2),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s12),

              // Visit Metadata
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Visit Information', style: t.titleSmall),
                    const SizedBox(height: Space.s12),
                    _DetailRow(
                      label: 'Appointment Date',
                      value: appt.appointmentDate,
                    ),
                    const SizedBox(height: Space.s8),
                    _DetailRow(
                      label: 'Time Slot',
                      value: '${appt.startTime} - ${appt.endTime}',
                    ),
                    const SizedBox(height: Space.s8),
                    _DetailRow(label: 'Visit Type', value: appt.visitType),
                    if (appt.dependentName != null) ...[
                      const SizedBox(height: Space.s8),
                      _DetailRow(
                        label: 'Patient',
                        value: appt.dependentRelationship != null
                            ? '${appt.dependentName} (${appt.dependentRelationship})'
                            : appt.dependentName!,
                      ),
                    ],
                    if (appt.reasonForVisit != null &&
                        appt.reasonForVisit!.isNotEmpty) ...[
                      const SizedBox(height: Space.s12),
                      Divider(color: c.borderSubtle, height: 1),
                      const SizedBox(height: Space.s12),
                      Text(
                        'Clinical Reason',
                        style: t.labelSmall?.copyWith(color: c.text2),
                      ),
                      const SizedBox(height: Space.s4),
                      Text(appt.reasonForVisit!, style: t.bodyMedium),
                    ],
                  ],
                ),
              ),
              if (appt.consultationSummary != null &&
                      appt.consultationSummary!.isNotEmpty ||
                  (appt.followUpRecommendation != null &&
                      appt.followUpRecommendation != 'NONE')) ...[
                const SizedBox(height: Space.s12),
                StitchCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Visit Summary', style: t.titleSmall),
                      if (appt.consultationSummary != null &&
                          appt.consultationSummary!.isNotEmpty) ...[
                        const SizedBox(height: Space.s8),
                        Text(appt.consultationSummary!, style: t.bodyMedium),
                      ],
                      if (appt.followUpRecommendation != null &&
                          appt.followUpRecommendation != 'NONE') ...[
                        const SizedBox(height: Space.s8),
                        Text(
                          _followUpLabel(appt.followUpRecommendation, false) ??
                              '',
                          style: t.bodySmall?.copyWith(color: c.brand),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: Space.s12),

              // Request Progress Timeline
              StitchCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Request Progress', style: t.titleSmall),
                    const SizedBox(height: Space.s12),
                    _TimelineStep(
                      icon: Icons.check_rounded,
                      bg: c.successContainer,
                      fg: c.onSuccessContainer,
                      title: 'Request Submitted',
                      subtitle:
                          'Sent to ${appt.doctorName ?? 'assigned doctor'}',
                    ),
                    const SizedBox(height: Space.s12),
                    _TimelineStep(
                      icon: isConfirmed
                          ? Icons.check_rounded
                          : Icons.schedule_rounded,
                      bg: isConfirmed ? c.successContainer : c.warningContainer,
                      fg: isConfirmed
                          ? c.onSuccessContainer
                          : c.onWarningContainer,
                      title: 'Doctor Review',
                      subtitle: isConfirmed
                          ? 'Approved by ${appt.doctorName ?? 'doctor'}'
                          : 'Waiting for ${appt.doctorName ?? 'doctor'} to approve',
                    ),
                    const SizedBox(height: Space.s12),
                    _TimelineStep(
                      icon: Icons.qr_code_2_rounded,
                      bg: isConfirmed ? c.primaryContainer : c.surface2,
                      fg: isConfirmed ? c.onPrimaryContainer : c.text2,
                      title: 'QR Check-In Ticket',
                      subtitle: isConfirmed
                          ? 'Ready for reception check-in'
                          : 'Issued automatically after approval',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.s16),

              if (appt.status == 'Confirmed')
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    widget.onOpenTicket(appt);
                  },
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('View QR Ticket'),
                ),
              if ((appt.status == 'Checked-In' || appt.status == 'Confirmed') &&
                  widget.onLoadQueueStatus != null) ...[
                const SizedBox(height: Space.s12),
                _LiveQueueCard(
                  appointment: appt,
                  isAm: false,
                  onLoad: () => widget.onLoadQueueStatus!(appt),
                ),
              ],
              if (appt.needsDeposit && widget.onPayDeposit != null) ...[
                const SizedBox(height: Space.s8),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    widget.onPayDeposit!(appt);
                  },
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: const Text('Pay deposit'),
                ),
              ],
              if (appt.status == 'Pending' || appt.status == 'Confirmed') ...[
                const SizedBox(height: Space.s8),
                Row(
                  children: [
                    if (appt.status == 'Confirmed' &&
                        widget.onRescheduleAppointment != null)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            widget.onRescheduleAppointment!(appt);
                          },
                          child: const Text('Reschedule'),
                        ),
                      ),
                    if (appt.status == 'Confirmed' &&
                        widget.onRescheduleAppointment != null)
                      const SizedBox(width: Space.s8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: c.errorContainer,
                          foregroundColor: c.onErrorContainer,
                          side: BorderSide(color: c.danger),
                        ),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          widget.onCancelAppointment(appt);
                        },
                        child: const Text('Cancel Request'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _openReviewSheet(BuildContext context, AppointmentItem appt) {
    int selectedRating = 5;
    final commentController = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final t = Theme.of(ctx).textTheme;
          final c = ctx.colors;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              Space.s16,
              Space.s16,
              Space.s16,
              Space.s16 +
                  MediaQuery.viewPaddingOf(ctx).bottom +
                  MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Rate your visit', style: t.titleLarge),
                  const SizedBox(height: Space.s8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: StitchMonoBadge(text: appt.referenceCode),
                  ),
                  const SizedBox(height: Space.s16),
                  Wrap(
                    spacing: Space.s4,
                    children: List.generate(5, (i) {
                      final star = i + 1;
                      return IconButton(
                        tooltip: '$star stars',
                        onPressed: () =>
                            setSheetState(() => selectedRating = star),
                        icon: Icon(
                          star <= selectedRating
                              ? Icons.star_outlined
                              : Icons.star_outline,
                          color: star <= selectedRating ? c.brand : c.text3,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: Space.s12),
                  TextField(
                    controller: commentController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Comments (optional)',
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  FilledButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      widget.onSubmitReview?.call(
                        appt,
                        selectedRating,
                        commentController.text.trim(),
                      );
                    },
                    child: const Text('Submit review'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).whenComplete(commentController.dispose);
  }

  @override
  Widget build(BuildContext context) {
    final isAm =
        context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final state = context.watch<BookingBloc>().state;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        final totalCount = state is BookingLoaded ? state.appointments.length : 0;
        final pendingCount = state is BookingLoaded
            ? state.appointments.where((a) => a.status == 'Pending').length
            : 0;
        return MediConnectTealPage(
          header: MediConnectTealHeader(
            title: isAm ? 'የእኔ ቀጠሮዎች' : 'My Appointments',
            subtitle: isAm
                ? 'ጥያቄዎችን፣ የተረጋገጡ ጉብኝቶችን እና QR ቲኬቶችን ይከታተሉ'
                : 'Track requests, confirmed visits & QR tickets',
            onOpenNotifications: widget.onOpenNotifications,
            hasUnreadNotifications: widget.hasUnreadNotifications,
            actions: [
              StitchIconButton(
                icon: Icons.refresh_rounded,
                tooltip: isAm ? 'አድስ' : 'Refresh',
                onPressed: widget.onRefresh,
                onTeal: true,
                visualSize: 40,
                iconSize: 20,
              ),
            ],
          ),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Padding(
                padding: EdgeInsets.fromLTRB(edge, Space.s20, edge, Space.s32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _filters.map((f) {
                          final active = _statusFilter == f;
                          final count = f == 'All'
                              ? totalCount
                              : f == 'Pending'
                              ? pendingCount
                              : 0;
                          final label = count > 0 ? '$f ($count)' : f;
                          return Padding(
                            padding: const EdgeInsets.only(right: Space.s8),
                            child: ChoiceChip(
                              label: Text(label),
                              selected: active,
                              onSelected: (_) =>
                                  setState(() => _statusFilter = f),
                              selectedColor: c.brand,
                              backgroundColor: c.surface1,
                              labelStyle: t.labelMedium?.copyWith(
                                color: active ? c.onBrand : c.text1,
                                fontFeatures: AppType.tabular,
                              ),
                              shape: const StadiumBorder(),
                              side: BorderSide(
                                color: active ? c.brand : c.borderSubtle,
                              ),
                              showCheckmark: false,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    if (_statusFilter == 'Pending') ...[
                      const SizedBox(height: Space.s12),
                      Container(
                        padding: const EdgeInsets.all(Space.s12),
                        decoration: BoxDecoration(
                          color: c.warningContainer,
                          borderRadius: Radii.md,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.schedule_outlined,
                              size: 18,
                              color: c.onWarningContainer,
                            ),
                            const SizedBox(width: Space.s8),
                            Expanded(
                              child: Text(
                                isAm
                                    ? 'እነዚህ ጥያቄዎች የዶክተሩን ማረጋገጫ እየጠበቁ ናቸው። ከተረጋገጡ በኋላ የQR ቲኬትዎ ይዘጋጃል።'
                                    : 'These requests are waiting for the doctor\'s approval. Your QR ticket unlocks once confirmed.',
                                style: t.bodySmall?.copyWith(
                                  color: c.onWarningContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: Space.s16),
                    AnimatedSwitcher(
                      duration: AppMotion.medium,
                      switchInCurve: AppMotion.ease,
                      switchOutCurve: AppMotion.ease,
                      child: _buildStateBody(context, state, isAm, t, c),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStateBody(
    BuildContext context,
    BookingState state,
    bool isAm,
    TextTheme t,
    AppColors c,
  ) {
    if (state is BookingLoading) {
      return const Column(
        key: ValueKey('loading'),
        children: [
          SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          ),
          SizedBox(
            height: 80,
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (state is BookingFailure) {
      return StitchErrorState(
        key: ValueKey('error-${state.message}'),
        title: isAm ? 'ቀጠሮዎችን መጫን አልተቻለም' : 'Could not load appointments',
        message: state.message,
        onRetry: widget.onRefresh,
      );
    }
    if (state is! BookingLoaded) {
      return const SizedBox.shrink();
    }

    final visible = _statusFilter == 'All'
        ? state.appointments
        : state.appointments.where((a) => a.status == _statusFilter).toList();
    final activeWaitlist = state.waitlist
        .where((w) => w.isOffered || w.isWaiting)
        .toList()
      ..sort((a, b) {
        if (a.isOffered != b.isOffered) return a.isOffered ? -1 : 1;
        return 0;
      });

    return Column(
      key: ValueKey('loaded-${visible.length}-${activeWaitlist.length}-$_statusFilter'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.feedback != null) ...[
          AuthFeedbackBanner(message: state.feedback!, isSuccess: true),
          const SizedBox(height: Space.s12),
        ],
        if (activeWaitlist.isNotEmpty) ...[
          _WaitlistSection(
            entries: activeWaitlist,
            isAm: isAm,
            onAccept: widget.onAcceptWaitlistOffer,
            onDecline: widget.onDeclineWaitlistOffer,
            onLeave: widget.onLeaveWaitlist,
          ),
          const SizedBox(height: Space.s16),
        ],
        if (visible.isEmpty)
          StitchEmptyState(
            icon: state.appointments.isEmpty
                ? Icons.calendar_today_outlined
                : Icons.event_busy_outlined,
            actionLabel: state.appointments.isEmpty ? 'Book Appointment' : null,
            onAction: state.appointments.isEmpty
                ? widget.onBookAppointment
                : null,
            secondaryActionLabel: state.appointments.isEmpty
                ? 'Browse Facilities'
                : null,
            onSecondaryAction: state.appointments.isEmpty
                ? widget.onBrowseFacilities
                : null,
            title: isAm
                ? 'እስካሁን ምንም ቀጠሮ የለም'
                : state.appointments.isEmpty
                ? 'No appointments yet'
                : 'No appointments in this view',
            subtitle: isAm ? 'ሆስፒታል ወይም ሐኪም በመፈለግ አዲስ ቀጠሮ ይያዙ።' : 'Search for a healthcare facility or doctor to request a new appointment.',
          )
        else
          for (var i = 0; i < visible.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s12),
              child: _AppointmentCard(
                appt: visible[i],
                isAm: isAm,
                onTapDetails: () => _openDetailsSheet(context, visible[i]),
                onOpenTicket: () => widget.onOpenTicket(visible[i]),
                onCancel: () => widget.onCancelAppointment(visible[i]),
                onReschedule: widget.onRescheduleAppointment != null
                    ? () => widget.onRescheduleAppointment!(visible[i])
                    : null,
                onReview: widget.onSubmitReview != null
                    ? () => _openReviewSheet(context, visible[i])
                    : null,
                onPayDeposit: widget.onPayDeposit != null
                    ? () => widget.onPayDeposit!(visible[i])
                    : null,
                onLoadQueueStatus: widget.onLoadQueueStatus,
              ),
            ),
      ],
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appt,
    required this.isAm,
    required this.onTapDetails,
    required this.onOpenTicket,
    required this.onCancel,
    this.onReschedule,
    this.onReview,
    this.onPayDeposit,
    this.onLoadQueueStatus,
  });

  final AppointmentItem appt;
  final bool isAm;
  final VoidCallback onTapDetails;
  final VoidCallback onOpenTicket;
  final VoidCallback onCancel;
  final VoidCallback? onReschedule;
  final VoidCallback? onReview;
  final VoidCallback? onPayDeposit;
  final Future<QueueStatusItem> Function(AppointmentItem appointment)?
  onLoadQueueStatus;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return StitchCard(
      onTap: onTapDetails,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StitchAvatar(name: appt.doctorName ?? 'Doctor', size: 48),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appt.doctorName ?? 'Assigned doctor',
                      style: t.titleSmall,
                    ),
                    const SizedBox(height: Space.s2),
                    Text(
                      appt.facilityName ??
                          (appt.status == 'Confirmed'
                              ? 'Ready for check-in'
                              : appt.status == 'Pending'
                              ? 'Awaiting approval'
                              : 'Request reviewed'),
                      style: t.bodyMedium?.copyWith(color: c.text2),
                    ),
                    if (appt.dependentName != null) ...[
                      const SizedBox(height: Space.s2),
                      Text(
                        'For: ${appt.dependentName}${appt.dependentRelationship != null ? ' (${appt.dependentRelationship})' : ''}',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: Space.s8),
              StitchStatusBadge.forStatus(appt.status),
            ],
          ),
          const SizedBox(height: Space.s12),

          // Stitch 2-column Date & Reference ID container
          Container(
            padding: const EdgeInsets.all(Space.s12),
            decoration: BoxDecoration(
              color: c.bg,
              borderRadius: Radii.md,
              border: Border.all(color: c.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isAm ? 'ቀን እና ሰዓት' : 'Date & time',
                        style: t.labelSmall?.copyWith(color: c.text2),
                      ),
                      const SizedBox(height: Space.s4),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: c.brand,
                          ),
                          const SizedBox(width: Space.s4),
                          Expanded(
                            child: Text(
                              '${appt.appointmentDate} · ${appt.startTime}',
                              style: t.labelMedium?.copyWith(
                                fontFeatures: AppType.tabular,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      isAm ? 'የማጣቀሻ ቁጥር' : 'Reference ID',
                      style: t.labelSmall?.copyWith(color: c.text2),
                    ),
                    const SizedBox(height: Space.s2),
                    StitchMonoBadge(text: appt.referenceCode),
                  ],
                ),
              ],
            ),
          ),

          if (appt.status == 'Pending') ...[
            const SizedBox(height: Space.s8),
            Text(
              isAm
                  ? 'በዶክተሩ እየተገመገመ ነው። ከተረጋገጠ በኋላ የQR ቲኬት ይሰጣል።'
                  : 'Awaiting review by ${appt.doctorName ?? 'your doctor'}. Your QR ticket will be issued once approved.',
              style: t.bodySmall?.copyWith(color: c.text2),
            ),
          ],
          if (appt.status == 'Checked-In' && onLoadQueueStatus != null) ...[
            const SizedBox(height: Space.s8),
            _LiveQueueCard(
              appointment: appt,
              isAm: isAm,
              onLoad: () => onLoadQueueStatus!(appt),
            ),
          ],
          if (appt.status == 'Completed' &&
              ((appt.consultationSummary?.isNotEmpty ?? false) ||
                  (appt.followUpRecommendation != null &&
                      appt.followUpRecommendation != 'NONE'))) ...[
            const SizedBox(height: Space.s8),
            Container(
              padding: const EdgeInsets.all(Space.s12),
              decoration: BoxDecoration(
                color: c.bg,
                borderRadius: Radii.md,
                border: Border.all(color: c.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.assignment_outlined,
                        size: 18,
                        color: c.text2,
                      ),
                      const SizedBox(width: Space.s8),
                      Expanded(
                        child: Text(
                          isAm ? 'የጉብኝት ማጠቃለያ' : 'Visit summary',
                          style: t.labelMedium,
                        ),
                      ),
                    ],
                  ),
                  if (appt.consultationSummary != null &&
                      appt.consultationSummary!.isNotEmpty) ...[
                    const SizedBox(height: Space.s4),
                    Text(
                      appt.consultationSummary!,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: t.bodySmall?.copyWith(color: c.text2),
                    ),
                  ],
                  if (_followUpLabel(appt.followUpRecommendation, isAm) !=
                      null) ...[
                    const SizedBox(height: Space.s4),
                    Text(
                      _followUpLabel(appt.followUpRecommendation, isAm)!,
                      style: t.bodySmall?.copyWith(color: c.brand),
                    ),
                  ],
                ],
              ),
            ),
          ],

          const SizedBox(height: Space.s12),
          Wrap(
            spacing: Space.s8,
            runSpacing: Space.s8,
            children: [
              if (appt.needsDeposit && onPayDeposit != null)
                FilledButton.icon(
                  onPressed: onPayDeposit,
                  icon: const Icon(Icons.payments_outlined, size: 18),
                  label: Text(isAm ? 'ክፍያ ይክፈሉ' : 'Pay deposit'),
                ),
              if (appt.status == 'Confirmed')
                FilledButton.icon(
                  onPressed: onOpenTicket,
                  icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                  label: Text(isAm ? 'QR ቲኬት' : 'View QR Ticket'),
                ),
              OutlinedButton(
                onPressed: onTapDetails,
                child: Text(isAm ? 'ዝርዝር' : 'Details'),
              ),
              if (appt.status == 'Confirmed' && onReschedule != null)
                OutlinedButton(
                  onPressed: onReschedule,
                  child: Text(isAm ? 'ቀይር' : 'Reschedule'),
                ),
              if (appt.status == 'Pending' || appt.status == 'Confirmed')
                TextButton(
                  onPressed: onCancel,
                  style: TextButton.styleFrom(foregroundColor: c.danger),
                  child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
                ),
              if (appt.status == 'Completed' && onReview != null)
                FilledButton.icon(
                  onPressed: onReview,
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: const Text('Leave review'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: t.bodyMedium?.copyWith(color: c.text2)),
        const SizedBox(width: Space.s12),
        Flexible(
          child: Text(value, style: t.labelLarge, textAlign: TextAlign.end),
        ),
      ],
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color bg;
  final Color fg;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Icon(icon, size: 16, color: fg),
        ),
        const SizedBox(width: Space.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: t.labelLarge),
              Text(subtitle, style: t.bodySmall?.copyWith(color: c.text2)),
            ],
          ),
        ),
      ],
    );
  }
}

class _WaitlistSection extends StatefulWidget {
  const _WaitlistSection({
    required this.entries,
    required this.isAm,
    this.onAccept,
    this.onDecline,
    this.onLeave,
  });

  final List<WaitlistEntryItem> entries;
  final bool isAm;
  final void Function(WaitlistEntryItem entry)? onAccept;
  final void Function(WaitlistEntryItem entry)? onDecline;
  final void Function(WaitlistEntryItem entry)? onLeave;

  @override
  State<_WaitlistSection> createState() => _WaitlistSectionState();
}

class _WaitlistSectionState extends State<_WaitlistSection> {
  Timer? _ticker;
  DateTime _now = DateTime.now().toUtc();

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _WaitlistSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  void _syncTicker() {
    final hasActiveOffer = widget.entries.any(
      (e) => e.isOffered && e.offerExpiresAt != null,
    );
    if (hasActiveOffer && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _now = DateTime.now().toUtc());
      });
    } else if (!hasActiveOffer && _ticker != null) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.isAm ? 'የጥበቃ ዝርዝር' : 'Waitlist',
          style: t.titleSmall?.copyWith(color: c.text1),
        ),
        const SizedBox(height: Space.s8),
        for (var i = 0; i < widget.entries.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == widget.entries.length - 1 ? 0 : Space.s8,
            ),
            child: _WaitlistEntryCard(
              entry: widget.entries[i],
              nowUtc: _now,
              isAm: widget.isAm,
              onAccept: widget.onAccept,
              onDecline: widget.onDecline,
              onLeave: widget.onLeave,
            ),
          ),
      ],
    );
  }
}

class _WaitlistEntryCard extends StatelessWidget {
  const _WaitlistEntryCard({
    required this.entry,
    required this.nowUtc,
    required this.isAm,
    this.onAccept,
    this.onDecline,
    this.onLeave,
  });

  final WaitlistEntryItem entry;
  final DateTime nowUtc;
  final bool isAm;
  final void Function(WaitlistEntryItem entry)? onAccept;
  final void Function(WaitlistEntryItem entry)? onDecline;
  final void Function(WaitlistEntryItem entry)? onLeave;

  String _formatEatSlot(DateTime startUtc, DateTime? endUtc) {
    final s = toEatTime(startUtc);
    final date =
        '${s.year}-${s.month.toString().padLeft(2, '0')}-${s.day.toString().padLeft(2, '0')}';
    final start =
        '${s.hour.toString().padLeft(2, '0')}:${s.minute.toString().padLeft(2, '0')}';
    if (endUtc == null) return '$date · $start';
    final e = toEatTime(endUtc);
    final end =
        '${e.hour.toString().padLeft(2, '0')}:${e.minute.toString().padLeft(2, '0')}';
    return '$date · $start - $end';
  }

  String _formatRemaining(DateTime expiresAt) {
    final diff = expiresAt.toUtc().difference(nowUtc);
    if (diff.isNegative || diff.inSeconds == 0) {
      return isAm ? 'ጊዜው አልፏል' : 'Offer expired';
    }
    final totalSecs = diff.inSeconds;
    final mins = (totalSecs ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSecs % 60).toString().padLeft(2, '0');
    return isAm ? 'ቀሪ ጊዜ $mins:$secs' : 'Expires in $mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final offered = entry.isOffered;
    final expired =
        offered &&
        entry.offerExpiresAt != null &&
        !entry.offerExpiresAt!.toUtc().isAfter(nowUtc);

    return Container(
      padding: const EdgeInsets.all(Space.s16),
      decoration: BoxDecoration(
        color: c.surface1,
        borderRadius: Radii.lg,
        border: Border.all(
          color: offered && !expired ? c.warning : c.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                offered
                    ? Icons.notifications_active_outlined
                    : Icons.hourglass_top_outlined,
                size: 20,
                color: offered ? c.warning : c.text2,
              ),
              const SizedBox(width: Space.s8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.doctorName ?? 'Assigned doctor',
                      style: t.titleSmall,
                    ),
                    if (entry.facilityName != null) ...[
                      const SizedBox(height: Space.s2),
                      Text(
                        entry.facilityName!,
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s8),
          if (offered) ...[
            if (entry.slotStartUtc != null)
              Text(
                _formatEatSlot(entry.slotStartUtc!, entry.slotEndUtc),
                style: t.bodyMedium?.copyWith(
                  color: c.text1,
                  fontFeatures: AppType.tabular,
                ),
              ),
            if (entry.offerExpiresAt != null) ...[
              const SizedBox(height: Space.s4),
              Text(
                _formatRemaining(entry.offerExpiresAt!),
                style: t.bodySmall?.copyWith(
                  color: expired ? c.danger : c.warning,
                  fontFeatures: AppType.tabular,
                ),
              ),
            ],
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                if (!expired && onAccept != null)
                  FilledButton(
                    onPressed: () => onAccept!(entry),
                    child: Text(isAm ? 'ተቀበል' : 'Accept'),
                  ),
                if (onDecline != null)
                  OutlinedButton(
                    onPressed: () => onDecline!(entry),
                    child: Text(isAm ? 'አልፈልግም' : 'Decline'),
                  ),
              ],
            ),
          ] else ...[
            Text(
              isAm
                  ? 'ክፍት ሰዓት በመጠበቅ ላይ'
                  : 'Waiting for an available slot',
              style: t.bodySmall?.copyWith(color: c.text2),
            ),
            if (onLeave != null) ...[
              const SizedBox(height: Space.s8),
              OutlinedButton(
                onPressed: () => onLeave!(entry),
                child: Text(isAm ? 'ከዝርዝሩ ውጣ' : 'Leave waitlist'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

String? _followUpLabel(String? code, bool isAm) {
  switch (code) {
    case '2_WEEKS':
      return isAm ? 'በ2 ሳምንት ውስጥ ተመልሰው ይታዩ' : 'Follow-up in 2 weeks';
    case '1_MONTH':
      return isAm ? 'በ1 ወር ውስጥ ተመልሰው ይታዩ' : 'Follow-up in 1 month';
    default:
      return null;
  }
}

class _LiveQueueCard extends StatefulWidget {
  const _LiveQueueCard({
    required this.appointment,
    required this.isAm,
    required this.onLoad,
  });

  final AppointmentItem appointment;
  final bool isAm;
  final Future<QueueStatusItem> Function() onLoad;

  @override
  State<_LiveQueueCard> createState() => _LiveQueueCardState();
}

class _LiveQueueCardState extends State<_LiveQueueCard> {
  QueueStatusItem? _status;
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final res = await widget.onLoad();
      if (!mounted) return;
      setState(() {
        _status = res;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    final isCheckedIn = widget.appointment.status == 'Checked-In';

    return Container(
      padding: const EdgeInsets.all(Space.s12),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: Radii.md,
        border: Border.all(color: isCheckedIn ? c.brand : c.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(
            Icons.groups_outlined,
            size: 20,
            color: isCheckedIn ? c.brand : c.text2,
          ),
          const SizedBox(width: Space.s8),
          Expanded(
            child: _loading
                ? Text(
                    widget.isAm
                        ? 'የወረፋ መረጃ በመጫን ላይ...'
                        : 'Loading live queue...',
                    style: t.bodySmall?.copyWith(color: c.text2),
                  )
                : _failed || _status == null || _status!.queuePosition == null
                ? Text(
                    widget.isAm
                        ? 'የወረፋ መረጃን ማግኘት አልተቻለም'
                        : 'Queue estimate unavailable',
                    style: t.bodySmall?.copyWith(color: c.text2),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isAm
                            ? 'ወረፋ #${_status!.queuePosition}'
                            : 'Queue #${_status!.queuePosition}',
                        style: t.labelLarge?.copyWith(
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                      const SizedBox(height: Space.s2),
                      Text(
                        widget.isAm
                            ? 'ከፊትዎ ${_status!.checkedInAhead} · ግምታዊ ${_status!.estimatedWaitMinutes} ደቂቃ'
                            : '${_status!.checkedInAhead} ahead · ~${_status!.estimatedWaitMinutes} min wait',
                        style: t.bodySmall?.copyWith(
                          color: c.text2,
                          fontFeatures: AppType.tabular,
                        ),
                      ),
                    ],
                  ),
          ),
          IconButton(
            tooltip: widget.isAm ? 'ወረፋ አድስ' : 'Refresh queue',
            onPressed: _loading ? null : _fetch,
            icon: const Icon(Icons.refresh_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
