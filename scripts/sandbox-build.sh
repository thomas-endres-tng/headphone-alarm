#!/bin/sh
# Builds/tests the app in restricted environments (e.g. agent sandboxes) where actool cannot
# reach ~/Library/Developer/Xcode/UserData and Xcode's nested sandbox breaks macro plugins.
# Generates a throwaway project without the asset catalog. Normal development: use
# `xcodegen generate` and Xcode.
# Usage: scripts/sandbox-build.sh build|test
set -e
cd "$(dirname "$0")/.."
ACTION="${1:-build}"
CACHE="${OMAC_CACHE_DIR:-${TMPDIR:-/tmp}}"
export CLANG_MODULE_CACHE_PATH="$CACHE/clang-modules"

python3 - <<'EOF'
s = open('project.yml').read()
s = s.replace("name: HeadphoneAlarm\n", "name: HeadphoneAlarmSandbox\n", 1)
s = s.replace("""    sources:
      - HeadphoneAlarm
      - Shared""", """    sources:
      - path: HeadphoneAlarm
        excludes: ["Resources/Assets.xcassets"]
      - Shared""")
s = s.replace("        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon\n", "")
open('.sandbox-project.yml', 'w').write(s)
EOF
xcodegen generate --quiet --spec .sandbox-project.yml
rm .sandbox-project.yml

xcodebuild -project HeadphoneAlarmSandbox.xcodeproj -scheme HeadphoneAlarm \
  -destination "${DESTINATION:-platform=iOS Simulator,name=iPhone 17}" \
  -derivedDataPath "$CACHE/DerivedData" \
  OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' "$ACTION"
