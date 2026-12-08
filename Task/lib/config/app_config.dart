/// Central configuration for the app.
///
/// Fill in the two values below from your Supabase project
/// (Dashboard -> Project Settings -> API) to enable sign-in and cloud sync:
///   - `Project URL`        -> [supabaseUrl]
///   - `anon public` key    -> [supabaseAnonKey]
///
/// Until they are filled in, the app opens on the sign-in page with a
/// "Continue offline" escape hatch so you can still test it without keys.
import 'package:supabase_flutter/supabase_flutter.dart';

class AppConfig {
  AppConfig._();

  static const String supabaseUrl = 'YOUR_SUPABASE_URL';
  static const String supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';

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
