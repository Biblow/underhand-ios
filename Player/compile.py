"""Compile the SDL player and the runtime it uses for an ARM64 iPhone."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess
import sys

work, host_source, executable = map(Path, sys.argv[1:4])
runtime = work / "Husk/src/translation-layer-next"
shared = work / "Husk/src/translation-layer"
objects_dir = work / "playerbuild"
objects_dir.mkdir(exist_ok=True)
sdk = subprocess.check_output(
    ["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], text=True
).strip()
compiler = [
    "xcrun", "clang", "-target", "arm64-apple-ios16.0", "-isysroot", sdk,
    "-O1", "-g", "-fobjc-arc", "-ffunction-sections", "-fdata-sections",
    "-I" + str(runtime), "-I" + str(shared), "-Wno-deprecated-declarations",
]
sources = sorted(
    path for path in runtime.iterdir()
    if path.suffix in (".c", ".m") and path.name != "husk-tl-unity-app.c"
)
sources.extend(shared / f"husk-tl-{name}.c" for name in ("elf", "zip", "sound"))
sources.append(host_source)


def compile_source(path):
    output = objects_dir / (path.stem + ".o")
    if not output.exists() or output.stat().st_mtime < path.stat().st_mtime:
        subprocess.run([*compiler, "-c", path, "-o", output], check=True)
    return output


with ThreadPoolExecutor(max_workers=4) as pool:
    objects = list(pool.map(compile_source, sources))

frameworks = (
    "UIKit Metal IOSurface QuartzCore Security CoreText CoreGraphics AudioToolbox "
    "Foundation CoreFoundation ImageIO AVFoundation Accelerate VideoToolbox CoreMedia "
    "CoreVideo WebKit CoreMotion GameController"
).split()
framework_args = [item for name in frameworks for item in ("-framework", name)]
subprocess.run(
    [*compiler, *objects, "-Wl,-dead_strip", "-Wl,-rpath,@executable_path/Frameworks",
     "-lz", "-lm", "-lresolv", "-lsqlite3", *framework_args, "-o", executable],
    check=True,
)
