import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'package:share_plus/share_plus.dart';
import '../models/quran_verse.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';
import '../utils/constants.dart';

class QuranPageText extends StatefulWidget {
  final Map<int, List<QuranVerse>> versesBySurah;
  final double fontSize;
  final int? highlightAyah;
  final int pageNumber;

  const QuranPageText({
    super.key,
    required this.versesBySurah,
    this.fontSize = 26.0,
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
        tween: Tween(begin: 0.0, end: 0.7).chain(
          CurveTween(curve: Curves.easeInOut),
        ), // Smoother rise, lower max intensity
        weight: 40,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.7, end: 0.4).chain(
          CurveTween(curve: Curves.easeInOut),
        ), // Gentle dip aka "breathing"
        weight: 30,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 0.4,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInOut)), // Smooth fade out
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
            // Text(
            //   'Ayah ${verse.ayaNumber}',
            //   style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            // ),
            // const SizedBox(height: 16),
            // Text(verse.text),
            // const SizedBox(height: 16),
            // Text(verse.text),
            // const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // _buildActionButton(Icons.copy, 'Copy', () {
                //   Clipboard.setData(
                //     ClipboardData(
                //       text:
                //           '${verse.text} [${verse.surahName}:${verse.ayaNumber}]',
                //     ),
                //   ).then((_) {
                //     if (context.mounted) {
                //       ScaffoldMessenger.of(context).showSnackBar(
                //         const SnackBar(
                //           content: Text('Ayah copied to clipboard'),
                //         ),
                //       );
                //       Navigator.pop(context);
                //     }
                //   });
                // }),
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
                        // Optional: Close sheet or keep open to show state change?
                        // Navigator.pop(context);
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

  @override
  Widget build(BuildContext context) {
    if (_recognizers.isEmpty && widget.versesBySurah.isNotEmpty) {
      _prepareRecognizers();
    }

    int recognizerIndex = 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: widget.versesBySurah.entries
          .map((entry) {
            final surahNum = entry.key;
            final surahVerses = entry.value;
            final isStartOfSurah = surahVerses.first.ayaNumber == 1;

            final int startIndex = recognizerIndex;
            recognizerIndex += surahVerses.length;

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isStartOfSurah) ...[
                  const SizedBox(height: 8),
                  // Decorative Surah Header
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF228B22).withValues(alpha: 0.15),
                          const Color(0xFF228B22).withValues(alpha: 0.25),
                          const Color(0xFF228B22).withValues(alpha: 0.15),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: const Color(0xFF228B22).withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '❁',
                          style: TextStyle(
                            color: Color(0xFFDDA0DD),
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'سُورَةُ ${surahVerses.first.surahName}',
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: widget.fontSize - 4,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1B5E20),
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          '❁',
                          style: TextStyle(
                            color: Color(0xFFDDA0DD),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Bismillah
                  if (surahNum != 9) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFB8860B).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'بِسْمِ ٱللَّهِ ٱلرَّحْمَـٰنِ ٱلرَّحِيمِ',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: widget.fontSize - 2,
                          color: const Color(0xFF8B4513),
                        ),
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                    const SizedBox(height: 15),
                  ],
                ],

                // Verses Text
                AnimatedBuilder(
                  animation: _glowAnimation,
                  builder: (context, child) {
                    int localIndex = startIndex;
                    return RichText(
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: widget.fontSize,
                          height: 1.8,
                          color: const Color(0xFF2C1810),
                        ),
                        children: surahVerses.map((verse) {
                          String cleanText = verse.text;
                          final recognizer = _recognizers[localIndex++];

                          final isLongPressed = _selectedVerse == verse;
                          final isTemporaryHighlight =
                              verse.ayaNumber == _temporaryHighlightAyah;

                          final double glowIntensity = isTemporaryHighlight
                              ? _glowAnimation.value
                              : (isLongPressed ? 1.0 : 0.0);

                          final highlightColor = Color.alphaBlend(
                            AppConstants.primaryGreen.withValues(alpha: 0.6),
                            const Color(0xFFFFFDD0),
                          );

                          return TextSpan(
                            children: [
                              TextSpan(
                                text: '$cleanText ',
                                recognizer: recognizer,
                                style: TextStyle(
                                  color: glowIntensity > 0.5
                                      ? Colors.red
                                      : Colors.black,
                                  fontWeight: glowIntensity > 0.5
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  shadows: glowIntensity > 0
                                      ? [
                                          Shadow(
                                            color: highlightColor.withValues(
                                              alpha: glowIntensity * 0.6,
                                            ),
                                            blurRadius: 70 * glowIntensity,
                                          ),
                                          Shadow(
                                            color: highlightColor.withValues(
                                              alpha: glowIntensity * 0.6,
                                            ),
                                            blurRadius: 50 * glowIntensity,
                                          ),
                                          Shadow(
                                            color: highlightColor.withValues(
                                              alpha: glowIntensity * 0.6,
                                            ),
                                            blurRadius: 30 * glowIntensity,
                                          ),
                                          Shadow(
                                            color: highlightColor.withValues(
                                              alpha: glowIntensity * 0.6,
                                            ),
                                            blurRadius: 10 * glowIntensity,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                              TextSpan(
                                text: ' ۝${_toArabicNumeral(verse.ayaNumber)} ',
                                style: TextStyle(
                                  color: const Color(0xFF2E7D32), // Dark green
                                  fontSize: widget.fontSize - 4,
                                  fontWeight: FontWeight.bold,
                                  backgroundColor: const Color(
                                    0xFFE8F5E9,
                                  ).withValues(alpha: 0.6),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
              ],
            );
          })
          .map((widget) {
            // Increment global index by the number of verses in this entry
            // Wait, this map structure is a bit tricky for index management
            // because of the nest structures.
            // Actually, since surahVerses.map is INSIDE AnimatedBuilder,
            // and AnimatedBuilder is INSIDE the entries.map,
            // I need to be careful with the index.
            return widget;
          })
          .toList(),
    );
  }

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
