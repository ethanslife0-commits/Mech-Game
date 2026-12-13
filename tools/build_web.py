"""Builds the browser version and zips it for itch.io.

Run from the project folder:   python tools/build_web.py
Makes build/reggies_web.zip. Upload that file to the itch.io page (replace the old one).
Needs Godot 4.8 with its web export templates installed (see docs/WEB_BUILD.md).
"""
import os
import subprocess
import sys
import zipfile

GODOT = os.environ.get("GODOT", r"C:\Users\Rober\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe")
OUT_DIR = os.path.join("build", "web")
ZIP = os.path.join("build", "reggies_web.zip")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for f in os.listdir(OUT_DIR):   # no leftovers from older builds
        os.remove(os.path.join(OUT_DIR, f))
    r = subprocess.run([GODOT, "--headless", "--path", ".", "--export-release", "Web",
                        os.path.join(OUT_DIR, "index.html")])
    if r.returncode != 0 or not os.path.exists(os.path.join(OUT_DIR, "index.html")):
        sys.exit("Export failed.")
    with zipfile.ZipFile(ZIP, "w", zipfile.ZIP_DEFLATED) as z:
        for f in os.listdir(OUT_DIR):
            z.write(os.path.join(OUT_DIR, f), f)   # index.html must sit at the top of the zip
    print("Made %s (%d MB)" % (ZIP, os.path.getsize(ZIP) // 1048576))


if __name__ == "__main__":
    main()
