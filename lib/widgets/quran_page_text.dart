import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:share_plus/share_plus.dart';
import '../models/quran_verse.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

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
  int? _temporaryHighlightAyah;
  late AnimationController _highlightController;
  late Animation<double> _glowAnimation;

  // Cached layout calculation
  double _fontSize = 20.0;
  double _lineHeight = 1.8;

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
  }

  @override
  void dispose() {
    for (var recognizer in _recognizers) {
      recognizer.dispose();
    }
    _highlightController.dispose();
    super.dispose();
  }

  void _handleAyahLongPress(QuranVerse verse) {
    setState(() {
      _selectedVerse = verse;
    });

    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildActionButton(
                  Icons.bookmark_added_rounded, // Distinct icon for Last Read
                  'Set Last Read',
                  () async {
                    await StorageService.saveLastReadPosition(
                      surah: verse.surahNumber,
                      ayah: verse.ayaNumber,
                      page: widget.pageNumber,
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Marked as last read')),
                      );
                      Navigator.pop(context);
                      setState(() {
                        // Force rebuild to show highlight if we add it
                      });
                    }
                  },
                  color: AppConstants.secondaryGold,
                ),
                StatefulBuilder(
                  builder: (context, setState) {
                    final isBookmarked = StorageService.isBookmarked(verse);
                    return _buildActionButton(
                      isBookmarked ? Icons.favorite : Icons.favorite_border,
                      isBookmarked ? 'Saved' : 'Save',
                      () async {
                        if (isBookmarked) {
                          await StorageService.removeBookmark(verse);
                        } else {
                          await StorageService.addBookmark(verse);
                        }
                        setState(() {});
                      },
                      color: isBookmarked ? AppConstants.primaryGreen : null,
                    );
                  },
                ),
                _buildActionButton(Icons.share, 'Share', () {
                  Share.share(
                    '${verse.text} [${verse.surahName}:${verse.ayaNumber}]',
                  );
                  Navigator.pop(context);
                }),
                _buildActionButton(Icons.menu_book, 'Tafseer', () {
                  Navigator.pop(context);
                  _showTafseer(context, verse);
                }),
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
        recognizer.onLongPress = () => _handleAyahLongPress(verse);
        _recognizers.add(recognizer);
      }
    }
  }

  @override
  void didUpdateWidget(QuranPageText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.versesBySurah != oldWidget.versesBySurah) {
      _prepareRecognizers();
    }
    // Recalculate if size or content changed
    if (widget.layoutSize != oldWidget.layoutSize ||
        widget.versesBySurah != oldWidget.versesBySurah) {
      // Logic will run in build
    }
  }

  /// Calculates the best font size and line height to fit the content exactly
  void _calculateOptimalLayout() {
    // Safety buffer to prevent overflow due to rendering differences
    // Global fix: Increased to 0.98 now that we have precise constraints from LayoutBuilder
    double safetyFactor = 0.98;

    // Pages 1 and 2 are special (Fatiha and Baqarah start)
    // They usually have more margins/decorations.
    if (widget.pageNumber == 1 || widget.pageNumber == 2) {
      safetyFactor = 0.85; // More vertical space for "frame" look
    }

    final effectiveHeight = widget.layoutSize.height * safetyFactor;

    // Also consider special width for pages 1/2
    double effectiveWidth = widget.layoutSize.width;
    if (widget.pageNumber == 1 || widget.pageNumber == 2) {
      effectiveWidth = widget.layoutSize.width * 0.85;
    }

    // Binary search for font size
    double minFs = 10.0;
    double maxFs = 80.0; // Unlikely to be bigger
    double bestFs = minFs;
    double bestContentHeight = 0;

    // Tolerance
    const double epsilon = 0.5;

    // First pass: Find max font size that fits with default tight line height (e.g. 1.5)
    // We want to maximize font size first.
    while (maxFs - minFs > epsilon) {
      final midFs = (minFs + maxFs) / 2;
      final height = _measureTotalHeight(
        midFs,
        1.8,
        effectiveWidth,
      ); // Standard line height

      if (height <= effectiveHeight) {
        // Use effectiveHeight here too
        bestFs = midFs;
        bestContentHeight = height;
        minFs = midFs;
      } else {
        maxFs = midFs;
      }
    }

    _fontSize = bestFs;

    // Second pass: Adjust line height to fill vertical space if needed (stretch)
    // We stretch to fill the *effective* height, or maybe the full layout height?
    // If we stretch to full layout height on Page 1/2, it might look spread out.
    // Better to center it.
    // Let's stretch to effectiveHeight for now to keep consistency with "safety".

    final targetHeight = effectiveHeight;

    // If we are close enough, just use it.
    if (targetHeight - bestContentHeight < 0.0) {
      _lineHeight = 1.8;
      return;
    }

    // Stretch logic
    if (bestContentHeight > 0) {
      double ratio = targetHeight / bestContentHeight;
      double newHeight = 1.8 * ratio;
      if (newHeight > 2.8) newHeight = 2.8;

      _lineHeight = newHeight;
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

        // Surah Name (approx height)
        // We removed the box based on code in view, but kept space?
        // Wait, the viewed code had comments around Surah Name.
        // But it had Bismillah text.

        final surahNum = entry.key;
        if (surahNum != 9) {
          // No Bismillah for Repentance
          final bismillahPainter = TextPainter(
            text: TextSpan(
              text: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: fontSize,
                height: 1.5, // Tighter for bismillah usually
              ),
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            textScaleFactor: 1.0, // Force no scaling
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
        textScaleFactor: 1.0, // Force no scaling
      );

      // Use effective width (considering padding passed in parent or here?)
      // Parent passes container max width. But Text touches edges?
      // QuranPageText build has horizontal padding 8.0 in previous code.
      // Wait, let's check previous build method.
      // "Padding(padding: const EdgeInsets.symmetric(horizontal: 8.0)..."
      // So effective width for text is layoutWidth - 16.

      painter.layout(maxWidth: width - 16);
      totalHeight += painter.height + 10; // +10 bottom padding per block
    }
    return totalHeight;
  }

  @override
  Widget build(BuildContext context) {
    if (_recognizers.isEmpty && widget.versesBySurah.isNotEmpty) {
      _prepareRecognizers();
    }

    _calculateOptimalLayout();

    int recognizerIndex = 0;

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: SizedBox(
        height: widget.layoutSize.height,
        width: widget.layoutSize.width,
        child: Center(
          child: SizedBox(
            width: (widget.pageNumber == 1 || widget.pageNumber == 2)
                ? widget.layoutSize.width * 0.85
                : widget.layoutSize.width,
            child: Column(
              mainAxisSize: MainAxisSize.min, // or Max? We want to fill.
              mainAxisAlignment: MainAxisAlignment.center, // Center vertically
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
                    if (isStartOfSurah) ...[
                      const SizedBox(height: 10),
                      // Bismillah
                      if (surahNum != 9) ...[
                        Text(
                          'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: _fontSize, // Use calculated size
                            color: Colors.black,
                          ),
                          textAlign: TextAlign.center,
                          textDirection: TextDirection.rtl,
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],

                    // Verses Text
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0),
                      child: AnimatedBuilder(
                        animation: _glowAnimation,
                        builder: (context, child) {
                          int localIndex = startIndex;
                          return RichText(
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.justify,
                            text: TextSpan(
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: _fontSize, // Use calculated
                                height: _lineHeight, // Use calculated
                                color: Colors.black,
                              ),
                              children: surahVerses.map((verse) {
                                String cleanText = verse.text;
                                final recognizer = _recognizers[localIndex++];

                                final isLongPressed = _selectedVerse == verse;
                                final isTemporaryHighlight =
                                    verse.ayaNumber == _temporaryHighlightAyah;

                                final double glowIntensity =
                                    isTemporaryHighlight
                                    ? _glowAnimation.value
                                    : (isLongPressed ? 1.0 : 0.0);

                                return TextSpan(
                                  children: [
                                    TextSpan(
                                      text: cleanText,
                                      recognizer: recognizer,
                                      style: TextStyle(
                                        backgroundColor: glowIntensity > 0
                                            ? AppConstants.primaryGreen
                                                  .withValues(
                                                    alpha: 0.3 * glowIntensity,
                                                  )
                                            : null,
                                      ),
                                    ),
                                    TextSpan(
                                      text:
                                          ' \u06dd${_toArabicNumeral(verse.ayaNumber)} ',
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: _fontSize - 4,
                                        fontFamily: 'Amiri',
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          );
                        },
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
                                'Tafseer',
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
                      future: DatabaseService().getTafseer(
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
                              'Error loading Tafseer',
                              style: TextStyle(color: AppConstants.error),
                            ),
                          );
                        }

                        final tafseer = snapshot.data;
                        if (tafseer == null) {
                          return Center(
                            child: Text(
                              'Tafseer not available',
                              style: TextStyle(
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
                            Text(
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
