# FirebaseService API Documentation

## Overview

`FirebaseService` handles Firebase and FCM (Firebase Cloud Messaging) initialization in a non-blocking way. It ensures the app can start quickly even if Firebase initialization takes time or fails.

## Architecture

- **Pattern**: Singleton pattern for consistent access
- **Initialization**: Non-blocking initialization to prevent app startup delays
- **Background Tasks**: FCM setup runs in background without blocking main thread
- **Location**: `lib/services/firebase_service.dart`

## Key Methods

### `safeInitialize()`

Initialize Firebase without blocking the main thread indefinitely.

**Returns**: `Future<void>`

**Behavior**:
- Initializes Firebase Core synchronously
- Sets up FCM listeners and subscriptions in background
- Idempotent: safe to call multiple times
- Handles errors gracefully without crashing

**Example**:
```dart
final service = FirebaseService();
await service.safeInitialize();
```

**Note**: This method is typically called during app startup. The FCM setup continues in the background after Firebase Core is initialized.

---

### `ensureHealthCheckTopicSubscribed()`

Ensure the health_check topic subscription is active. Call this when app comes to foreground.

**Returns**: `Future<void>`

**Behavior**:
- No-op if Firebase is not initialized
- No-op if device is offline (will retry on next call)
- Subscribes to `health_check` topic with retries
- Required for FCM revive feature

**Example**:
```dart
final service = FirebaseService();
await service.ensureHealthCheckTopicSubscribed();
```

**Use Cases**:
- App resume from background
- After connectivity is restored
- Periodic health checks

---

## Background Message Handler

### `firebaseMessagingBackgroundHandler(RemoteMessage message)`

Static top-level handler for background FCM messages.

**Parameters**:
- `message` (RemoteMessage): The FCM message received

**Returns**: `Future<void>`

**Note**: This is a top-level function required by Firebase Messaging. It must be registered in `main.dart`:

```dart
FirebaseMessaging.onBackgroundMessage(FirebaseService.firebaseMessagingBackgroundHandler);
```

---

## Features

### Health Check Topic Subscription

The service automatically subscribes to a `health_check` topic for FCM revive functionality. This allows Cloud Functions to ping the app and revive the monitoring service if it stops.

### Connectivity Monitoring

The service monitors connectivity changes and retries topic subscription when connection is restored.

### Error Handling

- All errors are logged using `ErrorHandler.logError()`
- Initialization failures don't crash the app
- FCM setup failures are logged but don't block app functionality

## Thread Safety

The service uses singleton pattern and is thread-safe. Multiple calls to `safeInitialize()` are safe (idempotent).

## Dependencies

- `firebase_core` - Firebase initialization
- `firebase_messaging` - FCM functionality
- `connectivity_plus` - Connectivity monitoring
- `ErrorHandler` - Error logging

## Best Practices

1. **Call `safeInitialize()` early**: Call during app startup, but don't await it if you need fast startup
2. **Call `ensureHealthCheckTopicSubscribed()` on resume**: Ensure topic subscription is active when app comes to foreground
3. **Handle offline gracefully**: The service handles offline scenarios automatically
4. **Don't block on initialization**: The service is designed to be non-blocking

## Limitations

- FCM token retrieval may timeout (10 seconds) in debug mode
- Topic subscription may fail if device is offline (will retry automatically)
- Background message handler must be top-level function
