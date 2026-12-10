import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin wrapper around the Supabase REST client for the four synced tables.
///
/// Security: every request is scoped to the signed-in user. Each row carries
/// a `user_id` column (default auth.uid()) and per-user RLS policies in
/// supabase/schema.sql enforce server-side that one user can never read or
/// write another user's rows — the `.eq('user_id', ...)` filters here are
/// the client-side mirror of that.
class RemoteService {
  RemoteService() : _client = Supabase.instance.client;

  final SupabaseClient _client;

  /// Tables synced to Supabase, in dependency-safe order (contacts first so
  /// messages/calls referencing them are pushed afterwards).
  static const List<String> tables = [
    'contacts',
    'messages',
    'calls',
    'statuses',
  ];

  /// Id of the signed-in user. Sync refuses to run without a session — no
  /// row ever leaves the device anonymously.
  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null || id.isEmpty) {
      throw StateError('No signed-in Supabase user — sync aborted.');
    }
    return id;
  }

  /// All rows whose updated_at is newer than [since], oldest first.
  Future<List<Map<String, dynamic>>> fetchUpdatedSince(
      String table, DateTime since) async {
    final rows = await _client
        .from(table)
        .select()
        .eq('user_id', _userId)
        .gt('updated_at', since.toIso8601String())
        .order('updated_at', ascending: true)
        .limit(5000);
    return rows;
  }

  /// Insert-or-update full rows on the server (idempotent by primary key).
  /// Every row is stamped with the signed-in user's id.
  Future<void> upsertRows(String table, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final uid = _userId;
    final stamped =
        rows.map((row) => {...row, 'user_id': uid}).toList();
    await _client.from(table).upsert(stamped, onConflict: 'id');
  }

  /// Propagates a local soft delete (tombstone) to the server.
  Future<void> softDelete(String table, String id, String iso) async {
    await _client
        .from(table)
        .update({'deleted_at': iso, 'updated_at': iso})
        .eq('id', id)
        .eq('user_id', _userId);
  }
}
