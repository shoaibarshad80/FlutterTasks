import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../services/sync_service.dart';
import '../ui/theme.dart';

/// Simple pages used by the named routes — Settings shows the real
/// offline-sync status and the signed-in account with a Sign out button.
class SimplePage extends StatelessWidget {
  const SimplePage({super.key, required this.title, this.onSignOut});

  final String title;

  /// Only provided for the Settings route — shows "Sign out".
  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    if (title == 'Settings') return _SettingsPage(onSignOut: onSignOut);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: whatsAppLightGreen.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                title == 'Profile' ? Icons.person : Icons.help_outline,
                size: 56,
                color: whatsAppGreen,
              ),
            ),
            const SizedBox(height: 20),
            if (title == 'Profile') ...[
              Text(AppConfig.currentDisplayName,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text(AppConfig.currentEmail ?? 'Offline mode — not signed in',
                  style: TextStyle(
                      fontSize: 14, color: Colors.grey[600])),
              const SizedBox(height: 8),
              const Text(
                  'Offline-first WhatsApp-style demo with Supabase sync',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: Colors.grey)),
            ] else ...[
              Text('$title Page',
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              Text('Tap back to return',
                  style: TextStyle(fontSize: 14, color: Colors.grey[500])),
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({this.onSignOut});

  final Future<void> Function()? onSignOut;

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _SectionHeader('Account'),
          ListTile(
            leading: const Icon(Icons.alternate_email),
            title: const Text('Signed in as'),
            subtitle: Text(AppConfig.currentEmail ?? 'Offline mode (no account)'),
          ),
          if (onSignOut != null)
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Sign out',
                  style: TextStyle(color: Colors.red)),
              subtitle: const Text(
                  'Removes all locally stored data and returns to the '
                  'sign-in page'),
              onTap: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Sign out?'),
                    content: const Text(
                        'All data stored on this device will be deleted and '
                        'you return to the sign-in page. Data already synced '
                        'to Supabase stays in your project.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Sign out',
                            style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) await onSignOut!();
              },
            ),
          const _SectionHeader('Cloud sync (Supabase)'),
          ListTile(
            leading: const Icon(Icons.cloud_outlined),
            title: const Text('Supabase project'),
            subtitle: Text(AppConfig.supabaseConfigured
                ? 'Configured — your data syncs in the background'
                : 'Not configured — add your keys in lib/config/app_config.dart'),
          ),
          ListTile(
            leading: Icon(sync.online ? Icons.wifi : Icons.wifi_off),
            title: const Text('Connection'),
            subtitle: Text(sync.online ? 'Online' : 'Offline'),
          ),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('Last sync'),
            subtitle: Text(sync.lastSyncAt == null
                ? 'Never'
                : sync.lastSyncAt!.toLocal().toString().split('.').first),
          ),
          ListTile(
            leading: const Icon(Icons.sync_problem),
            title: const Text('Pending changes'),
            subtitle: Text(sync.lastError == null
                ? 'No errors so far'
                : 'Last error: ${sync.lastError}'),
            trailing: FutureBuilder<int>(
              future: sync.pendingCount(),
              builder: (context, snapshot) =>
                  Text('${snapshot.data ?? 0}'),
            ),
          ),
          const _SectionHeader('About'),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Offline-first WhatsApp demo'),
            subtitle: Text(
                'The local SQLite database is the source of truth. Every '
                'change is queued locally and pushed to Supabase whenever '
                'the device is online; remote changes are pulled and merged '
                'with last-write-wins.'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(title.toUpperCase(),
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: whatsAppGreen)),
      );
}
