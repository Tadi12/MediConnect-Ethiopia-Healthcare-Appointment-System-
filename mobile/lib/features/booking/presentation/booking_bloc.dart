import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
  });
  final String accessToken;
  final String appointmentId;
  @override
  List<Object?> get props => [accessToken, appointmentId];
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

abstract class BookingState extends Equatable {
  const BookingState();
  @override
  List<Object?> get props => [];
}

class BookingLoading extends BookingState {
  const BookingLoading();
}

class BookingLoaded extends BookingState {
  const BookingLoaded(this.appointments, {this.feedback});
  final List<AppointmentItem> appointments;
  final String? feedback;
  @override
  List<Object?> get props => [appointments, feedback];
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
  }

  final BookingGateway api;

  Future<void> _onLoadMy(
    BookingLoadMyRequested event,
    Emitter<BookingState> emit,
  ) async {
    emit(const BookingLoading());
    try {
      final list = await api.getMyAppointments(accessToken: event.accessToken);
      emit(BookingLoaded(list));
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
    try {
      final updated = await api.cancelAppointment(
        accessToken: event.accessToken,
        appointmentId: event.appointmentId,
      );
      final next = existing
          .map((a) => a.appointmentId == updated.appointmentId ? updated : a)
          .toList();
      emit(BookingLoaded(next, feedback: 'Appointment cancelled.'));
    } catch (e) {
      emit(BookingLoaded(existing, feedback: e.toString()));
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
    try {
      await api.submitReview(
        accessToken: event.accessToken,
        appointmentId: event.appointmentId,
        rating: event.rating,
        comment: event.comment,
      );
      emit(BookingLoaded(existing, feedback: 'Thank you for your review.'));
    } catch (e) {
      emit(BookingLoaded(existing, feedback: e.toString()));
    }
  }
}
