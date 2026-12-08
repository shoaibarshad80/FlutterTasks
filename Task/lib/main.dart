import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/app_config.dart';
import 'data/local_database.dart';
import 'data/supabase_service.dart';
import 'services/sync_service.dart';
import 'state/app_state.dart';
import 'ui/home_screen.dart';
import 'ui/sign_in_page.dart';
import 'ui/simple_page.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Local SQLite database — the offline-first source of truth.
  final db = LocalDatabase.instance;
  await db.init();
  await db.vacuumOldTombstones();

  // 2. Supabase — only initialised when the keys in app_config.dart are set.
  final configured = AppConfig.supabaseConfigured;
  if (configured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  }

  // 3. Run the app; the root widget decides between the sign-in page and
  //    the main app depending on the auth state.
  runApp(TaskAppRoot(db: db, configured: configured));
}

/// Root widget: owns the database-backed services and gates the UI on the
/// Supabase auth state. The app ALWAYS launches on the sign-in page; the
/// main screen appears only after signing in — or via "Continue offline"
/// when Supabase is not configured yet.
class TaskAppRoot extends StatefulWidget {
  const TaskAppRoot({super.key, required this.db, required this.configured});

  final LocalDatabase db;
  final bool configured;

  @override
  State<TaskAppRoot> createState() => _TaskAppRootState();
}

class _TaskAppRootState extends State<TaskAppRoot> {
  late final SyncService sync;
  late final AppState state;
  final ValueNotifier<bool> guestMode = ValueNotifier(false);
  StreamSubscription<AuthState>? _authSub;
  bool _signedIn = false;

  @override
  void initState() {
    super.initState();
    sync = SyncService(widget.db, widget.configured ? RemoteService() : null);
    state = AppState(widget.db, sync);
    if (widget.configured) {
      // React to session changes (covers the restored session on app start,
      // sign-in and sign-out — supabase fires initialAuthState after the
      // stored session is recovered).
      _authSub = Supabase.instance.client.auth.onAuthStateChange.listen(
        (data) => _handleAuth(data.session != null),
      );
    }
  }

  Future<void> _handleAuth(bool signedIn) async {
    if (!signedIn) {
      if (_signedIn) {
        // Session ended (sign-out): wipe local data and stop the engine.
        sync.stop();
        await widget.db.clearAll();
        await state.loadAll();
      }
      if (mounted) setState(() => _signedIn = false);
      return;
    }
    state.userDisplayName = AppConfig.currentDisplayName;
    await state.loadAll();
    sync.start();
    if (mounted) setState(() => _signedIn = true);
  }

  /// Sign out from the drawer/settings: stops sync, wipes the local database
  /// ("remove all data") and returns to the sign-in page.
  Future<void> _signOut() async {
    sync.stop();
    if (widget.configured &&
        Supabase.instance.client.auth.currentSession != null) {
      await Supabase.instance.client.auth.signOut();
    }
    await widget.db.clearAll();
    await state.loadAll();
    guestMode.value = false;
    if (mounted) setState(() => _signedIn = false);
  }

  void _continueOffline() {
    guestMode.value = true;
    state.userDisplayName = 'Guest';
    state.loadAll();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    sync.dispose();
    guestMode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          ChangeNotifierProvider<SyncService>.value(value: sync),
          ChangeNotifierProvider<AppState>.value(value: state),
        ],
        child: widget.configured
            // Supabase configured: sign-in gate on the live auth state.
            ? _signedIn
                ? WhatsAppApp(onSignOut: _signOut)
                : const SignInPage(offlineMode: false)
            // Not configured: sign-in page with an offline escape hatch.
            : ValueListenableBuilder<bool>(
                valueListenable: guestMode,
                builder: (context, isGuest, _) => isGuest
                    ? WhatsAppApp(onSignOut: _signOut)
                    : SignInPage(
                        offlineMode: true,
                        onContinueOffline: _continueOffline,
                      ),
              ),
      );
}

/// MaterialApp + routes. The database-backed services are provided above
/// this widget (so every screen, including routes, can access them).
class WhatsAppApp extends StatelessWidget {
  const WhatsAppApp({super.key, required this.onSignOut});

  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: whatsAppGreen),
          primarySwatch: Colors.green,
          scaffoldBackgroundColor: Colors.white,
          appBarTheme: const AppBarTheme(
            backgroundColor: whatsAppGreen,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: whatsAppLightGreen,
            foregroundColor: Colors.white,
          ),
        ),
        initialRoute: '/',
        routes: {
          '/': (context) => HomeScreen(onSignOut: onSignOut),
          '/settings': (context) =>
              SimplePage(title: 'Settings', onSignOut: onSignOut),
          '/profile': (context) => const SimplePage(title: 'Profile'),
          '/help': (context) => const SimplePage(title: 'Help'),
        },
      );
}

/// Kept as the widget the tests pump directly (with providers above it).
class WhatsAppDemo extends StatelessWidget {
  const WhatsAppDemo({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: whatsAppGreen),
          primarySwatch: Colors.green,
          scaffoldBackgroundColor: Colors.white,
          appBarTheme: const AppBarTheme(
            backgroundColor: whatsAppGreen,
            foregroundColor: Colors.white,
            elevation: 0,
          ),
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            backgroundColor: whatsAppLightGreen,
            foregroundColor: Colors.white,
          ),
        ),
        initialRoute: '/',
        routes: {
          '/': (context) => const HomeScreen(onSignOut: null),
          '/settings': (context) => const SimplePage(title: 'Settings'),
          '/profile': (context) => const SimplePage(title: 'Profile'),
          '/help': (context) => const SimplePage(title: 'Help'),
        },
      );
}
