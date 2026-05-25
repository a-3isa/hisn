# Feature Implementation Review Prompt

## Overview
Review the following feature implementations to ensure they work correctly and are properly integrated:

## Features to Review

### 1. Overlay Checkboxes for Missed Prayers and Daily Checks

**Location:** `android/app/src/main/kotlin/com/ahmed/hisn/OverlayService.kt`

**Expected Behavior:**
- When overlay is shown, it should display checkboxes for:
  - Missed prayers (shown as soon as adhan time is reached, not after prayer time passes)
  - Morning adhkar (only shown during Fajr → Dhuhr time window)
  - Evening adhkar (only shown during Asr → Maghrib time window)

**Review Checklist:**
- [ ] Prayer checkboxes appear as soon as adhan time is reached (now >= adhanTime), not after prayer time passes
- [ ] Prayer checkboxes remain visible until marked complete (even hours after adhan time)
- [ ] Checkboxes appear for morning adhkar only during morning time window (Fajr to Dhuhr)
- [ ] Checkboxes appear for evening adhkar only during evening time window (Asr to Maghrib)
- [ ] Checkboxes don't appear outside their respective time windows
- [ ] When checkbox is checked, it marks the item as completed in SharedPreferences
- [ ] Checked checkboxes show strikethrough text and dimmed color
- [ ] Completion is saved with correct key format: `flutter.daily_check_completed_YYYY-MM-DD_morning_adhkar` or `flutter.daily_check_completed_YYYY-MM-DD_evening_adhkar`

**Key Code Sections to Review:**
1. `HesnMonitorService.checkForIncompletePrayers()` - Lines 785-838: How missed prayers are detected (uses `now >= adhanTime` not `now > adhanTime`)
2. `onStartCommand()` - Lines 224-267: How missed prayers/daily checks are parsed from intent
3. `renderOverlayContent()` - Lines 1101-1180: How checkboxes are filtered and rendered
4. Checkbox `setOnCheckedChangeListener` - Lines 1267-1281: How completion is saved

**Debug Logs to Check:**
- `"Checking prayers with adhan reached: X prayers, now=..."` - Shows how many prayers have adhan time reached
- `"Prayer X: adhanTime=..., now=..., completed=..."` - Shows each prayer's status
- `"Added missed prayer: X (adhan time reached but not completed)"` - Confirms prayer is added when adhan time reached
- `"Total missed prayers: X"` - Final count of missed prayers
- `"Received X missed prayers"` - Should show count > 0 if prayers have adhan time reached
- `"Received X missing daily checks"` - Should show count > 0 if checks are incomplete
- `"[renderOverlayContent] Total checkItems after filtering: X"` - Should be > 0 to show checkboxes
- `"[renderOverlayContent] Time windows: morning=X, evening=Y"` - Verify time window detection
- `"[Checkbox] Marking as complete: key=..."` - Verify completion is being saved

---

### 2. Completion Badge on Adhkar Screen

**Location:** `lib/screens/adhkar_screen.dart`

**Expected Behavior:**
- Morning adhkar card (category ID 1) shows a green checkmark badge when completed for today
- Evening adhkar card (category ID 2) shows a green checkmark badge when completed for today
- Badge appears in top-right corner of the card
- Badge updates when:
  - User marks complete from overlay
  - User marks complete from detail screen
  - App resumes (in case overlay updated it)

**Review Checklist:**
- [ ] Badge appears on morning adhkar card when completed
- [ ] Badge appears on evening adhkar card when completed
- [ ] Badge disappears when not completed
- [ ] Badge updates immediately after marking complete from detail screen
- [ ] Badge updates when app resumes (if marked complete from overlay)
- [ ] Badge only appears on categories 1 and 2 (not other categories)

**Key Code Sections to Review:**
1. `_checkCompletionStatus()` - Lines 142-171: How completion status is read from SharedPreferences
2. `_buildCategoryCard()` - Lines 325-340: How badge is conditionally rendered
3. `_navigateToCategory()` - Lines 383-392: How completion status refreshes after navigation
4. `didChangeAppLifecycleState()` - Lines 50-57: How completion status refreshes on app resume

**Debug Logs to Check:**
- `"[AdhkarScreen] Checking morning key: ... -> true/false"` - Verify key format and value
- `"[AdhkarScreen] Checking evening key: ... -> true/false"` - Verify key format and value
- `"[AdhkarScreen] Completion status updated: morning=X, evening=Y"` - Verify state update
- `"[AdhkarScreen] Category X completion status: Y"` - Verify badge rendering decision

