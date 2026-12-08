import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../data/local_database.dart';
import '../data/supabase_service.dart';

enum SyncPhase { idle, syncing, error }

/// The offline-first sync engine.
///
/// The local SQLite database is the source of truth. This service:
///   1. pushes every locally pending row (new / updated / soft-deleted) to
///      Supabase,
///   2. pulls rows changed remotely since the last sync and merges them into
///      the local database (last write wins on `updated_at`).
///
/// A sync runs whenever the device is online: on sign-in, when connectivity
/// returns, after any local change (debounced), and once a minute as a
/// safety net.
class SyncService extends ChangeNotifier {
  SyncService(this._db, this._remote);

  final LocalDatabase _db;
  final RemoteService? _remote;

  SyncPhase phase = SyncPhase.idle;
  bool online = false;
  DateTime? lastSyncAt;
  String? lastError;

  bool get configured => _remote != null;

  StreamSubscription<List<ConnectivityResult>>? _connSub;
  Timer? _debounce;
  Timer? _periodic;
  bool _busy = false;
  bool _started = false;

  /// Starts connectivity monitoring and the periodic safety-net sync.
  /// Idempotent; does nothing when Supabase is not configured (pure offline
  /// mode) or when it is already running.
  void start() {
    if (!configured || _started) return;
    _started = true;
    Connectivity().checkConnectivity().then((results) {
      online = results.any((r) => r != ConnectivityResult.none);
      notifyListeners();
      sync();
    });
    _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final connected = results.any((r) => r != ConnectivityResult.none);
      final wasOffline = !online;
      online = connected;
      notifyListeners();
      if (online && wasOffline) sync(); // back online -> sync now
    });
    _periodic = Timer.periodic(const Duration(minutes: 1), (_) => sync());
  }

  /// Cancels all timers and listeners (called on sign-out so nothing keeps
  /// running or pushing after the session ends).
  void stop() {
    _connSub?.cancel();
    _connSub = null;
    _debounce?.cancel();
    _debounce = null;
    _periodic?.cancel();
    _periodic = null;
    _started = false;
  }

  /// Called by AppState right after any local change; debounced so that a
  /// burst of changes triggers a single sync.
  void notifyLocalChange() {
    if (!configured || !_started) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), () => sync());
  }

  /// Runs one push + pull cycle. Safe to call concurrently (reentrant calls
  /// are skipped while a sync is already running).
  Future<void> sync({bool force = false}) async {
    if (_remote == null || _busy) return;
    if (!force && !online) return;
    _busy = true;
    phase = SyncPhase.syncing;
    notifyListeners();
    try {
      await _pushPending();
      await _pullChanges();
      lastSyncAt = DateTime.now();
      phase = SyncPhase.idle;
      lastError = null;
    } catch (e) {
      phase = SyncPhase.error;
      lastError = e.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _pushPending() async {
    final remote = _remote!;
    for (final table in RemoteService.tables) {
      final pending = await _db.pendingRows(table);
      if (pending.isEmpty) continue;
      final upserts = <Map<String, dynamic>>[];
      for (final row in pending) {
        final status = row['sync_status'] as int;
        final clean = Map<String, dynamic>.from(row)..remove('sync_status');
        if (status == 3) {
          // pendingDelete: propagate the tombstone
          await remote.softDelete(
              table, row['id'] as String, clean['updated_at'] as String);
        } else {
          upserts.add(clean);
        }
      }
      await remote.upsertRows(table, upserts);
      for (final row in pending) {
        await _db.markSynced(table, row['id'] as String);
      }
    }
  }

  Future<void> _pullChanges() async {
    final remote = _remote!;
    final sinceIso = await _db.metaGet('last_synced_at');
    final since =
        sinceIso == null ? DateTime.utc(1970) : DateTime.parse(sinceIso);
    for (final table in RemoteService.tables) {
      final rows = await remote.fetchUpdatedSince(table, since);
      for (final row in rows) {
        await _db.applyRemoteRow(table, row);
      }
    }
    // Overlap a couple of seconds so rows written in the same second as this
    // sync are not missed on the next pull; duplicates are harmless (LWW).
    final next = DateTime.now()
        .toUtc()
        .subtract(const Duration(seconds: 2))
        .toIso8601String();
    await _db.metaSet('last_synced_at', next);
  }

  /// Number of rows still waiting to be pushed (Settings page).
  Future<int> pendingCount() => _db.pendingCount();

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
