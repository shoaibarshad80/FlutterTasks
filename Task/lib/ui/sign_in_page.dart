import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'theme.dart';
import 'widgets.dart';

/// The launch screen of the app.
///
/// Shown whenever there is no signed-in session. Signs the user in against
/// Supabase (email + password) or creates a new account. When Supabase is
/// not configured yet (no keys in lib/config/app_config.dart), a
/// "Continue offline" escape hatch is shown so the app can still be tested.
class SignInPage extends StatefulWidget {
  const SignInPage({
    super.key,
    required this.offlineMode,
    this.onContinueOffline,
  });

  /// True when Supabase keys are not configured — sign-in buttons are
  /// disabled and the offline-continue escape hatch is shown instead.
  final bool offlineMode;

  /// Called when the user chooses to continue in offline (guest) mode.
  final VoidCallback? onContinueOffline;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool createAccount}) async {
    if (widget.offlineMode) {
      setState(() {
        _error =
            'Supabase is not configured. Add your Project URL and anon key '
            'in lib/config/app_config.dart to enable sign-in.';
      });
      return;
    }
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!email.contains('@')) {
      setState(() => _error = 'Please enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      final auth = Supabase.instance.client.auth;
      if (createAccount) {
        final result = await auth.signUp(email: email, password: password);
        if (result.session == null) {
          // Email confirmation is enabled on the project.
          setState(() => _info =
              'Account created. Check your email to confirm it, then sign in.');
        }
        // else: already signed in — the auth gate switches screens.
      } else {
        await auth.signInWithPassword(email: email, password: password);
        // The auth gate reacts to the onAuthStateChange event.
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Sign-in failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Continues with Google: opens the Google consent screen (browser tab on
  /// mobile, redirect on web) and returns through the auth deep link.
  /// Requires the Google provider to be enabled on the Supabase project
  /// (Dashboard -> Authentication -> Sign In / Providers -> Google).
  Future<void> _continueWithGoogle() async {
    if (widget.offlineMode) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo:
            kIsWeb ? null : 'io.supabase.fluttertasks://login-callback',
      );
      // On web the browser now navigates away; on mobile the session comes
      // back through the deep link and the auth gate switches screens.
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Google sign-in failed: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: whatsAppGreen,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const WhatsAppIcon(size: 64),
                const SizedBox(height: 16),
                const Text('WhatsApp Demo',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('Sign in to sync your chats',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14)),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(20),
                  constraints: const BoxConstraints(maxWidth: 420),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.offlineMode) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3CD),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE0C77E)),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.cloud_off,
                                  size: 20, color: Colors.brown),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Supabase not configured — add your keys '
                                  'in lib/config/app_config.dart to enable '
                                  'sign-in and cloud sync.',
                                  style: TextStyle(
                                      fontSize: 12.5, color: Colors.brown),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        enabled: !widget.offlineMode,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.alternate_email),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _passwordController,
                        obscureText: _obscure,
                        enabled: !widget.offlineMode,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _submit(createAccount: false),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: const OutlineInputBorder(),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 10),
                        Text(_error!,
                            style: const TextStyle(
                                color: Colors.red, fontSize: 13)),
                      ],
                      if (_info != null) ...[
                        const SizedBox(height: 10),
                        Text(_info!,
                            style: const TextStyle(
                                color: Colors.green, fontSize: 13)),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: whatsAppGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: (_busy || widget.offlineMode)
                            ? null
                            : () => _submit(createAccount: false),
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Sign in',
                                style: TextStyle(fontSize: 16)),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: whatsAppGreen,
                          side: const BorderSide(color: whatsAppGreen),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: (_busy || widget.offlineMode)
                            ? null
                            : () => _submit(createAccount: true),
                        child: const Text('Create account',
                            style: TextStyle(fontSize: 16)),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.black87,
                          side: BorderSide(color: Colors.grey.shade300),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: (_busy || widget.offlineMode)
                            ? null
                            : _continueWithGoogle,
                        icon: const Text('G',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF4285F4))),
                        label: const Text('Continue with Google',
                            style: TextStyle(fontSize: 16)),
                      ),
                      if (widget.offlineMode &&
                          widget.onContinueOffline != null) ...[
                        const SizedBox(height: 14),
                        TextButton(
                          onPressed: widget.onContinueOffline,
                          child: const Text('Continue offline (test mode)'),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  widget.offlineMode
                      ? 'Offline mode: data is stored on this device only'
                      : 'Your data syncs to your Supabase project',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
