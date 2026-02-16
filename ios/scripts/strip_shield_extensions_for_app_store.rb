#!/usr/bin/env ruby
# Removes extension embedding/dependencies from Runner for App Store uploads.
# This keeps extension targets in the project, but prevents them from ending up
# in Runner.app/PlugIns where App Store validation currently rejects them.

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

if content != original
  File.write(pbxproj, content)
  puts "Patched #{pbxproj}: stripped app extensions from Runner archive path."
else
  puts "No changes needed in #{pbxproj}."
end
