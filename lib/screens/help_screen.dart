// lib/screens/help_screen.dart
// Help screen with topics and FAQs

import 'package:flutter/material.dart';
import '../utils/constants.dart';

class HelpTopic {
  final String title;
  final String content;

  const HelpTopic({required this.title, required this.content});
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  final List<HelpTopic> topics = const [
    HelpTopic(
      title: 'How do overlays work?',
      content:
          'Overlays appear when you open a blocked app. They show a verse or dhikr '
          'that you can read. Swipe down to dismiss and continue using the app, or tap '
          '"Keep Reading" to open Hesn at that content.',
    ),
    HelpTopic(
      title: 'How to block apps?',
      content:
          'Go to Settings > Blocked Apps and select the apps you want to block. '
          'When you open these apps, an overlay will appear with content.',
    ),
    HelpTopic(
      title: 'Why isn\'t the overlay appearing?',
      content:
          'Make sure you have:\n'
          '1. Granted Usage Access permission\n'
          '2. Granted Overlay permission\n'
          '3. Selected at least one blocked app\n'
          '4. The monitoring service is running\n\n'
          'Check Settings > Permissions to verify all permissions are granted.',
    ),
    HelpTopic(
      title: 'How does content scheduling work?',
      content:
          'The app automatically schedules content for overlays. It alternates between '
          'Quran verses and adhkar (remembrances), following your reading progress. '
          'Content advances each time you see an overlay.',
    ),
    HelpTopic(
      title: 'How to use prayer times?',
      content:
          'Prayer times are calculated based on your location. Make sure Location '
          'permission is granted. You can mark prayers as completed in the overlay or '
          'in the app. Prayer notifications will remind you at prayer times.',
    ),
    HelpTopic(
      title: 'What are content notifications?',
      content:
          'Content notifications show verses or adhkar when you haven\'t opened a '
          'blocked app for a certain time. This helps you stay connected even when not '
          'using blocked apps. You can configure the interval in Settings.',
    ),
    HelpTopic(
      title: 'How to reset counters?',
      content:
          'Adhkar counters can be reset from the Adhkar screen. Tap the reset button '
          'to start counting from zero again.',
    ),
    HelpTopic(
      title: 'How to bookmark verses?',
      content:
          'While reading Quran, tap the bookmark icon to save a verse. Access your '
          'bookmarks from the Bookmarks screen in the main menu.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & FAQ'),
        backgroundColor: AppConstants.backgroundDark,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: topics.length,
        itemBuilder: (context, index) {
          return _buildTopicCard(topics[index]);
        },
      ),
    );
  }

  Widget _buildTopicCard(HelpTopic topic) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: AppConstants.backgroundDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: AppConstants.primaryGreen.withValues(alpha: 0.3),
        ),
      ),
      child: ExpansionTile(
        title: Text(
          topic.title,
          style: const TextStyle(
            color: AppConstants.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              topic.content,
              style: const TextStyle(
                color: AppConstants.textSecondary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
