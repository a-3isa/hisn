# Quickstart: FCM Revive Reliability

## 1. Prerequisites

- Flutter SDK matching `D:/hisn/pubspec.yaml` (`sdk: ^3.10.4`)
- Node.js 20 for Firebase Functions
- Firebase CLI configured for the target project
- Android device/emulator with notification permission enabled

## 2. Build and run local components

```powershell
cd D:/hisn
flutter pub get

cd D:/hisn/functions
npm ci
npm run build
```

## 3. Run app and validate baseline subscription

```powershell
cd D:/hisn
flutter run
```

Validation checks:
- App initializes Firebase without blocking startup.
- `health_check` topic subscription succeeds (logs from `FirebaseService`).
- Background message handler is registered in `main.dart`.

## 4. Start functions emulator (if available)

```powershell
cd D:/hisn/functions
firebase emulators:start --only functions
```

If emulator is not used, deploy to staging and use the staging function URL.

## 5. Trigger revive signal ingestion

```powershell
curl -X POST "http://127.0.0.1:5001/<project>/us-central1/reviveApi/v1/revive/signals" ^
  -H "Content-Type: application/json" ^
  -H "Authorization: Bearer <token>" ^
  -d "{\"signalType\":\"provider_outage\",\"observedAt\":\"2026-02-23T00:00:00Z\",\"source\":\"fcm_health_monitor\",\"sustainedWindowSeconds\":30}"
```

Expected result:
- API returns `202` with `incidentId` and incident state (`detecting` or `active`).

## 6. Verify incident and delivery visibility

```powershell
curl -H "Authorization: Bearer <token>" "http://127.0.0.1:5001/<project>/us-central1/reviveApi/v1/revive/incidents/<incidentId>"
curl -H "Authorization: Bearer <token>" "http://127.0.0.1:5001/<project>/us-central1/reviveApi/v1/revive/incidents/<incidentId>/deliveries?state=recovering&pageSize=100&onlyUnexpired=true"
```

Expected result:
- Incident reflects trigger sources and lifecycle state.
- Delivery records show recovery progression without duplicates.

## 7. Execute and monitor replay

```powershell
curl -X POST "http://127.0.0.1:5001/<project>/us-central1/reviveApi/v1/revive/replays" ^
  -H "Content-Type: application/json" ^
  -H "Authorization: Bearer <token>" ^
  -d "{\"requestedBy\":\"support.user\",\"incidentId\":\"<incidentId>\",\"statusViewedAt\":\"2026-02-23T00:00:00Z\",\"selection\":{\"states\":[\"failed\"],\"onlyUnexpired\":true,\"maxRecipients\":5000}}"
```

Expected result:
- Replay job enters `running` then terminal state with processed and delivered counters.
- Already-delivered recipients are skipped by dedupe rules.

## 8. Execute individual-recipient replay

```powershell
curl -X POST "http://127.0.0.1:5001/<project>/us-central1/reviveApi/v1/revive/replays" ^
  -H "Content-Type: application/json" ^
  -H "Authorization: Bearer <token>" ^
  -d "{\"requestedBy\":\"support.user\",\"incidentId\":\"<incidentId>\",\"statusViewedAt\":\"2026-02-23T00:00:00Z\",\"selection\":{\"recipientIds\":[\"recipient-123\"],\"states\":[\"failed\"],\"onlyUnexpired\":true,\"maxRecipients\":1}}"
```

Expected result:
- Replay targets only `recipient-123` if eligible and non-delivered.
- Response status and counters reflect single-recipient processing.

## 9. Acceptance verification checklist

- iOS silent `health_check` push updates service-health counters and emits app-failure threshold signal after 3 failures within 5 minutes
- Recovery activation latency <= 1 minute (SC-003)
- Duplicate notification rate < 0.1% during retry/failover/replay (SC-004)
- Backlog recovery reaches 99% valid records within 60 minutes after restoration (SC-006)
- Support can identify failed recipients and trigger replay within 5 minutes (SC-005)
- Monthly SLO aggregation outputs are produced for SC-001, SC-002, SC-003, SC-004, SC-005, and SC-006
- SC-003 report includes transient-failure-to-recovery-entry latency compliance
- SC-005 report includes status-visibility-to-replay-request latency compliance
