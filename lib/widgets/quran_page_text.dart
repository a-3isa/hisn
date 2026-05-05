import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/quran_verse.dart';
import 'package:share_plus/share_plus.dart';
import '../repositories/quran_index_repository.dart';
import '../services/app_monitor_service.dart';
import '../services/content_scheduler.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';
import '../l10n/generated/app_localizations.dart';

class QuranPageText extends StatefulWidget {
  final Map<int, List<QuranVerse>> versesBySurah;
  final Size layoutSize;
  final int? highlightAyah;
  final int pageNumber;

  const QuranPageText({
    super.key,
    required this.versesBySurah,
    required this.layoutSize,
    this.highlightAyah,
    required this.pageNumber,
  });

  @override
  State<QuranPageText> createState() => _QuranPageTextState();
}

class _QuranPageTextState extends State<QuranPageText>
    with SingleTickerProviderStateMixin {
  final List<LongPressGestureRecognizer> _recognizers = [];
  QuranVerse? _selectedVerse;
  QuranVerse? _longPressedVerse;
  int? _temporaryHighlightAyah;
  late AnimationController _highlightController;
  late Animation<double> _glowAnimation;

  // Cached layout calculation
  double _fontSize = 20.0;
  double _lineHeight = 1.8;

  @override
  void didUpdateWidget(QuranPageText oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only recalculate layout if relevant properties changed
    if (widget.layoutSize != oldWidget.layoutSize ||
        widget.versesBySurah != oldWidget.versesBySurah ||
        widget.pageNumber != oldWidget.pageNumber) {
      _calculateOptimalLayout();
      _prepareRecognizers();
    }
  }

  @override
  void initState() {
    super.initState();
    _highlightController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _glowAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: 0.7,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.7,
          end: 0.4,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.4,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 30,
      ),
    ]).animate(_highlightController);

    if (widget.highlightAyah != null) {
      _temporaryHighlightAyah = widget.highlightAyah;
      _highlightController.forward().then((_) {
        if (mounted) {
          setState(() {
            _temporaryHighlightAyah = null;
          });
        }
      });
    }

    // Initial calculation
    _calculateOptimalLayout();
    _prepareRecognizers();
  }

  @override
  void dispose() {
    for (var recognizer in _recognizers) {
      recognizer.dispose();
    }
    _highlightController.dispose();
    super.dispose();
  }

  void _handleLongPressStart(QuranVerse verse) {
    HapticFeedback.mediumImpact();
    setState(() {
      _longPressedVerse = verse;
    });
  }

  void _handleLongPressEnd(QuranVerse verse) {
    if (_longPressedVerse != null) {
      setState(() {
        _longPressedVerse = null;
      });
      _handleAyahLongPress(verse);
    }
  }

  void _handleLongPressCancel() {
    if (_longPressedVerse != null) {
      setState(() {
        _longPressedVerse = null;
      });
    }
  }

  void _handleAyahLongPress(QuranVerse verse) {
    setState(() {
      _selectedVerse = verse;
    });

    // Capture the messenger before the async gap so we use the parent
    // Scaffold's ScaffoldMessenger, not the bottom sheet's (which unmounts on pop).
    final messenger = ScaffoldMessenger.of(context);
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildActionButton(
                  Icons.bookmark_added_rounded,
                  LocaleHelper.isArabic ? 'تحديد كآخر قراءة' : 'Set Last Read',
                  () async {
                    await StorageService.setLastReadFromVerse(
                      surah: verse.surahNumber,
                      ayah: verse.ayaNumber,
                    );
                    if (Platform.isIOS) {
                      try {
                        await ContentScheduler().scheduleNextQuranContent(
                          force: true,
                        );
                        final refreshed =
                            StorageService.getNextScheduledContent();
                        if (refreshed != null) {
                          await AppMonitorService().syncAyahDataToAppGroup(
                            refreshed,
                          );
                        }
                      } catch (_) {}
                    }
                    if (!sheetContext.mounted) return;
                    Navigator.pop(sheetContext);
                    if (!mounted) return;
                    final l10n = AppLocalizations.of(context);
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          l10n?.markedAsLastRead ??
                              (LocaleHelper.isArabic
                                  ? 'تم التحديد كآخر موضع قراءة'
                                  : 'Marked as last read'),
                        ),
                      ),
                    );
                    setState(() {});
                  },
                  color: AppConstants.secondaryGold,
                ),
                StatefulBuilder(
                  builder: (_, setSheetState) {
                    final isBookmarked = StorageService.isBookmarked(verse);
                    return _buildActionButton(
                      isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                      isBookmarked
                          ? (LocaleHelper.isArabic ? 'محفوظ' : 'Saved')
                          : (LocaleHelper.isArabic ? 'حفظ' : 'Save'),
                      () async {
                        if (isBookmarked) {
                          await StorageService.removeBookmark(verse);
                        } else {
                          await StorageService.addBookmark(verse);
                        }
                        setSheetState(() {});
                      },
                      color: isBookmarked ? AppConstants.primaryGreen : null,
                    );
                  },
                ),
                _buildActionButton(
                  Icons.share,
                  LocaleHelper.isArabic ? 'مشاركة' : 'Share',
                  () {
                    Share.share(
                      '${verse.text} [${verse.surahName}:${verse.ayaNumber}]',
                    );
                    Navigator.pop(sheetContext);
                  },
                ),
                _buildActionButton(
                  Icons.menu_book,
                  LocaleHelper.isArabic ? 'التفسير' : 'Tafseer',
                  () {
                    Navigator.pop(sheetContext);
                    _showTafseer(context, verse);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      if (mounted) {
        setState(() {
          _selectedVerse = null;
        });
      }
    });
  }

  Widget _buildActionButton(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color? color,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 28, color: color),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: color)),
        ],
      ),
    );
  }

  void _prepareRecognizers() {
    for (var recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();

    for (var entry in widget.versesBySurah.entries) {
      for (var verse in entry.value) {
        final recognizer = LongPressGestureRecognizer(
          duration: const Duration(milliseconds: 300),
        );
        recognizer.onLongPressStart = (_) => _handleLongPressStart(verse);
        recognizer.onLongPressEnd = (_) => _handleLongPressEnd(verse);
        recognizer.onLongPressCancel = _handleLongPressCancel;
        _recognizers.add(recognizer);
      }
    }
  }

  /// Calculates the best font size and line height to fit the content exactly
  void _calculateOptimalLayout() {
    // Safety buffer to prevent overflow due to rendering differences
    // Pages 1 and 2 are special (Fatiha and Baqarah start)
    final bool isFramePage = widget.pageNumber == 1 || widget.pageNumber == 2;
    final double safetyFactor = isFramePage ? 0.85 : 0.98;

    final effectiveHeight = widget.layoutSize.height * safetyFactor;
    final effectiveWidth = isFramePage
        ? widget.layoutSize.width * 0.85
        : widget.layoutSize.width;

    // Binary search for font size
    double minFs = 10.0;
    double maxFs = 80.0;
    double bestFs = minFs;
    double bestContentHeight = 0;
    const double epsilon = 0.5;

    while (maxFs - minFs > epsilon) {
      final midFs = (minFs + maxFs) / 2;
      final height = _measureTotalHeight(midFs, 1.8, effectiveWidth);

      if (height <= effectiveHeight) {
        bestFs = midFs;
        bestContentHeight = height;
        minFs = midFs;
      } else {
        maxFs = midFs;
      }
    }

    _fontSize = bestFs;

    // Adjust line height to fill vertical space
    final targetHeight = effectiveHeight;
    if (bestContentHeight > 0 && targetHeight > bestContentHeight) {
      double ratio = targetHeight / bestContentHeight;
      double newHeight = 1.8 * ratio;
      _lineHeight = newHeight.clamp(1.8, 2.8);
    } else {
      _lineHeight = 1.8;
    }
  }

  double _measureTotalHeight(
    double fontSize,
    double distinctLineHeight,
    double width,
  ) {
    double totalHeight = 0;

    for (var entry in widget.versesBySurah.entries) {
      final surahVerses = entry.value;
      final isStartOfSurah = surahVerses.first.ayaNumber == 1;

      if (isStartOfSurah) {
        totalHeight += 10; // Top padding

        final surahNum = entry.key;
        if (surahNum != 9) {
          // No Bismillah for Repentance
          final bismillahPainter = TextPainter(
            text: TextSpan(
              text: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
              style: TextStyle(
                fontFamily: 'Amiri',
                color: Colors.deepOrange,
                fontSize: fontSize,
                height: 1.5,
              ),
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
          );
          bismillahPainter.layout(maxWidth: width);
          totalHeight += bismillahPainter.height + 10;
        }
      }

      // Verses
      final textSpan = TextSpan(
        style: TextStyle(
          fontFamily: 'Amiri',
          fontSize: fontSize,
          height: distinctLineHeight,
        ),
        children: surahVerses.map((verse) {
          return TextSpan(
            children: [
              TextSpan(text: verse.text),
              TextSpan(
                text: ' \u06dd${_toArabicNumeral(verse.ayaNumber)} ',
                style: TextStyle(fontSize: fontSize - 4),
              ),
            ],
          );
        }).toList(),
      );

      final painter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
        textScaler: TextScaler.noScaling,
      );

      painter.layout(maxWidth: width - 16);
      totalHeight += painter.height + 10;
    }
    return totalHeight;
  }

  @override
  Widget build(BuildContext context) {
    // Optimization: Removed redundant calculation calls from build.
    // They are now handled in initState and didUpdateWidget.

    int recognizerIndex = 0;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        height: widget.layoutSize.height,
        width: widget.layoutSize.width,
        child: Center(
          child: SizedBox(
            width: widget.layoutSize.width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.versesBySurah.entries.map((entry) {
                final surahNum = entry.key;
                final surahVerses = entry.value;
                final isStartOfSurah = surahVerses.first.ayaNumber == 1;

                final int startIndex = recognizerIndex;
                recognizerIndex += surahVerses.length;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isStartOfSurah && surahNum != 9) ...[
                      Text(
                        'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: _fontSize,
                          color: Colors.deepOrange,
                        ),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                      ),
                      const SizedBox(height: 15),
                    ],

                    // Verses Text
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: AnimatedScale(
                        scale: _longPressedVerse?.surahNumber == surahNum
                            ? 0.98
                            : 1.0,
                        duration: const Duration(milliseconds: 150),
                        curve: Curves.easeOut,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          curve: Curves.easeOut,
                          decoration: const BoxDecoration(),
                          child: AnimatedBuilder(
                            animation: _glowAnimation,
                            builder: (context, child) {
                              int localIndex = startIndex;
                              int currentTextPosition = 0;
                              TextRange? highlightRange;
                              TextRange? longPressRange;
                              double highlightOpacity = 0.0;
                              double longPressOpacity = 0.0;

                              final List<InlineSpan> textSpans = [];

                              for (var verse in surahVerses) {
                                final cleanText = verse.text;
                                final recognizer = _recognizers[localIndex++];

                                final isLongPressed = _selectedVerse == verse;
                                final isBeingPressed =
                                    _longPressedVerse == verse;
                                final isTemporaryHighlight =
                                    verse.ayaNumber == _temporaryHighlightAyah;

                                final double glowIntensity =
                                    isTemporaryHighlight
                                    ? _glowAnimation.value
                                    : (isLongPressed ? 1.0 : 0.0);

                                // Determine Ranges
                                if (glowIntensity > 0) {
                                  highlightRange = TextRange(
                                    start: currentTextPosition,
                                    end: currentTextPosition + cleanText.length,
                                  );
                                  highlightOpacity = 0.4 * glowIntensity;
                                } else if (isBeingPressed) {
                                  longPressRange = TextRange(
                                    start: currentTextPosition,
                                    end: currentTextPosition + cleanText.length,
                                  );
                                  longPressOpacity = 0.2;
                                }

                                // Add Verse Span
                                textSpans.add(
                                  TextSpan(
                                    text: cleanText,
                                    recognizer: recognizer,
                                    style: const TextStyle(
                                      color: Colors
                                          .black, // Revert to black, highlight is background
                                    ),
                                  ),
                                );
                                currentTextPosition += cleanText.length;

                                // Add Marker Span
                                final markerText =
                                    ' \u06dd${_toArabicNumeral(verse.ayaNumber)} ';
                                textSpans.add(
                                  TextSpan(
                                    text: markerText,
                                    style: TextStyle(
                                      color: Colors.black,
                                      fontSize: _fontSize - 4,
                                      fontFamily: 'Amiri',
                                    ),
                                  ),
                                );
                                currentTextPosition += markerText.length;
                              }

                              final mainTextSpan = TextSpan(
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: _fontSize,
                                  height: _lineHeight,
                                  color: Colors.black,
                                ),
                                children: textSpans,
                              );

                              return CustomPaint(
                                painter: VerseHighlightPainter(
                                  textSpan: mainTextSpan,
                                  highlightRange: highlightRange,
                                  longPressRange: longPressRange,
                                  highlightColor: AppConstants.primaryGreen
                                      .withValues(alpha: highlightOpacity),
                                  longPressColor: AppConstants.primaryGreen
                                      .withValues(alpha: longPressOpacity),
                                ),
                                child: RichText(
                                  textDirection: TextDirection.rtl,
                                  textAlign: TextAlign.justify,
                                  text: mainTextSpan,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  // Unused helpers removed

  void _showTafseer(BuildContext context, QuranVerse verse) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      enableDrag: true,
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Navigator.of(context).pop(),
        child: DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, scrollController) => GestureDetector(
            onTap: () {}, // Prevent closing when tapping the content
            child: Container(
              decoration: BoxDecoration(
                color: AppConstants.backgroundDark,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Handle bar
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppConstants.textSecondary.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  // Header
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.menu_book,
                          color: AppConstants.primaryGreen,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                LocaleHelper.isArabic ? 'التفسير' : 'Tafseer',
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 14,
                                  color: AppConstants.textSecondary,
                                ),
                              ),
                              Text(
                                '${verse.surahName} : ${verse.ayaNumber}',
                                style: const TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppConstants.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          color: AppConstants.textSecondary,
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                  const Divider(color: AppConstants.divider),
                  // Content
                  Expanded(
                    child: FutureBuilder<String?>(
                      future: QuranIndexRepository().getTafseer(
                        verse.surahNumber,
                        verse.ayaNumber,
                      ),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(
                              color: AppConstants.primaryGreen,
                            ),
                          );
                        }

                        if (snapshot.hasError) {
                          return Center(
                            child: Text(
                              LocaleHelper.isArabic
                                  ? 'تعذر تحميل التفسير'
                                  : 'Error loading Tafseer',
                              style: const TextStyle(color: AppConstants.error),
                            ),
                          );
                        }

                        final tafseer = snapshot.data;
                        if (tafseer == null) {
                          return Center(
                            child: Text(
                              LocaleHelper.isArabic
                                  ? 'التفسير غير متاح'
                                  : 'Tafseer not available',
                              style: const TextStyle(
                                color: AppConstants.textSecondary,
                              ),
                            ),
                          );
                        }

                        return ListView(
                          controller: scrollController,
                          padding: const EdgeInsets.all(20),
                          children: [
                            // Verse text for context
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppConstants.backgroundMid,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                verse.text,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 20,
                                  height: 1.8,
                                  color: AppConstants.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            // Tafseer Text
                            const Text(
                              'التفسير الميسر',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppConstants.primaryGreen,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              tafseer,
                              textAlign: TextAlign.justify,
                              textDirection: TextDirection.rtl,
                              style: const TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 18,
                                height: 1.8,
                                color: AppConstants.textPrimary,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _toArabicNumeral(int number) {
    const arabicNumerals = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
    return number
        .toString()
        .split('')
        .map((d) => arabicNumerals[int.parse(d)])
        .join();
  }
}

class VerseHighlightPainter extends CustomPainter {
  final InlineSpan textSpan;
  final TextRange? highlightRange;
  final TextRange? longPressRange;
  final Color highlightColor;
  final Color longPressColor;

  VerseHighlightPainter({
    required this.textSpan,
    this.highlightRange,
    this.longPressRange,
    required this.highlightColor,
    required this.longPressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.justify,
    );

    textPainter.layout(maxWidth: size.width);

    if (highlightRange != null) {
      _drawHighlight(canvas, textPainter, highlightRange!, highlightColor);
    }
    if (longPressRange != null) {
      _drawHighlight(canvas, textPainter, longPressRange!, longPressColor);
    }
  }

  void _drawHighlight(
    Canvas canvas,
    TextPainter textPainter,
    TextRange range,
    Color color,
  ) {
    final boxes = textPainter.getBoxesForSelection(
      TextSelection(baseOffset: range.start, extentOffset: range.end),
    );

    if (boxes.isEmpty) return;

    final paint = Paint()..color = color;

    // Sort boxes by top position to handle potential out-of-order returns
    // This groups them roughly by line.
    final sortedBoxes = boxes.toList()
      ..sort((a, b) => a.toRect().top.compareTo(b.toRect().top));

    List<Rect> mergedRects = [];
    Rect currentLineBox = sortedBoxes.first.toRect();

    for (int i = 1; i < sortedBoxes.length; i++) {
      final box = sortedBoxes[i].toRect();

      // Check for significant vertical overlap to determine if they are on the same line.
      // We assume if they overlap by more than 50% of the smaller height, they are on the same line.
      final intersectionTop = math.max(currentLineBox.top, box.top);
      final intersectionBottom = math.min(currentLineBox.bottom, box.bottom);
      final overlapHeight = math.max(0.0, intersectionBottom - intersectionTop);

      final minHeight = math.min(currentLineBox.height, box.height);

      if (overlapHeight > minHeight * 0.5) {
        // Same line, merge horizontal bounds
        currentLineBox = currentLineBox.expandToInclude(box);
      } else {
        // New line, push current and start new
        mergedRects.add(currentLineBox);
        currentLineBox = box;
      }
    }
    // Add the fast one
    mergedRects.add(currentLineBox);

    for (final rect in mergedRects) {
      // Add subtle padding/rounding
      final rrect = RRect.fromRectAndRadius(
        rect.inflate(2),
        const Radius.circular(5),
      );
      canvas.drawRRect(rrect, paint);
    }
  }

  @override
  bool shouldRepaint(covariant VerseHighlightPainter oldDelegate) {
    return oldDelegate.textSpan != textSpan ||
        oldDelegate.highlightRange != highlightRange ||
        oldDelegate.longPressRange != longPressRange ||
        oldDelegate.highlightColor != highlightColor ||
        oldDelegate.longPressColor != longPressColor;
  }
}
