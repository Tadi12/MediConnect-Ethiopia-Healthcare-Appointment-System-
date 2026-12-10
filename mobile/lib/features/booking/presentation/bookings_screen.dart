import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/l10n/app_strings.dart';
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
    this.onRescheduleAppointment,
    this.onSubmitReview,
  });

  final void Function(AppointmentItem appointment) onOpenTicket;
  final void Function(AppointmentItem appointment) onCancelAppointment;
  final VoidCallback onRefresh;
  final void Function(AppointmentItem appointment)? onRescheduleAppointment;
  final void Function(AppointmentItem appointment, int rating, String comment)?
      onSubmitReview;

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  String _statusFilter = 'All';
  static const _filters = [
    'All',
    'Pending',
    'Confirmed',
    'Completed',
    'Cancelled',
    'Expired',
    'Missed',
  ];

  Color _dotColor(AppColors c, String status) {
    switch (status) {
      case 'Confirmed':
      case 'Checked-In':
      case 'Completed':
        return c.success;
      case 'Pending':
      case 'Approved':
        return c.warning;
      default:
        return c.danger;
    }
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
              0,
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
                  Text(
                    appt.referenceCode,
                    style: t.bodyMedium?.copyWith(
                      color: c.text2,
                      fontFeatures: AppType.tabular,
                    ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAm = context.watch<AppSettingsCubit>().state.language == AppLanguage.am;
    final t = Theme.of(context).textTheme;
    final c = context.colors;
    final state = context.watch<BookingBloc>().state;

    return LayoutBuilder(
      builder: (context, constraints) {
        final edge = constraints.maxWidth >= 600 ? Space.s24 : Space.s16;
        final pendingCount = state is BookingLoaded
            ? state.appointments.where((a) => a.status == 'Pending').length
            : 0;
        return ListView(
          padding: EdgeInsets.all(edge),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isAm ? 'የእኔ ቀጠሮዎች' : 'My appointments',
                    style: t.headlineSmall,
                  ),
                ),
                Semantics(
                  label: isAm ? 'አድስ' : 'Refresh',
                  button: true,
                  child: IconButton(
                    tooltip: isAm ? 'አድስ' : 'Refresh',
                    onPressed: widget.onRefresh,
                    icon: const Icon(Icons.refresh_outlined),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((f) {
                  final active = _statusFilter == f;
                  final label = f == 'Pending' && pendingCount > 0
                      ? '$f ($pendingCount)'
                      : f;
                  return Padding(
                    padding: const EdgeInsets.only(right: Space.s8),
                    child: InkWell(
                      borderRadius: Radii.md,
                      onTap: () => setState(() => _statusFilter = f),
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        curve: AppMotion.ease,
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s12,
                          vertical: Space.s8,
                        ),
                        decoration: BoxDecoration(
                          color: active ? c.selected : c.surface1,
                          borderRadius: Radii.md,
                          border: Border.all(
                            color: active ? c.brand : c.borderSubtle,
                            width: active ? 1.5 : 1,
                          ),
                        ),
                        child: Text(
                          label,
                          style: t.bodySmall?.copyWith(
                            color: active ? c.brand : c.text2,
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ),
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
                  color: c.surface1,
                  borderRadius: Radii.md,
                  border: Border.all(color: c.borderSubtle),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.schedule_outlined, size: 18, color: c.warning),
                    const SizedBox(width: Space.s8),
                    Expanded(
                      child: Text(
                        isAm
                            ? 'እነዚህ ጥያቄዎች የዶክተሩን ማረጋገጫ እየጠበቁ ናቸው። ከተረጋገጡ በኋላ የQR ቲኬትዎ ይዘጋጃል።'
                            : 'These requests are waiting for the doctor\'s approval. Your QR ticket unlocks once confirmed.',
                        style: t.bodySmall?.copyWith(color: c.text2),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: Space.s12),
            AnimatedSwitcher(
              duration: AppMotion.fast,
              switchInCurve: AppMotion.ease,
              switchOutCurve: AppMotion.ease,
              child: _buildStateBody(context, state, isAm, t, c),
            ),
          ],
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
      return const Padding(
        key: ValueKey('loading'),
        padding: EdgeInsets.symmetric(vertical: Space.s32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state is BookingFailure) {
      return AuthFeedbackBanner(
        key: ValueKey('error-${state.message}'),
        message: state.message,
      );
    }
    if (state is! BookingLoaded) {
      return const SizedBox.shrink();
    }

    final visible = _statusFilter == 'All'
        ? state.appointments
        : state.appointments
            .where((a) => a.status == _statusFilter)
            .toList();

    return Column(
      key: ValueKey('loaded-${visible.length}-$_statusFilter'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.feedback != null) ...[
          AuthFeedbackBanner(message: state.feedback!, isSuccess: true),
          const SizedBox(height: Space.s12),
        ],
        if (visible.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(Space.s16),
              child: Text(
                isAm ? 'እስካሁን ምንም ቀጠሮ የለም።' : 'No appointments in this view.',
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
            ),
          )
        else
          for (final appt in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.s12),
              child: _AppointmentCard(
                appt: appt,
                isAm: isAm,
                dotColor: _dotColor(c, appt.status),
                onOpenTicket: () => widget.onOpenTicket(appt),
                onCancel: () => widget.onCancelAppointment(appt),
                onReschedule: widget.onRescheduleAppointment != null
                    ? () => widget.onRescheduleAppointment!(appt)
                    : null,
                onReview: widget.onSubmitReview != null
                    ? () => _openReviewSheet(context, appt)
                    : null,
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
    required this.dotColor,
    required this.onOpenTicket,
    required this.onCancel,
    this.onReschedule,
    this.onReview,
  });

  final AppointmentItem appt;
  final bool isAm;
  final Color dotColor;
  final VoidCallback onOpenTicket;
  final VoidCallback onCancel;
  final VoidCallback? onReschedule;
  final VoidCallback? onReview;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.colors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: Space.s12,
              runSpacing: Space.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: Space.s8),
                    Text(appt.status, style: t.titleSmall),
                  ],
                ),
                Text(
                  appt.referenceCode,
                  style: t.bodySmall?.copyWith(
                    color: c.text3,
                    fontFeatures: AppType.tabular,
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.s8),
            if (appt.doctorName != null || appt.facilityName != null) ...[
              Text(
                appt.doctorName ?? 'Assigned doctor',
                style: t.titleMedium,
              ),
              if (appt.facilityName != null) ...[
                const SizedBox(height: Space.s2),
                Text(
                  appt.facilityName!,
                  style: t.bodySmall?.copyWith(color: c.text2),
                ),
              ],
              const SizedBox(height: Space.s8),
            ],
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(Space.s8),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: Radii.sm,
                      border: Border.all(color: c.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm ? 'ቀን' : 'Date',
                          style: t.labelSmall?.copyWith(color: c.text3),
                        ),
                        const SizedBox(height: Space.s2),
                        Text(
                          appt.appointmentDate,
                          style: t.bodySmall?.copyWith(
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: Space.s8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(Space.s8),
                    decoration: BoxDecoration(
                      color: c.bg,
                      borderRadius: Radii.sm,
                      border: Border.all(color: c.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAm ? 'ሰዓት' : 'Time',
                          style: t.labelSmall?.copyWith(color: c.text3),
                        ),
                        const SizedBox(height: Space.s2),
                        Text(
                          '${appt.startTime} - ${appt.endTime}',
                          style: t.bodySmall?.copyWith(
                            fontFeatures: AppType.tabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (appt.reasonForVisit != null) ...[
              const SizedBox(height: Space.s4),
              Text(
                appt.reasonForVisit!,
                style: t.bodyMedium?.copyWith(color: c.text2),
              ),
            ],
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                if (appt.status == 'Confirmed')
                  FilledButton.icon(
                    onPressed: onOpenTicket,
                    icon: const Icon(Icons.qr_code_outlined),
                    label: Text(isAm ? 'QR ቲኬት' : 'View QR ticket'),
                  ),
                if (appt.status == 'Confirmed' && onReschedule != null)
                  OutlinedButton(
                    onPressed: onReschedule,
                    child: Text(isAm ? 'ቀይር' : 'Reschedule'),
                  ),
                if (appt.status == 'Pending' || appt.status == 'Confirmed')
                  OutlinedButton(
                    onPressed: onCancel,
                    child: Text(isAm ? 'ሰርዝ' : 'Cancel'),
                  ),
                if (appt.status == 'Completed' && onReview != null)
                  FilledButton.icon(
                    onPressed: onReview,
                    icon: const Icon(Icons.rate_review_outlined),
                    label: const Text('Leave review'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
