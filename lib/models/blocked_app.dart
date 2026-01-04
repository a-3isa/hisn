// lib/models/blocked_app.dart
// BlockedApp model for apps that should trigger Islamic content overlay

import 'dart:convert';

/// BlockedApp represents an application that the user wants to receive
/// Islamic content interruptions for when opened.
class BlockedApp {
  /// Package name of the app (e.g., 'com.instagram.android')
  final String packageName;

  /// User-friendly name of the app (e.g., 'Instagram')
  final String appName;

  /// Path to the app's icon (cached locally)
  final String? iconPath;

  /// Whether interruptions are enabled for this app
  final bool isEnabled;

  /// Date when the app was added to the blocked list
  final DateTime addedDate;

  /// Optional category for the app (e.g., 'social', 'gaming', 'video')
  final String? category;

  /// Number of times this app triggered an interruption
  final int interruptionCount;

  /// Creates a new BlockedApp
  const BlockedApp({
    required this.packageName,
    required this.appName,
    this.iconPath,
    this.isEnabled = true,
    required this.addedDate,
    this.category,
    this.interruptionCount = 0,
  });

  /// Creates a BlockedApp from JSON map
  factory BlockedApp.fromJson(Map<String, dynamic> json) {
    return BlockedApp(
      packageName: json['packageName'] as String,
      appName: json['appName'] as String,
      iconPath: json['iconPath'] as String?,
      isEnabled: json['isEnabled'] as bool? ?? true,
      addedDate: json['addedDate'] != null
          ? DateTime.parse(json['addedDate'] as String)
          : DateTime.now(),
      category: json['category'] as String?,
      interruptionCount: json['interruptionCount'] as int? ?? 0,
    );
  }

  /// Creates a BlockedApp from JSON string
  factory BlockedApp.fromJsonString(String jsonString) {
    return BlockedApp.fromJson(json.decode(jsonString) as Map<String, dynamic>);
  }

  /// Converts BlockedApp to JSON map
  Map<String, dynamic> toJson() {
    return {
      'packageName': packageName,
      'appName': appName,
      'iconPath': iconPath,
      'isEnabled': isEnabled,
      'addedDate': addedDate.toIso8601String(),
      'category': category,
      'interruptionCount': interruptionCount,
    };
  }

  /// Converts BlockedApp to JSON string
  String toJsonString() => json.encode(toJson());

  /// Creates a copy of this BlockedApp with the given fields replaced
  BlockedApp copyWith({
    String? packageName,
    String? appName,
    String? iconPath,
    bool? isEnabled,
    DateTime? addedDate,
    String? category,
    int? interruptionCount,
  }) {
    return BlockedApp(
      packageName: packageName ?? this.packageName,
      appName: appName ?? this.appName,
      iconPath: iconPath ?? this.iconPath,
      isEnabled: isEnabled ?? this.isEnabled,
      addedDate: addedDate ?? this.addedDate,
      category: category ?? this.category,
      interruptionCount: interruptionCount ?? this.interruptionCount,
    );
  }

  /// Increment the interruption count
  BlockedApp incrementInterruptionCount() {
    return copyWith(interruptionCount: interruptionCount + 1);
  }

  /// Toggle the enabled state
  BlockedApp toggleEnabled() {
    return copyWith(isEnabled: !isEnabled);
  }

  /// Days since the app was added
  int get daysSinceAdded {
    return DateTime.now().difference(addedDate).inDays;
  }

  /// Human-readable time since added
  String get timeSinceAdded {
    final days = daysSinceAdded;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days < 7) return '$days days ago';
    if (days < 30) return '${(days / 7).floor()} weeks ago';
    if (days < 365) return '${(days / 30).floor()} months ago';
    return '${(days / 365).floor()} years ago';
  }

  @override
  String toString() {
    return 'BlockedApp(packageName: $packageName, appName: $appName, isEnabled: $isEnabled)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BlockedApp && other.packageName == packageName;
  }

  @override
  int get hashCode => packageName.hashCode;
}

/// Extension to work with lists of BlockedApp
extension BlockedAppListExtension on List<BlockedApp> {
  /// Get only enabled apps
  List<BlockedApp> get enabledApps => where((app) => app.isEnabled).toList();

  /// Get only disabled apps
  List<BlockedApp> get disabledApps => where((app) => !app.isEnabled).toList();

  /// Find app by package name
  BlockedApp? findByPackage(String packageName) {
    try {
      return firstWhere((app) => app.packageName == packageName);
    } catch (_) {
      return null;
    }
  }

  /// Check if package is blocked
  bool isBlocked(String packageName) {
    return any((app) => app.packageName == packageName && app.isEnabled);
  }

  /// Convert list to JSON string
  String toJsonString() {
    return json.encode(map((app) => app.toJson()).toList());
  }

  /// Create list from JSON string
  static List<BlockedApp> fromJsonString(String jsonString) {
    final list = json.decode(jsonString) as List<dynamic>;
    return list
        .map((item) => BlockedApp.fromJson(item as Map<String, dynamic>))
        .toList();
  }
}
