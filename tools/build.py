"""Makes the zip for friends: the game with its own exe, nothing to install.

    python tools/build.py

It ends up in build/, and in build/next/ while the game in build/ is open. Pushing a version tag makes GitHub do the same and
publish it on the Releases page, see .github/workflows/release.yml. The exe is Godot's own signed program under another name.
It starts the .pck file with the same name beside it, which holds the game.
"""
import datetime
import os
import pathlib
import shutil
import subprocess
import sys
import zipfile

HERE = pathlib.Path(__file__).resolve().parent.parent
NAME = "Bomber Co-op"
godot = pathlib.Path(os.environ.get("GODOT") or pathlib.Path.home() / "Tools/godot-4.8/Godot_v4.8-stable_win64.exe")
godot = godot.with_name(godot.name.replace("_console", ""))
if not godot.exists():
    sys.exit(f"Godot was not found at {godot}. Set GODOT to the full path of the exe.")


def git(*words):
    return subprocess.run(["git", *words], cwd=HERE, capture_output=True, text=True, check=True).stdout.strip()


version = os.environ.get("VERSION") or f"{datetime.date.today()}-{git('rev-parse', '--short', 'HEAD')}"
if not os.environ.get("VERSION") and git("status", "--porcelain"):
    version += "-changed"
    print("There are changes that are not committed. They go into the build too.")


def in_use(exe):
    """Windows does not let anyone write to a program that is running."""
    try:
        with open(exe, "r+b"):
            return False
    except FileNotFoundError:
        return False
    except PermissionError:
        return True


folder = HERE / "build" / NAME
if in_use(folder / f"{NAME}.exe"):
    folder = HERE / "build" / "next" / NAME
    print(f"The game is open, so its folder stays as it is. The new version goes to {folder}")
    if in_use(folder / f"{NAME}.exe"):
        sys.exit("That one is open as well. Close it first.")
if folder.exists():
    shutil.rmtree(folder)
folder.mkdir(parents=True)
pack = folder / f"{NAME}.pck"

# Goes into the .pck, so the game knows its own version. See scripts/update_files.gd.
note = HERE / "version.txt"
note.write_text(version, encoding="utf-8")
try:
    for step in (["--import"], ["--export-pack", "Windows", str(pack)]):
        run = subprocess.run([str(godot), "--headless", "--path", str(HERE), *step], capture_output=True, text=True, errors="replace")
        wrong = [line for line in (run.stdout + run.stderr).splitlines() if "ERROR" in line]
        if run.returncode or wrong:
            sys.exit("\n".join([f"Godot failed at {step[0]} (code {run.returncode}):", *wrong[:20]]))
finally:
    note.unlink()
if not pack.exists():
    sys.exit("Godot did not write the game file.")

shutil.copy2(godot, folder / f"{NAME}.exe")
for text in (HERE / "tools/package").iterdir():
    shutil.copy2(text, folder)
guide = folder / "How to play.txt"
guide.write_text(guide.read_text(encoding="utf-8").replace("VERSION", version, 1), encoding="utf-8")
shutil.copy2(HERE / "CREDITS.md", folder / "Credits.txt")

target = HERE / "build" / f"{NAME.replace(' ', '-')}-{version}.zip"
with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as out:
    for one in sorted(folder.iterdir()):
        out.write(one, f"{NAME}/{one.name}")
print(f"{target}  {target.stat().st_size / 1e6:.0f} MB")
