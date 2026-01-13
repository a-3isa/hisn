// lib/services/daily_tasks_service.dart
// Service for managing daily Islamic tasks

import 'package:flutter/foundation.dart';
import '../models/daily_task.dart';
import 'storage_service.dart';

/// DailyTasksService manages daily Islamic task tracking.
///
/// Provides predefined tasks, tracks completion, and handles
/// daily resets at midnight.
class DailyTasksService {
  static final DailyTasksService _instance = DailyTasksService._internal();
  factory DailyTasksService() => _instance;
  DailyTasksService._internal();

  /// List of user's daily tasks
  List<DailyTask> _tasks = [];

  /// Initialization state
  bool _isInitialized = false;

  /// Initialize the service
  Future<void> initialize() async {
    if (_isInitialized) return;

    await _loadTasks();
    _checkAndResetTasks();
    _isInitialized = true;

    if (kDebugMode) {
      print('[DailyTasksService] Initialized with ${_tasks.length} tasks');
    }
  }

  /// Get all daily tasks
  List<DailyTask> getTasks() {
    return List.unmodifiable(_tasks);
  }

  /// Get tasks by category
  List<DailyTask> getTasksByCategory(TaskCategory category) {
    return _tasks.where((task) => task.taskCategory == category).toList();
  }

  /// Get morning tasks
  List<DailyTask> getMorningTasks() {
    return getTasksByCategory(TaskCategory.morning);
  }

  /// Get evening tasks
  List<DailyTask> getEveningTasks() {
    return getTasksByCategory(TaskCategory.evening);
  }

  /// Complete a task (increment or mark done)
  Future<void> completeTask(String taskId) async {
    final taskIndex = _tasks.indexWhere((t) => t.id == taskId);
    if (taskIndex == -1) return;

    _tasks[taskIndex].complete();
    await _saveTasks();

    if (kDebugMode) {
      print('[DailyTasksService] Task completed: $taskId');
    }
  }

  /// Increment task progress
  Future<void> incrementTask(String taskId) async {
    final taskIndex = _tasks.indexWhere((t) => t.id == taskId);
    if (taskIndex == -1) return;

    _tasks[taskIndex].increment();
    await _saveTasks();
  }

  /// Reset a specific task
  Future<void> resetTask(String taskId) async {
    final taskIndex = _tasks.indexWhere((t) => t.id == taskId);
    if (taskIndex == -1) return;

    _tasks[taskIndex].reset();
    await _saveTasks();
  }

  /// Get overall daily completion percentage
  double getOverallProgress() {
    if (_tasks.isEmpty) return 0.0;

    int completed = 0;
    for (final task in _tasks) {
      if (task.isCompleted) completed++;
    }

    return completed / _tasks.length;
  }

  /// Get completion count
  int getCompletedCount() {
    return _tasks.where((t) => t.isCompleted).length;
  }

  /// Get total task count
  int getTotalCount() {
    return _tasks.length;
  }

  /// Add a custom task
  Future<void> addTask(DailyTask task) async {
    _tasks.add(task);
    await _saveTasks();
  }

  /// Remove a custom task
  Future<void> removeTask(String taskId) async {
    _tasks.removeWhere((t) => t.id == taskId);
    await _saveTasks();
  }

  /// Reset all daily tasks
  Future<void> resetAllTasks() async {
    for (final task in _tasks) {
      if (task.shouldReset()) {
        task.reset();
      }
    }
    await _saveTasks();

    if (kDebugMode) {
      print('[DailyTasksService] All tasks reset');
    }
  }

  /// Load tasks from storage
  Future<void> _loadTasks() async {
    try {
      _tasks = StorageService.loadDailyTasks();

      // If no tasks, create defaults
      if (_tasks.isEmpty) {
        _tasks = _getDefaultTasks();
      } else {
        await _mergeDefaultTasks();
      }

      // Ensure consistent sort order
      _tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    } catch (e) {
      if (kDebugMode) {
        print('[DailyTasksService] Error loading tasks: $e');
      }
      _tasks = _getDefaultTasks();
    }
  }

  /// Merge defaults to ensure new tasks/categories are applied
  Future<void> _mergeDefaultTasks() async {
    final defaults = _getDefaultTasks();
    bool needsSave = false;

    // 1. Add missing default tasks
    for (final defTask in defaults) {
      if (!_tasks.any((t) => t.id == defTask.id)) {
        _tasks.add(defTask);
        needsSave = true;
      }
    }

    // 2. Update existing default tasks (categories/sortOrder)
    for (int i = 0; i < _tasks.length; i++) {
      final task = _tasks[i];
      try {
        final defTask = defaults.firstWhere((d) => d.id == task.id);

        // Update category or sort order if changed
        if (task.category != defTask.category ||
            task.sortOrder != defTask.sortOrder ||
            task.titleAr != defTask.titleAr) {
          // Also sync titles/desc if needed

          _tasks[i] = task.copyWith(
            category: defTask.category,
            sortOrder: defTask.sortOrder,
            titleAr: defTask.titleAr,
            titleEn: defTask.titleEn,
            descriptionAr: defTask.descriptionAr,
            descriptionEn: defTask.descriptionEn,
            iconName: defTask.iconName,
          );
          needsSave = true;
        }
      } catch (_) {
        // Task not in defaults (custom user task), skip
      }
    }

    if (needsSave) {
      await _saveTasks();
    }
  }

