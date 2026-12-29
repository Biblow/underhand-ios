# Underhand iOS adapter

Build a signed iPhone player for a locally supplied Underhand 1.0 Android APK. The Objective-C host connects the original ARM64 game to touch input, Metal graphics through ANGLE, iOS audio, and app-local saves. The build extracts the Home Screen icon from the supplied APK.

## Build on an Apple silicon Mac

Install Xcode, XcodeGen, and Python 3. Sign in to Xcode with an Apple development team authorized to provision the app. From the repository root, run:

```sh
export DEVELOPMENT_TEAM="your-apple-team-id"
./Player/build.sh "/path/to/Underhand-1.0.apk"
```

The script verifies the input digest, fetches the pinned Husk source and release for the runtime and ANGLE, applies the compatibility patch, and converts the APK’s five ARM64 libraries. It compiles the host, signs the app locally, and writes `Underhand.ipa` in the repository root. It also prints the path to the signed `Underhand.app`.

Install the signed app with `xcrun devicectl device install app --device <device-id> <path-to-Underhand.app>`. Aaron’s installed player uses the default bundle identifier. Keep that identifier and the same signing team for updates. For a separate installation, set `PRODUCT_BUNDLE_IDENTIFIER` to an identifier your team can provision.

The patch supports this version’s SDL startup and audio callbacks and preserves relative jump-table addresses during library conversion. See [the compatibility changes](Player/legacy-sdl.patch) and [the iPhone host](Player/main.m).
