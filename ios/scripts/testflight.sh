#!/bin/zsh
# Builds the app and uploads it to TestFlight, with no Xcode window.
#
#   ios/scripts/testflight.sh
#
# Uses the Apple account signed in to Xcode (Settings → Accounts). The build
# number is the repo's commit count, so every upload is higher than the last.
# Needs the app record to exist in App Store Connect (bundle id
# com.manyworldss.takeatrip) and an app icon in Assets.xcassets/AppIcon.
set -euo pipefail
cd "$(dirname "$0")/.."

build=$(git rev-list --count HEAD)
out=$(mktemp -d)
echo "Archiving build $build…"
xcodebuild -project Moments.xcodeproj -scheme Moments -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$out/TakeATrip.xcarchive" \
  -allowProvisioningUpdates CURRENT_PROJECT_VERSION="$build" archive -quiet

echo "Uploading to App Store Connect…"
xcodebuild -exportArchive -archivePath "$out/TakeATrip.xcarchive" \
  -exportOptionsPlist scripts/ExportOptions.plist -exportPath "$out/export" \
  -allowProvisioningUpdates -quiet

echo "Uploaded build $build. It shows up in TestFlight after Apple processes it (usually 10–30 minutes)."
