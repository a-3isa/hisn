#!/usr/bin/env ruby
# T018: Shield extensions (ShieldAction, ShieldConfiguration) have been removed from the project
# (006-ios-blocked-app-notification). This script is now a no-op.
#
# Previously: Removed Shield extensions and switched Runner to no-FC entitlements for CI builds.
# The overlay has been replaced with content notifications; extensions are no longer in the project.
puts "Shield extensions removed from project (006). Nothing to strip."
exit 0

# === Original script (kept for reference) ===
# candidates = [...]
# content.gsub!(...) # Remove Shield extensions from embed phase
# content.gsub!(...) # Override Runner to no-FC entitlements
