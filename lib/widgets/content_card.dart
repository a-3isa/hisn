// lib/widgets/content_card.dart
// Reusable card widget for displaying Islamic content

import 'package:flutter/material.dart';

import '../models/content_item.dart';
import '../utils/constants.dart';
import '../utils/themes.dart';
import '../utils/locale_helper.dart';

/// ContentCard displays a ContentItem with proper styling.
class ContentCard extends StatelessWidget {
  final ContentItem content;
  final bool compact;
  final VoidCallback? onTap;

  const ContentCard({
    super.key,
    required this.content,
    this.compact = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(compact ? 12 : 20),
        decoration: BoxDecoration(
          color: AppConstants.overlayLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppConstants.primaryGreen.withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Type badge
            _buildTypeBadge(),

            if (!compact) ...[
              const SizedBox(height: 16),

              // Arabic text (if available)
              if (content.arabic != null) ...[
                Text(
                  content.arabic!,
                  textDirection: TextDirection.rtl,
                  style: compact
                      ? AppThemes.arabicSmall
                      : AppThemes.arabicMedium,
                ),
                const SizedBox(height: 12),
              ],
            ] else
              const SizedBox(height: 8),

            // English text
            // Text(
            //   content.english,
            //   maxLines: compact ? 2 : null,
            //   overflow: compact ? TextOverflow.ellipsis : null,
            //   style: TextStyle(
            //     fontFamily: 'Inter',
            //     fontSize: compact ? 13 : 16,
            //     color: AppConstants.textPrimary,
            //     height: 1.5,
            //   ),
            // ),
            const SizedBox(height: 8),

            // Reference
            Text(
              content.reference,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: compact ? 11 : 12,
                color: AppConstants.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeBadge() {
    Color badgeColor;
    String label;

    switch (content.type) {
      case 'quran':
        badgeColor = AppConstants.primaryGreen;
        label = LocaleHelper.isArabic ? 'قرآن' : 'QURAN';
        break;
      case 'supplication':
        badgeColor = AppConstants.secondaryGold;
        label = LocaleHelper.isArabic ? 'دعاء' : 'SUPPLICATION';
        break;
      default:
        badgeColor = AppConstants.textSecondary;
        label = content.type.toUpperCase();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: badgeColor,
          letterSpacing: LocaleHelper.isArabic ? 0 : 1,
        ),
      ),
    );
  }
}
