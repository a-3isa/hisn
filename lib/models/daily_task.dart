// lib/models/daily_task.dart
// Model for daily Islamic tasks tracking

import 'package:hive/hive.dart';

part 'daily_task.g.dart';

/// Category for daily tasks
enum TaskCategory { morning, evening, prayer, quran, general }

/// Reset frequency for tasks
enum TaskResetFrequency { daily, weekly, monthly, never }

/// DailyTask represents a trackable Islamic task.
///
/// This model supports tasks like morning/evening adhkar completion,
/// Quran reading goals, and other daily Islamic practices.
@HiveType(typeId: 10)
class DailyTask extends HiveObject {
  /// Unique identifier
  @HiveField(0)
  final String id;

  /// Task title in Arabic
  @HiveField(1)
  final String titleAr;

  /// Task title in English
  @HiveField(2)
  final String titleEn;

  /// Optional description in Arabic
  @HiveField(3)
  final String? descriptionAr;

  /// Optional description in English
  @HiveField(4)
  final String? descriptionEn;

  /// Task category
  @HiveField(5)
  final String category;

  /// Target count (e.g., 33 for tasbeeh, 1 for simple completion)
  @HiveField(6)
  final int targetCount;

  /// Current completed count
  @HiveField(7)
  int completedCount;

  /// When the task resets
  @HiveField(8)
  final String resetFrequency;

  /// Last completion date
  @HiveField(9)
  DateTime? lastCompletedDate;

  /// Icon name for display
  @HiveField(10)
  final String? iconName;

  /// Order for sorting
  @HiveField(11)
  final int sortOrder;

  /// Creates a new DailyTask
  DailyTask({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    this.descriptionAr,
    this.descriptionEn,
    required this.category,
    this.targetCount = 1,
    this.completedCount = 0,
    this.resetFrequency = 'daily',
    this.lastCompletedDate,
    this.iconName,
    this.sortOrder = 0,
  });

  /// Check if task is completed
  bool get isCompleted => completedCount >= targetCount;

  /// Get completion progress (0.0 to 1.0)
  double get progress =>
      targetCount > 0 ? (completedCount / targetCount).clamp(0.0, 1.0) : 0.0;

  /// Get task category enum
  TaskCategory get taskCategory {
    switch (category.toLowerCase()) {
      case 'morning':
        return TaskCategory.morning;
      case 'evening':
        return TaskCategory.evening;
      case 'prayer':
        return TaskCategory.prayer;
      case 'quran':
        return TaskCategory.quran;
      default:
        return TaskCategory.general;
    }
  }

  /// Get reset frequency enum
  TaskResetFrequency get resetFrequencyEnum {
    switch (resetFrequency.toLowerCase()) {
      case 'daily':
        return TaskResetFrequency.daily;
      case 'weekly':
        return TaskResetFrequency.weekly;
      case 'monthly':
        return TaskResetFrequency.monthly;
      case 'never':
        return TaskResetFrequency.never;
      default:
        return TaskResetFrequency.daily;
    }
  }

  /// Increment the completion count
  void increment() {
    if (completedCount < targetCount) {
      completedCount++;
      lastCompletedDate = DateTime.now();
    }
  }

  /// Mark as fully complete
  void complete() {
    completedCount = targetCount;
    lastCompletedDate = DateTime.now();
  }

  /// Reset completion count
  void reset() {
    completedCount = 0;
  }

  /// Check if task should reset based on frequency
  bool shouldReset() {
    if (lastCompletedDate == null) return false;

    final now = DateTime.now();
    final lastDate = lastCompletedDate!;

    switch (resetFrequencyEnum) {
      case TaskResetFrequency.daily:
        return now.day != lastDate.day ||
            now.month != lastDate.month ||
            now.year != lastDate.year;
      case TaskResetFrequency.weekly:
        final daysDiff = now.difference(lastDate).inDays;
        return daysDiff >= 7 || now.weekday < lastDate.weekday;
      case TaskResetFrequency.monthly:
        return now.month != lastDate.month || now.year != lastDate.year;
      case TaskResetFrequency.never:
        return false;
    }
  }

  /// Create from JSON
  factory DailyTask.fromJson(Map<String, dynamic> json) {
    return DailyTask(
      id: json['id'] as String,
      titleAr: json['titleAr'] as String,
      titleEn: json['titleEn'] as String,
      descriptionAr: json['descriptionAr'] as String?,
      descriptionEn: json['descriptionEn'] as String?,
      category: json['category'] as String? ?? 'general',
      targetCount: json['targetCount'] as int? ?? 1,
      completedCount: json['completedCount'] as int? ?? 0,
      resetFrequency: json['resetFrequency'] as String? ?? 'daily',
      lastCompletedDate: json['lastCompletedDate'] != null
          ? DateTime.parse(json['lastCompletedDate'] as String)
          : null,
      iconName: json['iconName'] as String?,
      sortOrder: json['sortOrder'] as int? ?? 0,
    );
  }

  /// Convert to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'titleAr': titleAr,
      'titleEn': titleEn,
      'descriptionAr': descriptionAr,
      'descriptionEn': descriptionEn,
      'category': category,
      'targetCount': targetCount,
      'completedCount': completedCount,
      'resetFrequency': resetFrequency,
      'lastCompletedDate': lastCompletedDate?.toIso8601String(),
      'iconName': iconName,
      'sortOrder': sortOrder,
    };
  }

  /// Create a copy with updated fields
  DailyTask copyWith({
    String? id,
    String? titleAr,
    String? titleEn,
    String? descriptionAr,
    String? descriptionEn,
    String? category,
    int? targetCount,
    int? completedCount,
    String? resetFrequency,
    DateTime? lastCompletedDate,
    String? iconName,
    int? sortOrder,
  }) {
    return DailyTask(
      id: id ?? this.id,
      titleAr: titleAr ?? this.titleAr,
      titleEn: titleEn ?? this.titleEn,
      descriptionAr: descriptionAr ?? this.descriptionAr,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      category: category ?? this.category,
      targetCount: targetCount ?? this.targetCount,
      completedCount: completedCount ?? this.completedCount,
      resetFrequency: resetFrequency ?? this.resetFrequency,
      lastCompletedDate: lastCompletedDate ?? this.lastCompletedDate,
      iconName: iconName ?? this.iconName,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  String toString() {
    return 'DailyTask(id: $id, title: $titleEn, progress: $completedCount/$targetCount)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DailyTask && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}
