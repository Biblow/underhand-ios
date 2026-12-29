#!/bin/bash
# Build a personal device player from the local APK and the pinned Husk runtime.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
project="$(dirname "$here")"
apk="${1:?Specify the path to your Underhand 1.0 APK}"
team="${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to your Apple development team ID}"
bundle_id="${PRODUCT_BUNDLE_IDENTIFIER:?Set PRODUCT_BUNDLE_IDENTIFIER to your own unique bundle identifier}"
destination="${IOS_DESTINATION:-generic/platform=iOS}"
work="$(mktemp -d -t underhand-build)"
echo "Build directory: $work"
verify() {
    local expected="$1" file="$2" actual
    actual="$(shasum -a 256 "$file" | awk '{print $1}')"
    [[ "$expected" == "$actual" ]] || { echo "Digest mismatch: $file" >&2; exit 1; }
}
if [[ ! -f "$apk" ]]; then
    echo "APK file not found: $apk" >&2
    exit 1
fi
verify ab00129c971245fe9c1a91cb7c14edca4d519287fba01887e2b7d6975fbe6e83 "$apk"
git clone --quiet --depth 1 --branch 3.5.1 https://github.com/Leviidev/Husk.git "$work/Husk"
[[ "$(git -C "$work/Husk" rev-parse HEAD)" == 9d2678f248852c60f4eb33dcdf15287668744dcb ]]
git -C "$work/Husk" apply "$here/legacy-sdl.patch"
curl --fail --location --silent --show-error https://github.com/Leviidev/Husk/releases/download/3.5.1/Husk.ipa -o "$work/Husk.ipa"
verify b5f2a12739e03a33f015a7f335aea4aac07a0e53ee42c27033b3fd1959b9ee9e "$work/Husk.ipa"
(cd "$work/Husk" && bash tools/regress/build.sh tools/elf2macho-test.c "$work/elf2macho")
cp -R "$project/Signing" "$work/Signing"
(cd "$work/Signing" && xcodegen generate)
xcodebuild -quiet -project "$work/Signing/AdapterSigning.xcodeproj" -scheme AdapterSigning \
    -configuration Debug -destination "$destination" -derivedDataPath "$work/signer" \
    -allowProvisioningUpdates DEVELOPMENT_TEAM="$team" PRODUCT_BUNDLE_IDENTIFIER="$bundle_id" build
probe="$work/signer/Build/Products/Debug-iphoneos/AdapterSigning.app"
app="$work/Payload/Underhand.app"
mkdir -p "$app/Frameworks" "$work/libs"
unzip -jq "$apk" 'lib/arm64-v8a/*.so' -d "$work/libs"
unzip -p "$work/Husk.ipa" Payload/Husk.app/Frameworks/libANGLE-shared.dylib > "$app/Frameworks/libANGLE-shared.dylib"
for lib in "$work"/libs/*.so; do
    python3 "$here/convert.py" "$work/elf2macho" "$lib" "$app/Frameworks/" --ios
done
identity="$(codesign -dvv "$probe" 2>&1 | sed -n 's/^Authority=//p' | head -1)"
codesign -d --entitlements :- "$probe" > "$work/entitlements.plist" 2>/dev/null
for lib in "$app"/Frameworks/*.dylib; do
    codesign --force --sign "$identity" --timestamp=none "$lib"
done
cp "$apk" "$app/base.apk"
cp "$probe/embedded.mobileprovision" "$app/"
cp "$probe/Info.plist" "$app/"
plutil -replace CFBundleExecutable -string Underhand "$app/Info.plist"
plutil -replace CFBundleName -string Underhand "$app/Info.plist"
plutil -replace CFBundleDisplayName -string Underhand "$app/Info.plist"
plutil -replace UISupportedInterfaceOrientations -json '["UIInterfaceOrientationPortrait"]' "$app/Info.plist"
python3 "$here/icon.py" "$apk" "$app"
python3 "$here/compile.py" "$work" "$here/main.m" "$app/Underhand"
codesign --force --sign "$identity" --timestamp=none --entitlements "$work/entitlements.plist" "$app"
codesign --verify --strict --deep "$app"
(cd "$work" && zip -qr Underhand.ipa Payload)
cp "$work/Underhand.ipa" "$project/Underhand.ipa"
echo "Signed device app: $app"
