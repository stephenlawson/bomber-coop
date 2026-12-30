"""Steps that GitHub runs to make a release, see .github/workflows/release.yml.

    python tools/ci.py get-godot FOLDER     downloads Godot and checks it
    python tools/ci.py try                  starts the packed game and tests it
"""
import hashlib
import io
import os
import pathlib
import subprocess
import sys
import urllib.request
import zipfile

NAME = "Godot_v4.8-stable_win64.exe.zip"
URL = "https://github.com/godotengine/godot/releases/download/4.8-stable/" + NAME
SHA512 = "77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a"
GAME = pathlib.Path(__file__).resolve().parent.parent / "build/Bomber Co-op/Bomber Co-op.exe"

if sys.argv[1] == "get-godot":
    data = urllib.request.urlopen(URL, timeout=300).read()
    if hashlib.sha512(data).hexdigest() != SHA512:
        sys.exit("Godot's zip is not the one expected. Stopping.")
    zipfile.ZipFile(io.BytesIO(data)).extractall(sys.argv[2])
    print("Godot is in", sys.argv[2], [p.name for p in pathlib.Path(sys.argv[2]).iterdir()])
elif sys.argv[1] == "try":
    run = subprocess.run([str(GAME), "--headless", "--fixed-fps", "60", "--", "--solo", "--mission", "--watch=rules"],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=600)
    print(run.stdout)
    if "RULES PASS" not in run.stdout or "SCRIPT ERROR" in run.stdout:
        sys.exit("The packed game did not pass its check.")
    # A game that does not know its version could never update itself.
    run = subprocess.run([str(GAME), "--headless", "--", "--keys=update"],
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", timeout=300)
    print(run.stdout)
    if "UPDATE PASS" not in run.stdout or "SCRIPT ERROR" in run.stdout or f"version {os.environ.get('VERSION', '')}" not in run.stdout:
        sys.exit("The updater in the packed game did not pass its check.")
