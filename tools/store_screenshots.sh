#!/bin/sh
# Chụp ảnh cho App Store: iPhone 6.9" (1320×2868) và iPad 13" (2064×2752) → store/screenshots/<thiết bị>/
# Chạy: sh tools/store_screenshots.sh   (cần bản Debug: dùng cờ -route/-demoProgress/...)
set -e
cd "$(dirname "$0")/.."
BID=vn.hoanggia.bangcuuchuong
APP=.dd/Build/Products/Debug-iphonesimulator/BangCuuChuong.app
xcodegen generate -q
xcodebuild -project BangCuuChuong.xcodeproj -scheme BangCuuChuong -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath .dd CODE_SIGNING_ALLOWED=NO build -quiet
shoot() { # thiết bị, thư mục
  SIM=$(xcrun simctl list devices available | grep "$1 (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
  OUT="store/screenshots/$2"; mkdir -p "$OUT"
  xcrun simctl boot "$SIM" 2>/dev/null || true; xcrun simctl bootstatus "$SIM" -b >/dev/null
  xcrun simctl status_bar "$SIM" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
  xcrun simctl uninstall "$SIM" $BID 2>/dev/null || true; xcrun simctl install "$SIM" "$APP"
  snap() { name=$1; shift; xcrun simctl terminate "$SIM" $BID 2>/dev/null || true
    xcrun simctl launch "$SIM" $BID "$@" >/dev/null; sleep 4; xcrun simctl io "$SIM" screenshot "$OUT/$name.png" >/dev/null 2>&1; }
  snap 1-home -demoProgress
  snap 2-practice -route practice -choices -facts 6x7,3x4,7x8,4x9,8x6,9x3,5x8,2x9,7x7,6x4
  snap 3-tryagain -route practice -choices -facts 3x4,6x7,7x8,4x9,8x6,9x3,5x8,2x9,7x7,6x4 -demoWrong
  snap 4-learn -demoProgress -route table4 -expand 3
  snap 5-setup -route practice -tables 2,5,7
  snap 6-achievements -demoProgress -route achievements
  xcrun simctl status_bar "$SIM" clear
}
shoot "iPhone 17 Pro Max" iphone-69
shoot "iPad Pro 13-inch (M5)" ipad-13
ls store/screenshots/*
