import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../booking/domain/booking_models.dart';
import '../../discovery/domain/discovery_models.dart';

class QueuedSyncItem {
  const QueuedSyncItem({
    required this.id,
    required this.actionType,
    required this.payloadJson,
    required this.status,
    required this.retryCount,
    required this.createdAt,
  });

  final String id;
  final String actionType;
  final String payloadJson;
  final String status;
  final int retryCount;
  final int createdAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'action_type': actionType,
    'payload_json': payloadJson,
    'status': status,
    'retry_count': retryCount,
    'created_at': createdAt,
  };

  factory QueuedSyncItem.fromMap(Map<String, dynamic> map) => QueuedSyncItem(
    id: map['id'] as String,
    actionType: map['action_type'] as String,
    payloadJson: map['payload_json'] as String,
    status: map['status'] as String,
    retryCount: (map['retry_count'] as num).toInt(),
    createdAt: (map['created_at'] as num).toInt(),
  );
}

abstract class LocalCacheStore {
  Future<void> cacheFacilities(List<FacilitySummary> facilities);
  Future<List<FacilitySummary>> getCachedFacilities();
  Future<void> cacheAppointments(List<AppointmentItem> appointments);
  Future<List<AppointmentItem>> getCachedAppointments();
  Future<void> enqueueSync(QueuedSyncItem item);
  Future<List<QueuedSyncItem>> getPendingSyncItems();
  Future<void> markSyncItemStatus(String id, String status);
  Future<void> removeSyncItem(String id);
}

class SqliteLocalCacheStore implements LocalCacheStore {
  Database? _db;

  Future<Database> _getDb() async {
    if (_db != null) return _db!;
    final dbPath = p.join(await getDatabasesPath(), 'mediconnect_cache.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE facilities_cache (
            facility_id TEXT PRIMARY KEY,
            payload_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE appointments_cache (
            appointment_id TEXT PRIMARY KEY,
            payload_json TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE sync_queue (
            id TEXT PRIMARY KEY,
            action_type TEXT NOT NULL,
            payload_json TEXT NOT NULL,
            status TEXT NOT NULL,
            retry_count INTEGER DEFAULT 0,
            created_at INTEGER NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  @override
  Future<void> cacheFacilities(List<FacilitySummary> facilities) async {
    final db = await _getDb();
    final batch = db.batch();
    for (final f in facilities) {
      batch.insert('facilities_cache', {
        'facility_id': f.facilityId,
        'payload_json': jsonEncode({
          'facilityId': f.facilityId,
          'name': f.name,
          'facilityType': f.facilityType,
          'city': f.city,
          'subCity': f.subCity,
          'address': f.address,
          'approvalPolicy': f.approvalPolicy,
          'averageRating': f.averageRating,
          'logoUrl': f.logoUrl,
          'coverImageUrl': f.coverImageUrl,
        }),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<FacilitySummary>> getCachedFacilities() async {
    final db = await _getDb();
    final rows = await db.query('facilities_cache');
    return rows
        .map(
          (r) => FacilitySummary.fromJson(
            jsonDecode(r['payload_json'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  @override
  Future<void> cacheAppointments(List<AppointmentItem> appointments) async {
    final db = await _getDb();
    final batch = db.batch();
    for (final a in appointments) {
      batch.insert('appointments_cache', {
        'appointment_id': a.appointmentId,
        'payload_json': jsonEncode({
          'appointmentId': a.appointmentId,
          'referenceCode': a.referenceCode,
          'doctorId': a.doctorId,
          'facilityId': a.facilityId,
          'appointmentDate': a.appointmentDate,
          'startTime': a.startTime,
          'endTime': a.endTime,
          'status': a.status,
          'approvalPolicy': a.approvalPolicy,
          'depositRequired': a.depositRequired,
          'depositAmountEtb': a.depositAmountEtb,
          'depositPaid': a.depositPaid,
          'qrTokenHash': a.qrTokenHash,
          'reasonForVisit': a.reasonForVisit,
        }),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<AppointmentItem>> getCachedAppointments() async {
    final db = await _getDb();
    final rows = await db.query('appointments_cache');
    return rows
        .map(
          (r) => AppointmentItem.fromJson(
            jsonDecode(r['payload_json'] as String) as Map<String, dynamic>,
          ),
        )
        .toList();
  }

  @override
  Future<void> enqueueSync(QueuedSyncItem item) async {
    final db = await _getDb();
    await db.insert(
      'sync_queue',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<QueuedSyncItem>> getPendingSyncItems() async {
    final db = await _getDb();
    final rows = await db.query(
      'sync_queue',
      where: 'status = ?',
      whereArgs: ['PENDING_SYNC'],
      orderBy: 'created_at ASC',
    );
    return rows.map(QueuedSyncItem.fromMap).toList();
  }

  @override
  Future<void> markSyncItemStatus(String id, String status) async {
    final db = await _getDb();
    await db.update(
      'sync_queue',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  @override
  Future<void> removeSyncItem(String id) async {
    final db = await _getDb();
    await db.delete('sync_queue', where: 'id = ?', whereArgs: [id]);
  }
}

class InMemoryLocalCacheStore implements LocalCacheStore {
  final Map<String, FacilitySummary> _facilities = {};
  final Map<String, AppointmentItem> _appointments = {};
  final List<QueuedSyncItem> _queue = [];

  @override
  Future<void> cacheFacilities(List<FacilitySummary> facilities) async {
    for (final f in facilities) {
      _facilities[f.facilityId] = f;
    }
  }

  @override
  Future<List<FacilitySummary>> getCachedFacilities() async =>
      _facilities.values.toList();

  @override
  Future<void> cacheAppointments(List<AppointmentItem> appointments) async {
    for (final a in appointments) {
      _appointments[a.appointmentId] = a;
    }
  }

  @override
  Future<List<AppointmentItem>> getCachedAppointments() async =>
      _appointments.values.toList();

  @override
  Future<void> enqueueSync(QueuedSyncItem item) async {
    _queue.add(item);
  }

  @override
  Future<List<QueuedSyncItem>> getPendingSyncItems() async {
    final items = _queue.where((q) => q.status == 'PENDING_SYNC').toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return items;
  }

  @override
  Future<void> markSyncItemStatus(String id, String status) async {
    final idx = _queue.indexWhere((q) => q.id == id);
    if (idx >= 0) {
      final old = _queue[idx];
      _queue[idx] = QueuedSyncItem(
        id: old.id,
        actionType: old.actionType,
        payloadJson: old.payloadJson,
        status: status,
        retryCount: old.retryCount,
        createdAt: old.createdAt,
      );
    }
  }

  @override
  Future<void> removeSyncItem(String id) async {
    _queue.removeWhere((q) => q.id == id);
  }
}
