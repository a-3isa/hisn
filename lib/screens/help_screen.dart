import 'package:flutter/material.dart';
import 'package:hisn/l10n/generated/app_localizations.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

class HelpTopic {
  final String title;
  final String content;

  const HelpTopic({required this.title, required this.content});
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  List<HelpTopic> _getTopics(AppLocalizations l10n) {
    return [
      HelpTopic(title: l10n.helpTopic1Title, content: l10n.helpTopic1Content),
      HelpTopic(title: l10n.helpTopic2Title, content: l10n.helpTopic2Content),
      HelpTopic(title: l10n.helpTopic3Title, content: l10n.helpTopic3Content),
      HelpTopic(title: l10n.helpTopic4Title, content: l10n.helpTopic4Content),
      HelpTopic(title: l10n.helpTopic5Title, content: l10n.helpTopic5Content),
      HelpTopic(title: l10n.helpTopic6Title, content: l10n.helpTopic6Content),
      HelpTopic(title: l10n.helpTopic7Title, content: l10n.helpTopic7Content),
      HelpTopic(title: l10n.helpTopic8Title, content: l10n.helpTopic8Content),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return const SizedBox.shrink();
    final topics = _getTopics(l10n);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          l10n.helpAndFaq,
          style: TextStyle(
            fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          ),
        ),
        backgroundColor: AppConstants.backgroundDark,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: topics.length,
        itemBuilder: (context, index) {
          return _buildTopicCard(context, topics[index]);
        },
      ),
    );
  }

  Widget _buildTopicCard(BuildContext context, HelpTopic topic) {
    final isArabic = LocaleHelper.isArabic;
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
          style: TextStyle(
            color: AppConstants.textPrimary,
            fontWeight: FontWeight.w600,
            fontFamily: isArabic ? 'Amiri' : 'Inter',
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              topic.content,
              style: TextStyle(
                color: AppConstants.textSecondary,
                height: 1.5,
                fontFamily: isArabic ? 'Amiri' : 'Inter',
                fontSize: isArabic ? 16 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
