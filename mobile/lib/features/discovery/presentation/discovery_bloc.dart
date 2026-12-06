import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/discovery_api_client.dart';
import '../domain/discovery_models.dart';

abstract class DiscoveryEvent extends Equatable {
  const DiscoveryEvent();
  @override
  List<Object?> get props => [];
}

class DiscoveryLoadRequested extends DiscoveryEvent {
  const DiscoveryLoadRequested({this.query});
  final String? query;
  @override
  List<Object?> get props => [query];
}

class DiscoveryDoctorsRequested extends DiscoveryEvent {
  const DiscoveryDoctorsRequested({required this.facility});
  final FacilitySummary facility;
  @override
  List<Object?> get props => [facility];
}

abstract class DiscoveryState extends Equatable {
  const DiscoveryState();
  @override
  List<Object?> get props => [];
}

class DiscoveryLoading extends DiscoveryState {
  const DiscoveryLoading();
}

class DiscoveryLoaded extends DiscoveryState {
  const DiscoveryLoaded({
    required this.facilities,
    this.selectedFacility,
    this.doctors = const [],
  });

  final List<FacilitySummary> facilities;
  final FacilitySummary? selectedFacility;
  final List<DoctorSummary> doctors;

  @override
  List<Object?> get props => [facilities, selectedFacility, doctors];
}

class DiscoveryFailure extends DiscoveryState {
  const DiscoveryFailure(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class DiscoveryBloc extends Bloc<DiscoveryEvent, DiscoveryState> {
  DiscoveryBloc({required this.api}) : super(const DiscoveryLoading()) {
    on<DiscoveryLoadRequested>(_onLoad);
    on<DiscoveryDoctorsRequested>(_onLoadDoctors);
  }

  final DiscoveryGateway api;

  Future<void> _onLoad(
    DiscoveryLoadRequested event,
    Emitter<DiscoveryState> emit,
  ) async {
    emit(const DiscoveryLoading());
    try {
      final facilities = await api.listFacilities(query: event.query);
      emit(DiscoveryLoaded(facilities: facilities));
    } catch (_) {
      emit(const DiscoveryFailure(
        'Could not load verified facilities. Check your connection and try again.',
      ));
    }
  }

  Future<void> _onLoadDoctors(
    DiscoveryDoctorsRequested event,
    Emitter<DiscoveryState> emit,
  ) async {
    final current = state;
    final facilities =
        current is DiscoveryLoaded ? current.facilities : <FacilitySummary>[];
    emit(const DiscoveryLoading());
    try {
      final doctors =
          await api.listDoctors(facilityId: event.facility.facilityId);
      emit(DiscoveryLoaded(
        facilities: facilities,
        selectedFacility: event.facility,
        doctors: doctors,
      ));
    } catch (_) {
      emit(const DiscoveryFailure(
        'Could not load doctors for this facility. Try again.',
      ));
    }
  }
}
