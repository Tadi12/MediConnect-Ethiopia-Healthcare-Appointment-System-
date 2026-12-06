import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/discovery/domain/discovery_models.dart';
import 'package:mediconnect_mobile/features/sync/data/local_cache_store.dart';
import 'package:mediconnect_mobile/features/sync/data/sync_api_client.dart';
import 'package:mediconnect_mobile/features/sync/presentation/sync_cubit.dart';

class _FakeSyncGateway implements SyncGateway {
  @override
  Future<SyncPullResponse> pullDelta({
    required String accessToken,
    String? sinceUtc,
  }) async {
    return const SyncPullResponse(
      appointments: [
        AppointmentItem(
          appointmentId: 'a1',
          referenceCode: 'MC-SYNC0001',
          doctorId: 'd1',
          facilityId: 'f1',
          appointmentDate: '2026-12-10',
          startTime: '09:00',
          endTime: '09:30',
          status: 'Confirmed',
          qrTokenHash: 'hmac_sync',
        ),
      ],
      serverTimeUtc: '2026-12-06T20:30:00.000Z',
    );
  }

  @override
  Future<List<SyncPushResultItem>> pushQueue({
    required String accessToken,
    required List<QueuedSyncItem> items,
  }) async {
    return [
      SyncPushResultItem(id: items.first.id, status: 'APPLIED'),
      if (items.length > 1)
        SyncPushResultItem(
          id: items[1].id,
          status: 'CONFLICT',
          reason: 'Selected slot was booked while offline.',
        ),
    ];
  }
}

void main() {
  test('InMemoryLocalCacheStore caches facilities and appointments offline', () async {
    final store = InMemoryLocalCacheStore();
    await store.cacheFacilities(const [
      FacilitySummary(
        facilityId: 'f1',
        name: 'Black Lion Hospital',
        facilityType: 'Public Referral Hospital',
        city: 'Addis Ababa',
        address: 'Churchill Ave',
        approvalPolicy: 'MANUAL',
        averageRating: 4.8,
      ),
    ]);
    final cached = await store.getCachedFacilities();
    expect(cached.length, 1);
    expect(cached.first.name, 'Black Lion Hospital');
  });

  test('SyncCubit queues offline items, flushes FIFO on reconnect, and surfaces Server-Wins conflicts', () async {
    final store = InMemoryLocalCacheStore();
    final cubit = SyncCubit(store: store, api: _FakeSyncGateway());

    await cubit.setOnline(false);
    await cubit.enqueueOfflineAction(
      idempotencyKey: 'key-1',
      actionType: 'BOOKING_DRAFT',
      payload: {'slotId': 's1'},
    );
    await cubit.enqueueOfflineAction(
      idempotencyKey: 'key-2',
      actionType: 'BOOKING_DRAFT',
      payload: {'slotId': 's2'},
    );
    expect(cubit.state.pendingCount, 2);

    await cubit.setOnline(true, accessToken: 'token');
    expect(cubit.state.isOnline, isTrue);
    expect(cubit.state.pendingCount, 0);
    expect(cubit.state.conflictMessages.length, 1);
    expect(cubit.state.conflictMessages.first, contains('booked while offline'));

    final cachedAppts = await store.getCachedAppointments();
    expect(cachedAppts.length, 1);
    expect(cachedAppts.first.referenceCode, 'MC-SYNC0001');
    await cubit.close();
  });
}
