import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mediconnect_mobile/core/services/network_status_service.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/sync/data/local_cache_store.dart';
import 'package:mediconnect_mobile/features/sync/data/sync_api_client.dart';
import 'package:mediconnect_mobile/features/sync/presentation/sync_cubit.dart';
import 'package:mediconnect_mobile/features/sync/presentation/sync_status_banner.dart';

class _FakeNetworkStatusService implements NetworkStatusService {
  final _controller = StreamController<bool>.broadcast();
  bool current = false;

  void emitStatus(bool online) {
    current = online;
    _controller.add(online);
  }

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  @override
  Future<bool> checkReachable() async => current;

  @override
  void dispose() {
    _controller.close();
  }
}

class _ConflictSyncGateway implements SyncGateway {
  int pushCalls = 0;

  @override
  Future<List<SyncPushResultItem>> pushQueue({
    required String accessToken,
    required List<QueuedSyncItem> items,
  }) async {
    pushCalls++;
    return items
        .map(
          (i) => SyncPushResultItem(
            id: i.id,
            status: 'CONFLICT',
            reason: 'Slot was already booked while offline.',
          ),
        )
        .toList();
  }

  @override
  Future<SyncPullResponse> pullDelta({
    required String accessToken,
    String? sinceUtc,
  }) async {
    return const SyncPullResponse(
      appointments: [],
      serverTimeUtc: '2026-12-17T09:30:00Z',
    );
  }
}

void main() {
  testWidgets(
    'SyncCubit auto-syncs on reconnect and SyncStatusBanner shows dismissible conflict',
    (tester) async {
      final store = InMemoryLocalCacheStore();
      final network = _FakeNetworkStatusService();
      final api = _ConflictSyncGateway();

      final cubit = SyncCubit(
        store: store,
        api: api,
        networkStatus: network,
        initialState: const SyncState(isOnline: false),
      );

      await cubit.enqueueOfflineAction(
        idempotencyKey: 'draft-1',
        actionType: 'BOOKING_DRAFT',
        payload: {'doctorId': 'd1', 'facilityId': 'f1', 'slotId': 's1'},
      );
      await cubit.startListening('token-1');

      await tester.pumpWidget(
        BlocProvider.value(
          value: cubit,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: SyncStatusBanner(onSyncNow: () => cubit.syncNow('token-1')),
            ),
          ),
        ),
      );

      expect(find.text('Offline mode · 1 queued'), findsOneWidget);

      network.emitStatus(true);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(api.pushCalls, 1);
      expect(find.text('Booking conflict while offline'), findsOneWidget);
      expect(
        find.text('Slot was already booked while offline.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Dismiss'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Booking conflict while offline'), findsNothing);

      cubit.close();
    },
  );
}
