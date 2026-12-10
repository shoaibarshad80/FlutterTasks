// Tests for the offline-first WhatsApp demo.
//
// They run against an in-memory SQLite database (sqflite_common_ffi) with
// Supabase disabled, proving the app is fully functional offline and that
// no mock data is baked in.
//
// Note: plain `test()` blocks exercise the database + app-state layer; the
// widget tests use tester.runAsync() for the real-async SQLite isolate work
// (inside the FakeAsync zone of testWidgets it would deadlock).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:task/data/local_database.dart';
import 'package:task/main.dart';
import 'package:task/services/sync_service.dart';
import 'package:task/state/app_state.dart';
import 'package:task/ui/sign_in_page.dart';
import 'package:task/ui/tutorial_page.dart';

void _noop() {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<(LocalDatabase, SyncService, AppState)> makeState() async {
    final db = LocalDatabase.test();
    await db.init(inMemory: true);
    final sync = SyncService(db, null); // Supabase not configured
    final state = AppState(db, sync);
    await state.loadAll();
    return (db, sync, state);
  }

  test('app starts with empty lists — no mock data', () async {
    final (_, _, state) = await makeState();
    expect(state.contacts, isEmpty);
    expect(state.calls, isEmpty);
    expect(state.statuses, isEmpty);
    expect(state.messagesByContact, isEmpty);
    expect(state.chatList, isEmpty);
    expect(await state.pendingCount(), 0);
  });

  test('contact + message + call + status persist locally as pending',
      () async {
    final (_, _, state) = await makeState();

    await state.addContact('Ali', Colors.indigo);
    expect(state.contacts, hasLength(1));
    expect(state.contacts.first.name, 'Ali');

    await state.sendMessage(state.contacts.first.id, 'Hello brother!');
    expect(state.messagesFor(state.contacts.first.id), hasLength(1));
    expect(state.messagesFor(state.contacts.first.id).first.body,
        'Hello brother!');
    expect(state.chatList.first.lastMessage!.body, 'Hello brother!');

    await state.logCall(state.contacts.first.id, missed: true);
    await state.addStatus('Viva preparation done', Colors.teal);
    expect(state.calls, hasLength(1));
    expect(state.calls.first.isMissed, isTrue);
    expect(state.statuses, hasLength(1));
    expect(state.statuses.first.body, 'Viva preparation done');

    // Supabase is not wired here — all four rows must be waiting to sync.
    expect(await state.pendingCount(), 4);
  });

  test('deleting a contact tombstones it instead of hard-deleting', () async {
    final (_, _, state) = await makeState();

    await state.addContact('Hamza', Colors.teal);
    final id = state.contacts.first.id;
    await state.sendMessage(id, 'See you at the university');
    expect(state.contacts, hasLength(1));

    await state.deleteContact(id);
    expect(state.contacts, isEmpty);
    expect(state.chatList, isEmpty);

    // Rows remain locally as tombstones (sync_status = pendingDelete) so the
    // deletion can be propagated to Supabase on the next sync.
    expect(state.contactIndex[id]!.deletedAt, isNotNull);
    expect(state.messagesFor(id), isEmpty);
    expect(await state.pendingCount(), 2);
  });

  test('sign out wipes all local data', () async {
    final (db, _, state) = await makeState();

    await state.addContact('Ali', Colors.indigo);
    await state.sendMessage(state.contacts.first.id, 'Hello!');
    expect(await db.pendingCount(), 2);

    // What the sign-out flow does (TaskAppRoot._signOut / auth listener):
    await db.clearAll();
    await state.loadAll();

    expect(state.contacts, isEmpty);
    expect(state.chatList, isEmpty);
    expect(state.contactIndex, isEmpty);
    expect(await state.pendingCount(), 0);
  });

  testWidgets('chats tab renders the empty state', (WidgetTester tester) async {
    // The SQLite FFI database talks to a real isolate — real async work
    // must run outside the FakeAsync zone via tester.runAsync().
    final (_, sync, state) = (await tester.runAsync(() async {
      final db = LocalDatabase.test();
      await db.init(inMemory: true);
      final sync = SyncService(db, null); // Supabase not configured
      final state = AppState(db, sync);
      await state.loadAll();
      return (db, sync, state);
    }))!;
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<SyncService>.value(value: sync),
        ChangeNotifierProvider<AppState>.value(value: state),
      ],
      child: const WhatsAppDemo(),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('WhatsApp'), findsWidgets);
    expect(find.text('No chats yet'), findsOneWidget);
  });

  testWidgets('sign-in page is the launch screen (offline mode)',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: SignInPage(
        offlineMode: true,
        onContinueOffline: _noop,
      ),
    ));
    await tester.pump();

    // The launch screen is the sign-in page.
    expect(find.text('Sign in to sync your chats'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign in'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Create account'),
        findsOneWidget);
    // Two inputs: email + password.
    expect(find.byType(TextField), findsNWidgets(2));
    // Not-configured banner + offline escape hatch are visible.
    expect(find.textContaining('Supabase not configured'), findsOneWidget);
    expect(find.text('Continue offline (test mode)'), findsOneWidget);
    // Sign-in buttons are disabled until keys are configured.
    final signInButton =
        tester.widget<FilledButton>(find.byType(FilledButton));
    expect(signInButton.onPressed, isNull);
    // The Google option is rendered but disabled in offline mode too.
    final googleButton = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Continue with Google'));
    expect(googleButton.onPressed, isNull);
  });

  testWidgets('sign-in page in configured mode has no offline escape',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: SignInPage(offlineMode: false)));
    await tester.pump();

    expect(find.text('Sign in to sync your chats'), findsOneWidget);
    expect(find.textContaining('Supabase not configured'), findsNothing);
    expect(find.text('Continue offline (test mode)'), findsNothing);
    // OAuth option is available once Supabase is configured.
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('tutorial walks through slides once, then finishes',
      (WidgetTester tester) async {
    var done = false;
    await tester.pumpWidget(MaterialApp(
      home: TutorialPage(onDone: () => done = true, userName: 'Shoaib'),
    ));
    await tester.pump();

    // Slide 1 greets the new user.
    expect(find.text('Welcome, Shoaib!'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    expect(done, isFalse);

    // Next -> slide 2 (Chats).
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Chats'), findsOneWidget);

    // Next -> slide 3 (Calls & Statuses).
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Calls & Statuses'), findsOneWidget);

    // Next -> slide 4 (Cloud Sync) — the button is now "Get Started".
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Cloud Sync'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Finishing hands over to the dashboard (onDone).
    await tester.tap(find.text('Get Started'));
    await tester.pump();
    expect(done, isTrue);
  });

  testWidgets('tutorial can be skipped from the first slide',
      (WidgetTester tester) async {
    var done = false;
    await tester.pumpWidget(MaterialApp(
      home: TutorialPage(onDone: () => done = true),
    ));
    await tester.pump();
    await tester.tap(find.text('Skip'));
    await tester.pump();
    expect(done, isTrue);
  });
}
