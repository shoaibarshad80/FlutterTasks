/// Central configuration for the app.
///
/// The two values below are the public Supabase credentials of the project
/// (Dashboard -> Project Settings -> API). The publishable key
/// (`sb_publishable_...`, formerly "anon public") is safe to embed in a
/// client app by design — it grants no direct access to data: every table
/// is protected by per-user row level security (see supabase/schema.sql),
/// so each signed-in user can only ever reach their own rows.
///
/// With the keys in place the app opens on the sign-in page offering
/// email/password and "Continue with Google".
import 'package:supabase_flutter/supabase_flutter.dart';

class AppConfig {
  AppConfig._();

  static const String supabaseUrl = 'https://uskiinirktgnwpjwsxnd.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_hs0qYX-trTtK6YUp1ENt9Q_ZrA-4cG6';

  /// True when both values have been replaced with real credentials.
  static bool get supabaseConfigured =>
      supabaseUrl != 'YOUR_SUPABASE_URL' &&
      supabaseUrl.startsWith('http') &&
      supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY' &&
      supabaseAnonKey.isNotEmpty;

  /// Email of the currently signed-in Supabase user (null when offline /
  /// not signed in). Used by the drawer and the profile page.
  static String? get currentEmail {
    if (!supabaseConfigured) return null;
    try {
      return Supabase.instance.client.auth.currentUser?.email;
    } catch (_) {
      return null;
    }
  }

  /// Display name shown in the drawer header and as status author:
  /// the part before the @ of the signed-in email, or 'Guest'.
  static String get currentDisplayName {
    final email = currentEmail;
    if (email == null || email.isEmpty) return 'Guest';
    final prefix = email.split('@').first;
    if (prefix.isEmpty) return 'Guest';
    return prefix[0].toUpperCase() + prefix.substring(1);
  }
}
