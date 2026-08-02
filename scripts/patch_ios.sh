#!/usr/bin/env bash
set -euo pipefail
PLIST="ios/Runner/Info.plist"
/usr/libexec/PlistBuddy -c "Delete :NSLocalNetworkUsageDescription" "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :NSLocalNetworkUsageDescription string GS334 Print Hub cần truy cập mạng Wi-Fi nội bộ để gửi phiếu đến máy in tại tiệm." "$PLIST"
/usr/libexec/PlistBuddy -c "Delete :CFBundleDisplayName" "$PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string GS334 Print Hub" "$PLIST"
