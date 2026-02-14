#!/usr/bin/env ruby
# Run this script before building the IPA for App Store Connect when using the
# full app (Family Controls). It removes only the ShieldAction and ShieldConfiguration
# app extensions from the Runner target so they are not embedded in the IPA.
#
# App Store Connect (Xcode 26+) rejects the Shield extension NSExtensionPointIdentifier
# values as invalid, so the only way to pass validation is to ship without those extensions.
# The main app keeps Family Controls entitlement and Screen Time code; only the
# Shield UI/action extensions are omitted from the bundle.
#
# Does NOT change entitlements or HESN_NO_FAMILY_CONTROLS (unlike strip_shield_extensions_for_no_fc.rb).
# Restore the project from git if you need to build an IPA that includes the extensions (e.g. ad-hoc).

candidates = [
  File.expand_path('../Runner.xcodeproj/project.pbxproj', __dir__),
  File.expand_path('ios/Runner.xcodeproj/project.pbxproj', Dir.pwd),
  File.expand_path('Runner.xcodeproj/project.pbxproj', Dir.pwd),
]
pbxproj = candidates.find { |p| File.exist?(p) }
unless pbxproj
  puts "Error: project.pbxproj not found. Tried:"
  candidates.each { |c| puts "  - #{c}" }
  exit 1
end
puts "Using: #{pbxproj} (App Store: strip extensions only)"

content = File.read(pbxproj)

# Remove Shield extensions from "Embed App Extensions" phase (Runner target).
content.gsub!(/\s*D0C20001000000000000000E \/\* ShieldAction\.appex in Embed App Extensions \*\/,\n/, '')
content.gsub!(/\s*D0C20002000000000000000E \/\* ShieldConfiguration\.appex in Embed App Extensions \*\/,\n/, '')

# Remove Shield extension target dependencies from Runner target.
content.gsub!(/\s*D0C200010000000000000010 \/\* PBXTargetDependency \*\/,\n/, '')
content.gsub!(/\s*D0C200020000000000000010 \/\* PBXTargetDependency \*\/,\n/, '')

File.write(pbxproj, content)
puts "Stripped Shield extensions from embed phase (Runner keeps Family Controls). IPA will pass App Store validation."
