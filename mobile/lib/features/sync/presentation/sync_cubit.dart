import 'dart:async';
import 'dart:convert';
import 'dart:ui' show VoidCallback;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/services/network_status_service.dart';
import '../data/local_cache_store.dart';
import '../data/sync_api_client.dart';

class SyncState extends Equatable {
  const SyncState({
    this.isOnline = true,
    this.isSyncing = false,
    this.pendingCount = 0,
    this.lastSyncedUtc,
    this.conflictMessages = const [],
  });

  final bool isOnline;
  final bool isSyncing;
  final int pendingCount;
  final String? lastSyncedUtc;
  final List<String> conflictMessages;

  SyncState copyWith({
    bool? isOnline,
    bool? isSyncing,
    int? pendingCount,
    String? lastSyncedUtc,
    List<String>? conflictMessages,
  }) {
    return SyncState(
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingCount: pendingCount ?? this.pendingCount,
      lastSyncedUtc: lastSyncedUtc ?? this.lastSyncedUtc,
      conflictMessages: conflictMessages ?? this.conflictMessages,
    );
  }

  @override
  List<Object?> get props =>
      [isOnline, isSyncing, pendingCount, lastSyncedUtc, conflictMessages];
}

class SyncCubit extends Cubit<SyncState> {
  SyncCubit({
    required this.store,
    required this.api,
    this.networkStatus,
    this.onSyncApplied,
    SyncState? initialState,
  }) : super(initialState ?? const SyncState());

  final LocalCacheStore store;
  final SyncGateway api;
  final NetworkStatusService? networkStatus;
  final VoidCallback? onSyncApplied;
  StreamSubscription<bool>? _connectivitySub;

  Future<void> startListening(String accessToken) async {
    final pending = await store.getPendingSyncItems();
    if (pending.length != state.pendingCount) {
      emit(state.copyWith(pendingCount: pending.length));
    }

    await _connectivitySub?.cancel();
    final monitor = networkStatus;
    if (monitor == null) return;

    _connectivitySub = monitor.onConnectivityChanged.listen((online) async {
      if (!online) {
        if (state.isOnline) {
          emit(state.copyWith(isOnline: false));
        }
        return;
      }
      final wasOffline = !state.isOnline;
      if (wasOffline || state.pendingCount > 0) {
        await setOnline(true, accessToken: accessToken);
      }
    });
  }

  void dismissConflicts() {
    if (state.conflictMessages.isEmpty) return;
    emit(state.copyWith(conflictMessages: const []));
  }

  @override
  Future<void> close() async {
    await _connectivitySub?.cancel();
    networkStatus?.dispose();
    return super.close();
  }

  Future<void> setOnline(bool online, {String? accessToken}) async {
    emit(state.copyWith(isOnline: online));
    if (online && accessToken != null) {
      await syncNow(accessToken);
    }
  }

  Future<void> enqueueOfflineAction({
    required String idempotencyKey,
    required String actionType,
    required Map<String, dynamic> payload,
  }) async {
    await store.enqueueSync(QueuedSyncItem(
      id: idempotencyKey,
      actionType: actionType,
      payloadJson: jsonEncode(payload),
      status: 'PENDING_SYNC',
      retryCount: 0,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    ));
    final pending = await store.getPendingSyncItems();
    emit(state.copyWith(pendingCount: pending.length));
  }

  Future<void> syncNow(String accessToken) async {
    if (state.isSyncing) return;
    emit(state.copyWith(isSyncing: true, conflictMessages: const []));

    try {
      final pending = await store.getPendingSyncItems();
      final conflicts = <String>[];

      if (pending.isNotEmpty) {
        final results = await api.pushQueue(
          accessToken: accessToken,
          items: pending,
        );
        var appliedCount = 0;
        for (final r in results) {
          if (r.status == 'APPLIED' || r.status == 'ALREADY_APPLIED') {
            await store.removeSyncItem(r.id);
            appliedCount++;
          } else if (r.status == 'CONFLICT') {
            await store.markSyncItemStatus(r.id, 'CONFLICT');
            conflicts.add(
              r.reason ??
                  'A queued booking slot was taken while offline. Please choose another slot.',
            );
          }
        }
        if (appliedCount > 0) {
          onSyncApplied?.call();
        }
      }

      final delta = await api.pullDelta(
        accessToken: accessToken,
        sinceUtc: state.lastSyncedUtc,
      );
      if (delta.appointments.isNotEmpty) {
        await store.cacheAppointments(delta.appointments);
      }

      final remaining = await store.getPendingSyncItems();
      emit(state.copyWith(
        isOnline: true,
        isSyncing: false,
        pendingCount: remaining.length,
        lastSyncedUtc: delta.serverTimeUtc,
        conflictMessages: conflicts,
      ));
    } catch (_) {
      final remaining = await store.getPendingSyncItems();
      emit(state.copyWith(
        isOnline: false,
        isSyncing: false,
        pendingCount: remaining.length,
      ));
    }
  }
}
