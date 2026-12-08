import 'package:intl/intl.dart';

/// Time label used in chat list rows:
///   today      -> 10:30 AM
///   yesterday  -> Yesterday
///   this week  -> Monday
///   older      -> 21/10/26
String chatListTime(DateTime timestamp) {
  final local = timestamp.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final thatDay = DateTime(local.year, local.month, local.day);
  final diff = today.difference(thatDay).inDays;
  if (diff <= 0) return DateFormat('h:mm a').format(local);
  if (diff == 1) return 'Yesterday';
  if (diff < 7) return DateFormat('EEEE').format(local);
  return DateFormat('d/M/yy').format(local);
}

/// Clock label used on chat bubbles.
String clockTime(DateTime timestamp) =>
    DateFormat('h:mm a').format(timestamp.toLocal());
