# Tasks: Prayer Times Home Screen Widget

**Input**: Design documents from `/specs/010-prayer-times-widget/`
**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/widget-data-bridge.yaml

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (e.g., US1, US2, US3)
- Include exact file paths in descriptions

---

## Phase 1: Setup (Flutter Data Bridge)

**Purpose**: Extend Flutter layer to write widget-required data to native storage

- [x] T001 Add `flutter.prayer_enabled` boolean write to `StorageService.savePrayerSettings()` in `lib/services/storage_service.dart` — write `_nativePrefs!.setBool('prayer_enabled', settings.enabled)` after saving prayer settings JSON
- [x] T002 [P] Add `syncWidgetData` method channel call to `PrayerService.syncPrayerTimesToNative()` in `lib/services/prayer_service.dart` — after existing native sync, invoke `com.ahmed.app/prayer` → `syncWidgetData` with fajr/dhuhr/asr/maghrib/isha timestamps, language, and enabled flag
- [x] T003 [P] Add `refreshPrayerWidget` method call to `PrayerServiceHelper.updatePrayerSettings()` in `lib/services/prayer_service_helper.dart` — invoke `com.ahmed.app/prayer` → `refreshPrayerWidget` after sync completes so the widget updates immediately

**Checkpoint**: Flutter now writes all data the widget needs and can signal native to refresh

---

## Phase 2: Foundational (Native Widget Scaffolding)

**Purpose**: Register empty but compilable widget on both platforms — widget appears in picker but shows placeholder content

**⚠️ CRITICAL**: No user story work can begin until this phase is complete

### Android Scaffolding

- [x] T004 Add widget-related preference key constants to `android/app/src/main/kotlin/com/ahmed/hisn/Constants.kt` — add `PRAYER_ENABLED = "flutter.prayer_enabled"` inside `PrefKeys` object
- [x] T005 [P] Create small widget XML layout `android/app/src/main/res/layout/widget_prayer_times_small.xml` — LinearLayout with 5 rows (prayer name + time), placeholder text, system-adaptive background (`?android:attr/colorBackground`)
- [x] T006 [P] Create medium widget XML layout `android/app/src/main/res/layout/widget_prayer_times_medium.xml` — extends small layout with header row for Hijri date and a countdown text below the next prayer
- [x] T007 [P] Create small widget metadata `android/app/src/main/res/xml/prayer_times_widget_small_info.xml` — `minWidth=110dp`, `minHeight=110dp`, `updatePeriodMillis=1800000`, `previewLayout`, `widgetCategory=home_screen`
- [x] T008 [P] Create medium widget metadata `android/app/src/main/res/xml/prayer_times_widget_medium_info.xml` — `minWidth=250dp`, `minHeight=110dp`, `updatePeriodMillis=1800000`, `previewLayout`, `widgetCategory=home_screen`
- [x] T009 Create `PrayerTimesWidgetProvider.kt` in `android/app/src/main/kotlin/com/ahmed/hisn/` — extend `AppWidgetProvider`, implement `onUpdate` (placeholder RemoteViews), `onEnabled`, `onDisabled`; handle both small and medium via separate provider subclasses or widget info check
- [x] T010 Register widget providers and receivers in `android/app/src/main/AndroidManifest.xml` — add `<receiver>` entries for small and medium providers with `APPWIDGET_UPDATE` intent filter and `<meta-data>` pointing to widget info XMLs
- [x] T011 Handle `refreshPrayerWidget` and `syncWidgetData` method channels in `android/app/src/main/kotlin/com/ahmed/hisn/MainActivity.kt` — add cases in the existing prayer channel handler; `refreshPrayerWidget` sends `APPWIDGET_UPDATE` broadcast; `syncWidgetData` is a no-op on Android (data already in SharedPreferences)

### iOS Scaffolding

