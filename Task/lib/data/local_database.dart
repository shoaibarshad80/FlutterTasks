import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/chat_models.dart';
import 'db_platform.dart' show initDesktopFactory, isDesktop;
import 'db_web.dart' show initWebFactory;

/// The local SQLite database — the offline-first source of truth.
///
/// Every table carries the sync bookkeeping columns (`sync_status`,
/// `deleted_at`) so the SyncService can push local changes to Supabase and
/// merge remote changes back in with last-write-wins semantics.
class LocalDatabase {
  LocalDatabase._();

  /// Fresh instance for widget tests (the [instance] singleton is shared).
  factory LocalDatabase.test() => LocalDatabase._();

  static final LocalDatabase instance = LocalDatabase._();

  Database? _db;

  static const _tables = ['contacts', 'messages', 'calls', 'statuses'];

  /// Opens the database. Pass `inMemory: true` in widget tests.
  Future<void> init({bool inMemory = false}) async {
    if (_db != null) return;
    if (kIsWeb) {
      // Web build: SQLite compiled to wasm (sqflite_common_ffi_web); the
      // database is kept by the browser (IndexedDB) under a fixed name.
      initWebFactory();
      _db = await openDatabase('whatsapp_offline.db',
          version: 1, onCreate: _onCreate);
      return;
    }
    if (isDesktop) {
      // SQLite FFI implementation for Windows/Linux.
      initDesktopFactory();
    }
    if (inMemory) {
      // singleInstance: false gives every test its own isolated :memory:
      // database (otherwise sqflite reuses one shared connection per path).
      _db = await openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: _onCreate,
        singleInstance: false,
      );
      return;
    }
    final dir = await getApplicationSupportDirectory();
    _db = await openDatabase(
      p.join(dir.path, 'whatsapp_offline.db'),
      version: 1,
      onCreate: _onCreate,
    );
  }

  /// Parses the ISO-8601 timestamps stored locally and returned by Supabase.
  DateTime _date(Object? v) {
    if (v is DateTime) return v;
    return DateTime.parse(v as String).toUtc();
  }

  Database get _d {
    final db = _db;
    if (db == null) {
      throw StateError('LocalDatabase.init() must be called first');
    }
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE contacts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        contact_id TEXT NOT NULL,
        body TEXT NOT NULL,
        is_me INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
        'CREATE INDEX idx_messages_contact ON messages (contact_id, created_at)');
    await db.execute('''
      CREATE TABLE calls (
        id TEXT PRIMARY KEY,
        contact_id TEXT NOT NULL,
        is_incoming INTEGER NOT NULL DEFAULT 1,
        is_missed INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE statuses (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        body TEXT NOT NULL,
        color TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        sync_status INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
        'CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
  }

  // ------------------------------------------------------------------
  // Generic row helpers (shared by all four synced tables)
  // ------------------------------------------------------------------

  Future<List<Map<String, Object?>>> _rows(
    String table, {
    String? where,
    List<Object?>? args,
    String? orderBy,
  }) =>
      _d.query(table, where: where, whereArgs: args, orderBy: orderBy);

  /// sqlite has no bool type: mobile sqflite encodes bools as ints
  /// automatically, but the desktop FFI factory rejects them — normalize
  /// defensively here so rows pulled from Supabase (JSON booleans) insert
  /// cleanly on every platform.
  Map<String, Object?> _normalizeForSqlite(Map<String, Object?> row) =>
      row.map((k, v) => MapEntry(k, v is bool ? (v ? 1 : 0) : v));

  Future<void> insertRow(String table, Map<String, Object?> row) =>
      _d.insert(table, _normalizeForSqlite(row),
          conflictAlgorithm: ConflictAlgorithm.replace);

  /// Soft delete: keep the row locally (tombstone) so the deletion can be
  /// propagated to Supabase and to other devices on the next sync.
  Future<void> softDelete(String table, String id) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await _d.rawUpdate(
      'UPDATE $table SET deleted_at = ?, updated_at = ?, sync_status = ? '
      'WHERE id = ?',
      [now, now, SyncStatus.pendingDelete.code, id],
    );
  }

  /// Rows that still need to be pushed to Supabase.
  Future<List<Map<String, Object?>>> pendingRows(String table) =>
      _d.rawQuery(
          'SELECT * FROM $table WHERE sync_status != 0 ORDER BY created_at ASC');

  Future<void> markSynced(String table, String id) =>
      _d.rawUpdate('UPDATE $table SET sync_status = 0 WHERE id = ?', [id]);

  /// Total number of rows waiting to be pushed (used by the Settings page).
  Future<int> pendingCount() async {
    var total = 0;
    for (final table in _tables) {
      final rows = await _d
          .rawQuery('SELECT COUNT(*) AS n FROM $table WHERE sync_status != 0');
      total += (rows.first['n'] as int? ?? 0);
    }
    return total;
  }

  /// Wipes every table including sync bookkeeping. Called on sign-out so
  /// the next user starts with a clean device ("remove all data").
  Future<void> clearAll() async {
    for (final table in [..._tables, 'meta']) {
      await _d.delete(table);
    }
  }

  /// Merges one row pulled from Supabase into the local database using
  /// last-write-wins: a row with pending local changes always wins, otherwise
  /// the newer `updated_at` wins.
  Future<void> applyRemoteRow(String table, Map<String, Object?> row) async {
    final id = row['id'] as String;
    final existing =
        await _d.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (existing.isNotEmpty) {
      final local = existing.first;
      final localPending = (local['sync_status'] as int) != 0;
      final remoteNewer =
          _date(row['updated_at']).isAfter(_date(local['updated_at']));
      if (localPending || !remoteNewer) return; // local wins — keep as is
    }
    final clean = Map<String, Object?>.from(row)
      ..['sync_status'] = SyncStatus.synced.code;
    await _d.insert(table, clean, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ------------------------------------------------------------------
  // meta table (sync bookkeeping)
  // ------------------------------------------------------------------

  Future<String?> metaGet(String key) async {
    final rows =
        await _d.query('meta', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> metaSet(String key, String value) =>
      insertRow('meta', {'key': key, 'value': value});

  /// Removes synced tombstones older than [keepDays] — they have already been
  /// propagated everywhere they need to be.
  Future<void> vacuumOldTombstones({int keepDays = 30}) async {
    final cutoff = DateTime.now()
        .toUtc()
        .subtract(Duration(days: keepDays))
        .toIso8601String();
    for (final table in _tables) {
      await _d.rawUpdate(
        'DELETE FROM $table WHERE sync_status = 0 AND deleted_at IS NOT NULL '
        'AND updated_at < ?',
        [cutoff],
      );
    }
  }

  // ------------------------------------------------------------------
  // Entity queries used by AppState
  // ------------------------------------------------------------------

  Future<List<Contact>> loadContacts({bool includeDeleted = false}) async {
    final rows = await _rows('contacts',
        where: includeDeleted ? null : 'deleted_at IS NULL',
        orderBy: 'created_at ASC');
    return rows.map(Contact.fromMap).toList();
  }

  Future<void> upsertContact(Contact contact) =>
      insertRow('contacts', contact.toRow());

  Future<void> softDeleteContact(String id) => softDelete('contacts', id);

  Future<List<ChatMessage>> loadMessages({bool includeDeleted = false}) async {
    final rows = await _rows('messages',
        where: includeDeleted ? null : 'deleted_at IS NULL',
        orderBy: 'created_at ASC');
    return rows.map(ChatMessage.fromMap).toList();
  }

  Future<void> upsertMessage(ChatMessage message) =>
      insertRow('messages', message.toRow());

  Future<void> softDeleteMessage(String id) => softDelete('messages', id);

  Future<List<CallEntry>> loadCalls({bool includeDeleted = false}) async {
    final rows = await _rows('calls',
        where: includeDeleted ? null : 'deleted_at IS NULL',
        orderBy: 'created_at DESC');
    return rows.map(CallEntry.fromMap).toList();
  }

  Future<void> upsertCall(CallEntry call) => insertRow('calls', call.toRow());

  Future<List<StatusEntry>> loadStatuses({bool includeDeleted = false}) async {
    final rows = await _rows('statuses',
        where: includeDeleted ? null : 'deleted_at IS NULL',
        orderBy: 'created_at DESC');
    return rows.map(StatusEntry.fromMap).toList();
  }

  Future<void> upsertStatus(StatusEntry status) =>
      insertRow('statuses', status.toRow());
}
