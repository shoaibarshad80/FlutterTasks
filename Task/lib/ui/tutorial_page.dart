import 'package:flutter/material.dart';

import 'theme.dart';

/// One-time onboarding shown right after registration (or the very first
/// sign-in with a new account). Four swipeable slides introduce chats,
/// calls, statuses and cloud sync; "Get Started" opens the dashboard and
/// the tutorial never appears again — the seen-flag is stored in the
/// user's Supabase metadata, so it applies across all devices.
class TutorialPage extends StatefulWidget {
  const TutorialPage({super.key, required this.onDone, this.userName});

  /// Called when the user finishes (Get Started / Skip).
  final VoidCallback onDone;

  /// Display name of the freshly signed-in user (nullable).
  final String? userName;

  @override
  State<TutorialPage> createState() => _TutorialPageState();
}

class _TutorialPageState extends State<TutorialPage> {
  final PageController _controller = PageController();
  int _page = 0;

  late final List<({IconData icon, Color color, String title, String text})>
      _slides;

  @override
  void initState() {
    super.initState();
    final name = (widget.userName?.trim().isNotEmpty ?? false)
        ? widget.userName!.trim()
        : null;
    _slides = [
      (
        icon: Icons.waving_hand_rounded,
        color: whatsAppGreen,
        title: 'Welcome${name == null ? '' : ', $name'}!',
        text: 'This is your offline-first messenger demo. Everything you do '
            'here is yours alone — stored on this device and synced to your '
            'own private space in the cloud.',
      ),
      (
        icon: Icons.chat_bubble_rounded,
        color: Colors.indigo,
        title: 'Chats',
        text: 'Create contacts and send messages even when you are offline. '
            'As soon as the connection returns, everything is pushed to the '
            'cloud automatically — last write wins.',
      ),
      (
        icon: Icons.call_rounded,
        color: Colors.teal,
        title: 'Calls & Statuses',
        text: 'Log incoming, outgoing and missed calls, and share short '
            'status updates. All entries survive app restarts and sync '
            'across your devices.',
      ),
      (
        icon: Icons.cloud_sync_rounded,
        color: whatsAppLightGreen,
        title: 'Cloud Sync',
        text: 'Sign in with email or Google on any device to see the same '
            'data. Your rows are protected by per-user security — nobody '
            'else can ever read them. Ready? Let\'s go!',
      ),
    ];
  }

  void _next() {
    if (_page >= _slides.length - 1) {
      widget.onDone();
      return;
    }
    _controller.nextPage(
        duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _page == _slides.length - 1;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextButton(
                  onPressed: widget.onDone,
                  child: const Text('Skip'),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (context, i) {
                  final slide = _slides[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 120,
                          height: 120,
                          decoration: BoxDecoration(
                            color: slide.color.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child:
                              Icon(slide.icon, size: 56, color: slide.color),
                        ),
                        const SizedBox(height: 32),
                        Text(slide.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 26, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 14),
                        Text(slide.text,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 15.5,
                                height: 1.4,
                                color: Colors.grey.shade700)),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _slides.length; i++)
                  Container(
                    width: i == _page ? 22 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color:
                          i == _page ? whatsAppGreen : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: whatsAppGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _next,
                  child: Text(isLast ? 'Get Started' : 'Next',
                      style: const TextStyle(fontSize: 16)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
