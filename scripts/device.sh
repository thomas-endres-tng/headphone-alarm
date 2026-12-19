#!/bin/sh
# Build, install, launch and inspect Headphone Alarm on a physical iPhone — CLI only.
#
# Usage:  TEAM_ID=ABCDE12345 scripts/device.sh <command>
#   check     toolchain, device and signing status
#   build     xcodegen + signed device build (creates/updates provisioning profiles)
#   install   install the built app on the device
#   launch    (re)start the app on the device, detached — keeps running after this exits
#   console   start the app attached to this terminal (Ctrl-C/disconnect KILLS the app — debugging only)
#   run       build + install + launch
#   crashes   copy Headphone Alarm crash reports from the device to build/crashes/
#   pull-log  copy the persistent event log from the device to build/events.log (works over Wi-Fi)
#   logs      stream the app's log lines (needs: brew install libimobiledevice); USB or Wi-Fi
#
# Environment:
#   TEAM_ID   Apple Developer Team ID (10 chars). Required for build/run.
#   DEVICE    device name or identifier (default: iPhoneTwo)
#   ASC_KEY_PATH / ASC_KEY_ID / ASC_ISSUER_ID   optional App Store Connect API key, lets
#             xcodebuild manage signing without an account logged into Xcode (paid accounts).
set -eu
cd "$(dirname "$0")/.."

DEVICE="${DEVICE:-iPhoneTwo}"
BUNDLE_ID="com.endrest.headphonealarm"
DERIVED="build/device"
APP="$DERIVED/Build/Products/Debug-iphoneos/HeadphoneAlarm.app"

require_team() {
    if [ -z "${TEAM_ID:-}" ]; then
        echo "TEAM_ID is not set. Find it with: scripts/device.sh check" >&2
        exit 1
    fi
}

auth_flags() {
    if [ -n "${ASC_KEY_PATH:-}" ]; then
        echo "-authenticationKeyPath $ASC_KEY_PATH -authenticationKeyID $ASC_KEY_ID -authenticationKeyIssuerID $ASC_ISSUER_ID"
    fi
}

cmd_check() {
    echo "== Xcode"
    xcodebuild -version
    echo "== Devices"
    xcrun devicectl list devices
    echo "== Signing identities (Team ID = the OU field)"
    security find-identity -v -p codesigning || true
    security find-certificate -a -c "Apple Development" -p 2>/dev/null \
        | openssl x509 -noout -subject 2>/dev/null || echo "(no Apple Development certificate yet)"
}

cmd_build() {
    require_team
    xcodegen generate --quiet
    # shellcheck disable=SC2046 # auth_flags intentionally splits into separate arguments
    xcodebuild -project HeadphoneAlarm.xcodeproj -scheme HeadphoneAlarm -configuration Debug \
        -destination "platform=iOS,name=$DEVICE" \
        -derivedDataPath "$DERIVED" \
        -allowProvisioningUpdates $(auth_flags) \
        DEVELOPMENT_TEAM="$TEAM_ID" CODE_SIGN_STYLE=Automatic \
        build
}

cmd_install() {
    [ -d "$APP" ] || { echo "No build at $APP — run: scripts/device.sh build" >&2; exit 1; }
    xcrun devicectl device install app --device "$DEVICE" "$APP"
}

cmd_launch() {
    xcrun devicectl device process launch --device "$DEVICE" --terminate-existing "$BUNDLE_ID"
}

cmd_console() {
    xcrun devicectl device process launch --device "$DEVICE" --terminate-existing --console "$BUNDLE_ID"
}

cmd_pull_log() {
    mkdir -p build
    xcrun devicectl device copy from --device "$DEVICE" \
        --domain-type appDataContainer --domain-identifier "$BUNDLE_ID" \
        --source Library/Logs/events.log --destination build/events.log
    echo "== last 60 events (full log: build/events.log)"
    tail -n 60 build/events.log
}

cmd_crashes() {
    mkdir -p build/crashes
    xcrun devicectl device info files --device "$DEVICE" --domain-type systemCrashLogs 2>/dev/null \
        | awk '/HeadphoneAlarm/ { print $1 }' | while read -r name; do
            xcrun devicectl device copy from --device "$DEVICE" --domain-type systemCrashLogs \
                --source "$name" --destination "build/crashes/$(basename "$name")" >/dev/null && echo "build/crashes/$(basename "$name")"
        done
    ls build/crashes 2>/dev/null | grep -q . || echo "no Headphone Alarm crash reports on the device"
}

udid() {
    xcrun devicectl device info details --device "$DEVICE" 2>/dev/null | awk '/udid:/ { print $NF; exit }'
}

cmd_logs() {
    command -v idevicesyslog >/dev/null || { echo "Install first: brew install libimobiledevice" >&2; exit 1; }
    id="$(udid)"
    [ -n "$id" ] || { echo "Device $DEVICE not found (unlock it / check: xcrun devicectl list devices)" >&2; exit 1; }
    # USB first; over Wi-Fi idevicesyslog needs -n and "Show this iPhone when on Wi-Fi" (Finder).
    if idevice_id -l 2>/dev/null | grep -q "$id"; then
        idevicesyslog -u "$id" --process HeadphoneAlarm
    else
        echo "No USB connection — using Wi-Fi (-n)…" >&2
        idevicesyslog -n -u "$id" --process HeadphoneAlarm
    fi
}

case "${1:-}" in
    check) cmd_check ;;
    build) cmd_build ;;
    install) cmd_install ;;
    launch) cmd_launch ;;
    console) cmd_console ;;
    run) cmd_build; cmd_install; cmd_launch ;;
    logs) cmd_logs ;;
    pull-log) cmd_pull_log ;;
    crashes) cmd_crashes ;;
    *) sed -n '2,21p' "$0"; exit 1 ;;
esac
