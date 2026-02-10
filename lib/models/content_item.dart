// lib/models/content_item.dart
// ContentItem model for Islamic content (Quran, Hadith, Wisdom)

import 'package:hive/hive.dart';

part 'content_item.g.dart';

/// Enum representing the type of Islamic content
enum ContentType { quran, supplication }

/// Enum representing the tone/mood of the content
enum ContentTone { motivational, reflective, warning, grateful, peaceful }

/// Enum representing the length category of content
enum ContentLength {
  short, // < 50 words
  medium, // 50-100 words
  long, // > 100 words
}

/// ContentItem represents a piece of Islamic content to display during interruptions.
///
/// This model is Hive-annotated for local database storage and supports
/// JSON serialization for API communication and content loading.
@HiveType(typeId: 0)
class ContentItem extends HiveObject {
  /// Unique identifier for the content
  @HiveField(0)
  final String id;

  /// Type of content (quran, hadith, wisdom, supplication)
  @HiveField(1)
  final String type;

  /// Category for smart selection (e.g., 'morning_motivation', 'midday_focus')
  @HiveField(2)
  final String category;

  /// Arabic text of the content (nullable for non-Arabic wisdom)
  @HiveField(3)
  final String? arabic;

  /// Transliteration of the Arabic text
  @HiveField(4)
  final String? transliteration;

  /// Reference for the content (e.g., "Surah Al-Baqarah 2:286")
  @HiveField(6)
  final String reference;

  /// Source of the content (e.g., book name, collection)
  @HiveField(7)
  final String? source;

  /// Length category (short, medium, long)
  @HiveField(8)
  final String length;

  /// Tone of the content (motivational, reflective, etc.)
  @HiveField(9)
  final String tone;

  /// The unique row ID of the Ayah in the database
  @HiveField(10)
  final int? ayahUQnumber;

  /// The page number of the Ayah in the Quran
  @HiveField(11)
  final int? page;

  /// The ID of the category (for Adhkar visibility logic)
  @HiveField(12)
  final int? categoryId;

  /// The end ayah number if this content represents a chunk
  @HiveField(13)
  final int? endAyahNum;

  /// Creates a new ContentItem
  ContentItem({
    required this.id,
    required this.type,
    required this.category,
    this.arabic,
    this.transliteration,
    required this.reference,
    this.source,
    required this.length,
    required this.tone,
    this.ayahUQnumber,
    this.page,
    this.categoryId,
    this.endAyahNum,
  });

  /// Creates a ContentItem from JSON map
  factory ContentItem.fromJson(Map<String, dynamic> json) {
    return ContentItem(
      id: json['id'] as String,
      type: json['type'] as String,
      category: json['category'] as String,
      arabic: json['arabic'] as String?,
      transliteration: json['transliteration'] as String?,
      reference: json['reference'] as String,
      source: json['source'] as String?,
      length: json['length'] as String? ?? 'medium',
      tone: json['tone'] as String? ?? 'reflective',
      ayahUQnumber: json['ayahUQnumber'] as int?,
      page: json['page'] as int?,
      categoryId: json['categoryId'] as int?,
      endAyahNum: json['endAyahNum'] as int?,
    );
  }

  /// Converts ContentItem to JSON map
  Map<String, dynamic> toJson() {
    final json = {
      'id': id,
      'type': type,
      'category': category,
      'arabic': arabic,
      'transliteration': transliteration,
      'reference': reference,
      'source': source,
      'length': length,
      'tone': tone,
      'ayahUQnumber': ayahUQnumber,
      'page': page,
      'categoryId': categoryId,
      'endAyahNum': endAyahNum,
    };
    
    // Add surahId and ayahNum explicitly for Android overlay to read
    if (isQuran) {
      json['surahId'] = surahId;
      json['ayahNum'] = ayahNum;
    }
    
    // Add adhkarId and categoryName for Adhkar content
    if (isSupplication) {
      json['adhkarId'] = adhkarId;
      json['categoryName'] = categoryName; // Explicit for Android
    }
    
    return json;
  }

  /// Creates a copy of this ContentItem with the given fields replaced
  ContentItem copyWith({
    String? id,
    String? type,
    String? category,
    String? arabic,
    String? transliteration,
    String? reference,
    String? source,
    String? length,
    String? tone,
    int? ayahUQnumber,
    int? page,
    int? categoryId,
    int? endAyahNum,
  }) {
    return ContentItem(
      id: id ?? this.id,
      type: type ?? this.type,
      category: category ?? this.category,
      arabic: arabic ?? this.arabic,
      transliteration: transliteration ?? this.transliteration,
      reference: reference ?? this.reference,
      source: source ?? this.source,
      length: length ?? this.length,
      tone: tone ?? this.tone,
      ayahUQnumber: ayahUQnumber ?? this.ayahUQnumber,
      page: page ?? this.page,
      categoryId: categoryId ?? this.categoryId,
      endAyahNum: endAyahNum ?? this.endAyahNum,
    );
  }

  /// Get the ContentType enum from string type
  ContentType get contentType {
    switch (type.toLowerCase()) {
      case 'quran':
        return ContentType.quran;
      case 'supplication':
        return ContentType.supplication;
      default:
        return ContentType.quran;
    }
  }

  /// Get the ContentTone enum from string tone
  ContentTone get contentTone {
    switch (tone.toLowerCase()) {
      case 'motivational':
        return ContentTone.motivational;
      case 'reflective':
        return ContentTone.reflective;
      case 'warning':
        return ContentTone.warning;
      case 'grateful':
        return ContentTone.grateful;
      case 'peaceful':
        return ContentTone.peaceful;
      default:
        return ContentTone.reflective;
    }
  }

  /// Get the ContentLength enum from string length
  ContentLength get contentLength {
    switch (length.toLowerCase()) {
      case 'short':
        return ContentLength.short;
      case 'medium':
        return ContentLength.medium;
      case 'long':
        return ContentLength.long;
      default:
        return ContentLength.medium;
    }
  }

  // ============================================
  // Navigation Helper Getters
  // ============================================

  /// Check if this is Quran content
  bool get isQuran => type.toLowerCase() == 'quran';

  /// Check if this is supplication/adhkar content
  bool get isSupplication =>
      type.toLowerCase() == 'supplication' || type.toLowerCase() == 'adhkar';

  /// Parse surah ID from Quran content ID (format: quran_{surahId}_{ayahNum})
  /// Returns null if not a valid Quran content ID
  int? get surahId {
    if (!isQuran) return null;
    final parts = id.split('_');
    if (parts.length >= 2) {
      return int.tryParse(parts[1]);
    }
    return null;
  }

  int? get ayahNum {
    if (!isQuran) return null;
    final parts = id.split('_');
    if (parts.length >= 3) {
      return int.tryParse(parts[2]);
    }
    return null;
  }

  /// Parse adhkar ID from Adhkar content ID
  /// Returns 0 (default) or parsed ID if valid
  int get adhkarId {
    if (!isSupplication) return 0;
    // Assuming ID is just the number for Adhkar, or try to parse it
    return int.tryParse(id) ?? 0;
  }

  /// Get category name for navigation (uses category field for adhkar)
  String get categoryName => category;

  /// Check if this content has valid navigation data
  bool get hasNavigationData {
    if (isQuran) {
      return surahId != null;
    } else if (isSupplication) {
      return category.isNotEmpty && category != 'general';
    }
    return false;
  }

  @override
  String toString() {
    return 'ContentItem(id: $id, type: $type, category: $category, ayahUQnumber: $ayahUQnumber, page: $page)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ContentItem && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
