"""Compile the original APK launcher artwork into the iOS Home Screen icon."""
import json
import plistlib
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

apk, app = map(Path, sys.argv[1:3])
with tempfile.TemporaryDirectory() as temp:
    work = Path(temp)
    catalog = work / "Assets.xcassets"
    icon = catalog / "AppIcon.appiconset"
    icon.mkdir(parents=True)
    metadata = {"version": 1, "author": "xcode"}
    (catalog / "Contents.json").write_text(json.dumps({"info": metadata}))
    with zipfile.ZipFile(apk) as package:
        original = package.read("res/drawable-xxxhdpi-v4/ic_launcher.png")
    (work / "launcher.png").write_bytes(original)
    # The source is 192 square. Xcode takes one 1024-square image for all sizes.
    subprocess.run(["sips", "-z", "1024", "1024", work / "launcher.png",
                    "--out", icon / "launcher.png"], check=True, stdout=subprocess.DEVNULL)
    (icon / "Contents.json").write_text(json.dumps({
        "images": [{"idiom": "universal", "platform": "ios",
                    "size": "1024x1024", "filename": "launcher.png"}],
        "info": metadata,
    }))
    partial = work / "icons.plist"
    subprocess.run(["xcrun", "actool", "--compile", app, "--platform", "iphoneos",
                    "--minimum-deployment-target", "16.0", "--target-device", "iphone",
                    "--target-device", "ipad", "--app-icon", "AppIcon",
                    "--output-partial-info-plist", partial, catalog], check=True)
    info = app / "Info.plist"
    values = plistlib.loads(info.read_bytes())
    values.update(plistlib.loads(partial.read_bytes()))
    info.write_bytes(plistlib.dumps(values))
