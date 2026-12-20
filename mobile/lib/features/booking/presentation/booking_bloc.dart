import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/appointment_actions_api_client.dart';
import '../data/booking_api_client.dart';
import '../domain/booking_models.dart';

abstract class BookingEvent extends Equatable {
  const BookingEvent();
  @override
  List<Object?> get props => [];
}

class BookingLoadMyRequested extends BookingEvent {
  const BookingLoadMyRequested(this.accessToken);
  final String accessToken;
  @override
  List<Object?> get props => [accessToken];
}

class BookingCancelRequested extends BookingEvent {
  const BookingCancelRequested({
    required this.accessToken,
    required this.appointmentId,
    this.reason,
  });
  final String accessToken;
  final String appointmentId;
  final String? reason;
  @override
  List<Object?> get props => [accessToken, appointmentId, reason];
}

class BookingReviewRequested extends BookingEvent {
  const BookingReviewRequested({
    required this.accessToken,
    required this.appointmentId,
    required this.rating,
    this.comment,
  });
  final String accessToken;
  final String appointmentId;
  final int rating;
  final String? comment;
  @override
  List<Object?> get props => [accessToken, appointmentId, rating, comment];
}

class BookingWaitlistAcceptRequested extends BookingEvent {
  const BookingWaitlistAcceptRequested({
    required this.accessToken,
    required this.waitlistId,
  });
  final String accessToken;
  final String waitlistId;
  @override
  List<Object?> get props => [accessToken, waitlistId];
}

class BookingWaitlistDeclineRequested extends BookingEvent {
  const BookingWaitlistDeclineRequested({
    required this.accessToken,
    required this.waitlistId,
  });
  final String accessToken;
  final String waitlistId;
  @override
  List<Object?> get props => [accessToken, waitlistId];
}

class BookingWaitlistLeaveRequested extends BookingEvent {
  const BookingWaitlistLeaveRequested({
    required this.accessToken,
    required this.waitlistId,
  });
  final String accessToken;
  final String waitlistId;
  @override
  List<Object?> get props => [accessToken, waitlistId];
}

abstract class BookingState extends Equatable {
  const BookingState();
  @override
  List<Object?> get props => [];
}

class BookingLoading extends BookingState {
  const BookingLoading();
}

class BookingLoaded extends BookingState {
  const BookingLoaded(
    this.appointments, {
    this.waitlist = const [],
    this.feedback,
  });
  final List<AppointmentItem> appointments;
  final List<WaitlistEntryItem> waitlist;
  final String? feedback;
  @override
  List<Object?> get props => [appointments, waitlist, feedback];
}

