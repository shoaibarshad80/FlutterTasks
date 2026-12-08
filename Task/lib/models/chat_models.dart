import 'package:flutter/material.dart';

/// Sync state of a row in the local SQLite database.
///
/// The local database is the source of truth: every local change is flagged
/// as pending and pushed to Supabase by the SyncService; rows pulled from
/// Supabase are stored with [synced].
enum SyncStatus { synced, pendingNew, pendingUpdate, pendingDelete }

extension SyncStatusX on SyncStatus {
  /// Compact integer code persisted in the `sync_status` column.
  int get code => switch (this) {
        SyncStatus.synced => 0,
        SyncStatus.pendingNew => 1,
        SyncStatus.pendingUpdate => 2,
        SyncStatus.pendingDelete => 3,
      };

  static SyncStatus fromCode(int code) => switch (code) {
        1 => SyncStatus.pendingNew,
        2 => SyncStatus.pendingUpdate,
        _ => SyncStatus.synced,
      };
}

DateTime _date(Object? v) {
  if (v is DateTime) return v;
  return DateTime.parse(v as String).toUtc();
}

bool _bool(Object? v) => v is bool ? v : (v as int? ?? 0) != 0;

/// A chat partner. [color] is persisted as an ARGB integer string because
/// Postgres INTEGER cannot hold the full 32-bit ARGB range.
class Contact {
  final String id;
  final String name;
  final Color color;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  const Contact({
    required this.id,
    required this.name,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.synced,
  });

  String get initial => name.isEmpty ? '?' : name[0].toUpperCase();

  /// Reads both a local SQLite row and a Supabase JSON row (they share the
  /// same column names; `sync_status` only exists locally).
  factory Contact.fromMap(Map<String, Object?> map) => Contact(
        id: map['id'] as String,
        name: map['name'] as String,
        color: Color(int.parse(map['color'] as String)),
        createdAt: _date(map['created_at']),
        updatedAt: _date(map['updated_at']),
        deletedAt:
            map['deleted_at'] == null ? null : _date(map['deleted_at']),
        syncStatus: map['sync_status'] == null
            ? SyncStatus.synced
            : SyncStatusX.fromCode(map['sync_status'] as int),
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'name': name,
        'color': color.toARGB32().toString(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
        'sync_status': syncStatus.code,
      };

  /// Row for Supabase (no local-only columns there).
  Map<String, dynamic> toRemoteJson() =>
      Map<String, dynamic>.from(toRow())..remove('sync_status');
}

/// A single chat message.
class ChatMessage {
  final String id;
  final String contactId;
  final String body;
  final bool isMe;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  const ChatMessage({
    required this.id,
    required this.contactId,
    required this.body,
    required this.isMe,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.synced,
  });

  factory ChatMessage.fromMap(Map<String, Object?> map) => ChatMessage(
        id: map['id'] as String,
        contactId: map['contact_id'] as String,
        body: map['body'] as String,
        isMe: _bool(map['is_me']),
        createdAt: _date(map['created_at']),
        updatedAt: _date(map['updated_at']),
        deletedAt:
            map['deleted_at'] == null ? null : _date(map['deleted_at']),
        syncStatus: map['sync_status'] == null
            ? SyncStatus.synced
            : SyncStatusX.fromCode(map['sync_status'] as int),
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'contact_id': contactId,
        'body': body,
        // sqlite has no bool type — persist as 0/1 (sqflite on Android does
        // this automatically, the desktop FFI implementation does not).
        'is_me': isMe ? 1 : 0,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
        'sync_status': syncStatus.code,
      };

  Map<String, dynamic> toRemoteJson() =>
      Map<String, dynamic>.from(toRow())..remove('sync_status');
}

/// A logged call with a chat partner.
class CallEntry {
  final String id;
  final String contactId;
  final bool isIncoming;
  final bool isMissed;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  const CallEntry({
    required this.id,
    required this.contactId,
    required this.isIncoming,
    required this.isMissed,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.synced,
  });

  factory CallEntry.fromMap(Map<String, Object?> map) => CallEntry(
        id: map['id'] as String,
        contactId: map['contact_id'] as String,
        isIncoming: _bool(map['is_incoming']),
        isMissed: _bool(map['is_missed']),
        createdAt: _date(map['created_at']),
        updatedAt: _date(map['updated_at']),
        deletedAt:
            map['deleted_at'] == null ? null : _date(map['deleted_at']),
        syncStatus: map['sync_status'] == null
            ? SyncStatus.synced
            : SyncStatusX.fromCode(map['sync_status'] as int),
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'contact_id': contactId,
        'is_incoming': isIncoming ? 1 : 0,
        'is_missed': isMissed ? 1 : 0,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
        'sync_status': syncStatus.code,
      };

  Map<String, dynamic> toRemoteJson() =>
      Map<String, dynamic>.from(toRow())..remove('sync_status');
}

/// A status update ("WhatsApp status").
class StatusEntry {
  final String id;
  final String name;
  final String body;
  final Color color;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  const StatusEntry({
    required this.id,
    required this.name,
    required this.body,
    required this.color,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.synced,
  });

  factory StatusEntry.fromMap(Map<String, Object?> map) => StatusEntry(
        id: map['id'] as String,
        name: map['name'] as String,
        body: map['body'] as String,
        color: Color(int.parse(map['color'] as String)),
        createdAt: _date(map['created_at']),
        updatedAt: _date(map['updated_at']),
        deletedAt:
            map['deleted_at'] == null ? null : _date(map['deleted_at']),
        syncStatus: map['sync_status'] == null
            ? SyncStatus.synced
            : SyncStatusX.fromCode(map['sync_status'] as int),
      );

  Map<String, Object?> toRow() => {
        'id': id,
        'name': name,
        'body': body,
        'color': color.toARGB32().toString(),
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted_at': deletedAt?.toUtc().toIso8601String(),
        'sync_status': syncStatus.code,
      };

  Map<String, dynamic> toRemoteJson() =>
      Map<String, dynamic>.from(toRow())..remove('sync_status');
}

/// Derived view model for a row in the chats list: a contact plus its most
/// recent message (if any). Never persisted — computed from the database.
class ChatListEntry {
  final Contact contact;
  final ChatMessage? lastMessage;

  const ChatListEntry(this.contact, this.lastMessage);

  DateTime get sortAt => lastMessage?.createdAt ?? contact.createdAt;
}
