// test/helpers/test_helpers.dart
// Shared test utilities and mocks for Hisn tests.
//
// Use this module to:
// - Add shared fakes (e.g. in-memory Hive, fake SharedPreferences) to avoid
//   duplicating setup across storage_service_test, content_scheduler_test, etc.
// - Add test doubles for DatabaseService, StorageService, or method channels
//   when testing AppMonitorService or navigation flows.
//
// Example usage:
//   import '../helpers/test_helpers.dart';  // from test/services/ or test/models/
//   // Then use shared mocks in your test setup.

/// Placeholder for shared test configuration (e.g. timeout, skip conditions).
const bool kTestHelpersAvailable = true;
