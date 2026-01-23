// lib/screens/daily_tasks_screen.dart
// Screen for viewing and managing daily Islamic tasks and personal tasks

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'dart:ui' as ui;

import '../models/daily_task.dart';
import '../services/daily_tasks_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

/// DailyTasksScreen displays a checklist of daily Islamic obligations
/// and user-created personal tasks.
class DailyTasksScreen extends StatefulWidget {
  const DailyTasksScreen({super.key});

  @override
  State<DailyTasksScreen> createState() => _DailyTasksScreenState();
}

class _DailyTasksScreenState extends State<DailyTasksScreen> {
  final DailyTasksService _tasksService = DailyTasksService();
  bool _isLoading = true;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    await _tasksService.initialize();
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// Normalize date to start of day for comparison
  DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  bool get _isToday {
    final today = _normalizeDate(DateTime.now());
    final selected = _normalizeDate(_selectedDate);
    return today == selected;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: _isLoading ? _buildLoadingState() : _buildBody(),
      floatingActionButton: _buildAddTaskFAB(),
    );
  }

  Widget _buildAddTaskFAB() {
    return FloatingActionButton(
      onPressed: _showAddTaskDialog,
      backgroundColor: AppConstants.primaryGreen,
      child: const Icon(Icons.add_rounded, color: Colors.white),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final completed = _tasksService.getCompletedCountForDate(_selectedDate);
    final total = _tasksService.getTotalCountForDate(_selectedDate);
    final theme = Theme.of(context);

    return AppBar(
      backgroundColor: theme.appBarTheme.backgroundColor,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded),
        color: theme.textTheme.bodyLarge?.color,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        LocaleHelper.isArabic ? 'المهام اليومية' : 'DAILY TASKS',
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: LocaleHelper.isArabic ? 0 : 2,
          color: theme.textTheme.bodyLarge?.color,
        ),
      ),

      actions: [
        if (!_isLoading)
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$completed / $total',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.primaryGreen,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildLoadingState() {
    return const Center(
      child: CircularProgressIndicator(color: AppConstants.primaryGreen),
    );
  }

  Widget _buildBody() {
    final tasks = _tasksService.getTasksForDate(_selectedDate);
    final progress = _tasksService.getProgressForDate(_selectedDate);

    return RefreshIndicator(
      onRefresh: () async {
        await _tasksService.resetAllTasks();
        setState(() {});
      },
      color: AppConstants.primaryGreen,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date navigation
            _buildDateNavigation(),
            const SizedBox(height: 20),

            // Progress card (only show if there are tasks)
            if (tasks.isNotEmpty) ...[
              _buildProgressCard(progress),
              const SizedBox(height: 24),
            ],

            // Tasks list or empty state
            if (tasks.isEmpty) _buildEmptyState() else _buildTasksList(tasks),

            const SizedBox(height: 20),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 24),
      decoration: BoxDecoration(
        color: AppConstants.backgroundMid.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.add_task_rounded,
            size: 64,
            color: AppConstants.primaryGreen.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 20),
          Text(
            LocaleHelper.isArabic ? 'لا توجد مهام' : 'No tasks yet',
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: AppConstants.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            LocaleHelper.isArabic
                ? 'اضغط على + لإضافة مهمة جديدة'
                : 'Tap + to add a new task',
            style: TextStyle(
              fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
              fontSize: 14,
              color: AppConstants.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTasksList(List<DailyTask> tasks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppConstants.secondaryGold.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.checklist_rounded,
                color: AppConstants.secondaryGold,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              LocaleHelper.isArabic ? 'مهامي' : 'My Tasks',
              style: TextStyle(
                fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppConstants.textPrimary,
              ),
            ),
            const Spacer(),
            Text(
              '${tasks.where((t) => t.isCompleted).length}/${tasks.length}',
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: AppConstants.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...tasks.map((task) => _buildDismissibleTaskCard(task)),
      ],
    );
  }

  Widget _buildDismissibleTaskCard(DailyTask task) {
    return Dismissible(
      key: Key(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppConstants.error.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(Icons.delete_rounded, color: AppConstants.error),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                backgroundColor: AppConstants.backgroundMid,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Text(
                  LocaleHelper.isArabic ? 'حذف المهمة؟' : 'Delete Task?',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    color: AppConstants.textPrimary,
                  ),
                ),
                content: Text(
                  LocaleHelper.isArabic
                      ? 'هل أنت متأكد من حذف هذه المهمة؟'
                      : 'Are you sure you want to delete this task?',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    color: AppConstants.textSecondary,
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      LocaleHelper.isArabic ? 'إلغاء' : 'Cancel',
                      style: TextStyle(color: AppConstants.textSecondary),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: Text(
                      LocaleHelper.isArabic ? 'حذف' : 'Delete',
                      style: TextStyle(color: AppConstants.error),
                    ),
                  ),
                ],
              ),
            ) ??
            false;
      },
      onDismissed: (direction) async {
        await _tasksService.deleteTask(task.id);
        setState(() {});
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                LocaleHelper.isArabic ? 'تم حذف المهمة' : 'Task deleted',
                style: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                ),
              ),
              backgroundColor: AppConstants.backgroundMid,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
        }
      },
      child: _buildTaskCard(task, isPersonal: true),
    );
  }

  Widget _buildDateNavigation() {
    final dateFormat = DateFormat(
      'EEEE, MMM d',
      LocaleHelper.isArabic ? 'ar' : 'en',
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppConstants.backgroundMid.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Previous day button
          IconButton(
            onPressed: () {
              setState(() {
                _selectedDate = _selectedDate.subtract(const Duration(days: 1));
              });
            },
            icon: const Icon(Icons.chevron_left_rounded),
            color: AppConstants.textPrimary,
          ),

          // Date display (tappable for date picker)
          GestureDetector(
            onTap: _showDatePicker,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: _isToday
                    ? AppConstants.primaryGreen.withValues(alpha: 0.2)
                    : AppConstants.overlayLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 16,
                    color: _isToday
                        ? AppConstants.primaryGreen
                        : AppConstants.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isToday
                        ? (LocaleHelper.isArabic ? 'اليوم' : 'Today')
                        : dateFormat.format(_selectedDate),
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: _isToday
                          ? AppConstants.primaryGreen
                          : AppConstants.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Next day button
          IconButton(
            onPressed: () {
              setState(() {
                _selectedDate = _selectedDate.add(const Duration(days: 1));
              });
            },
            icon: const Icon(Icons.chevron_right_rounded),
            color: AppConstants.textPrimary,
          ),
        ],
      ),
    );
  }

  Future<void> _showDatePicker() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.dark(
              primary: AppConstants.primaryGreen,
              onPrimary: Colors.white,
              surface: AppConstants.backgroundMid,
              onSurface: AppConstants.textPrimary,
            ),
            dialogTheme: DialogThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Widget _buildProgressCard(double progress) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppConstants.primaryGreen.withValues(alpha: 0.2),
            AppConstants.backgroundMid.withValues(alpha: 0.3),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          // Progress ring
          SizedBox(
            width: 80,
            height: 80,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 80,
                  height: 80,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 8,
                    backgroundColor: AppConstants.overlayLight,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      progress >= 1.0
                          ? AppConstants.primaryGreen
                          : AppConstants.secondaryGold,
                    ),
                  ),
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  LocaleHelper.isArabic
                      ? (progress >= 1.0 ? 'ما شاء الله!' : 'أحسنت! استمر')
                      : (progress >= 1.0 ? 'Excellent!' : 'Keep Going!'),
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textPrimary,
                  ),
                  textDirection: LocaleHelper.isArabic
                      ? ui.TextDirection.rtl
                      : ui.TextDirection.ltr,
                ),
                const SizedBox(height: 4),
                Text(
                  progress >= 1.0
                      ? (LocaleHelper.isArabic
                            ? 'لقد أكملت جميع مهامك!'
                            : 'You completed all tasks!')
                      : (LocaleHelper.isArabic
                            ? 'استمر، أنت تقوم بعمل رائع!'
                            : 'Keep going, you\'re doing great!'),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 14,
                    color: AppConstants.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (progress >= 1.0)
            const Icon(
              Icons.celebration_rounded,
              color: AppConstants.secondaryGold,
              size: 32,
            ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(DailyTask task, {bool isPersonal = false}) {
    return GestureDetector(
      onTap: () => _toggleTask(task),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: task.isCompleted
              ? (isPersonal
                    ? AppConstants.secondaryGold.withValues(alpha: 0.1)
                    : AppConstants.primaryGreen.withValues(alpha: 0.1))
              : AppConstants.overlayLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: task.isCompleted
                ? (isPersonal
                      ? AppConstants.secondaryGold.withValues(alpha: 0.3)
                      : AppConstants.primaryGreen.withValues(alpha: 0.3))
                : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            // Checkbox
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: task.isCompleted
                    ? (isPersonal
                          ? AppConstants.secondaryGold
                          : AppConstants.primaryGreen)
                    : Colors.transparent,
                border: Border.all(
                  color: task.isCompleted
                      ? (isPersonal
                            ? AppConstants.secondaryGold
                            : AppConstants.primaryGreen)
                      : AppConstants.textSecondary.withValues(alpha: 0.5),
                  width: 2,
                ),
              ),
              child: task.isCompleted
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 18,
                    )
                  : null,
            ),
            const SizedBox(width: 16),
            // Task info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    LocaleHelper.isArabic ? task.titleAr : task.titleEn,
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: task.isCompleted
                          ? AppConstants.textSecondary
                          : AppConstants.textPrimary,
                      decoration: task.isCompleted
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                    textDirection: LocaleHelper.isArabic
                        ? ui.TextDirection.rtl
                        : ui.TextDirection.ltr,
                  ),
                ],
              ),
            ),

            // Progress for counted tasks
            if (task.targetCount > 1)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppConstants.backgroundDark,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${task.completedCount}/${task.targetCount}',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: task.isCompleted
                        ? (isPersonal
                              ? AppConstants.secondaryGold
                              : AppConstants.primaryGreen)
                        : AppConstants.textSecondary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Center(
      child: Text(
        LocaleHelper.isArabic
            ? 'اسحب للأسفل لتحديث المهام\nيعاد تعيين المهام في منتصف الليل تلقائياً'
            : 'Pull down to reset tasks\nTasks reset automatically at midnight',
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 12,
          color: AppConstants.textSecondary.withValues(alpha: 0.5),
        ),
        textAlign: TextAlign.center,
        textDirection: LocaleHelper.isArabic
            ? ui.TextDirection.rtl
            : ui.TextDirection.ltr,
      ),
    );
  }

  void _toggleTask(DailyTask task) {
    HapticFeedback.lightImpact();

    if (task.targetCount > 1) {
      // For counted tasks, increment
      _tasksService.incrementTask(task.id);
    } else {
      // For simple tasks, toggle
      if (task.isCompleted) {
        _tasksService.resetTask(task.id);
      } else {
        _tasksService.completeTask(task.id);
      }
    }

    setState(() {});

    // Check if all completed
    if (_tasksService.getProgressForDate(_selectedDate) >= 1.0) {
      HapticFeedback.heavyImpact();
      _showCompletionCelebration();
    }
  }

  void _showCompletionCelebration() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Text('🎉', style: TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ما شاء الله!',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    LocaleHelper.isArabic
                        ? 'لقد أكملت جميع مهامك اليومية!'
                        : 'You completed all your daily tasks!',
                    style: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        backgroundColor: AppConstants.primaryGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showAddTaskDialog() {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    int targetCount = 1;
    DateTime taskDate = _selectedDate;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppConstants.backgroundMid,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppConstants.textSecondary.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // Title
                Text(
                  LocaleHelper.isArabic ? 'إضافة مهمة جديدة' : 'Add New Task',
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppConstants.textPrimary,
                  ),
                ),
                const SizedBox(height: 20),
                // Task title input
                TextField(
                  controller: titleController,
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    color: AppConstants.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: LocaleHelper.isArabic
                        ? 'عنوان المهمة'
                        : 'Task title',
                    hintStyle: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      color: AppConstants.textSecondary.withValues(alpha: 0.5),
                    ),
                    filled: true,
                    fillColor: AppConstants.backgroundDark,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(
                      Icons.edit_rounded,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Description
                TextField(
                  controller: descriptionController,
                  style: TextStyle(
                    fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                    color: AppConstants.textPrimary,
                  ),
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: LocaleHelper.isArabic
                        ? 'الوصف (اختياري)'
                        : 'Description (optional)',
                    hintStyle: TextStyle(
                      fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                      color: AppConstants.textSecondary.withValues(alpha: 0.5),
                    ),
                    filled: true,
                    fillColor: AppConstants.backgroundDark,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    prefixIcon: const Icon(
                      Icons.notes_rounded,
                      color: AppConstants.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Date selector
                GestureDetector(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: taskDate,
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 30),
                      ),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      builder: (context, child) {
                        return Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: ColorScheme.dark(
                              primary: AppConstants.primaryGreen,
                              onPrimary: Colors.white,
                              surface: AppConstants.backgroundMid,
                              onSurface: AppConstants.textPrimary,
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (picked != null) {
                      setModalState(() => taskDate = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppConstants.backgroundDark,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_rounded,
                          color: AppConstants.primaryGreen,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              LocaleHelper.isArabic ? 'التاريخ' : 'Date',
                              style: TextStyle(
                                fontFamily: LocaleHelper.isArabic
                                    ? 'Amiri'
                                    : 'Inter',
                                fontSize: 12,
                                color: AppConstants.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatTaskDate(taskDate),
                              style: TextStyle(
                                fontFamily: LocaleHelper.isArabic
                                    ? 'Amiri'
                                    : 'Inter',
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppConstants.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppConstants.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Target count
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppConstants.backgroundDark,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.repeat_rounded,
                        color: AppConstants.secondaryGold,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        LocaleHelper.isArabic
                            ? 'عدد التكرار:'
                            : 'Repeat count:',
                        style: TextStyle(
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                          color: AppConstants.textSecondary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          if (targetCount > 1) {
                            setModalState(() => targetCount--);
                          }
                        },
                        icon: const Icon(Icons.remove_circle_outline),
                        color: AppConstants.textSecondary,
                        constraints: const BoxConstraints(),
                        padding: EdgeInsets.zero,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '$targetCount',
                        style: TextStyle(
                          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppConstants.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton(
                        onPressed: () => setModalState(() => targetCount++),
                        icon: const Icon(Icons.add_circle_outline),
                        color: AppConstants.primaryGreen,
                        constraints: const BoxConstraints(),
                        padding: EdgeInsets.zero,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Add button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (titleController.text.isEmpty) return;

                      final task = DailyTask(
                        id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                        titleAr: titleController.text,
                        titleEn: titleController.text,
                        descriptionAr: descriptionController.text,
                        descriptionEn: descriptionController.text,
                        category: 'general',
                        targetCount: targetCount,
                        iconName: 'check_circle',
                        sortOrder: 0, // Personal tasks at top
                        scheduledDate: taskDate,
                        isCustom: true,
                      );

                      await _tasksService.addTask(task);
                      if (!context.mounted) return;
                      setState(() {});
                      Navigator.pop(context);

                      // Switch to the task's date
                      setState(() {
                        _selectedDate = taskDate;
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryGreen,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      LocaleHelper.isArabic ? 'إضافة المهمة' : 'Add Task',
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatTaskDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final taskDay = DateTime(date.year, date.month, date.day);

    if (taskDay == today) {
      return LocaleHelper.isArabic ? 'اليوم' : 'Today';
    } else if (taskDay == tomorrow) {
      return LocaleHelper.isArabic ? 'غداً' : 'Tomorrow';
    } else {
      return DateFormat(
        'MMM d, yyyy',
        LocaleHelper.isArabic ? 'ar' : 'en',
      ).format(date);
    }
  }
}