---

### 3. Syncing Between Overlay and Adhkar Screen

**Expected Behavior:**
- When user checks a checkbox in overlay, the completion is saved to SharedPreferences
- When user views adhkar screen, it reads the same SharedPreferences and shows badge
- Both use the same key format (with "flutter." prefix handled automatically by plugin)

**Review Checklist:**
- [ ] Overlay writes to SharedPreferences file: `FlutterSharedPreferences`
- [ ] Overlay uses key format: `flutter.daily_check_completed_YYYY-MM-DD_morning_adhkar`
- [ ] Adhkar screen reads from same SharedPreferences file
- [ ] Adhkar screen uses key format: `daily_check_completed_YYYY-MM-DD_morning_adhkar` (plugin adds "flutter." prefix)
- [ ] Adhkar screen calls `prefs.reload()` before reading to get latest values
- [ ] Completion status syncs correctly between overlay and screen

**Key Code Sections to Review:**
1. OverlayService.kt - Line 1279: `Constants.DailyCheckKeys.getCompletedKey(today, itemName)`
2. OverlayService.kt - Line 1275: `prefs.edit().putBoolean(completedKey, true).apply()`
3. adhkar_screen.dart - Line 146: `await prefs.reload()` - Critical for syncing
4. adhkar_screen.dart - Lines 155, 159: Key format matches overlay (without flutter. prefix)

**SharedPreferences Key Format:**
- **Overlay writes:** `"flutter.daily_check_completed_2025-02-19_morning_adhkar"`
- **Flutter reads:** `"daily_check_completed_2025-02-19_morning_adhkar"` (plugin automatically adds "flutter." prefix when reading)

---

### 4. Time-Based Filtering for Adhkar Checks

**Expected Behavior:**
- Morning adhkar checkbox only appears between Fajr and Dhuhr prayer times
- Evening adhkar checkbox only appears between Asr and Maghrib prayer times
- Filtering happens in overlay rendering, not in HesnMonitorService

**Review Checklist:**
- [ ] Morning adhkar checkbox appears only during Fajr → Dhuhr window
- [ ] Evening adhkar checkbox appears only during Asr → Maghrib window
- [ ] Checkboxes don't appear outside their time windows
- [ ] Prayer times are correctly read from SharedPreferences
- [ ] Time window calculation is correct (now >= start && now < end)

**Key Code Sections to Review:**
1. OverlayService.kt - Lines 1154-1161: Time window calculation
2. OverlayService.kt - Lines 1167-1179: Filtering logic for adhkar checks
3. HesnMonitorService.kt - Lines 840-877: How incomplete checks are detected (also uses time windows)

**Time Window Logic:**
```kotlin
val inMorningWindow = fajr > 0L && dhuhr > 0L && now >= fajr && now < dhuhr
val inEveningWindow = asr > 0L && maghrib > 0L && now >= asr && now < maghrib
```

---

## Testing Scenarios

### Scenario 1: Missed Prayer Checkbox (After Adhan Time)
1. Set prayer times for today (e.g., Fajr at 5:00 AM)
2. Wait for adhan time to be reached (e.g., current time is 5:00 AM or later)
3. Don't mark the prayer as complete
4. Open a blocked app to trigger overlay
5. **Expected:** Checkbox for prayer appears immediately when adhan time is reached (not after prayer time passes)
6. Check the checkbox
7. **Expected:** Checkbox shows strikethrough, completion saved
8. **Expected:** Checkbox disappears from future overlays (until next day)

### Scenario 2: Morning Adhkar Checkbox (During Morning Window)
1. Set prayer times (Fajr and Dhuhr)
2. Ensure current time is between Fajr and Dhuhr
3. Don't mark morning adhkar as complete
4. Open a blocked app to trigger overlay
5. **Expected:** Morning adhkar checkbox appears
6. Check the checkbox
7. **Expected:** Completion saved, badge appears on adhkar screen

### Scenario 3: Morning Adhkar Checkbox (Outside Morning Window)
1. Set prayer times
2. Ensure current time is NOT between Fajr and Dhuhr (e.g., afternoon)
3. Don't mark morning adhkar as complete
4. Open a blocked app to trigger overlay
5. **Expected:** Morning adhkar checkbox does NOT appear (even if incomplete)

