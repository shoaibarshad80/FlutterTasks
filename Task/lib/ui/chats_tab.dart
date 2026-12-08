import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../utils/format.dart';
import '../models/chat_models.dart';
import 'chat_detail_page.dart';
import 'widgets.dart';

/// Chats tab — built from the local database (was: hardcoded contact list).
class ChatsTab extends StatelessWidget {
  const ChatsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final entries = app.chatList;
    if (entries.isEmpty) {
      return const EmptyState(
        icon: Icons.chat_bubble_outline,
        title: 'No chats yet',
        subtitle:
            'Tap the message button below to add a contact and start your '
            'first chat. Everything is stored on this device and syncs to '
            'Supabase when you are online.',
      );
    }
    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(left: 76),
        child: Divider(height: 1, color: Colors.grey.withValues(alpha: 0.2)),
      ),
      itemBuilder: (context, index) {
        final ChatListEntry entry = entries[index];
        final contact = entry.contact;
        final last = entry.lastMessage;
        return InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatDetailPage(contact: contact),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Hero(
                  tag: 'avatar-${contact.id}',
                  child: Avatar(
                      name: contact.name,
                      color: contact.color,
                      radius: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(contact.name,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 16.5)),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          if (last != null && last.isMe)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(Icons.done_all,
                                  size: 16, color: Colors.blue),
                            ),
                          Expanded(
                            child: Text(
                              last?.body ?? 'Tap to start chatting',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: last == null
                                    ? Colors.grey
                                    : Colors.grey[600],
                                fontStyle:
                                    last == null ? FontStyle.italic : null,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(chatListTime(entry.sortAt),
                    style: const TextStyle(fontSize: 12, color: Colors.grey)),
              ],
            ),
          ),
        );
      },
    );
  }
}
