import 'package:supabase_flutter/supabase_flutter.dart';

/// Thin wrapper around the Supabase REST client for the four synced tables.
///
/// The anon/public key is used (no per-user RLS in this app); access rules
/// are configured by permissive RLS policies in supabase/schema.sql for
/// both the anon and authenticated roles.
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

  /// All rows whose updated_at is newer than [since], oldest first.
  Future<List<Map<String, dynamic>>> fetchUpdatedSince(
      String table, DateTime since) async {
    final rows = await _client
        .from(table)
        .select()
        .gt('updated_at', since.toIso8601String())
        .order('updated_at', ascending: true)
        .limit(5000);
    return rows;
  }

  /// Insert-or-update full rows on the server (idempotent by primary key).
  Future<void> upsertRows(String table, List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    await _client.from(table).upsert(rows, onConflict: 'id');
  }

  /// Propagates a local soft delete (tombstone) to the server.
  Future<void> softDelete(String table, String id, String iso) async {
    await _client
        .from(table)
        .update({'deleted_at': iso, 'updated_at': iso}).eq('id', id);
  }
}
