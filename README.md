# Underhand for iPhone

This unofficial adapter lets you play the original Android version of Underhand locally on your iPhone. Bring your own copy of the supported APK and build the player on a Mac. Once installed, the game runs on the phone without a Mac connection or a debugger.

## What you need

- An Apple silicon Mac with Xcode, XcodeGen, Git, and Python 3. XcodeGen is available with `brew install xcodegen`.
- An iPhone set up for development and an Apple account configured for signing in Xcode. Xcode manages the device provisioning profile. With a free Personal Team, the app needs periodic re-signing. [Apple’s developer account guide](https://developer.apple.com/help/account/basics/about-your-developer-account/)
- Your own Underhand 1.0 APK, package `edu.cornell.gdiac.underhand`. The build has been tested with SHA-256 `ab00129c971245fe9c1a91cb7c14edca4d519287fba01887e2b7d6975fbe6e83`. Check yours with `shasum -a 256 "/path/to/Underhand-1.0.apk"`.

The repository contains the adapter source. The game, artwork, sounds, and launcher icon come from your APK during the build.

## Build and install

Clone the repository on your Mac:

```sh
git clone https://github.com/Biblow/underhand-ios.git
cd underhand-ios
```

Set the team ID from your Apple developer account and choose a unique bundle identifier for your copy. Replace both example values below:

```sh
export DEVELOPMENT_TEAM="YOUR_TEAM_ID"
export PRODUCT_BUNDLE_IDENTIFIER="com.yourname.underhand.player"
./Player/build.sh "/path/to/Underhand-1.0.apk"
```

The script fetches the pinned runtime source and graphics library, verifies their inputs, compiles the player, and signs it locally. It writes `Underhand.ipa` into the repository directory.

Connect and unlock your iPhone. List your devices, then install the build using the identifier from the list:

```sh
xcrun devicectl list devices
install_dir="$(mktemp -d)"
unzip -q Underhand.ipa -d "$install_dir"
xcrun devicectl device install app --device YOUR_DEVICE_ID "$install_dir/Payload/Underhand.app"
```

Open **Underhand** and tap **Play**. Progress is saved on the iPhone. For updates, use the same signing team and bundle identifier and install over the existing app.

## How it works

The build converts the APK’s five ARM64 libraries ahead of time using [Husk 3.5.1](https://github.com/Leviidev/Husk/tree/3.5.1). The [compatibility patch](Player/legacy-sdl.patch) supports Underhand’s older SDL startup and audio callbacks and keeps relative jump tables at their original distance from executable code. The [iPhone host](Player/main.m) forwards touch events, displays OpenGL ES through ANGLE on Metal, and plays stereo audio in Silent Mode.

Tested on an iPhone 17 Pro Max with the APK identified above. Compatibility with other APK builds and iPhone models is unverified.

## License and credits

The adapter is licensed under the **GNU General Public License, version 2 or any later version** (SPDX: GPL-2.0-or-later). See [LICENSE](LICENSE). The compatibility patch adapts Husk, which uses the same license. The build uses the ANGLE library distributed with Husk. Underhand is a game by Spoopy Squad. The adapter license covers the adapter code only.