### Scenario 4: Evening Adhkar Checkbox (During Evening Window)
1. Set prayer times (Asr and Maghrib)
2. Ensure current time is between Asr and Maghrib
3. Don't mark evening adhkar as complete
4. Open a blocked app to trigger overlay
5. **Expected:** Evening adhkar checkbox appears
6. Check the checkbox
7. **Expected:** Completion saved, badge appears on adhkar screen

### Scenario 5: Completion Badge Sync
1. Mark morning adhkar complete from overlay
2. Navigate to adhkar screen
3. **Expected:** Green checkmark badge appears on morning adhkar card
4. Mark evening adhkar complete from detail screen
5. Return to adhkar screen
6. **Expected:** Green checkmark badge appears on evening adhkar card

### Scenario 6: App Resume Sync
1. Mark morning adhkar complete from overlay
2. Minimize app
3. Resume app
4. Navigate to adhkar screen
5. **Expected:** Badge appears (completion status refreshed on resume)

---

## Common Issues to Check

### Issue 1: Checkboxes Not Appearing
**Possible Causes:**
- Lists are empty (no missed prayers/checks detected)
- Adhan time hasn't been reached yet (for prayers)
- Time window filtering is excluding all checks
- Condition check `checkItems.isNotEmpty()` is failing
- Rendering code not being reached

**Debug Steps:**
1. Check logcat for: `"Checking prayers with adhan reached: X prayers"` - Verify prayers are detected
2. Check logcat for: `"Prayer X: adhanTime=..., now=..., completed=..."` - Verify timing logic
3. Check logcat for: `"Received X missed prayers"` and `"Received X missing daily checks"`
4. Check logcat for: `"[renderOverlayContent] Total checkItems after filtering: X"`
5. Verify prayer times are set correctly in SharedPreferences
6. Verify current time is >= adhan time (for prayers) or within time windows (for adhkar)
7. Verify condition uses `now >= adhanTime` not `now > adhanTime` (should include exact moment)

### Issue 2: Badge Not Appearing
**Possible Causes:**
- Completion not being saved correctly
- Key format mismatch between overlay and screen
- SharedPreferences not reloading
- Badge rendering condition failing

**Debug Steps:**
1. Check logcat for: `"[Checkbox] Saved to SharedPreferences: ..."`
2. Check logcat for: `"[AdhkarScreen] Checking morning key: ... -> true"`
3. Verify key format matches exactly
4. Verify `prefs.reload()` is being called
5. Check logcat for: `"[AdhkarScreen] Category X completion status: true"`

### Issue 3: Completion Not Syncing
**Possible Causes:**
- Different SharedPreferences files being used
- Key format mismatch
- SharedPreferences not reloading before read
- Timing issue (reading before write completes)

**Debug Steps:**
1. Verify both use `"FlutterSharedPreferences"` file
2. Verify key formats match (with flutter. prefix handling)
3. Verify `prefs.reload()` is called before reading
4. Add delay or ensure `apply()` completes before reading

---

## Code Review Checklist

### HesnMonitorService.kt
- [ ] `checkForIncompletePrayers()` uses `now >= adhanTime` condition (not `now > adhanTime`)
- [ ] Prayer checkboxes appear as soon as adhan time is reached, not after prayer time passes
- [ ] Filters prayers where `now >= prayerTime` (adhan time reached)
- [ ] Checks completion status correctly
- [ ] Logs show "Checking prayers with adhan reached" with correct count

### OverlayService.kt
- [ ] `onStartCommand()` correctly parses `missed_prayers_json` and `missed_daily_checks_json`
- [ ] Lists are cleared before populating (no stale data)
- [ ] `renderOverlayContent()` checks `checkItems.isNotEmpty()` AFTER filtering
- [ ] Time window calculation uses correct prayer time keys
- [ ] Filtering logic correctly identifies morning/evening windows
- [ ] Checkbox `setOnCheckedChangeListener` saves with correct key format
- [ ] SharedPreferences file is `"FlutterSharedPreferences"`

### adhkar_screen.dart
- [ ] `_checkCompletionStatus()` calls `prefs.reload()` before reading
- [ ] Key format matches overlay (without flutter. prefix)
- [ ] Completion status refreshes on:
  - Category load
  - App resume
  - Return from detail screen
- [ ] Badge only renders for categories 1 and 2
- [ ] Badge condition checks `_completionStatus[category.id] ?? false`

### Constants.kt
- [ ] `DailyCheckKeys.getCompletedKey()` returns: `"flutter.daily_check_completed_${date}_${checkName.lowercase()}"`
- [ ] `MORNING_ADHKAR` = `"morning_adhkar"`
- [ ] `EVENING_ADHKAR` = `"evening_adhkar"`

