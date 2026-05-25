# Implementation Plan: FCM Revive Reliability

**Branch**: `001-fcm-revive-reliability` | **Date**: 2026-02-23 | **Spec**: [spec.md](D:/hisn/specs/001-fcm-revive-reliability/spec.md)
**Input**: Feature specification from `D:/hisn/specs/001-fcm-revive-reliability/spec.md`

## Summary

Implement a resilient revive pipeline that uses dual trigger signals (FCM/provider and app-level delivery-failure thresholds), activates recovery with anti-flap controls, retries eligible notifications with strict deduplication, preserves auditable delivery history, and supports safe operator replay for unresolved failures.

## Technical Context

**Language/Version**: Dart 3.10.4 (Flutter), Kotlin (Android), TypeScript 4.9 (Firebase Functions, Node 20)  
**Primary Dependencies**: firebase_messaging, firebase_core, connectivity_plus, shared_preferences, firebase-functions, firebase-admin  
**Storage**: Device SharedPreferences (runtime health flags), Firestore (delivery records, incidents, replay jobs), Cloud Logging (operational telemetry)  
**Testing**: flutter_test, Android service/instrumentation tests, Firebase Emulator integration tests for functions APIs  
**Target Platform**: Android/iOS app clients + Firebase serverless backend  
**Project Type**: Mobile app + serverless API  
**Performance Goals**: Meet SC-001..SC-006 (99.5% <=2m normal critical delivery, 98% <=10m single-route outage, recovery entry <=1m, duplicate rate <0.1%, backlog recovery <=60m)  
**Constraints**: Revive mode enters when either signal remains active for 30s; app-level failure threshold is 3 consecutive failures in 5 minutes from Android and iOS signal sources; retry cadence is 15s, 60s, 180s, 600s, then every 15m up to 24 attempts; replay supports bulk and single-recipient selection for valid non-delivered recipients (max 5000 targets/job); strict dedupe across retry/failover/replay  
**Scale/Scope**: Initial rollout for revive-eligible categories with critical always included; expected tens of thousands of active recipients and burst outage recovery batches up to 5,000 recipients per replay job

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

Constitution source: `D:/hisn/.specify/memory/constitution.md` (Version 1.0.0, ratified 2026-02-23).

### Pre-Phase 0 Gates

- Gate 1 (I. Specification-First Delivery): Requirements, plan constraints, and task decomposition are traceable -> PASS
- Gate 2 (II. Reliability and Safety for Background Recovery): Trigger conditions, bounded retry policy, dedupe, expiry, and terminal failure behavior are defined -> PASS
- Gate 3 (III. Security and Operator Control): Replay authorization and audit obligations are defined -> PASS
- Gate 4 (IV. Observability and Measurable Outcomes): SLO-linked metrics and reporting requirements are defined -> PASS
- Gate 5 (V. Cross-Platform Consistency): Android+iOS trigger signal coverage is included in implementation scope -> PASS

### Post-Phase 1 Re-check

- Gate 1 (I): Design artifacts map every functional requirement to data model/contracts/tasks -> PASS
- Gate 2 (II, III): Contracts and planned handlers include dedupe, replay safety, and authorization boundaries -> PASS
- Gate 3 (IV): Quickstart and planned SLO aggregation tasks cover measurable verification flows -> PASS
- Gate 4 (V): Platform parity tasks include Android and iOS app-level signal paths -> PASS

## Project Structure

### Documentation (this feature)

```text
D:/hisn/specs/001-fcm-revive-reliability/
|- plan.md
|- research.md
|- data-model.md
|- quickstart.md
|- contracts/
|  |- revive-api.openapi.yaml
`- tasks.md                # Created by /speckit.tasks
```

### Source Code (repository root)

```text
D:/hisn/lib/
|- main.dart
`- services/
   `- firebase_service.dart

D:/hisn/android/app/src/main/kotlin/com/ahmed/hisn/
|- FCMService.kt
|- ServiceRestartReceiver.kt
|- HesnMonitorService.kt
`- ServiceHealthAnalytics.kt

D:/hisn/ios/Runner/
|- AppDelegate.swift
`- NotificationManager.swift

D:/hisn/functions/src/
|- index.ts
`- revive/                 # Planned: signal ingestion, incident status, replay APIs

D:/hisn/test/
|- integration/
|- services/
`- helpers/
```

**Structure Decision**: Keep the existing Flutter + native Android + iOS + Firebase Functions architecture. Add revive orchestration and operator-facing API contracts in Functions, and keep client-side signal handling in existing Firebase/monitor services on both mobile platforms.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| None | N/A | N/A |

## Phase 0: Research Output

`D:/hisn/specs/001-fcm-revive-reliability/research.md` captures trigger policy, threshold tuning, retry strategy, dedupe approach, audit storage, replay safeguards, and observability decisions. All initial unknowns are resolved in research decisions.

## Phase 1: Design Output

- `D:/hisn/specs/001-fcm-revive-reliability/data-model.md`
- `D:/hisn/specs/001-fcm-revive-reliability/contracts/revive-api.openapi.yaml`
- `D:/hisn/specs/001-fcm-revive-reliability/quickstart.md`

Agent context is updated via:
`D:/hisn/.specify/scripts/powershell/update-agent-context.ps1 -AgentType codex`
