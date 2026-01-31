import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart'; // Changed to hijri package
import 'package:hisn/utils/constants.dart';
import 'package:hisn/utils/locale_helper.dart';

class HijriCalendarScreen extends StatefulWidget {
  const HijriCalendarScreen({super.key});

  @override
  State<HijriCalendarScreen> createState() => _HijriCalendarScreenState();
}

class _HijriCalendarScreenState extends State<HijriCalendarScreen> {
  late HijriCalendar _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = HijriCalendar.now();
  }

  void _changeMonth(int offset) {
    setState(() {
      int newMonth = _selectedDate.hMonth + offset;
      int newYear = _selectedDate.hYear;

      if (newMonth > 12) {
        newMonth = 1;
        newYear++;
      } else if (newMonth < 1) {
        newMonth = 12;
        newYear--;
      }

      _selectedDate = HijriCalendar()
        ..hYear = newYear
        ..hMonth = newMonth
        ..hDay = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isArabic = LocaleHelper.isArabic;

    // Set language for hijri calendar
    HijriCalendar.setLocal(isArabic ? 'ar' : 'en');

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          isArabic ? 'التقويم الهجري' : 'Hijri Calendar',
          style: TextStyle(
            fontFamily: isArabic ? 'Amiri' : 'Inter',
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.appBarTheme.backgroundColor,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_rounded,
            color: theme.textTheme.bodyLarge?.color,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          _buildMonthHeader(isArabic, theme),
          Expanded(child: _buildCalendarGrid(isArabic, theme)),
        ],
      ),
    );
  }

  Widget _buildMonthHeader(bool isArabic, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      color: AppConstants.primaryGreen.withOpacity(0.1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => _changeMonth(-1),
            icon: Icon(
              Icons.chevron_left_rounded,
              color: AppConstants.primaryGreen,
              size: 30,
            ),
          ),
          Column(
            children: [
              Text(
                _selectedDate.toFormat('MMMM'),
                style: TextStyle(
                  fontFamily: isArabic ? 'Amiri' : 'Inter',
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppConstants.primaryGreen,
                ),
              ),
              Text(
                _selectedDate.toFormat('yyyy'),
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 16,
                  color: theme.textTheme.bodyMedium?.color,
                ),
              ),
            ],
          ),
          IconButton(
            onPressed: () => _changeMonth(1),
            icon: Icon(
              Icons.chevron_right_rounded,
              color: AppConstants.primaryGreen,
              size: 30,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCalendarGrid(bool isArabic, ThemeData theme) {
    // Basic calendar logic
    final daysInMonth = _selectedDate.getDaysInMonth(
      _selectedDate.hYear,
      _selectedDate.hMonth,
    );
    // Find the weekday of the first day of the month
    // Note: HijriCalendar might not give weekday directly easily without converting to Gregorian,
    // but let's see if we can get it. getDaoWeek() might be available or we assume 1.
    // Actually, converting to Gregorian is safest for weekday
    final tempHijri = HijriCalendar()
      ..hYear = _selectedDate.hYear
      ..hMonth = _selectedDate.hMonth
      ..hDay = 1;
    final gregorianDate = tempHijri.hijriToGregorian(
      tempHijri.hYear,
      tempHijri.hMonth,
      tempHijri.hDay,
    );
    final firstWeekday = gregorianDate.weekday; // 1 = Mon, 7 = Sun.
    // Adjust logic if needed based on start of week preferences (e.g. Sat or Sun)

    // Let's assume week starts on Sunday (typical for religious calendars) or Monday.
    // Standard Flutter calendar starts checking user locale but let's stick to Sunday start for now?
    // Actually Monday is 1, Sunday is 7 in DateTime.
    // Let's make Sunday the start.
    // If Sunday (7) is start, then offset is (weekday % 7).
    // Mon(1) -> 1, Tue(2) -> 2... Sun(7) -> 0.
    final startingOffset = gregorianDate.weekday % 7;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          _buildWeekDaysHeader(isArabic, theme),
          const SizedBox(height: 10),
          Expanded(
            child: GridView.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: (daysInMonth + startingOffset).toInt(),
              itemBuilder: (context, index) {
                if (index < startingOffset) {
                  return const SizedBox.shrink();
                }
                final day = index - startingOffset + 1;
                final isToday = _isToday(day);

                return Container(
                  decoration: BoxDecoration(
                    color: isToday
                        ? AppConstants.primaryGreen
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: isToday
                        ? null
                        : Border.all(color: Colors.grey.withOpacity(0.2)),
                  ),
                  child: Stack(
                    children: [
                      // Hijri Date (Center)
                      Center(
                        child: Text(
                          '$day',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontWeight: isToday
                                ? FontWeight.bold
                                : FontWeight.bold,
                            fontSize: 18,
                            color: isToday
                                ? Colors.white
                                : theme.textTheme.bodyLarge?.color,
                          ),
                        ),
                      ),
                      // Gregorian Date (Bottom Right or Bottom Center)
                      Positioned(
                        bottom: 0,
                        right: 4,
                        left: 4,
                        child: Text(
                          _getGregorianDayString(day),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 10,
                            color: isToday
                                ? Colors.white.withOpacity(0.8)
                                : theme.textTheme.bodySmall?.color?.withOpacity(
                                    0.6,
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  bool _isToday(int day) {
    final now = HijriCalendar.now();
    return now.hYear == _selectedDate.hYear &&
        now.hMonth == _selectedDate.hMonth &&
        now.hDay == day;
  }

  Widget _buildWeekDaysHeader(bool isArabic, ThemeData theme) {
    final enDays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final arDays = [
      'الأحد',
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
    ];
    final days = isArabic ? arDays : enDays;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days
          .map(
            (day) => Expanded(
              child: Center(
                child: Text(
                  day,
                  style: TextStyle(
                    fontFamily: isArabic ? 'Amiri' : 'Inter',
                    fontWeight: FontWeight.bold,
                    color: AppConstants.secondaryGold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  String _getGregorianDayString(int hijriDay) {
    final tempHijri = HijriCalendar()
      ..hYear = _selectedDate.hYear
      ..hMonth = _selectedDate.hMonth
      ..hDay = hijriDay;

    final gDate = tempHijri.hijriToGregorian(
      tempHijri.hYear,
      tempHijri.hMonth,
      tempHijri.hDay,
    );
    return '${gDate.day}/${gDate.month}';
  }
}
