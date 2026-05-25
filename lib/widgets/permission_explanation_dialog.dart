// lib/widgets/permission_explanation_dialog.dart
// T053: Explains why each permission is needed (notification, usage, overlay, location)

import 'dart:async';

import 'package:flutter/material.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

class PermissionExplanationDialog extends StatelessWidget {
  final String title;
  final String explanation;
  final String whyNeeded;
  final String privacyNote;
  final FutureOr<void> Function() onGrant;
  final IconData icon;

  const PermissionExplanationDialog({
    super.key,
    required this.title,
    required this.explanation,
    required this.whyNeeded,
    required this.privacyNote,
    required this.onGrant,
    this.icon = Icons.info_outline,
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
          Icon(icon, color: AppConstants.primaryGreen, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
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
            explanation,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppConstants.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          _buildBulletPoint(context, whyNeeded, fontFamily),
          const SizedBox(height: 12),
          _buildBulletPoint(context, privacyNote, fontFamily),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            isArabic ? 'إلغاء' : 'Cancel',
            style: TextStyle(
              fontFamily: fontFamily,
              color: AppConstants.textSecondary,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppConstants.primaryGreen,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            isArabic ? 'منح الإذن' : 'Grant Permission',
            style: TextStyle(
              fontFamily: fontFamily,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBulletPoint(
    BuildContext context,
    String text,
    String fontFamily,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 6),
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
              fontFamily: fontFamily,
              fontSize: 14,
              height: 1.5,
              color: AppConstants.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  /// Show usage stats permission explanation
  static Future<void> showUsageStats(
    BuildContext context,
    FutureOr<void> Function() onGrant,
  ) async {
    final isArabic = LocaleHelper.isArabic;
    final shouldGrant = await showDialog<bool>(
      context: context,
      builder: (context) => PermissionExplanationDialog(
        title: isArabic ? 'إذن الوصول للاستخدام' : 'Usage Access Permission',
        explanation: isArabic
            ? 'يحتاج التطبيق إلى إذن الوصول للاستخدام لمراقبة التطبيقات المحظورة.'
            : 'The app needs Usage Access permission to monitor blocked apps.',
        whyNeeded: isArabic
            ? 'لماذا؟ للكشف عن فتح التطبيقات المحظورة وعرض التذكيرات.'
            : 'Why? To detect when you open blocked apps and show reminders.',
        privacyNote: isArabic
            ? 'الخصوصية: جميع البيانات محلية ولا يتم إرسالها إلى أي مكان.'
            : 'Privacy: All data is stored locally and never sent anywhere.',
        icon: Icons.apps,
        onGrant: onGrant,
      ),
    );
    if (shouldGrant == true) {
      await onGrant();
    }
  }

  /// Show overlay permission explanation
  static Future<void> showOverlay(
    BuildContext context,
    FutureOr<void> Function() onGrant,
  ) async {
    final isArabic = LocaleHelper.isArabic;
    final shouldGrant = await showDialog<bool>(
      context: context,
      builder: (context) => PermissionExplanationDialog(
        title: isArabic ? 'إذن العرض فوق التطبيقات' : 'Overlay Permission',
        explanation: isArabic
            ? 'يحتاج التطبيق إلى إذن العرض فوق التطبيقات لإظهار التذكيرات.'
            : 'The app needs Overlay permission to display reminders.',
        whyNeeded: isArabic
            ? 'لماذا؟ لعرض الآيات والأذكار فوق التطبيقات المحظورة.'
            : 'Why? To display verses and remembrances over blocked apps.',
        privacyNote: isArabic
            ? 'الخصوصية: التذكيرات محلية فقط ولا يتم تتبع نشاطك.'
            : 'Privacy: Reminders are local only and your activity is not tracked.',
        icon: Icons.layers,
        onGrant: onGrant,
      ),
    );
    if (shouldGrant == true) {
      await onGrant();
    }
  }

  /// Show location permission explanation
  static Future<void> showLocation(
    BuildContext context,
    FutureOr<void> Function() onGrant,
  ) async {
    final isArabic = LocaleHelper.isArabic;
    final shouldGrant = await showDialog<bool>(
      context: context,
      builder: (context) => PermissionExplanationDialog(
        title: isArabic ? 'إذن الموقع' : 'Location Permission',
        explanation: isArabic
            ? 'يحتاج التطبيق إلى إذن الموقع لحساب أوقات الصلاة بدقة.'
            : 'The app needs Location permission to calculate accurate prayer times.',
        whyNeeded: isArabic
            ? 'لماذا؟ أوقات الصلاة تعتمد على موقعك الجغرافي.'
            : 'Why? Prayer times depend on your geographical location.',
        privacyNote: isArabic
            ? 'الخصوصية: الموقع يُستخدم محلياً فقط ولا يتم إرساله.'
            : 'Privacy: Location is used locally only and never sent.',
        icon: Icons.location_on,
        onGrant: onGrant,
      ),
    );
    if (shouldGrant == true) {
      await onGrant();
    }
  }

  /// Show notification permission explanation
  static Future<void> showNotification(
    BuildContext context,
    FutureOr<void> Function() onGrant,
  ) async {
    final isArabic = LocaleHelper.isArabic;
    final shouldGrant = await showDialog<bool>(
      context: context,
      builder: (context) => PermissionExplanationDialog(
        title: isArabic ? 'إذن الإشعارات' : 'Notification Permission',
        explanation: isArabic
            ? 'يحتاج التطبيق إلى إذن الإشعارات لإرسال تذكيرات الصلاة والمحتوى.'
            : 'The app needs Notification permission to send prayer and content reminders.',
        whyNeeded: isArabic
            ? 'لماذا؟ لإشعارك بأوقات الصلاة والتذكيرات الروحية.'
            : 'Why? To notify you about prayer times and spiritual reminders.',
        privacyNote: isArabic
            ? 'الخصوصية: الإشعارات محلية فقط ولا تحتوي على بيانات شخصية.'
            : 'Privacy: Notifications are local only and contain no personal data.',
        icon: Icons.notifications,
        onGrant: onGrant,
      ),
    );
    if (shouldGrant == true) {
      await onGrant();
    }
  }
}