- [x] T012 [P] Add `writePrayerWidgetData()` and `readPrayerWidgetData()` to `ios/Runner/AppGroupManager.swift` — write/read `widget_prayer_fajr` through `widget_prayer_isha`, `widget_prayer_language`, `widget_prayer_enabled` to App Group UserDefaults
- [x] T013 Create WidgetKit extension target `ios/PrayerTimesWidget/` — add new Widget Extension target in Xcode with `PrayerTimesWidgetBundle.swift`, `Info.plist`, and App Group entitlement (`group.com.ahmed.hisn`)
- [x] T014 Create `PrayerTimesWidget.swift` in `ios/PrayerTimesWidget/` — implement `TimelineProvider` with `placeholder`, `getSnapshot`, `getTimeline` returning placeholder entries; define `PrayerTimesEntry` conforming to `TimelineEntry`
- [x] T015 [P] Create placeholder `PrayerTimesSmallView.swift` in `ios/PrayerTimesWidget/` — SwiftUI view with 5 hardcoded prayer name/time rows
- [x] T016 [P] Create placeholder `PrayerTimesMediumView.swift` in `ios/PrayerTimesWidget/` — SwiftUI view extending small with Hijri date header and countdown text
- [x] T017 Handle `syncWidgetData` and `refreshPrayerWidget` method channels in `ios/Runner/AppDelegate.swift` — add cases in prayer channel handler; `syncWidgetData` calls `AppGroupManager.writePrayerWidgetData()`; `refreshPrayerWidget` calls `WidgetCenter.shared.reloadAllTimelines()`

**Checkpoint**: Both widgets appear in the platform picker and show placeholder content. Compiles and installs cleanly.

---

## Phase 3: User Story 1 — Core Widget Display (Priority: P1) 🎯 MVP

**Goal**: Widget displays all 5 prayer times with correct values, next-prayer highlight, Hijri date (medium), and countdown (medium)

**Independent Test**: Add widget to home screen → verify all 5 times match in-app values; next prayer is highlighted; medium widget shows Hijri date and countdown

### Android Implementation

- [x] T018 [P] [US1] Create `PrayerTimesWidgetUtils.kt` in `android/app/src/main/kotlin/com/ahmed/hisn/` — helper functions: `readPrayerTimesFromPrefs(prefs)` returns map of 5 timestamps; `getNextPrayer(times)` returns which prayer is next; `formatTime(ms, locale)` returns "5:23 AM"/"٥:٢٣ ص"; `getHijriDateString(locale)` using `HijrahDate.now()` (API 26+ with fallback); `getCountdown(nextPrayerMs)` returns "Xh Ym" string
- [x] T019 [US1] Implement `onUpdate` in `PrayerTimesWidgetProvider.kt` — read prayer times via `PrayerTimesWidgetUtils`, populate RemoteViews for each prayer row (name + time), highlight next prayer row with accent color, set Hijri date and countdown for medium variant
- [x] T020 [US1] Add AlarmManager scheduling in `PrayerTimesWidgetProvider.onEnabled()` in `android/app/src/main/kotlin/com/ahmed/hisn/PrayerTimesWidgetProvider.kt` — schedule repeating alarm every 60 seconds that triggers widget update; cancel in `onDisabled()` when no widgets remain
- [x] T021 [US1] Update small widget XML layout `android/app/src/main/res/layout/widget_prayer_times_small.xml` — replace placeholder text IDs with proper view IDs for each prayer row that `onUpdate` populates; add light/dark theme support via `?android:attr/` color references
- [x] T022 [US1] Update medium widget XML layout `android/app/src/main/res/layout/widget_prayer_times_medium.xml` — add view IDs for Hijri date header and countdown text; ensure consistent styling with small variant; add light/dark support

### iOS Implementation

- [x] T023 [P] [US1] Implement data reading in `PrayerTimesWidget.swift` — `PrayerTimesEntry` stores 5 prayer `Date` values, `nextPrayer` enum, `countdown` string, `hijriDate` string, `isConfigured` bool; `TimelineProvider.getTimeline` reads from App Group, computes next prayer, generates per-minute entries (capped at 60), uses `.atEnd` reload policy
- [x] T024 [US1] Implement `PrayerTimesSmallView.swift` — SwiftUI view reading from `PrayerTimesEntry`; 5 rows with prayer name + time; highlight next prayer with accent color; adapt to `@Environment(\.colorScheme)` for light/dark
- [x] T025 [US1] Implement `PrayerTimesMediumView.swift` — extend small view layout with Hijri date header (computed via `Calendar(identifier: .islamicUmmAlQura)`) and countdown text ("Xh Ym") for next prayer; light/dark adaptive

