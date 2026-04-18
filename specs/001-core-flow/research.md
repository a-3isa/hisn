# Research: Core Flows (001-core-flow)

**Branch**: `001-core-flow` | **Date**: 2025-02-14

## Architecture Decisions (User Clarifications)

### 1. State Management

**Decision**: Riverpod 3.x (replacing GetX)

**Rationale**: Riverpod is the top choice for Flutter 2024–2025: compile-time safety, no widget-tree dependency, built-in persistence support, modular architecture. GetX is not recommended for new projects due to maintenance crisis and single-maintainer risk. Hisn already uses GetX; migration to Riverpod improves long-term maintainability.

**Alternatives considered**:
- GetX (current): Fast prototyping but technical debt and maintenance risk
- Provider: Lightweight but recommended for legacy; Riverpod supersedes
- BLoC: Enterprise-grade but heavier boilerplate; overkill for this scale
- Signals: Emerging option; Riverpod more established

---

### 2. Dependency Injection

**Decision**: get_it + injectable (code generation)

**Rationale**: get_it is the standard service locator for Flutter; injectable adds compile-time registration and lifecycle control (singleton, lazySingleton). Enables clean unit testing (override dependencies), environment-specific injection, and minimal boilerplate. Integrates well with Riverpod.

**Alternatives considered**:
- Manual singletons: Harder to test and replace
- Riverpod-only: Riverpod can act as DI; get_it separates service layer from UI layer for clearer boundaries
- Provider: get_it + injectable preferred for non-UI service injection

---

### 3. Single Storage (Persistence Consolidation)

**Decision**: SharedPreferences only for app state; remove Hive; retain sqflite for Quran content in quran_library

**Rationale**: User prefers one persistence layer to reduce app size. SharedPreferences is accessible by both Flutter and native (same FlutterSharedPreferences file). Native overlay/notification must read progress and scheduled content when Flutter may be backgrounded—SharedPreferences allows this. Migrate Hive data (settings, bookmarks, indices) to SharedPreferences (JSON for complex types). sqflite remains only for Quran DB (read-only content in quran_library package); not app state.

**Alternatives considered**:
- Hive only: Native cannot read Hive (Dart-native format)
- SQLite for app state: Possible (both can use SQLite) but SharedPreferences is simpler for key-value; already proven for bridge
- Keep Hive + SharedPreferences: Increases app size; user requested single layer

---

### 4. Flutter ↔ Native Android Communication

**Decision**: SharedPreferences (same prefs file; both read/write)

**Rationale**: SharedPreferences uses FlutterSharedPreferences on Android; native Kotlin reads the same file via context.getSharedPreferences("FlutterSharedPreferences", MODE_PRIVATE). No platform channels needed for state sync. Overlay runs when Flutter may be killed—native must read storage directly. SharedPreferences enables instant read without Flutter.

**Alternatives considered**:
- Platform channels: Requires Flutter to be running; overlay shows when app backgrounded
- MethodChannel for native→Flutter: Async; adds latency
- Native-owned storage: Would invert source of truth; current design keeps Flutter as owner

---

### 5. Migration Strategy

**Decision**: Phased rollout with feature flags

**Rationale**: User-specified. Gradual migration reduces risk. Feature flags allow toggling new architecture (Riverpod, SharedPreferences) per screen or flow. Enables A/B testing and quick rollback.

**Alternatives considered**:
- Big-bang refactor: Higher risk
- No flags: Harder to revert

---

### 6. Code Organization

**Decision**: Keep layer-first (services/, screens/, models/, widgets/)

**Rationale**: User-specified. Matches current structure. Clear separation of concerns. Add providers/ for Riverpod and injection.dart for get_it.

---

### 7. Dart vs Native Logic Split

**Decision**: Dart-only business logic; native handles platform APIs only

**Rationale**: User-specified. All domain logic (progress, scheduling, content selection) in Dart. Native (Kotlin/Swift) only: overlay UI, notification display, app monitoring, system APIs. Eliminates duplicate logic between Dart and Kotlin; single source of truth in Dart.

**Alternatives considered**:
- Duplicate logic in native: Causes drift; harder to maintain
- Native-owned logic: Flutter becomes thin client; overlay needs logic when Flutter not running—requires either duplication or channel calls (latency)

---

## 8. Chunk-Based Quran Progress

**Decision**: Progress tracks chunks (multi-verse segments), not individual verses. Global 0-based linear index (0–6235) for 6236 verses.

**Rationale**: Reduces sync frequency, aligns with overlay/notification display units, and simplifies pre-scheduling. Chunk boundaries follow natural reading segments (e.g., 3–5 verses).

**Alternatives considered**:
- Per-verse granularity: More precise but higher sync load and UI churn
- Page-based: Coarser; doesn’t align with overlay content (often partial page)

---

## 2. Flutter ↔ Native Sync Strategy

**Decision**: SharedPreferences for bidirectional sync; structured JSON events for progress and scheduled content. Flutter writes `last_displayed_index`, `prefetch_index`, `scheduled_content`; native reads for overlay/notification display.

**Rationale**: Already used for scheduled content (`flutter.scheduled_content`). SharedPreferences is accessible from both Flutter and Android Kotlin; iOS uses UserDefaults or equivalent. No new protocols.

**Alternatives considered**:
- Platform channels: Extra boilerplate; SharedPreferences is sufficient for small state
- Native-owned storage: Would require Flutter to read via channels; current design keeps Flutter as source of truth

---

## 3. Content Pre-Scheduling

**Decision**: Next content is pre-scheduled before display. 50/50 mix of Quran (sequential from `prefetch_index`) and Adhkar (time-based). ContentScheduler writes to SharedPreferences; native ContentManager reads for instant overlay display.

**Rationale**: Spec requires instant overlay; pre-scheduling avoids async delay. 50/50 balances Quran continuity with variety (Adhkar).

**Alternatives considered**:
- On-demand fetch: Would introduce latency
- Pure Quran sequential: Less variety; spec explicitly requires Adhkar mix

---

## 4. Service Communication (Event Bus)

**Decision**: Services communicate via publish/subscribe events, not shared mutable state. No shared state between app monitor, prayer scheduler, content scheduler, and overlay/notification handlers.

**Rationale**: Spec mandates event bus; matches current service boundaries. Reduces coupling and simplifies testing.

**Alternatives considered**:
- Shared state/global singleton: Increases coupling; spec forbids it

---

## 5. Platform Differences (Android vs iOS)

**Decision**: Android uses intervention overlays when blocked apps opened; iOS uses content notifications at time intervals. Shared logic: progress state, content scheduling, chunk selection. Platform-specific: overlay UI (Android), notification scheduling (iOS).

**Rationale**: iOS does not support overlay interception for third-party apps; Android does. Both share the same progress model.

**Alternatives considered**:
- Unified overlay on iOS: Not possible for third-party apps
- Different progress models: Would cause drift; spec requires single source of truth

---

## 6. Progress Update Latency (<100ms)

**Decision**: Use synchronous SharedPreferences writes for progress updates; avoid heavy async chains. UI observes progress via Riverpod providers; updates on write.

**Rationale**: Spec requires progress updates in <100ms. SharedPreferences sync writes are fast; async chains can add delay.

**Alternatives considered**:
- Async persistence: Risk of >100ms under load
- Deferred batching: Could violate consistency guarantees
