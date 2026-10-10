// lib/screens/adhkar_search_results_screen.dart
// Screen for displaying search results for adhkar

import 'package:flutter/material.dart';
import '../utils/error_handler.dart';

import '../models/adhkar_category.dart';
import '../services/adhkar_service.dart';
import '../utils/constants.dart';
import '../utils/locale_helper.dart';

class AdhkarSearchResultsScreen extends StatefulWidget {
  final String query;

  const AdhkarSearchResultsScreen({super.key, required this.query});

  @override
  State<AdhkarSearchResultsScreen> createState() =>
      _AdhkarSearchResultsScreenState();
}

class _AdhkarSearchResultsScreenState extends State<AdhkarSearchResultsScreen> {
  final AdhkarService _adhkarService = AdhkarService();
  List<AdhkarItem> _searchResults = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _performSearch();
  }

  Future<void> _performSearch() async {
    try {
      final results = await _adhkarService.searchAdhkar(widget.query);
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isLoading = false;
        });
      }
    } catch (e) {
      ErrorHandler.logError('Error searching adhkar: $e', error: e);
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.backgroundDark,
      appBar: _buildAppBar(),
      body: SafeArea(top: false, child: _buildBody()),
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
      title: Text(
        LocaleHelper.isArabic
            ? 'نتائج البحث: ${widget.query}'
            : 'Results: ${widget.query}',
        style: const TextStyle(
          fontFamily: 'Amiri',
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppConstants.textPrimary,
        ),
        textDirection: LocaleHelper.isArabic
            ? TextDirection.rtl
            : TextDirection.ltr,
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppConstants.primaryGreen),
      );
    }

    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 64,
              color: AppConstants.textSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              LocaleHelper.isArabic
                  ? 'لم يتم العثور على نتائج'
                  : 'No results found',
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 18,
                color: AppConstants.textSecondary,
              ),
              textDirection: LocaleHelper.isArabic
                  ? TextDirection.rtl
                  : TextDirection.ltr,
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        return _buildResultCard(_searchResults[index]);
      },
    );
  }

  Widget _buildResultCard(AdhkarItem adhkar) {
    // Simplified card for list view
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppConstants.backgroundMid.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppConstants.primaryGreen.withValues(alpha: 0.2),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            // Optional: Navigate to category or just show details dialog
            // For now, we just let them view it here.
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  adhkar.arabic.replaceAll(RegExp(r'[()]'), ''),
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 18,
                    height: 1.8,
                    color: AppConstants.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                ),
                if (adhkar.reference != null || adhkar.currentCount > 0) ...[
                  const SizedBox(height: 12),
                  const Divider(color: AppConstants.overlayLight),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      if (adhkar.reference != null)
                        Expanded(
                          child: Text(
                            adhkar.reference!,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              color: AppConstants.textSecondary.withValues(
                                alpha: 0.7,
                              ),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      if (adhkar.repeatCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppConstants.primaryGreen.withValues(
                              alpha: 0.1,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            LocaleHelper.localizeDigits(
                              '${adhkar.repeatCount}x',
                            ),
                            style: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppConstants.primaryGreen,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
