#!/usr/bin/env ruby
# T017: Shield extensions (ShieldAction, ShieldConfiguration) have been removed from the project
# (006-ios-blocked-app-notification). This script is now a no-op.
#
# Previously: Removed Shield extensions from Runner for App Store validation.
# The overlay has been replaced with content notifications; extensions are no longer in the project.
puts "Shield extensions removed from project (006). Nothing to strip."
exit 0

# === Original script (kept for reference) ===
# candidates = [
#   File.expand_path('../Runner.xcodeproj/project.pbxproj', __dir__),
#   File.expand_path('ios/Runner.xcodeproj/project.pbxproj', Dir.pwd),
#   File.expand_path('Runner.xcodeproj/project.pbxproj', Dir.pwd),
# ]
# pbxproj = candidates.find { |p| File.exist?(p) }
# ...
