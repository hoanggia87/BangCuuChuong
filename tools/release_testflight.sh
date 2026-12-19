#!/bin/sh
# Build Release + upload lên App Store Connect/TestFlight (team R552MAJWNT).
# Ký và tải lên bằng API key App Store Connect. Mã key/issuer đọc từ ~/.appstoreconnect/asc.env
# (ASC_KEY_ID=..., ASC_ISSUER_ID=...), khoá ở ~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8.
# Ký bản phát hành bằng chứng chỉ "Apple Distribution" trên máy + profile "BangCuuChuong App Store"
# (API key không có quyền ký trên đám mây). Profile hết hạn cùng chứng chỉ (2027-05-21).
# Chạy: sh tools/release_testflight.sh
set -e
cd "$(dirname "$0")/.."
. "$HOME/.appstoreconnect/asc.env"
KEY="$HOME/.appstoreconnect/private_keys/AuthKey_$ASC_KEY_ID.p8"
AUTH="-authenticationKeyPath $KEY -authenticationKeyID $ASC_KEY_ID -authenticationKeyIssuerID $ASC_ISSUER_ID"
BUILD=$(date +%Y%m%d%H%M)
xcodegen generate -q
xcodebuild -project BangCuuChuong.xcodeproj -scheme BangCuuChuong -configuration Release \
  -destination 'generic/platform=iOS' -archivePath build/BangCuuChuong.xcarchive \
  -allowProvisioningUpdates CURRENT_PROJECT_VERSION=$BUILD archive -quiet $AUTH
cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>upload</string>
  <key>teamID</key><string>R552MAJWNT</string>
  <key>signingStyle</key><string>manual</string>
  <key>signingCertificate</key><string>Apple Distribution</string>
  <key>provisioningProfiles</key><dict>
    <key>vn.hoanggia.bangcuuchuong</key><string>BangCuuChuong App Store</string>
  </dict>
  <key>uploadSymbols</key><true/>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath build/BangCuuChuong.xcarchive \
  -exportOptionsPlist build/ExportOptions.plist -exportPath build/export -allowProvisioningUpdates $AUTH
git tag "build-$BUILD"
echo "Đã upload build $BUILD"
