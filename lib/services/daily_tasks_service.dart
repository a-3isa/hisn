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

  /// Get tasks for a specific date
  List<DailyTask> getTasksForDate(DateTime date) {
    return _tasks.where((task) => task.isForDate(date)).toList();
  }

  /// Get custom (user-created) tasks only
  List<DailyTask> getCustomTasks() {
    return _tasks.where((task) => task.isCustom).toList();
  }

  /// Get custom tasks for a specific date
  List<DailyTask> getCustomTasksForDate(DateTime date) {
    return _tasks
        .where((task) => task.isCustom && task.isForDate(date))
        .toList();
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

  /// Get progress for a specific date
  double getProgressForDate(DateTime date) {
    final dateTasks = getTasksForDate(date);
    if (dateTasks.isEmpty) return 0.0;
    int completed = dateTasks.where((t) => t.isCompleted).length;
    return completed / dateTasks.length;
  }

  /// Get completed count for date
  int getCompletedCountForDate(DateTime date) {
    return getTasksForDate(date).where((t) => t.isCompleted).length;
  }

  /// Get total count for date
  int getTotalCountForDate(DateTime date) {
    return getTasksForDate(date).length;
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

  /// Delete a task (alias for removeTask)
  Future<void> deleteTask(String taskId) async {
    await removeTask(taskId);
  }

  /// Update an existing task
  Future<void> updateTask(DailyTask updatedTask) async {
    final index = _tasks.indexWhere((t) => t.id == updatedTask.id);
    if (index != -1) {
      _tasks[index] = updatedTask;
      await _saveTasks();
    }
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
      // Ensure consistent sort order
      _tasks.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    } catch (e) {
      if (kDebugMode) {
        print('[DailyTasksService] Error loading tasks: $e');
      }
      _tasks = [];
    }
  }

  /// Save tasks to storage
  Future<void> _saveTasks() async {
    try {
      await StorageService.saveDailyTasks(_tasks);
      // Also sync to native for Android overlay
      await StorageService.saveDailyTasksForNative(_tasks);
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
}
