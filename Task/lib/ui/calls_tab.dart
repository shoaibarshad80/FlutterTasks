import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import '../ui/theme.dart';
import '../utils/format.dart';
import 'widgets.dart';

/// Calls tab — built from the local database (was: hardcoded call list).
/// Calls are logged from the phone icon inside a chat.
class CallsTab extends StatelessWidget {
  const CallsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.calls.isEmpty) {
      return const EmptyState(
        icon: Icons.call_outlined,
        title: 'No calls yet',
        subtitle:
            'Open a chat and tap the phone icon to log a call. Call history '
            'is saved on this device and synced to Supabase when online.',
      );
    }
    return ListView.separated(
      itemCount: app.calls.length,
      separatorBuilder: (context, index) => Padding(
        padding: const EdgeInsets.only(left: 76),
        child: Divider(height: 1, color: Colors.grey.withValues(alpha: 0.2)),
      ),
      itemBuilder: (context, index) {
        final call = app.calls[index];
        final partner = app.callPartner(call.contactId);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Avatar(name: partner.name, color: partner.color, radius: 24),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(partner.name,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                            color: call.isMissed
                                ? Colors.red
                                : Colors.black87)),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Icon(
                          call.isMissed
                              ? Icons.call_missed
                              : Icons.call_received,
                          size: 16,
                          color: call.isMissed ? Colors.red : Colors.green,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${call.isIncoming ? 'Incoming' : 'Outgoing'} · '
                          '${chatListTime(call.createdAt)}',
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: whatsAppLightGreen.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child:
                    const Icon(Icons.call, color: whatsAppGreen, size: 22),
              ),
            ],
          ),
        );
      },
    );
  }
}
