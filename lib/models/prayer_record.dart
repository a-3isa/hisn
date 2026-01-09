// lib/models/prayer_record.dart
// Prayer record model for tracking individual prayer completions

import 'dart:convert';

/// Prayer names enumeration
enum PrayerName {
  fajr,
  dhuhr,
  asr,
  maghrib,
  isha;

  /// Display name for the prayer
  String get displayName {
    switch (this) {
      case PrayerName.fajr:
        return 'Fajr';
      case PrayerName.dhuhr:
        return 'Dhuhr';
      case PrayerName.asr:
        return 'Asr';
      case PrayerName.maghrib:
        return 'Maghrib';
      case PrayerName.isha:
        return 'Isha';
    }
  }

  /// Arabic name for the prayer
  String get arabicName {
    switch (this) {
      case PrayerName.fajr:
        return 'الفجر';
      case PrayerName.dhuhr:
        return 'الظهر';
      case PrayerName.asr:
        return 'العصر';
      case PrayerName.maghrib:
        return 'المغرب';
      case PrayerName.isha:
        return 'العشاء';
    }
  }

  /// Convert string to PrayerName
  static PrayerName fromString(String value) {
    return PrayerName.values.firstWhere(
      (e) => e.name.toLowerCase() == value.toLowerCase(),
      orElse: () => PrayerName.fajr,
    );
  }
}

/// PrayerRecord tracks whether a specific prayer was completed on a specific date.
class PrayerRecord {
  /// Date of the prayer (date only, no time)
  final DateTime date;

  /// Name of the prayer (Fajr, Dhuhr, Asr, Maghrib, Isha)
  final PrayerName prayerName;

  /// Whether the prayer was completed (checkbox checked)
  final bool completed;

  /// Timestamp when the prayer was marked complete (null if not completed)
  final DateTime? completedAt;

  /// Prayer time for this record
  final DateTime? prayerTime;

  const PrayerRecord({
    required this.date,
    required this.prayerName,
    this.completed = false,
    this.completedAt,
    this.prayerTime,
  });

  /// Creates a new prayer record for today
  factory PrayerRecord.forToday(PrayerName prayerName, {DateTime? prayerTime}) {
    final now = DateTime.now();
    final dateOnly = DateTime(now.year, now.month, now.day);
    return PrayerRecord(
      date: dateOnly,
      prayerName: prayerName,
      completed: false,
      prayerTime: prayerTime,
    );
  }

  /// Creates PrayerRecord from JSON map
  factory PrayerRecord.fromJson(Map<String, dynamic> json) {
    return PrayerRecord(
      date: DateTime.parse(json['date'] as String),
      prayerName: PrayerName.fromString(json['prayerName'] as String),
      completed: json['completed'] as bool? ?? false,
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'] as String)
          : null,
      prayerTime: json['prayerTime'] != null
          ? DateTime.tryParse(json['prayerTime'] as String)
          : null,
    );
  }

  /// Creates PrayerRecord from JSON string
  factory PrayerRecord.fromJsonString(String jsonString) {
    return PrayerRecord.fromJson(
      json.decode(jsonString) as Map<String, dynamic>,
    );
  }

  /// Converts PrayerRecord to JSON map
  Map<String, dynamic> toJson() {
    return {
      'date': date.toIso8601String().split('T')[0], // Date only
      'prayerName': prayerName.name,
      'completed': completed,
      'completedAt': completedAt?.toIso8601String(),
      'prayerTime': prayerTime?.toIso8601String(),
    };
  }

  /// Converts PrayerRecord to JSON string
  String toJsonString() => json.encode(toJson());

  /// Creates a copy with updated fields
  PrayerRecord copyWith({
    DateTime? date,
    PrayerName? prayerName,
    bool? completed,
    DateTime? completedAt,
    DateTime? prayerTime,
  }) {
    return PrayerRecord(
      date: date ?? this.date,
      prayerName: prayerName ?? this.prayerName,
      completed: completed ?? this.completed,
      completedAt: completedAt ?? this.completedAt,
      prayerTime: prayerTime ?? this.prayerTime,
    );
  }

  /// Mark this prayer as completed
  PrayerRecord markCompleted() {
    return copyWith(completed: true, completedAt: DateTime.now());
  }

  /// Unique key for this prayer record (date + prayer name)
  String get key =>
      '${date.toIso8601String().split('T')[0]}_${prayerName.name}';

  @override
  String toString() {
    return 'PrayerRecord(date: ${date.toIso8601String().split('T')[0]}, prayer: ${prayerName.displayName}, completed: $completed)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PrayerRecord &&
        other.date == date &&
        other.prayerName == prayerName &&
        other.completed == completed;
  }

  @override
  int get hashCode {
    return Object.hash(date, prayerName, completed);
  }
}
