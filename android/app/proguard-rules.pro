# Flutter Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.**  { *; }
-keep class io.flutter.util.**  { *; }
-keep class io.flutter.view.**  { *; }
-keep class io.flutter.**  { *; }
-keep class io.flutter.plugins.**  { *; }

# Hive
-keep class * extends com.hive.** { *; }
-keep class * extends org.hive.** { *; }
-keep class * extends hive.** { *; }
-keep class * extends com.box.** { *; }
-keep class * extends com.google.flatbuffers.** { *; }

# Sqflite
-keep class com.tekartik.sqflite.** { *; }

# Dio
-keep class dio.** { *; }
-keep class com.dio.** { *; }

# GetX
-keep class rx.** { *; }
-keep class com.get.** { *; }

# Quran Library (Generic protection for generated code)
-keep class com.alheekmah.quranPackage.** { *; }

# Keep data classes used in JSON serialization (if any use reflection)
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes EnclosingMethod

# Google Play Services (Location)
-keep class com.google.android.gms.** { *; }

# Google Play Core (Fixes R8 "Missing classes" error)
-dontwarn com.google.android.play.core.**