class BookingFailure extends BookingState {
  const BookingFailure(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class BookingBloc extends Bloc<BookingEvent, BookingState> {
  BookingBloc({required this.api}) : super(const BookingLoading()) {
    on<BookingLoadMyRequested>(_onLoadMy);
    on<BookingCancelRequested>(_onCancel);
    on<BookingReviewRequested>(_onReview);
    on<BookingWaitlistAcceptRequested>(_onWaitlistAccept);
    on<BookingWaitlistDeclineRequested>(_onWaitlistDecline);
    on<BookingWaitlistLeaveRequested>(_onWaitlistLeave);
  }

  final BookingGateway api;

  Future<List<WaitlistEntryItem>> _safeLoadWaitlist(String accessToken) async {
    try {
      return await api.getMyWaitlist(accessToken: accessToken);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _onLoadMy(
    BookingLoadMyRequested event,
    Emitter<BookingState> emit,
  ) async {
    emit(const BookingLoading());
    try {
      final results = await Future.wait([
        api.getMyAppointments(accessToken: event.accessToken),
        _safeLoadWaitlist(event.accessToken),
      ]);
      emit(
        BookingLoaded(
          results[0] as List<AppointmentItem>,
          waitlist: results[1] as List<WaitlistEntryItem>,
        ),
      );
    } catch (_) {
      emit(const BookingFailure(
        'Could not load your appointments. Check your connection and try again.',
      ));
    }
  }

  Future<void> _onCancel(
    BookingCancelRequested event,
    Emitter<BookingState> emit,
  ) async {
    final current = state;
    final existing = current is BookingLoaded
        ? current.appointments
        : <AppointmentItem>[];
    final existingWaitlist = current is BookingLoaded
        ? current.waitlist
        : <WaitlistEntryItem>[];
    try {
      final actions = api is PatientAppointmentActionsGateway
          ? api as PatientAppointmentActionsGateway
          : null;
      final updated = actions != null
          ? await actions.cancelAppointmentWithReason(
              accessToken: event.accessToken,
              appointmentId: event.appointmentId,
              reason: event.reason,
            )
          : await api.cancelAppointment(
              accessToken: event.accessToken,
              appointmentId: event.appointmentId,
            );
      final next = existing
          .map((a) => a.appointmentId == updated.appointmentId ? updated : a)
          .toList();
      emit(
        BookingLoaded(
          next,
          waitlist: existingWaitlist,
          feedback: 'Appointment cancelled.',
        ),
      );
    } catch (e) {
      emit(
        BookingLoaded(
          existing,
          waitlist: existingWaitlist,
          feedback: e.toString(),
        ),
      );
    }
  }

  Future<void> _onReview(
    BookingReviewRequested event,
    Emitter<BookingState> emit,
  ) async {
    final current = state;
    final existing = current is BookingLoaded
        ? current.appointments
        : <AppointmentItem>[];
    final existingWaitlist = current is BookingLoaded
        ? current.waitlist
        : <WaitlistEntryItem>[];
    try {
      await api.submitReview(
        accessToken: event.accessToken,
        appointmentId: event.appointmentId,
        rating: event.rating,
        comment: event.comment,
      );
      emit(
        BookingLoaded(
          existing,
          waitlist: existingWaitlist,
          feedback: 'Thank you for your review.',
        ),
      );
    } catch (e) {
      emit(
        BookingLoaded(
          existing,
          waitlist: existingWaitlist,
          feedback: e.toString(),
        ),
      );
    }
  }

  Future<void> _onWaitlistAccept(
    BookingWaitlistAcceptRequested event,
    Emitter<BookingState> emit,
  ) async {
    final current = state;
    final existing = current is BookingLoaded
        ? current.appointments
        : <AppointmentItem>[];
    final existingWaitlist = current is BookingLoaded
        ? current.waitlist
        : <WaitlistEntryItem>[];
    try {
      await api.acceptWaitlistOffer(
        accessToken: event.accessToken,
        waitlistId: event.waitlistId,
      );
      final results = await Future.wait([
        api.getMyAppointments(accessToken: event.accessToken),
        _safeLoadWaitlist(event.accessToken),
      ]);
      emit(
        BookingLoaded(
          results[0] as List<AppointmentItem>,
          waitlist: results[1] as List<WaitlistEntryItem>,
          feedback: 'Waitlist offer accepted. Your booking is now pending.',
        ),
      );
    } catch (e) {
      emit(
        BookingLoaded(
          existing,
          waitlist: existingWaitlist,
          feedback: e.toString(),
        ),
      );
    }
  }

  Future<void> _onWaitlistDecline(
    BookingWaitlistDeclineRequested event,
    Emitter<BookingState> emit,
  ) async {
    final current = state;
    final existing = current is BookingLoaded
        ? current.appointments
        : <AppointmentItem>[];
    final existingWaitlist = current is BookingLoaded
        ? current.waitlist
        : <WaitlistEntryItem>[];
    try {
      await api.declineWaitlistOffer(
        accessToken: event.accessToken,
        waitlistId: event.waitlistId,
      );
      final nextWaitlist = existingWaitlist
          .where((w) => w.waitlistId != event.waitlistId)
          .toList();
      emit(
        BookingLoaded(
          existing,
          waitlist: nextWaitlist,
          feedback: 'Waitlist offer declined.',
        ),
      );
    } catch (e) {
      emit(
        BookingLoaded(
          existing,
          waitlist: existingWaitlist,
          feedback: e.toString(),
        ),
      );
    }
  }

  Future<void> _onWaitlistLeave(
    BookingWaitlistLeaveRequested event,
    Emitter<BookingState> emit,
  ) async {
    final current = state;
    final existing = current is BookingLoaded
        ? current.appointments
        : <AppointmentItem>[];
    final existingWaitlist = current is BookingLoaded
        ? current.waitlist
        : <WaitlistEntryItem>[];
    try {
      await api.leaveWaitlist(
        accessToken: event.accessToken,
        waitlistId: event.waitlistId,
      );
      final nextWaitlist = existingWaitlist
          .where((w) => w.waitlistId != event.waitlistId)
          .toList();
      emit(
        BookingLoaded(
          existing,
          waitlist: nextWaitlist,
          feedback: 'Removed from waitlist.',
        ),
      );
    } catch (e) {
      emit(
        BookingLoaded(
          existing,
          waitlist: existingWaitlist,
          feedback: e.toString(),
        ),
      );
    }
  }
}