  /// Save tasks to storage
  Future<void> _saveTasks() async {
    try {
      await StorageService.saveDailyTasks(_tasks);
    } catch (e) {
      if (kDebugMode) {
        print('[DailyTasksService] Error saving tasks: $e');
      }
    }
  }

  /// Check if tasks need to be reset (new day)
  void _checkAndResetTasks() {
    bool needsSave = false;

    for (final task in _tasks) {
      if (task.shouldReset()) {
        task.reset();
        needsSave = true;
      }
    }

    if (needsSave) {
      _saveTasks();
      if (kDebugMode) {
        print('[DailyTasksService] Tasks reset for new day');
      }
    }
  }

  /// Get predefined default tasks
  List<DailyTask> _getDefaultTasks() {
    return [
      // Morning tasks
      DailyTask(
        id: 'morning_adhkar',
        titleAr: 'أذكار الصباح',
        titleEn: 'Morning Adhkar',
        descriptionAr: 'قراءة أذكار الصباح كاملة',
        descriptionEn: 'Read complete morning remembrance',
        category: 'morning',
        targetCount: 1,
        iconName: 'wb_sunny',
        sortOrder: 1,
      ),

      // Prayers
      DailyTask(
        id: 'fajr_prayer',
        titleAr: 'صلاة الفجر',
        titleEn: 'Fajr Prayer',
        descriptionAr: 'أداء صلاة الفجر في وقتها',
        descriptionEn: 'Pray Fajr on time',
        category: 'prayer',
        targetCount: 1,
        iconName: 'mosque',
        sortOrder: 2,
      ),
      DailyTask(
        id: 'dhuha_prayer',
        titleAr: 'صلاة الضحى',
        titleEn: 'Dhuha Prayer',
        descriptionAr: 'صلاة الضحى ركعتين إلى ثمان',
        descriptionEn: '2-8 Rakaat optional prayer',
        category: 'prayer',
        targetCount: 1,
        iconName: 'wb_twilight',
        sortOrder: 3,
      ),
      DailyTask(
        id: 'dhuhr_prayer',
        titleAr: 'صلاة الظهر',
        titleEn: 'Dhuhr Prayer',
        descriptionAr: 'أداء صلاة الظهر في وقتها',
        descriptionEn: 'Pray Dhuhr on time',
        category: 'prayer',
        targetCount: 1,
        iconName: 'mosque',
        sortOrder: 4,
      ),
      DailyTask(
        id: 'asr_prayer',
        titleAr: 'صلاة العصر',
        titleEn: 'Asr Prayer',
        descriptionAr: 'أداء صلاة العصر في وقتها',
        descriptionEn: 'Pray Asr on time',
        category: 'prayer',
        targetCount: 1,
        iconName: 'mosque',
        sortOrder: 5,
      ),
      DailyTask(
        id: 'maghrib_prayer',
        titleAr: 'صلاة المغرب',
        titleEn: 'Maghrib Prayer',
        descriptionAr: 'أداء صلاة المغرب في وقتها',
        descriptionEn: 'Pray Maghrib on time',
        category: 'prayer',
        targetCount: 1,
        iconName: 'mosque',
        sortOrder: 6,
      ),
      DailyTask(
        id: 'isha_prayer',
        titleAr: 'صلاة العشاء',
        titleEn: 'Isha Prayer',
        descriptionAr: 'أداء صلاة العشاء في وقتها',
        descriptionEn: 'Pray Isha on time',
        category: 'prayer',
        targetCount: 1,
        iconName: 'mosque',
        sortOrder: 7,
      ),

      // Quran
      DailyTask(
        id: 'quran_reading',
        titleAr: 'قراءة القرآن',
        titleEn: 'Quran Reading',
        descriptionAr: 'قراءة صفحة واحدة على الأقل',
        descriptionEn: 'Read at least one page',
        category: 'quran',
        targetCount: 1,
        iconName: 'menu_book',
        sortOrder: 8,
      ),

      // Evening tasks
      DailyTask(
        id: 'evening_adhkar',
        titleAr: 'أذكار المساء',
        titleEn: 'Evening Adhkar',
        descriptionAr: 'قراءة أذكار المساء كاملة',
        descriptionEn: 'Read complete evening remembrance',
        category: 'evening',
        targetCount: 1,
        iconName: 'nights_stay',
        sortOrder: 10,
      ),
      DailyTask(
        id: 'sleep_adhkar',
        titleAr: 'أذكار النوم',
        titleEn: 'Sleep Adhkar',
        descriptionAr: 'قراءة أذكار النوم قبل النوم',
        descriptionEn: 'Read sleep remembrance before bed',
        category: 'evening',
        targetCount: 1,
        iconName: 'bedtime',
        sortOrder: 15,
      ),
    ];
  }
}
