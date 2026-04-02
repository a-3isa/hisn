// lib/screens/adhkar_screen.dart
// Screen for browsing adhkar categories and content

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/error_handler.dart';

import '../models/adhkar_category.dart';
import '../services/adhkar_service.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import 'adhkar_detail_screen.dart';
import 'adhkar_search_results_screen.dart';
import '../data/adhkar_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// AdhkarScreen displays adhkar categories in a beautiful grid layout.
class AdhkarScreen extends StatefulWidget {
  const AdhkarScreen({super.key});

  @override
  State<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends State<AdhkarScreen>
    with WidgetsBindingObserver {
  final AdhkarService _adhkarService = AdhkarService();
  List<AdhkarCategory> _categories = [];
  bool _isLoading = true;
  bool _isFetching = false; // Track active async operation separately
  String? _error;
  final Map<int, bool> _completionStatus = {}; // categoryId -> isCompleted

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Pre-warm database so detail screen loads instantly when user taps a category
    unawaited(DatabaseService().initialize().catchError((_) {}));
    // Always load fresh to check time constraints
    _loadCategories();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh categories when app resumes to update based on new time
      _loadCategories();
      // Also refresh completion status in case it was updated from overlay
      _checkCompletionStatus();
    }
  }

  Future<void> _loadCategories() async {
    // Prevent overlapping calls
    if (_isFetching) return;

    _isFetching = true;

    // Silent update if we already have data
    if (_categories.isEmpty && mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    int retryCount = 0;
    const maxRetries = 3;

    while (retryCount < maxRetries) {
      try {
        // We now rely on _adhkarService to lazily load only the Hisn DB.

        await _adhkarService.initialize().timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            throw TimeoutException('Adhkar service initialization timed out');
          },
        );

        // Changed to getVisibleCategories to apply time filtering
        final categories = await _adhkarService.getCategories().timeout(
          const Duration(seconds: 10),
          onTimeout: () {
            throw TimeoutException('Loading categories timed out');
          },
        );

        if (mounted) {
          // Check completion status for morning and evening adhkar
          await _checkCompletionStatus();
          setState(() {
            _categories = categories;
            _isLoading = false;
            _error = null;
          });
        }
        _isFetching = false;
        return; // Success
      } on TimeoutException catch (e) {
        ErrorHandler.logError(
          '[${DateTime.now()}] [AdhkarScreen] Timeout: $e',
          error: e,
        );
        if (retryCount >= maxRetries - 1) {
          _handleError('Connection timed out. Please try again.', e);
          break;
        }
      } catch (e) {
        debugPrint(
          '[${DateTime.now()}] [AdhkarScreen] Error loading categories: $e',
        );
        if (retryCount >= maxRetries - 1) {
          _handleError(e.toString(), e);
          break;
        }
      }

      // Exponential backoff: 1s, 2s, 4s...
      final delay = Duration(seconds: 1 << retryCount);
      await Future.delayed(delay);
      retryCount++;

      // Attempt to reset DB init on retry
      DatabaseService().retryInitialization();
    }
    _isFetching = false;
  }

  void _handleError(String message, Object error) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _isLoading = false;
    });
  }

  Future<void> _checkCompletionStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // CRITICAL: Reload to get latest updates from native overlay
      await prefs.reload();

      final now = DateTime.now();
      final morningKey = StorageService.buildDailyCheckCompletedKey(
        date: now,
        checkName: StorageService.dailyCheckMorningAdhkar,
      );
      final morningCompleted = prefs.getBool(morningKey) ?? false;
      debugPrint(
        '[AdhkarScreen] Checking morning key: $morningKey -> $morningCompleted',
      );

      final eveningKey = StorageService.buildDailyCheckCompletedKey(
        date: now,
        checkName: StorageService.dailyCheckEveningAdhkar,
      );
      final eveningCompleted = prefs.getBool(eveningKey) ?? false;
      debugPrint(
        '[AdhkarScreen] Checking evening key: $eveningKey -> $eveningCompleted',
      );

      if (mounted) {
        setState(() {
          _completionStatus[1] = morningCompleted;
          _completionStatus[2] = eveningCompleted;
        });
        debugPrint(
          '[AdhkarScreen] Completion status updated: morning=$morningCompleted, evening=$eveningCompleted',
        );
      }
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarScreen] Error checking completion status: $e',
        error: e,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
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
        LocaleHelper.isArabic ? 'الأذكـار' : 'ADHKAR',
        style: TextStyle(
          fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: LocaleHelper.isArabic ? 0 : 2,
          color: theme.textTheme.bodyLarge?.color,
        ),
      ),
      actions: [
        IconButton(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          icon: const Icon(Icons.search_rounded),
          color: theme.textTheme.bodySmall?.color,
          onPressed: _showSearchDialog,
        ),
      ],
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppConstants.primaryGreen),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 48,
              color: AppConstants.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Error loading adhkar',
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                color: Theme.of(
                  context,
                ).textTheme.bodyLarge?.color?.withValues(alpha: 0.8),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                DatabaseService().retryInitialization();
                setState(() {
                  _isLoading = true;
                  _error = null;
                });
                _loadCategories();
              },
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_categories.isEmpty) {
      return const Center(
        child: Text(
          'No adhkar categories found',
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 16,
            color: AppConstants.textSecondaryLight,
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadCategories,
      color: AppConstants.primaryGreen,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 0.85,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildCategoryCard(_categories[index]),
                childCount: _categories.length,
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 20)),
        ],
      ),
    );
  }

  Widget _buildCategoryCard(AdhkarCategory category) {
    return GestureDetector(
      onTap: () => unawaited(_navigateToCategory(category)),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppConstants.primaryGreen.withValues(alpha: 0.15),
              AppConstants.backgroundMid.withValues(alpha: 0.3),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppConstants.primaryGreen.withValues(alpha: 0.2),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              // Background pattern
              Positioned(
                right: -20,
                top: -20,
                child: Icon(
                  _getCategoryIcon(category),
                  size: 100,
                  color: AppConstants.primaryGreen.withValues(alpha: 0.08),
                ),
              ),
              // Completion badge (for morning/evening adhkar only)
              if (category.id == 1 || category.id == 2)
                Builder(
                  builder: (context) {
                    final isCompleted = _completionStatus[category.id] ?? false;
                    debugPrint(
                      '[AdhkarScreen] Category ${category.id} completion status: $isCompleted',
                    );
                    if (isCompleted) {
                      return Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppConstants.primaryGreen,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: AppConstants.primaryGreen.withValues(
                                  alpha: 0.5,
                                ),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      );
                    }
                    return const SizedBox.shrink();
                  },
                ),
              // Content
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Icon
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryGreen.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        _getCategoryIcon(category),
                        color: AppConstants.primaryGreen,
                        size: 24,
                      ),
                    ),
                    const Spacer(),
                    // Category name
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            adhkarCategoryNames.containsKey(category.id)
                                ? (LocaleHelper.isArabic
                                      ? (adhkarCategoryNames[category
                                                .id]?['ar'] ??
                                            category.nameAr)
                                      : (adhkarCategoryNames[category
                                                .id]?['en'] ??
                                            category.nameEn ??
                                            category.nameAr))
                                : (LocaleHelper.isArabic
                                      ? category.nameAr
                                      : (category.nameEn ?? category.nameAr)),
                            style: TextStyle(
                              fontFamily: LocaleHelper.isArabic
                                  ? 'Amiri'
                                  : 'Inter',
                              fontSize: LocaleHelper.isArabic ? 18 : 14,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(
                                context,
                              ).textTheme.bodyLarge?.color,
                            ),
                            textDirection: LocaleHelper.isArabic
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _getCategoryIcon(AdhkarCategory category) {
    final iconName = category.suggestedIcon;
    switch (iconName) {
      case 'wb_sunny':
        return Icons.wb_sunny_rounded;
      case 'nights_stay':
        return Icons.nights_stay_rounded;
      case 'bedtime':
        return Icons.bedtime_rounded;
      case 'mosque':
        return Icons.mosque_rounded;
      case 'restaurant':
        return Icons.restaurant_rounded;
      case 'flight':
        return Icons.flight_rounded;
      default:
        return Icons.auto_awesome_rounded;
    }
  }

  Future<void> _navigateToCategory(AdhkarCategory category) async {
    unawaited(HapticFeedback.lightImpact());
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AdhkarDetailScreen(category: category)),
    );
    // Refresh completion status when returning from detail screen
    if (mounted && (category.id == 1 || category.id == 2)) {
      await _checkCompletionStatus();
    }
  }

  void _showSearchDialog() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppConstants.backgroundMid,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppConstants.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              autofocus: true,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                color: AppConstants.textPrimary,
              ),
              textDirection: LocaleHelper.isArabic
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              decoration: InputDecoration(
                hintText: LocaleHelper.isArabic
                    ? 'ابحث في الأذكار...'
                    : 'Search Adhkar...',
                hintStyle: TextStyle(
                  fontFamily: LocaleHelper.isArabic ? 'Amiri' : 'Inter',
                  color: AppConstants.textSecondary.withValues(alpha: 0.5),
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppConstants.textSecondary,
                ),
                filled: true,
                fillColor: AppConstants.backgroundDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (query) {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        AdhkarSearchResultsScreen(query: query),
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