### HesnMonitorService.kt
- [ ] `checkForIncompleteMorningEveningChecks()` uses same time window logic
- [ ] Only adds checks if in appropriate time window
- [ ] Passes checks to overlay via `missed_daily_checks_json` intent extra

---

## Verification Commands

### Check Logcat for Overlay:
```bash
adb logcat | grep -E "(OverlayService|missed|daily_check|Checkbox)"
```

### Check Logcat for Adhkar Screen:
```bash
adb logcat | grep -E "(AdhkarScreen|completion|daily_check)"
```

### Check SharedPreferences Directly:
```bash
adb shell run-as com.ahmed.hisn cat /data/data/com.ahmed.hisn/shared_prefs/FlutterSharedPreferences.xml | grep daily_check
```

---

## Expected Log Output

### When Overlay Shows with Missed Items:
```
[HesnMonitorService] Checking prayers with adhan reached: 2 prayers, now=1737360000000
[HesnMonitorService] Prayer Fajr: adhanTime=1737345600000, now=1737360000000, completed=false
[HesnMonitorService] Added missed prayer: Fajr (adhan time reached but not completed)
[HesnMonitorService] Prayer Dhuhr: adhanTime=1737363600000, now=1737360000000, completed=false
[HesnMonitorService] Added missed prayer: Dhuhr (adhan time reached but not completed)
[HesnMonitorService] Total missed prayers: 2
[HesnMonitorService] Attached 2 missed prayers
[OverlayService] Received 2 missed prayers
[OverlayService] Received 1 missing daily checks
[OverlayService] [renderOverlayContent] Checking missed items: prayers=2, dailyChecks=1
[OverlayService] [renderOverlayContent] Time windows: morning=true, evening=false
[OverlayService] [renderOverlayContent] Adding adhkar check: morning_adhkar (in time window)
[OverlayService] [renderOverlayContent] Total checkItems after filtering: 3
[OverlayService] [renderOverlayContent] Rendering missed prayers/daily checks section with 3 items
[OverlayService] [renderOverlayContent] Creating 3 checkboxes
```

### When Checkbox is Checked:
```
[OverlayService] [Checkbox] Marking as complete: key=flutter.daily_check_completed_2025-02-19_morning_adhkar, item=morning_adhkar, isPrayer=false
[OverlayService] [Checkbox] Saved to SharedPreferences: flutter.daily_check_completed_2025-02-19_morning_adhkar = true
```

### When Adhkar Screen Checks Status:
```
[AdhkarScreen] Checking morning key: daily_check_completed_2025-02-19_morning_adhkar -> true
[AdhkarScreen] Checking evening key: daily_check_completed_2025-02-19_evening_adhkar -> false
[AdhkarScreen] Completion status updated: morning=true, evening=false
[AdhkarScreen] Category 1 completion status: true
```

---

## Review Questions

1. Are prayer checkboxes appearing as soon as adhan time is reached (not after prayer time passes)?
2. Do prayer checkboxes remain visible until marked complete (even hours after adhan)?
3. Are all checkboxes appearing when expected?
4. Is time-based filtering working correctly for adhkar checks?
5. Is completion being saved correctly?
6. Is the badge appearing on the adhkar screen?
7. Is syncing working between overlay and screen?
8. Are there any edge cases not handled?
9. Are debug logs providing enough information?
10. Is the user experience smooth and intuitive?

## Important Notes

### Prayer Checkbox Timing
- **Critical:** Prayer checkboxes should appear as soon as the adhan time is reached (`now >= adhanTime`)
- **Not:** After the prayer time window has passed
- **Example:** If Fajr adhan is at 5:00 AM, checkbox should appear at 5:00 AM (or any time after), not wait until 6:00 AM
- **Persistence:** Checkbox remains visible until user marks it complete, regardless of how much time has passed

### Adhkar Checkbox Timing
- Morning adhkar: Only appears during Fajr → Dhuhr window
- Evening adhkar: Only appears during Asr → Maghrib window
- These are time-window restricted (unlike prayers which appear once adhan time is reached)

---

## Next Steps After Review

1. Test all scenarios listed above
2. Check logcat output matches expected logs
3. Verify SharedPreferences keys are correct
4. Test edge cases (no prayer times, outside windows, etc.)
5. Verify UI/UX is intuitive
6. Check for any performance issues
7. Ensure error handling is robust
