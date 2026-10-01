// lib/models/adhkar_category.dart
// Model for adhkar categories from Hisnul Muslim

import '../data/adhkar_virtues.dart';

/// AdhkarCategory represents a grouping of related adhkar.
///
/// Maps to categories in the hisnul_muslim.sqlite database.
class AdhkarCategory {
  /// Category ID from database
  final int id;

  /// Category name in Arabic
  final String nameAr;

  /// Category name in English (optional)
  final String? nameEn;

  /// Number of adhkar in this category
  final int adhkarCount;

  /// Icon identifier for display
  final String iconName;

  /// Order for sorting
  final int sortOrder;

  /// Creates a new AdhkarCategory
  const AdhkarCategory({
    required this.id,
    required this.nameAr,
    this.nameEn,
    this.adhkarCount = 0,
    this.iconName = 'auto_awesome',
    this.sortOrder = 0,
  });

  /// Get display name based on locale
  String getDisplayName(String locale) {
    if (locale.startsWith('ar')) {
      return nameAr;
    }
    return nameEn ?? nameAr;
  }

  /// Create from database row
  factory AdhkarCategory.fromDb(Map<String, dynamic> row, {int count = 0}) {
    return AdhkarCategory(
      id: row['id'] as int? ?? row['category_id'] as int? ?? 0,
      nameAr:
          row['category_name'] as String? ?? row['name'] as String? ?? 'أذكار',
      nameEn: row['category_name_en'] as String? ?? row['name_en'] as String?,
      adhkarCount: count,
      sortOrder: row['sort_order'] as int? ?? 0,
    );
  }

  /// Create from JSON
  factory AdhkarCategory.fromJson(Map<String, dynamic> json) {
    return AdhkarCategory(
      id: json['id'] as int,
      nameAr: json['nameAr'] as String,
      nameEn: json['nameEn'] as String?,
      adhkarCount: json['adhkarCount'] as int? ?? 0,
      iconName: json['iconName'] as String? ?? 'auto_awesome',
      sortOrder: json['sortOrder'] as int? ?? 0,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nameAr': nameAr,
      'nameEn': nameEn,
      'adhkarCount': adhkarCount,
      'iconName': iconName,
      'sortOrder': sortOrder,
    };
  }

  /// Get icon based on category name
  String get suggestedIcon {
    final lowerName = nameAr.toLowerCase();
    if (lowerName.contains('صباح') || lowerName.contains('morning')) {
      return 'wb_sunny';
    }
    if (lowerName.contains('مساء') || lowerName.contains('evening')) {
      return 'nights_stay';
    }
    if (lowerName.contains('نوم') || lowerName.contains('sleep')) {
      return 'bedtime';
    }
    if (lowerName.contains('صلا') || lowerName.contains('prayer')) {
      return 'mosque';
    }
    if (lowerName.contains('طعام') || lowerName.contains('food')) {
      return 'restaurant';
    }
    if (lowerName.contains('سفر') || lowerName.contains('travel')) {
      return 'flight';
    }
    return 'auto_awesome';
  }

  @override
  String toString() {
    return 'AdhkarCategory(id: $id, name: $nameAr, count: $adhkarCount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AdhkarCategory && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

/// Individual Adhkar item with counter support
class AdhkarItem {
  /// Unique identifier
  final String id;

  /// Category ID this adhkar belongs to
  final int categoryId;

  /// Arabic text
  final String arabic;

  /// Transliteration (optional)
  final String? transliteration;

  /// English translation (optional)
  final String? translation;

  /// Reference/source
  final String? reference;

  /// Recommended repeat count
  final int repeatCount;

  /// Current counter value (for user tracking)
  int currentCount;

  /// Benefit/virtue of this dhikr
  final String? virtue;

  /// Hadith source of [virtue]
  final String? virtueSource;

  /// Order within category
  final int sortOrder;

  /// Creates a new AdhkarItem
  AdhkarItem({
    required this.id,
    required this.categoryId,
    required this.arabic,
    this.transliteration,
    this.translation,
    this.reference,
    this.repeatCount = 1,
    this.currentCount = 0,
    this.virtue,
    this.virtueSource,
    this.sortOrder = 0,
  });

  /// Check if recommended count is complete
  bool get isComplete => currentCount >= repeatCount;

  /// Get progress (0.0 to 1.0)
  double get progress =>
      repeatCount > 0 ? (currentCount / repeatCount).clamp(0.0, 1.0) : 0.0;

  /// Increment counter
  void increment() {
    if (currentCount < repeatCount) {
      currentCount++;
    }
  }

  /// Reset counter
  void reset() {
    currentCount = 0;
  }

  /// Create from database row
  factory AdhkarItem.fromDb(Map<String, dynamic> row) {
    final virtue = adhkarVirtues[row['id']];
    return AdhkarItem(
      id: 'adhkar_${row['id'] ?? 0}',
      categoryId: row['category_id'] as int? ?? 0,
      arabic: row['arabic_text'] as String? ?? '',
      transliteration: row['transliteration'] as String?,
      translation: row['translation_en'] as String?,
      reference: row['reference'] as String? ?? 'حصن المسلم',
      repeatCount: row['repetitions'] as int? ?? 1,
      virtue: virtue?['ar'],
      virtueSource: virtue?['source'],
      sortOrder: row['order_in_category'] as int? ?? 0,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'categoryId': categoryId,
      'arabic': arabic,
      'transliteration': transliteration,
      'translation': translation,
      'reference': reference,
      'repeatCount': repeatCount,
      'currentCount': currentCount,
      'virtue': virtue,
      'virtueSource': virtueSource,
      'sortOrder': sortOrder,
    };
  }

  @override
  String toString() {
    return 'AdhkarItem(id: $id, count: $currentCount/$repeatCount)';
  }
}
