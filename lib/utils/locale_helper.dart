// lib/utils/locale_helper.dart
// Helper utilities for handling locale/language throughout the app

import 'dart:ui' as ui;
import '../services/storage_service.dart';

/// LocaleHelper provides utility functions for locale-aware text display.
class LocaleHelper {
  /// Check if the system is using Arabic (RTL) language
  static bool get isArabic {
    // Check app settings first
    // Note: settingsNotifier is initialized with defaults (ar) if not loaded yet
    final appLanguage = StorageService.settingsNotifier.value.appLanguage;

    if (appLanguage == 'ar') return true;
    if (appLanguage == 'en') return false;

    // Fallback to system locale if setting is null/system
    final locale = ui.PlatformDispatcher.instance.locale;
    return locale.languageCode == 'ar';
  }

  /// Get the system locale language code
  static String get languageCode {
    // Check app settings first
    final appLanguage = StorageService.settingsNotifier.value.appLanguage;
    if (appLanguage != null && (appLanguage == 'ar' || appLanguage == 'en')) {
      return appLanguage;
    }

    return ui.PlatformDispatcher.instance.locale.languageCode;
  }

  /// Get localized text based on system language
  /// Returns Arabic text if system is Arabic, otherwise English
  static String getLocalizedText({required String arabic, String? english}) {
    if (isArabic) {
      return arabic;
    }
    return english ?? arabic;
  }

  /// Get localized text with fallback to Arabic if English is empty
  static String getLocalizedTextWithFallback({
    String? arabic,
    String? english,
  }) {
    if (isArabic) {
      return arabic ?? english ?? '';
    }
    return english ?? arabic ?? '';
  }
}
