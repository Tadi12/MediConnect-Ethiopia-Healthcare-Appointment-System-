import 'dart:convert';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
    SyncState? initialState,
  }) : super(initialState ?? const SyncState());

  final LocalCacheStore store;
  final SyncGateway api;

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
        for (final r in results) {
          if (r.status == 'APPLIED' || r.status == 'ALREADY_APPLIED') {
            await store.removeSyncItem(r.id);
          } else if (r.status == 'CONFLICT') {
            await store.markSyncItemStatus(r.id, 'CONFLICT');
            conflicts.add(r.reason ?? 'Slot was taken while offline.');
          }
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