**Checkpoint**: Widget shows correct prayer times, highlights next prayer, medium shows Hijri date + countdown. This is the MVP.

---

## Phase 4: User Story 2 — Settings Change Refresh (Priority: P2)

**Goal**: When user changes prayer settings (location, method, madhab), widget updates immediately

**Independent Test**: Change calculation method in settings → return to home screen → widget shows new times within seconds

- [x] T026 [US2] Wire `refreshPrayerWidget` call into `PrayerServiceHelper.updatePrayerSettings()` in `lib/services/prayer_service_helper.dart` — after `syncPrayerTimesToNative()` and `startPrayerScheduler()` complete, call the `refreshPrayerWidget` method channel to trigger immediate native widget refresh
- [x] T027 [US2] Wire `syncWidgetData` call into `PrayerService.syncPrayerTimesToNative()` in `lib/services/prayer_service.dart` — after writing prayer times to native prefs, call `syncWidgetData` with current timestamps, language, and enabled flag (iOS needs this to update App Group)
- [x] T028 [US2] Verify Android `refreshPrayerWidget` handler in `MainActivity.kt` sends `APPWIDGET_UPDATE` broadcast to both small and medium widget providers
- [x] T029 [US2] Verify iOS `refreshPrayerWidget` handler in `AppDelegate.swift` calls `WidgetCenter.shared.reloadAllTimelines()` after App Group write

**Checkpoint**: Settings changes immediately reflected in widget on both platforms

---

## Phase 5: User Story 3 — Bilingual Display (Priority: P2)

**Goal**: Widget shows Arabic prayer names with RTL layout when app language is Arabic; English with LTR when English

**Independent Test**: Switch app language to Arabic → widget shows الفجر، الظهر، العصر، المغرب، العشاء with RTL; switch to English → Fajr, Dhuhr, etc. with LTR

### Android

- [x] T030 [P] [US3] Add bilingual prayer name mapping to `PrayerTimesWidgetUtils.kt` — `getPrayerName(prayer, language)` returns Arabic or English name based on `flutter.app_language` preference; add RTL layout direction flag
- [x] T031 [US3] Update `PrayerTimesWidgetProvider.onUpdate()` to read `flutter.app_language` and apply correct prayer names; set `RemoteViews.setInt(layoutId, "setLayoutDirection", LAYOUT_DIRECTION_RTL)` when Arabic

### iOS

- [x] T032 [P] [US3] Add bilingual prayer name mapping to `PrayerTimesWidget.swift` — `PrayerTimesEntry` includes `language` field; prayer name arrays for Arabic and English
- [x] T033 [US3] Update `PrayerTimesSmallView.swift` and `PrayerTimesMediumView.swift` to use language from entry, apply `.environment(\.layoutDirection, .rightToLeft)` when Arabic, use Arabic prayer names

**Checkpoint**: Widget correctly displays bilingual content and respects layout direction

---

## Phase 6: User Story 4 — Tap to Open App (Priority: P3)

**Goal**: Tapping anywhere on the widget opens the Hisn app

**Independent Test**: Tap widget → app launches to home screen

- [x] T034 [US4] Add tap intent to Android `PrayerTimesWidgetProvider.onUpdate()` in `PrayerTimesWidgetProvider.kt` — create `PendingIntent` for `MainActivity` launch, apply to root layout via `RemoteViews.setOnClickPendingIntent()`
- [x] T035 [US4] Add tap URL/deeplink to iOS widget views in `PrayerTimesSmallView.swift` and `PrayerTimesMediumView.swift` — wrap body in `Link(destination: URL("hisn://home")!)` or use `.widgetURL(URL("hisn://home")!)`; register URL scheme in main app `Info.plist` if not present

**Checkpoint**: Tapping widget opens app on both platforms

---

## Phase 7: Polish & Edge Cases

**Purpose**: Handle unconfigured state, edge cases, and final validation

