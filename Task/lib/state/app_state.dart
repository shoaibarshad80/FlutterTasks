import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../data/local_database.dart';
import '../models/chat_models.dart';
import '../services/sync_service.dart';

/// Holds all user data loaded from the local database.
///
/// Every action writes to the local SQLite database first (flagged as a
/// pending change), refreshes the in-memory lists, and then asks the
/// SyncService to push the change to Supabase when the device is online.
class AppState extends ChangeNotifier {
  AppState(this._db, this._sync, {this.userDisplayName = 'Guest'});

  final LocalDatabase _db;
  final SyncService _sync;
  final _uuid = const Uuid();

  /// Display name used as the author of new status updates. Set from the
  /// signed-in Supabase account by the auth gate; 'Guest' when offline.
  String userDisplayName;

  /// Every contact ever created, including soft-deleted ones — used to
  /// resolve names for old calls. [contacts] filters deleted for the UI.
  Map<String, Contact> contactIndex = {};
  List<Contact> contacts = [];
  Map<String, List<ChatMessage>> messagesByContact = {};
  List<CallEntry> calls = [];
  List<StatusEntry> statuses = [];

  Future<void> loadAll() async {
    final allContacts = await _db.loadContacts(includeDeleted: true);
    contactIndex = {for (final c in allContacts) c.id: c};
    contacts = allContacts
        .where((c) => c.deletedAt == null)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final allMessages = await _db.loadMessages(includeDeleted: true);
    messagesByContact = {};
    for (final m in allMessages.where((m) => m.deletedAt == null)) {
      (messagesByContact[m.contactId] ??= []).add(m);
    }

    calls = await _db.loadCalls();
    statuses = await _db.loadStatuses();
    notifyListeners();
  }

  /// Chat list rows: every active contact with its most recent message,
  /// most recently active first.
  List<ChatListEntry> get chatList {
    final entries = <ChatListEntry>[];
    for (final contact in contacts) {
      final msgs = messagesByContact[contact.id];
      final last = (msgs == null || msgs.isEmpty) ? null : msgs.last;
      entries.add(ChatListEntry(contact, last));
    }
    entries.sort((a, b) => b.sortAt.compareTo(a.sortAt));
    return entries;
  }

  /// Messages of one chat, oldest first (unmodifiable copy for the UI).
  List<ChatMessage> messagesFor(String contactId) =>
      List.unmodifiable(messagesByContact[contactId] ?? const <ChatMessage>[]);

  /// Number of rows still waiting to be pushed to Supabase.
  Future<int> pendingCount() => _db.pendingCount();

  /// Contact display info for a call row; tombstoned/unknown contacts get a
  /// neutral fallback so old calls still render.
  ({String name, Color color}) callPartner(String contactId) {
    final contact = contactIndex[contactId];
    if (contact == null) return (name: 'Unknown', color: Colors.blueGrey);
    return (name: contact.name, color: contact.color);
  }

  // ------------------------------------------------------------------
  // Actions — local write first, then trigger a (debounced) sync
  // ------------------------------------------------------------------

  Future<void> addContact(String name, Color color) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final now = DateTime.now().toUtc();
    final contact = Contact(
      id: _uuid.v4(),
      name: trimmed,
      color: color,
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.pendingNew,
    );
    await _db.upsertContact(contact);
    await loadAll();
    _sync.notifyLocalChange();
  }

  Future<void> sendMessage(String contactId, String body) async {
    final text = body.trim();
    if (text.isEmpty) return;
    final now = DateTime.now().toUtc();
    final message = ChatMessage(
      id: _uuid.v4(),
      contactId: contactId,
      body: text,
      isMe: true,
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.pendingNew,
    );
    await _db.upsertMessage(message);
    await loadAll();
    _sync.notifyLocalChange();
  }

  /// Deletes a contact and its whole chat (soft delete on every row so the
  /// deletion propagates to Supabase on the next sync).
  Future<void> deleteContact(String contactId) async {
    await _db.softDeleteContact(contactId);
    for (final m in messagesByContact[contactId] ?? const <ChatMessage>[]) {
      await _db.softDeleteMessage(m.id);
    }
    await loadAll();
    _sync.notifyLocalChange();
  }

  Future<void> logCall(
    String contactId, {
    bool missed = false,
    bool incoming = true,
  }) async {
    final now = DateTime.now().toUtc();
    final call = CallEntry(
      id: _uuid.v4(),
      contactId: contactId,
      isIncoming: incoming,
      isMissed: missed,
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.pendingNew,
    );
    await _db.upsertCall(call);
    await loadAll();
    _sync.notifyLocalChange();
  }

  Future<void> addStatus(String body, Color color) async {
    final text = body.trim();
    if (text.isEmpty) return;
    final now = DateTime.now().toUtc();
    final status = StatusEntry(
      id: _uuid.v4(),
      name: userDisplayName,
      body: text,
      color: color,
      createdAt: now,
      updatedAt: now,
      syncStatus: SyncStatus.pendingNew,
    );
    await _db.upsertStatus(status);
    await loadAll();
    _sync.notifyLocalChange();
  }
}
