// Tool to help migrate print statements to ErrorHandler
// Run with: dart run tools/migrate_to_errorhandler.dart

import 'dart:io';

void main() {
  final files = [
    'lib/services/storage_service.dart',
    'lib/services/prayer_service.dart',
    'lib/services/app_monitor_service.dart',
    'lib/services/content_scheduler.dart',
  ];

  for (final file in files) {
    print('Processing $file...');
    final content = File(file).readAsStringSync();

    // Replace print statements with ErrorHandler calls
    var modified = content;

    // Replace error prints
    modified = modified.replaceAllMapped(
      RegExp(r"if \(kDebugMode\) \{\s*print\('\[(\w+)\] Error ([^']+)'\);"),
      (match) =>
          "ErrorHandler.logError('${match.group(1)}: ${match.group(2)}', error: e);",
    );

    // Replace info prints
    modified = modified.replaceAllMapped(
      RegExp(r"if \(kDebugMode\) \{\s*print\('\[(\w+)\] ([^']+)'\);"),
      (match) =>
          "ErrorHandler.logInfo('${match.group(1)}: ${match.group(2)}');",
    );

    // Replace warning prints
    modified = modified.replaceAllMapped(
      RegExp(r"if \(kDebugMode\) \{\s*print\('\[(\w+)\] ⚠️ ([^']+)'\);"),
      (match) =>
          "ErrorHandler.logWarning('${match.group(1)}: ${match.group(2)}');",
    );

    if (modified != content) {
      File(file).writeAsStringSync(modified);
      print('  ✓ Updated $file');
    } else {
      print('  - No changes needed');
    }
  }

  print('\nMigration complete!');
  print('Note: Review the changes and ensure ErrorHandler is imported.');
}