- [x] T036 [P] Add UNCONFIGURED state to Android widget — in `PrayerTimesWidgetProvider.onUpdate()`, check `flutter.prayer_enabled` and timestamp validity; if unconfigured, show "Open Hisn to set up prayer times" message with tap-to-open intent
- [x] T037 [P] Add UNCONFIGURED state to iOS widget — in `TimelineProvider.getTimeline()`, check `widget_prayer_enabled` and timestamps; return placeholder entry with setup prompt when unconfigured; show prompt in both small and medium views
- [x] T038 Handle post-Isha edge case — in `PrayerTimesWidgetUtils.getNextPrayer()` (Android) and `TimelineProvider` (iOS), when all 5 prayers have passed, either highlight nothing or show "Fajr tomorrow" if next-day data is available
- [ ] T039 (DEFERRED - needs design assets) Add widget preview images — create `android/app/src/main/res/drawable/widget_preview_small.png` and `widget_preview_medium.png` for Android widget picker; add preview provider for iOS WidgetKit
- [ ] T040 (MANUAL) Run quickstart.md verification checklist — manually test all items in `specs/010-prayer-times-widget/quickstart.md` on both Android and iOS

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — can start immediately
- **Foundational (Phase 2)**: Depends on Phase 1 completion — BLOCKS all user stories
- **US1 (Phase 3)**: Depends on Phase 2 — core MVP
- **US2 (Phase 4)**: Depends on Phase 1 (T002, T003) + Phase 2 (T011, T017) — can run in parallel with US1 if needed
- **US3 (Phase 5)**: Depends on Phase 3 (widget must render before language can be applied)
- **US4 (Phase 6)**: Depends on Phase 2 (widget must exist before tap intent added) — can run in parallel with US1/US3
- **Polish (Phase 7)**: Depends on all user stories being complete

### User Story Dependencies

- **US1 (P1)**: Blocked by Phase 2 only. No dependency on other stories.
- **US2 (P2)**: Independent of US1 widget content. Depends on Phase 1 sync methods.
- **US3 (P2)**: Depends on US1 (needs widget views to exist before adding language logic).
- **US4 (P3)**: Independent — only needs widget views from Phase 2.

### Parallel Opportunities

Within Phase 2:
- T005, T006, T007, T008 (Android layouts/metadata) can all run in parallel
- T012, T013, T014, T015, T016 (iOS scaffolding) can all run in parallel
- Android and iOS scaffolding tracks are fully independent

Within Phase 3:
- T018 (Android utils) and T023 (iOS data reading) can run in parallel
- T024, T025 (iOS views) can run in parallel after T023

Within Phase 5:
- T030 (Android bilingual) and T032 (iOS bilingual) can run in parallel

---

## Parallel Example: Phase 2 (Foundational)

```
# Android track (all parallel):
T005: Create widget_prayer_times_small.xml
T006: Create widget_prayer_times_medium.xml
T007: Create prayer_times_widget_small_info.xml
T008: Create prayer_times_widget_medium_info.xml

# iOS track (all parallel):
T012: Add AppGroupManager widget methods
T015: Create PrayerTimesSmallView.swift placeholder
T016: Create PrayerTimesMediumView.swift placeholder
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1: Flutter data bridge (T001–T003)
2. Complete Phase 2: Native scaffolding (T004–T017)
3. Complete Phase 3: US1 — core widget display (T018–T025)
4. **STOP and VALIDATE**: Add widget to home screen, verify 5 prayers match app, next prayer highlighted, countdown works
5. This is a shippable MVP

### Incremental Delivery

1. Phase 1 + 2 → Foundation ready
2. Phase 3 (US1) → Test → **MVP ship** (widget works with correct times)
3. Phase 4 (US2) → Settings changes refresh widget
4. Phase 5 (US3) → Arabic/English support
5. Phase 6 (US4) → Tap to open
6. Phase 7 → Polish, edge cases, preview images

---

## Notes

- [P] tasks = different files, no dependencies
- [Story] label maps task to specific user story for traceability
- Android widget uses RemoteViews (no Compose/Glance) per research.md R1
- iOS widget uses WidgetKit with App Group data bridge per research.md R2
- Hijri date computed natively per research.md R3
- Countdown updates every 60s via AlarmManager (Android) / Timeline (iOS) per research.md R4
- Commit after each task or logical group
