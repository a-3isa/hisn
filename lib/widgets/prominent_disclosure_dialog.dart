import 'package:flutter/material.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../services/app_monitor_service.dart';

class ProminentDisclosureDialog extends StatelessWidget {
  final VoidCallback onAccept;
  final VoidCallback onDeny;

  const ProminentDisclosureDialog({
    super.key,
    required this.onAccept,
    required this.onDeny,
  });

  @override
  Widget build(BuildContext context) {
    final isArabic = LocaleHelper.isArabic;
    final fontFamily = isArabic ? 'Amiri' : 'Inter';

    return AlertDialog(
      backgroundColor: AppConstants.backgroundDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      contentPadding: const EdgeInsets.all(24),
      title: Row(
        children: [
          const Icon(
            Icons.accessibility_new_rounded,
            color: AppConstants.primaryGreen,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isArabic ? 'إذن الوصول' : 'Accessibility Permission',
              style: TextStyle(
                fontFamily: fontFamily,
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppConstants.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isArabic
                ? 'يحتاج التطبيق إلى خدمة إمكانية الوصول لتحسين تجربتك.'
                : 'This app needs Accessibility Service to improve your experience.',
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          _buildBulletPoint(
            context,
            isArabic
                ? 'لماذا؟ للكشف بذكاء عن وقت استخدامك للهاتف لإخفاء التذكيرات حتى لا تقاطعك.'
                : 'Why? To intelligently detect when you are using the phone and hide reminders so they don\'t interrupt you.',
          ),
          const SizedBox(height: 12),
          _buildBulletPoint(
            context,
            isArabic
                ? 'الخصوصية: نحن لا نجمع أو نشارك أي بيانات شخصية.'
                : 'Privacy: We do NOT collect or share any personal data.',
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppConstants.primaryGreen.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppConstants.primaryGreen.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  color: AppConstants.primaryGreen,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isArabic
                        ? 'يرجى البحث عن "Hisn" في القائمة وتفعيله.'
                        : 'Please find "Hisn" in the list and enable it.',
                    style: TextStyle(
                      fontFamily: fontFamily,
                      fontSize: 12,
                      color: AppConstants.primaryGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: onDeny,
          child: Text(
            isArabic ? 'إلغاء' : 'Deny',
            style: TextStyle(
              fontFamily: fontFamily,
              color: AppConstants.textSecondary,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: onAccept,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppConstants.primaryGreen,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            isArabic ? 'موافق' : 'Accept',
            style: TextStyle(
              fontFamily: fontFamily,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBulletPoint(BuildContext context, String text) {
    final isArabic = LocaleHelper.isArabic;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: CircleAvatar(
            radius: 3,
            backgroundColor: AppConstants.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: isArabic ? 'Amiri' : 'Inter',
              fontSize: 14,
              height: 1.5,
              color: AppConstants.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  /// Show the dialog and handle navigation on accept
  static Future<void> show(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (context) => ProminentDisclosureDialog(
        onAccept: () async {
          Navigator.pop(context); // Close dialog
          await AppMonitorService().openAccessibilitySettings();
          // We rely on lifecycle resume to re-check
        },
        onDeny: () => Navigator.pop(context),
      ),
    );
  }
}
