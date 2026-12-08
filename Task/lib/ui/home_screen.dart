import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/app_config.dart';
import '../services/sync_service.dart';
import '../ui/theme.dart';
import '../utils/format.dart';
import 'calls_tab.dart';
import 'chats_tab.dart';
import 'new_chat_page.dart';
import 'status_tab.dart';
import 'widgets.dart';

/// Home screen: tabs, drawer, and a sync indicator in the app bar.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onSignOut});

  /// Called when the user taps "Sign out" — wipes local data and returns to
  /// the sign-in page. Null in tests / pure offline mode without sign-out.
  final Future<void> Function()? onSignOut;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  static const _titles = ['WhatsApp', 'Status', 'Calls'];

  /// The signed-in user's email, or an offline notice. No personal data is
  /// hardcoded anymore — everything comes from the Supabase session.
  String get _userEmail => AppConfig.currentEmail ?? 'Offline mode';

  /// Cloud-sync indicator shown in the app bar. `context.watch` subscribes
  /// this screen to SyncService changes, so the icon updates on its own.
  Widget _buildSyncIndicator() {
    final SyncService sync = context.watch<SyncService>();
    if (!sync.configured) {
      return const IconButton(
        tooltip:
            'Supabase not configured — data is stored offline only.\n'
            'Add your keys in lib/config/app_config.dart.',
        onPressed: null,
        icon: Icon(Icons.cloud_off),
      );
    }
    if (!sync.online) {
      return IconButton(
        tooltip: 'Offline — changes will sync when you reconnect.',
        onPressed: () => sync.sync(force: true),
        icon: const Icon(Icons.wifi_off),
      );
    }
    if (sync.phase == SyncPhase.syncing) {
      return IconButton(
        tooltip: 'Syncing with Supabase...',
        onPressed: () {},
        icon: const Icon(Icons.sync),
      );
    }
    if (sync.phase == SyncPhase.error) {
      return IconButton(
        tooltip: 'Sync error: ${sync.lastError ?? 'unknown'}',
        onPressed: () => sync.sync(force: true),
        icon: const Icon(Icons.error_outline, color: Colors.amber),
      );
    }
    return IconButton(
      tooltip: sync.lastSyncAt == null
          ? 'Synced with Supabase — tap to sync now'
          : 'Last sync: ${chatListTime(sync.lastSyncAt!)} — tap to sync now',
      onPressed: () => sync.sync(force: true),
      icon: const Icon(Icons.cloud_done),
    );
  }

  Widget _buildTitle() {
    if (_currentIndex == 0) {
      return const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          WhatsAppIcon(size: 32),
          SizedBox(width: 10),
          Text('WhatsApp',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5)),
        ],
      );
    }
    return Text(_titles[_currentIndex],
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: _buildTitle(),
          actions: [
            _buildSyncIndicator(),
            IconButton(
                onPressed: () {}, icon: const Icon(Icons.camera_alt_outlined)),
            IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'Settings') {
                  Navigator.pushNamed(context, '/settings');
                } else if (value == 'Profile') {
                  Navigator.pushNamed(context, '/profile');
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'Settings', child: Text('Settings')),
                PopupMenuItem(value: 'Profile', child: Text('Profile')),
              ],
            ),
          ],
        ),
        drawer: Drawer(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              DrawerHeader(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [whatsAppGreen, appBarBottomColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: Colors.white,
                      child:
                          Icon(Icons.person, size: 36, color: whatsAppGreen),
                    ),
                    const SizedBox(height: 12),
                    Text(AppConfig.currentDisplayName,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Flexible(
                      child: Text(_userEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 14)),
                    ),
                  ],
                ),
              ),
              _drawerItem(Icons.home, 'Home', () => Navigator.pop(context)),
              _drawerItem(Icons.person, 'Profile', () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/profile');
              }),
              _drawerItem(Icons.settings, 'Settings', () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/settings');
              }),
              const Divider(),
              _drawerItem(Icons.help_outline, 'Help', () {
                Navigator.pop(context);
                Navigator.pushNamed(context, '/help');
              }),
              if (widget.onSignOut != null) ...[
                const Divider(),
                _drawerItem(Icons.logout, 'Sign out', () async {
                  Navigator.pop(context); // close the drawer first
                  await widget.onSignOut!(); // wipes data -> back to sign-in
                }),
              ],
            ],
          ),
        ),
        body: const [
          ChatsTab(),
          StatusTab(),
          CallsTab(),
        ][_currentIndex],
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 8,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            selectedItemColor: whatsAppGreen,
            unselectedItemColor: Colors.grey,
            type: BottomNavigationBarType.fixed,
            selectedFontSize: 13,
            unselectedFontSize: 12,
            onTap: (index) => setState(() => _currentIndex = index),
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'Chats'),
              BottomNavigationBarItem(
                  icon: Icon(Icons.circle_outlined), label: 'Status'),
              BottomNavigationBarItem(icon: Icon(Icons.call), label: 'Calls'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          elevation: 4,
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const NewChatPage()),
          ),
          child: const Icon(Icons.message),
        ),
      );

  ListTile _drawerItem(IconData icon, String title, VoidCallback onTap) =>
      ListTile(
        leading: Icon(icon, color: whatsAppGreen),
        title: Text(title,
            style:
                const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      );
}
