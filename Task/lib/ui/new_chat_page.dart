import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../ui/theme.dart';
import 'chat_detail_page.dart';
import 'widgets.dart';

/// Contact picker backed by the local database, with an "add contact" flow
/// (replaces the hardcoded mock contact list).
class NewChatPage extends StatelessWidget {
  const NewChatPage({super.key});

  void _showAddContactDialog(BuildContext context) {
    _AddContactDialog.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select contact',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            Text('${app.contacts.length} contacts',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.normal,
                    color: Colors.white.withValues(alpha: 0.8))),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Add contact',
            onPressed: () => _showAddContactDialog(context),
            icon: const Icon(Icons.person_add),
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: app.contacts.length + 1, // +1 = "New contact" row
        separatorBuilder: (context, index) => Padding(
          padding: const EdgeInsets.only(left: 72),
          child: Divider(height: 1, color: Colors.grey.withValues(alpha: 0.2)),
        ),
        itemBuilder: (context, index) {
          if (index == 0) {
            return ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: CircleAvatar(
                radius: 22,
                backgroundColor: whatsAppLightGreen.withValues(alpha: 0.15),
                child: const Icon(Icons.person_add,
                    color: whatsAppGreen, size: 22),
              ),
              title: const Text('New contact',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: whatsAppGreen)),
              subtitle: const Text('Add someone to start chatting',
                  style: TextStyle(fontSize: 13, color: Colors.grey)),
              onTap: () => _showAddContactDialog(context),
            );
          }
          final contact = app.contacts[index - 1];
          return ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: Avatar(name: contact.name, color: contact.color, radius: 22),
            title: Text(contact.name,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 16)),
            subtitle: const Text('Tap to open chat',
                style: TextStyle(fontSize: 13, color: Colors.grey)),
            onTap: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => ChatDetailPage(contact: contact),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Dialog to create a new contact: name + avatar color. The contact is
/// written to the local database immediately and synced to Supabase.
class _AddContactDialog extends StatefulWidget {
  const _AddContactDialog();

  static void show(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => const _AddContactDialog(),
    );
  }

  @override
  State<_AddContactDialog> createState() => _AddContactDialogState();
}

class _AddContactDialogState extends State<_AddContactDialog> {
  final TextEditingController _nameController = TextEditingController();
  Color _selected = avatarPalette.first;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    context.read<AppState>().addContact(name, _selected);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('New contact'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final color in avatarPalette)
                  GestureDetector(
                    onTap: () => setState(() => _selected = color),
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: color,
                      child: _selected == color
                          ? const Icon(Icons.check,
                              size: 16, color: Colors.white)
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _save,
            child: const Text('Save'),
          ),
        ],
      );
}
