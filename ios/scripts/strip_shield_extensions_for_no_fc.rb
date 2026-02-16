#!/usr/bin/env ruby
# No-FC CI patch:
# - removes app extensions from Runner embedding/dependencies
# - switches Runner entitlements to RunnerNoFamilyControls.entitlements

candidates = [
  File.expand_path("../Runner.xcodeproj/project.pbxproj", __dir__),
  File.expand_path("ios/Runner.xcodeproj/project.pbxproj", Dir.pwd),
  File.expand_path("Runner.xcodeproj/project.pbxproj", Dir.pwd),
]
pbxproj = candidates.find { |p| File.exist?(p) }

unless pbxproj
  warn "Could not find Runner.xcodeproj/project.pbxproj"
  exit 1
end

content = File.read(pbxproj)
original = content.dup

# 1) Remove extension binaries from Runner "Embed App Extensions" phase.
content.gsub!(/\n\s*D0C20001000000000000000E \/\* ShieldAction\.appex in Embed App Extensions \*\/,\n/, "\n")
content.gsub!(/\n\s*D0C20002000000000000000E \/\* ShieldConfiguration\.appex in Embed App Extensions \*\/,\n/, "\n")
content.gsub!(/\n\s*D0C20004000000000000000E \/\* DeviceActivityMonitor\.appex in Embed App Extensions \*\/,\n/, "\n")

# 2) Remove extension target dependencies from Runner target.
content.gsub!(/\n\s*D0C200010000000000000010 \/\* PBXTargetDependency \*\/,\n/, "\n")
content.gsub!(/\n\s*D0C200020000000000000010 \/\* PBXTargetDependency \*\/,\n/, "\n")
content.gsub!(/\n\s*D0C200040000000000000010 \/\* PBXTargetDependency \*\/,\n/, "\n")

# 3) Remove dependency object blocks (safe cleanup; prevents stale references).
content.gsub!(/^\s*D0C200010000000000000010 \/\* PBXTargetDependency \*\/ = \{\n(?:.*\n)*?^\s*\};\n/m, "")
content.gsub!(/^\s*D0C200020000000000000010 \/\* PBXTargetDependency \*\/ = \{\n(?:.*\n)*?^\s*\};\n/m, "")
content.gsub!(/^\s*D0C200040000000000000010 \/\* PBXTargetDependency \*\/ = \{\n(?:.*\n)*?^\s*\};\n/m, "")

# 4) Switch main app to no-FC entitlements in this CI build clone.
content.gsub!("CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;",
              "CODE_SIGN_ENTITLEMENTS = Runner/RunnerNoFamilyControls.entitlements;")

if content != original
  File.write(pbxproj, content)
  puts "Patched #{pbxproj}: stripped app extensions + switched to no-FC entitlements."
else
  puts "No changes needed in #{pbxproj}."
end
