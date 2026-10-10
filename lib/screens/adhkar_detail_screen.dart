// lib/screens/adhkar_detail_screen.dart
// Screen for displaying individual adhkar with counter functionality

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

/// AdhkarDetailScreen displays adhkar items from a category with counters.
class AdhkarDetailScreen extends StatefulWidget {
  final AdhkarCategory category;

  const AdhkarDetailScreen({super.key, required this.category});

  @override
  State<AdhkarDetailScreen> createState() => _AdhkarDetailScreenState();
}

class _AdhkarDetailScreenState extends State<AdhkarDetailScreen> {
  final AdhkarService _adhkarService = AdhkarService();
  final PageController _pageController = PageController();
  List<AdhkarItem> _adhkarList = [];
  bool _isLoading = true;
  bool _isFetching = false;
  String? _error;
  int _currentIndex = 0;
  bool _isAutoAdvancing = false;
  DateTime? _lastTapTime;

  Future<void> _saveCurrentCategoryPosition(int index) async {
    await StorageService.saveAdhkarCategoryLastIndex(widget.category.id, index);
  }

  @override
  void initState() {
    super.initState();
    _loadAdhkar();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadAdhkar() async {
    if (_isFetching) return;
    _isFetching = true;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    int retryCount = 0;
    const maxRetries = 2;
    try {
      while (retryCount < maxRetries) {
        try {
          // Single 12-second budget covering Hisn DB init, service init, and queries.
          // Only the Hisn database is awaited — the Quran DB is unrelated to adhkar
          // and can block for several seconds on first asset copy.
          await _fetchAdhkar().timeout(
            const Duration(seconds: 12),
            onTimeout: () {
              throw TimeoutException('Adhkar loading timed out after 12s');
            },
          );
          return;
        } on TimeoutException catch (e) {
          debugPrint(
            '[AdhkarDetailScreen] Timeout (attempt ${retryCount + 1}): $e',
          );
        } catch (e) {
          ErrorHandler.logError(
            '[AdhkarDetailScreen] Load error (attempt ${retryCount + 1}): $e',
            error: e,
          );
        }

        retryCount++;
        if (retryCount < maxRetries) {
          final delayMs = 800 * retryCount;
          await Future.delayed(Duration(milliseconds: delayMs));
          DatabaseService().resetHisnDatabase();
          _adhkarService.resetForRetry();
          _adhkarService.clearCache();
        }
      }
      if (mounted) {
        setState(() {
          _error = 'تعذر تحميل الأذكار. حاول مرة أخرى';
          _isLoading = false;
        });
      }
    } catch (e) {
      ErrorHandler.logError(
        '[AdhkarDetailScreen] Fatal load error: $e',
        error: e,
      );
      if (mounted) {
        setState(() {
          _error = 'تعذر تحميل الأذكار. حاول مرة أخرى';
          _isLoading = false;
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  Future<void> _fetchAdhkar() async {
    await DatabaseService().ensureHisnReady();
    await _adhkarService.initialize();

    final adhkar = await _adhkarService.getAdhkarForCategory(
      widget.category.id,
    );
    final list = adhkar.isEmpty
        ? await _adhkarService.getAdhkarForCategoryName(widget.category.nameAr)
        : adhkar;

    if (!mounted) return;

    final savedIndex = StorageService.getAdhkarCategoryLastIndex(
      widget.category.id,
    );
    final initialIndex = list.isEmpty
        ? 0
        : savedIndex.clamp(0, list.length - 1);
    setState(() {
      _adhkarList = list;
      _currentIndex = initialIndex;
      _isLoading = false;
      _error = null;
    });
    if (list.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _pageController.jumpToPage(initialIndex);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: _buildAppBar(),
      body: _buildBody(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppConstants.backgroundDark,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_rounded),
        color: AppConstants.textPrimary,
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.category.nameAr,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppConstants.textPrimary,
            ),
            textDirection: TextDirection.rtl,
          ),
          if (!_isLoading && _adhkarList.isNotEmpty)
            Text(
              LocaleHelper.localizeDigits(
                '${_currentIndex + 1} / ${_adhkarList.length}',
              ),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: AppConstants.textSecondary,
              ),
            ),
        ],
      ),
      actions: [
        if (!_isLoading && _adhkarList.isNotEmpty) ...[
          IconButton(
            iconSize: 30,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            icon: const Icon(Icons.refresh_rounded),
            color: AppConstants.textSecondary,
            onPressed: _resetCurrentCounter,
            tooltip: 'Reset counter',
          ),
          IconButton(
            icon: const Icon(Icons.format_list_bulleted_rounded),
            color: AppConstants.textSecondary,
            onPressed: _showAdhkarList,
            tooltip: 'Show List',
          ),
        ],
      ],
    );
  }

  void _showAdhkarList() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppConstants.backgroundDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.7,
          minChildSize: 0.5,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: AppConstants.overlayLight,
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      const CloseButton(color: AppConstants.textSecondary),
                      Expanded(
                        child: Text(
                          widget.category.nameAr,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppConstants.textPrimary,
                          ),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                        ),
                      ),
                      const SizedBox(width: 40), // Balance CloseButton
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _adhkarList.length,
                    separatorBuilder: (context, index) => const Divider(
                      height: 1,
                      color: AppConstants.overlayLight,
                    ),
                    itemBuilder: (context, index) {
                      final adhkar = _adhkarList[index];
                      final isSelected = index == _currentIndex;

                      return ListTile(
                        onTap: () {
                          Navigator.pop(context);
                          _pageController.jumpToPage(index);
                          setState(() {
                            _currentIndex = index;
                          });
                        },
                        selected: isSelected,
                        selectedTileColor: AppConstants.primaryGreen.withValues(
                          alpha: 0.1,
                        ),
                        leading: Container(
                          width: 32,
                          height: 32,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected
                                ? AppConstants.primaryGreen
                                : AppConstants.overlayLight,
                          ),
                          child: Text(
                            LocaleHelper.localizeDigits('${index + 1}'),
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: isSelected
                                  ? Colors.white
                                  : AppConstants.textSecondary,
                            ),
                          ),
                        ),
                        title: Text(
                          adhkar.arabic.replaceAll(RegExp(r'[()]'), ''),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 18,
                            color: isSelected
                                ? AppConstants.primaryGreen
                                : AppConstants.textPrimary,
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 4,
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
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
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppConstants.error,
              ),
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 18,
                  color: AppConstants.textSecondary,
                ),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadAdhkar,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    if (_adhkarList.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 64,
              color: AppConstants.textSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            const Text(
              'لا توجد أذكار في هذا القسم',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                color: AppConstants.textSecondary,
              ),
              textDirection: TextDirection.rtl,
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Progress indicator
        _buildProgressIndicator(),
        // Page view for adhkar (ignore taps during auto-advance so extra tap doesn't stop scroll)
        Expanded(
          child: AbsorbPointer(
            absorbing: _isAutoAdvancing,
            child: PageView.builder(
              controller: _pageController,
              itemCount: _adhkarList.length,
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              itemBuilder: (context, index) {
                return _buildAdhkarCard(_adhkarList[index]);
              },
            ),
          ),
        ),
        // Navigation dots
        _buildNavigationDots(),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _buildProgressIndicator() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: LinearProgressIndicator(
        value: _adhkarList.isEmpty
            ? 0
            : (_currentIndex + 1) / _adhkarList.length,
        backgroundColor: AppConstants.overlayLight,
        valueColor: const AlwaysStoppedAnimation<Color>(
          AppConstants.primaryGreen,
        ),
        minHeight: 4,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  /// Merit (فضل) of the dhikr with its hadith source, shown below the text.
  Widget _buildVirtueCard(AdhkarItem adhkar) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppConstants.secondaryGold.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppConstants.secondaryGold.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(
                Icons.star_rounded,
                color: AppConstants.secondaryGold,
                size: 16,
              ),
              SizedBox(width: 6),
              Text(
                'فضله',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.secondaryGold,
                ),
                textDirection: TextDirection.rtl,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            adhkar.virtue!,
            style: const TextStyle(
              fontFamily: 'Amiri',
              fontSize: 15,
              height: 1.7,
              color: AppConstants.secondaryGold,
            ),
            textAlign: TextAlign.right,
            textDirection: TextDirection.rtl,
          ),
          if (adhkar.virtueSource != null) ...[
            const SizedBox(height: 4),
            Text(
              '[${adhkar.virtueSource}]',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 12,
                color: AppConstants.textSecondary.withValues(alpha: 0.8),
              ),
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAdhkarCard(AdhkarItem adhkar) {
    // Responsive text sizing based on content length
    final arabicTextLength = adhkar.arabic.length;
    double arabicFontSize;
    if (arabicTextLength > 500) {
      arabicFontSize = 20;
    } else if (arabicTextLength > 200) {
      arabicFontSize = 20;
    } else {
      arabicFontSize = 24;
    }

    return GestureDetector(
      onTap: () => unawaited(_incrementCounter(adhkar)),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppConstants.backgroundMid.withValues(alpha: 0.5),
              AppConstants.backgroundDark.withValues(alpha: 0.8),
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppConstants.primaryGreen.withValues(alpha: 0.3),
          ),
          boxShadow: [
            BoxShadow(
              color: AppConstants.primaryGreen.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            // Counter display
            _buildCounterSection(adhkar),
            const Divider(color: AppConstants.overlayLight, height: 1),
            // Arabic text
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Column(
                  children: [
                    Text(
                      adhkar.arabic.replaceAll(RegExp(r'[()]'), ''),
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: arabicFontSize,
                        height: 2,
                        color: AppConstants.textPrimary,
                      ),
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                    ),
                    if (adhkar.virtue != null) ...[
                      const SizedBox(height: 16),
                      _buildVirtueCard(adhkar),
                    ],
                  ],
                ),

                // Column(
                //   children: [
                //     Text(
                //       adhkar.arabic,
                //       style: TextStyle(
                //         fontFamily: 'Amiri',
                //         fontSize: arabicFontSize,
                //         height: 1.8,
                //         color: AppConstants.textPrimary,
                //       ),
                //       textAlign: TextAlign.center,
                //       textDirection: TextDirection.rtl,
                //     ),
                //     if (!LocaleHelper.isArabic &&
                //         adhkar.transliteration != null) ...[
                //       const SizedBox(height: 16),
                //       Text(
                //         adhkar.transliteration!,
                //         style: TextStyle(
                //           fontFamily: 'Inter',
                //           fontSize: 13,
                //           fontStyle: FontStyle.italic,
                //           color: AppConstants.textSecondary.withValues(
                //             alpha: 0.8,
                //           ),
                //         ),
                //         textAlign: TextAlign.center,
                //       ),
                //     ],
                //     if (!LocaleHelper.isArabic &&
                //         adhkar.translation != null) ...[
                //       const SizedBox(height: 12),
                //       Text(
                //         adhkar.translation!,
                //         style: const TextStyle(
                //           fontFamily: 'Inter',
                //           fontSize: 13,
                //           color: AppConstants.textSecondary,
                //         ),
                //         textAlign: TextAlign.center,
                //       ),
                //     ],
                //     if (adhkar.virtue != null) ...[
                //       const SizedBox(height: 16),
                //       Container(
                //         padding: const EdgeInsets.all(10),
                //         decoration: BoxDecoration(
                //           color: AppConstants.secondaryGold.withValues(
                //             alpha: 0.1,
                //           ),
                //           borderRadius: BorderRadius.circular(12),
                //         ),
                //         child: Row(
                //           children: [
                //             const Icon(
                //               Icons.star_rounded,
                //               color: AppConstants.secondaryGold,
                //               size: 16,
                //             ),
                //             const SizedBox(width: 8),
                //             Expanded(
                //               child: Text(
                //                 adhkar.virtue!,
                //                 style: const TextStyle(
                //                   fontFamily: 'Amiri',
                //                   fontSize: 13,
                //                   color: AppConstants.secondaryGold,
                //                 ),
                //                 textDirection: TextDirection.rtl,
                //               ),
                //             ),
                //           ],
                //         ),
                //       ),
                //     ],
                //   ],
                // ),
              ),
            ),
            // Tap to count hint
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Text(
                'اضغط للعد • Tap to count',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  color: AppConstants.textSecondary.withValues(alpha: 0.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCounterSection(AdhkarItem adhkar) {
    final isComplete = adhkar.isComplete;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Counter circle
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: isComplete
                  ? LinearGradient(
                      colors: [
                        AppConstants.primaryGreen.withValues(alpha: 0.3),
                        AppConstants.primaryGreen.withValues(alpha: 0.1),
                      ],
                    )
                  : null,
              color: isComplete ? null : AppConstants.overlayLight,
              border: Border.all(
                color: isComplete
                    ? AppConstants.primaryGreen
                    : AppConstants.textSecondary.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Progress ring
                SizedBox(
                  width: 76,
                  height: 76,
                  child: CircularProgressIndicator(
                    value: adhkar.progress,
                    strokeWidth: 4,
                    backgroundColor: Colors.transparent,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isComplete
                          ? AppConstants.primaryGreen
                          : AppConstants.secondaryGold,
                    ),
                  ),
                ),
                // Count display
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      LocaleHelper.localizeDigits('${adhkar.currentCount}'),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: isComplete
                            ? AppConstants.primaryGreen
                            : AppConstants.textPrimary,
                      ),
                    ),
                    Text(
                      LocaleHelper.localizeDigits('/ ${adhkar.repeatCount}'),
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: AppConstants.textSecondary.withValues(
                          alpha: 0.7,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isComplete) ...[
            const SizedBox(width: 16),
            const Icon(
              Icons.check_circle_rounded,
              color: AppConstants.primaryGreen,
              size: 32,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildNavigationDots() {
    return SizedBox(
      height: 20,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_adhkarList.length, (index) {
            final isActive = index == _currentIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: isActive ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: isActive
                    ? AppConstants.primaryGreen
                    : AppConstants.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ),
    );
  }

  Future<void> _incrementCounter(AdhkarItem adhkar) async {
    final now = DateTime.now();
    if (_lastTapTime != null &&
        now.difference(_lastTapTime!) < const Duration(milliseconds: 500)) {
      return;
    }
    _lastTapTime = now;

    if (adhkar.isComplete) return;

    await HapticFeedback.lightImpact();
    await _adhkarService.incrementCounter(adhkar);
    if (!mounted) return;
    setState(() {});

    // Show completion animation
    if (adhkar.isComplete) {
      await HapticFeedback.heavyImpact();
      await _adhkarService.syncDailyCheckCompletionForCategory(
        categoryId: widget.category.id,
        items: _adhkarList,
      );
      if (!mounted) return;

      // Only show completion feedback for the last adhkar
      if (_currentIndex == _adhkarList.length - 1) {
        _showCompletionFeedback();
      }

      // Auto-advance to next if available
      if (_currentIndex < _adhkarList.length - 1) {
        final nextIndex = _currentIndex + 1;
        await _saveCurrentCategoryPosition(nextIndex);
        // Vibrate when advancing to next zekr for tactile feedback
        try {
          await HapticFeedback.vibrate();
        } catch (_) {
          // Ignore unsupported-device haptics errors.
        }
        if (!mounted) return;
        setState(() => _isAutoAdvancing = true);
        try {
          await _pageController.nextPage(
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeInOut,
          );
        } finally {
          if (mounted) {
            setState(() => _isAutoAdvancing = false);
          }
        }
      } else {
        await _saveCurrentCategoryPosition(_currentIndex);
      }
    }
  }

  void _resetCurrentCounter() {
    if (_adhkarList.isNotEmpty) {
      HapticFeedback.mediumImpact();
      _adhkarService.resetCounter(_adhkarList[_currentIndex]);
      setState(() {});
    }
  }

  void _showCompletionFeedback() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white),
            SizedBox(width: 12),
            Text(
              'ما شاء الله! تم الانتهاء',
              style: TextStyle(fontFamily: 'Amiri', fontSize: 16),
            ),
          ],
        ),
        backgroundColor: AppConstants.primaryGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
