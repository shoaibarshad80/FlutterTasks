import 'package:flutter/material.dart';

import '../models/chat_models.dart';
import '../utils/format.dart';
import 'theme.dart';

/// The WhatsApp-style emblem used in the app bar and sign-in page.
class WhatsAppIcon extends StatelessWidget {
  const WhatsAppIcon({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: whatsAppLightGreen,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 4,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.chat_bubble,
                size: size * 0.72,
                color: Colors.white,
              ),
              Transform.rotate(
                angle: -0.28,
                child: Padding(
                  padding: EdgeInsets.only(bottom: size * 0.04),
                  child: Icon(
                    Icons.call,
                    size: size * 0.40,
                    color: whatsAppLightGreen,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

/// Circular avatar with the contact's first letter.
class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.name,
    required this.color,
    this.radius = 26,
  });

  final String name;
  final Color color;
  final double radius;

  String get initial => name.isEmpty ? '?' : name[0].toUpperCase();

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        backgroundColor: color,
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontSize: radius * 0.76,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
}

/// Shown in place of each list when there is no data yet (the app starts
/// empty — all mock data was removed).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: whatsAppLightGreen.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 52, color: whatsAppGreen),
            ),
            const SizedBox(height: 18),
            Text(title,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
            ),
          ],
        ),
      );
}

/// A single chat bubble.
class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) => Align(
        alignment: message.isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75),
          decoration: BoxDecoration(
            color: message.isMe ? myBubbleColor : Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(message.isMe ? 14 : 2),
              bottomRight: Radius.circular(message.isMe ? 2 : 14),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(message.body,
                  style: const TextStyle(fontSize: 15, height: 1.3)),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(clockTime(message.createdAt),
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey[600])),
                  if (message.isMe) ...[
                    const SizedBox(width: 3),
                    const Icon(Icons.done_all, size: 14, color: Colors.blue),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
}
