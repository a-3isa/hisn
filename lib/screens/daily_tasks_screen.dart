// lib/screens/daily_tasks_screen.dart
// Screen for viewing and managing daily Islamic tasks

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/daily_task.dart';
import '../services/daily_tasks_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

/// DailyTasksScreen displays a checklist of daily Islamic obligations.
class DailyTasksScreen extends StatefulWidget {
  const DailyTasksScreen({super.key});

  @override
  State<DailyTasksScreen> createState() => _DailyTasksScreenState();
}

class _DailyTasksScreenState extends State<DailyTasksScreen> {
  final DailyTasksService _tasksService = DailyTasksService();
  bool _isLoading = true;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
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
    final completed = _tasksService.getCompletedCount();
    final total = _tasksService.getTotalCount();

    return AppBar(
      backgroundColor: AppConstants.backgroundDark,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded),
        color: AppConstants.textPrimary,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Text(
        LocaleHelper.isArabic ? 'المهام اليومية' : 'DAILY TASKS',
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: LocaleHelper.isArabic ? 0 : 2,
          color: AppConstants.textPrimary,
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
    final tasks = _tasksService.getTasks();
    final progress = _tasksService.getOverallProgress();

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
            // Progress card
            _buildProgressCard(progress),
            const SizedBox(height: 24),

            // Morning section
            _buildTaskSection(
              title: 'الصباح',
              titleEn: 'Morning',
              icon: Icons.wb_sunny_rounded,
              tasks: tasks
                  .where((t) => t.taskCategory == TaskCategory.morning)
                  .toList(),
            ),

            // Evening section
            _buildTaskSection(
              title: 'المساء',
              titleEn: 'Evening',
              icon: Icons.nights_stay_rounded,
              tasks: tasks
                  .where((t) => t.taskCategory == TaskCategory.evening)
                  .toList(),
            ),

            // Prayer section
            _buildTaskSection(
              title: 'الصلاة',
              titleEn: 'Prayer',
              icon: Icons.mosque_rounded,
              tasks: tasks
                  .where((t) => t.taskCategory == TaskCategory.prayer)
                  .toList(),
            ),

            // Quran section
            _buildTaskSection(
              title: 'القرآن',
              titleEn: 'Quran',
              icon: Icons.menu_book_rounded,
              tasks: tasks
                  .where((t) => t.taskCategory == TaskCategory.quran)
                  .toList(),
            ),

            // General section
            _buildTaskSection(
              title: 'أذكار عامة',
              titleEn: 'General',
              icon: Icons.auto_awesome_rounded,
              tasks: tasks
                  .where((t) => t.taskCategory == TaskCategory.general)
                  .toList(),
            ),

            const SizedBox(height: 20),
            _buildFooter(),
          ],
        ),
      ),
    );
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
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                ),
                const SizedBox(height: 4),
                Text(
                  progress >= 1.0
                      ? 'You completed all tasks today!'
                      : 'Keep going, you\'re doing great!',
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

  Widget _buildTaskSection({
    required String title,
    required String titleEn,
    required IconData icon,
    required List<DailyTask> tasks,
  }) {
    if (tasks.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: AppConstants.primaryGreen, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppConstants.textPrimary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              titleEn,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: AppConstants.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...tasks.map((task) => _buildTaskCard(task)),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildTaskCard(DailyTask task) {
    return GestureDetector(
      onTap: () => _toggleTask(task),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: task.isCompleted
              ? AppConstants.primaryGreen.withValues(alpha: 0.1)
              : AppConstants.overlayLight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: task.isCompleted
                ? AppConstants.primaryGreen.withValues(alpha: 0.3)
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
                    ? AppConstants.primaryGreen
                    : Colors.transparent,
                border: Border.all(
                  color: task.isCompleted
                      ? AppConstants.primaryGreen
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
                        ? TextDirection.rtl
                        : TextDirection.ltr,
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
                        ? AppConstants.primaryGreen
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
            ? TextDirection.rtl
            : TextDirection.ltr,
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
    if (_tasksService.getOverallProgress() >= 1.0) {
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
    String selectedCategory = 'general';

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
                  ),
                ),
                const SizedBox(height: 16),
                // Target count
                Row(
                  children: [
                    Text(
                      LocaleHelper.isArabic ? 'عدد التكرار:' : 'Target count:',
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        color: AppConstants.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      onPressed: () {
                        if (targetCount > 1) {
                          setModalState(() => targetCount--);
                        }
                      },
                      icon: const Icon(Icons.remove_circle_outline),
                      color: AppConstants.textSecondary,
                    ),
                    Text(
                      '$targetCount',
                      style: TextStyle(
                        fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppConstants.textPrimary,
                      ),
                    ),
                    IconButton(
                      onPressed: () => setModalState(() => targetCount++),
                      icon: const Icon(Icons.add_circle_outline),
                      color: AppConstants.primaryGreen,
                    ),
                  ],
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
                        category: selectedCategory,
                        targetCount: targetCount,
                        iconName: 'check_circle',
                        sortOrder: 100,
                      );

                      await _tasksService.addTask(task);
                      if (!context.mounted) return;
                      setState(() {});
                      Navigator.pop(context);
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
}
