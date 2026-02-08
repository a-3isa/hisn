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

# Make Runner's "Release" configuration use no-FC entitlements and Swift flag, so CI building
# with -configuration Release (e.g. Codemagic/Flutter default) still produces a no-FC build.
content.sub!(
  /97C147071CF9000F007C117D \/\* Release \*\/ = \{\s*\n\s*isa = XCBuildConfiguration;\s*\n\s*baseConfigurationReference = 7AFA3C8E1D35360C0083082E \/\* Release\.xcconfig \*\/;/,
  "97C147071CF9000F007C117D /* Release */ = {\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbaseConfigurationReference = E81FC0A01E5F678900000001 /* ReleaseNoFC.xcconfig */;"
)
content.sub!(
  /(E81FC0A01E5F678900000001 \/\* ReleaseNoFC\.xcconfig \*\/;\s*\n.*?)CODE_SIGN_ENTITLEMENTS = Runner\/Runner\.entitlements;/m,
  '\1CODE_SIGN_ENTITLEMENTS = Runner/RunnerNoFamilyControls.entitlements;'
)

File.write(pbxproj, content)
puts "Stripped Shield extensions and set Runner Release to no-FC (entitlements + Swift). Use main app profile only (no Family Controls)."
