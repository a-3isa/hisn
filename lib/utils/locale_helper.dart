// lib/utils/locale_helper.dart
// Helper utilities for handling locale/language throughout the app

import 'dart:ui' as ui;
import '../services/storage_service.dart';
import '../data/surah_static_data.dart';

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

  /// Convert Western digits (0-9) to Arabic numerals (٠-٩)
  static String toArabicDigits(int number) {
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((char) {
          final digit = int.tryParse(char);
          return digit != null ? arabicDigits[digit] : char;
        })
        .join('');
  }

  /// Replace Western digits in [text] with Arabic-Indic digits when the app
  /// language is Arabic. intl's 'ar' locale formats with Latin digits, so
  /// numbers/times shown in Arabic UI must pass through this.
  static String localizeDigits(String text) {
    if (!isArabic) return text;
    const arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return text.replaceAllMapped(
      RegExp(r'[0-9]'),
      (m) => arabicDigits[m[0]!.codeUnitAt(0) - 0x30],
    );
  }

  /// Format ayah number with ornate brackets: ﴿{num}﴾
  /// Uses Arabic digits if locale is Arabic, Western otherwise
  static String formatAyahNumber(int ayahNum, {bool useArabicDigits = true}) {
    final numStr = useArabicDigits
        ? toArabicDigits(ayahNum)
        : ayahNum.toString();
    // \uFD3F = ﴿ (Ornate Right Parenthesis)
    // \uFD3E = ﴾ (Ornate Left Parenthesis)
    return '\uFD3F$numStr\uFD3E';
  }

  /// Strip existing numbers like (1) or ( ١ ) from ayah text
  static String stripAyahNumbers(String text) {
    return text.replaceAll(RegExp(r'\s*\([\d\u0660-\u0669]+\)\s*$'), '');
  }

  /// Get localized surah name by ID
  /// Returns Arabic name if isArabic is true, English otherwise
  static String getSurahName(int surahId, {bool isArabic = true}) {
    try {
      final surah = surahStaticData.firstWhere((s) => s['id'] == surahId);
      return isArabic ? surah['nameAr'] as String : surah['nameEn'] as String;
    } catch (_) {
      return surahId.toString(); // Fallback to ID if not found
    }
  }
}
