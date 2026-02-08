#!/usr/bin/env ruby
# Run this script before building the no–Family-Controls iOS app (e.g. on CI).
# It removes ShieldAction and ShieldConfiguration from the Runner target so they
# are not built or signed (no Family Controls provisioning needed).
# Restore the project from git if you need to build the full app again.
# Works no matter where the script is run from (repo root, ios/, or script dir).

# Try several possible locations for the Xcode project (depends on CWD and script location).
candidates = [
  File.expand_path('../Runner.xcodeproj/project.pbxproj', __dir__),  # run from repo root: script in ios/scripts/
  File.expand_path('ios/Runner.xcodeproj/project.pbxproj', Dir.pwd),   # run from repo root
  File.expand_path('Runner.xcodeproj/project.pbxproj', Dir.pwd),       # run from ios/
]
pbxproj = candidates.find { |p| File.exist?(p) }
unless pbxproj
  puts "Error: project.pbxproj not found. Tried:"
  candidates.each { |c| puts "  - #{c}" }
  exit 1
end
puts "Using: #{pbxproj}"

content = File.read(pbxproj)

# Remove Shield extensions from "Embed App Extensions" phase (Runner target).
content.gsub!(/\s*D0C20001000000000000000E \/\* ShieldAction\.appex in Embed App Extensions \*\/,\n/, '')
content.gsub!(/\s*D0C20002000000000000000E \/\* ShieldConfiguration\.appex in Embed App Extensions \*\/,\n/, '')

# Remove Shield extension target dependencies from Runner target.
content.gsub!(/\s*D0C200010000000000000010 \/\* PBXTargetDependency \*\/,\n/, '')
content.gsub!(/\s*D0C200020000000000000010 \/\* PBXTargetDependency \*\/,\n/, '')

File.write(pbxproj, content)
puts "Stripped Shield extensions from Runner target. Use ReleaseNoFC and RunnerNoFamilyControls.entitlements to build."
