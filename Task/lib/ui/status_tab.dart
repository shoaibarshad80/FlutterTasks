import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../ui/theme.dart';
import '../utils/format.dart';
import 'widgets.dart';

/// Status tab — built from the local database (was: hardcoded status list).
/// "My Status" lets you post a new status; it is stored locally and synced.
class StatusTab extends StatelessWidget {
  const StatusTab({super.key});

  void _showAddStatusDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('New status'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'What is on your mind?',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              context
                  .read<AppState>()
                  .addStatus(controller.text, whatsAppGreen);
              Navigator.pop(dialogContext);
            },
            child: const Text('Post'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            labelColor: whatsAppGreen,
            indicatorColor: whatsAppGreen,
            unselectedLabelColor: Colors.grey,
            tabs: [
              Tab(text: 'My Status'),
              Tab(text: 'Recent Updates'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // My Status — post a new update
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: whatsAppLightGreen.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.add_a_photo,
                            size: 50, color: whatsAppGreen),
                      ),
                      const SizedBox(height: 16),
                      const Text('Tap to add status update',
                          style: TextStyle(fontSize: 16, color: Colors.grey)),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => _showAddStatusDialog(context),
                        icon: const Icon(Icons.edit),
                        label: const Text('Post a status'),
                      ),
                    ],
                  ),
                ),
                // Recent Updates — from the database
                app.statuses.isEmpty
                    ? const EmptyState(
                        icon: Icons.circle_outlined,
                        title: 'No status updates',
                        subtitle:
                            'Post a status from the "My Status" tab. Updates '
                            'are stored on this device and synced to '
                            'Supabase when online.',
                      )
                    : ListView.builder(
                        itemCount: app.statuses.length,
                        itemBuilder: (context, index) {
                          final status = app.statuses[index];
                          return ListTile(
                            leading: Avatar(
                                name: status.name,
                                color: status.color,
                                radius: 20),
                            title: Text(status.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            subtitle: Text(
                                '${status.body} · ${chatListTime(status.createdAt)}'),
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
