"""Updates a real packed game, and breaks the update in every way it can break.

    set VERSION=v0.8 and run python tools/build.py, then the same with v0.9
    python tests/update_test.py FOLDER              all of them, FOLDER is for throwaway copies
    python tests/update_test.py FOLDER install      only the ones named

A small server on this PC plays GitHub. The game runs from a copy in FOLDER, off
the screen and without sound. tests/update.gd presses the buttons.
"""
import hashlib
import http.server
import json
import pathlib
import shutil
import subprocess
import sys
import threading
import time
import zipfile

HERE = pathlib.Path(__file__).resolve().parent.parent
NAME = "Bomber Co-op"
EXE, PACK = f"{NAME}.exe", f"{NAME}.pck"
OLD_EXE, OLD_PACK, WORK = f"{EXE}.exe", f"{EXE}.pck", f"{NAME} update"
GAME = [EXE, PACK, "Credits.txt", "Godot license.txt", "How to play.txt"]
# The player's own files. One also keeps the window away from the screen.
EXTRA = {"my notes.txt": "mine", "override.cfg": "[display]\nwindow/size/initial_position_type=0\nwindow/size/initial_position=Vector2i(-5000, 100)\nwindow/size/no_focus=true\n"}
NOTES = (HERE / ".github/release-notes.md").read_text(encoding="utf-8").replace("v0.8", "v0.9").replace("v0.7", "v0.8")

root = pathlib.Path(sys.argv[1]).resolve()
root.mkdir(parents=True, exist_ok=True)
old_zip, new_zip = (HERE / f"build/Bomber-Co-op-{v}.zip" for v in ("v0.8", "v0.9"))
bad = 0


def sha(path):
    with open(path, "rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


class GitHub(http.server.BaseHTTPRequestHandler):
    zip = new_zip
    change, asset, dies, asked = {}, {}, False, []

    def do_GET(self):
        GitHub.asked.append((self.path, self.headers["User-Agent"]))
        if self.path == "/latest":
            tag = self.change.get("tag_name", "v0.9")
            asset = {"name": "Bomber-Co-op.zip", "size": self.zip.stat().st_size, "digest": "sha256:" + sha(self.zip),
                     "browser_download_url": f"{address}/{tag}/Bomber-Co-op.zip"} | self.asset
            data = json.dumps({"tag_name": tag, "body": NOTES, "assets": [asset]} | self.change).encode()
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        elif self.path.startswith("/v"):          # like GitHub, the file is somewhere else
            self.send_response(302)
            self.send_header("Location", f"{address}/files/zip?signed=yes")
            self.send_header("Content-Length", "0")
            self.end_headers()
        else:
            size = self.zip.stat().st_size
            self.send_response(200)
            self.send_header("Content-Length", str(size))
            self.end_headers()
            sent = 0
            with open(self.zip, "rb") as file:
                while part := file.read(1 << 20):
                    if self.dies and sent > size * 0.4:
                        self.connection.close()
                        return
                    try:
                        self.wfile.write(part)
                    except OSError:
                        return
                    sent += len(part)
                    time.sleep(0.01)

    def log_message(self, *_):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), GitHub)
address = f"http://127.0.0.1:{server.server_port}"
threading.Thread(target=server.serve_forever, daemon=True).start()


def check(good, what):
    global bad
    bad += not good
    print("PASS " if good else "FAIL ", what, flush=True)


def fresh():
    """A v0.8 as a player has it, with some files of their own."""
    folder = root / "game" / NAME
    for old in (folder.parent, root / "new"):
        if old.exists():
            shutil.rmtree(old)
    with zipfile.ZipFile(old_zip) as out:
        out.extractall(folder.parent)
    for name, text in EXTRA.items():
        (folder / name).write_text(text)
    return folder


def play(folder, do, exe=EXE, server_=None, size="1280x720", limit=100):
    """Starts the game and waits until it, and whatever it started, is done."""
    out = root / "out"
    out.mkdir(exist_ok=True)
    log = out / "log.txt"
    log.unlink(missing_ok=True)
    GitHub.asked = []
    said = open(out / "game.txt", "w+", encoding="utf-8", errors="replace")
    first = subprocess.Popen([folder / exe, "--resolution", size, "--", "--keys=update", f"--update-server={server_ or address}", f"--do={do}", f"--out={out}"],
                             stdout=said, stderr=subprocess.STDOUT)
    until = time.time() + limit
    while time.time() < until and (not log.exists() or ": end" not in log.read_text(encoding="utf-8")):
        time.sleep(0.3)
    text = log.read_text(encoding="utf-8") if log.exists() else ""
    print("      " + text.strip().replace("\n", "\n      "))
    # Windows lets nobody write to an exe that still runs.
    until = time.time() + 30
    while time.time() < until:
        try:
            open(folder / exe, "r+b").close()
            break
        except OSError:
            time.sleep(0.3)
    if first.poll() is None:
        first.kill()
        check(False, "the game had to be stopped")
    said.seek(0)
    if "SCRIPT ERROR" in (errors := said.read()):
        check(False, "no script errors: " + errors[errors.index("SCRIPT ERROR"):][:400])
    return text


def holds(folder, source, exe_too=True):
    """Whether the folder has exactly this version, plus the player's own files."""
    names = sorted(p.name for p in folder.iterdir())
    if names != sorted(GAME + list(EXTRA)):
        print("      it holds", names, [p.name for p in (folder / WORK).glob("*")])
        return False
    with zipfile.ZipFile(source) as inside:
        for name in GAME:
            with inside.open(f"{NAME}/{name}") as file:
                if hashlib.file_digest(file, "sha256").hexdigest() != sha(folder / name):
                    print("      differs:", name)
                    return False
    return all((folder / name).read_text() == text for name, text in EXTRA.items())


def remade(name, change):
    """The new zip with something different in it."""
    path = root / name
    with zipfile.ZipFile(new_zip) as inside, zipfile.ZipFile(path, "w") as out:
        for one in inside.namelist():
            out.writestr(one, change(one, inside.read(one)))
        if name == "escape.zip":
            out.writestr(f"{NAME}/../../escaped.txt", "out")
    return path


def refused(what, do="install", says="", server_=None, asked=None):
    folder = fresh()
    text = play(folder, do, server_=server_)
    check(says in text and holds(folder, old_zip), f"{what}: the old version stays as it was")
    if asked is not None:
        check([path for path, _ in GitHub.asked] == asked, f"it asked for {asked}")


def install():
    folder = fresh()
    text = play(folder, "install")
    check("v0.9: notice not shown" in text and holds(folder, new_zip), "installed v0.9, started it and cleaned up")
    check([path for path, _ in GitHub.asked] == ["/latest", "/v0.9/Bomber-Co-op.zip", "/files/zip?signed=yes", "/latest"], "one question per start")
    check({who for _, who in GitHub.asked} == {"bomber-coop-game"}, "and says no more than its name")


def new_exe():
    GitHub.zip = remade("new_exe.zip", lambda name, data: data + b"\0" * 16 if name.endswith(".exe") else data)
    folder = fresh()
    text = play(folder, "install")
    check("v0.9: notice not shown" in text and holds(folder, GitHub.zip), "also with another exe, from a newer Godot")


def checksum():
    GitHub.asset = {"digest": "sha256:" + "0" * 64}
    refused("wrong checksum", says="arrived damaged")


def dies():
    GitHub.dies = True
    refused("server dies halfway", says="Check your internet connection")


def cancel():
    refused("cancel", "cancel", says='said: "", button "Update now"')


def later():
    refused("later", "later", says="later: notice gone, menu there", asked=["/latest"])


def no_digest():
    GitHub.asset = {"digest": None}
    refused("no checksum from GitHub", says="no button to install", asked=["/latest"])


def escape():
    GitHub.zip = remade("escape.zip", lambda _, data: data)
    refused("a zip that wants out of its folder", says="not what the game expected")
    check(not list(root.rglob("escaped.txt")), "and nothing got out")


def locked():
    folder = fresh()
    with open(folder / PACK, "rb"):
        text = play(folder, "install")
    check("still using" in text and holds(folder, old_zip), "a file in use: the old version stays as it was")


def no_folder():
    folder = fresh()
    (folder / WORK).write_text("a file where the folder should go")
    text = play(folder, "install")
    check("cannot write" in text and (folder / WORK).is_file(), "cannot make a folder there: says so")
    (folder / WORK).unlink()
    check(holds(folder, old_zip), "and the old version stays as it was")


def no_room():
    GitHub.asset = {"size": 10 ** 15}
    refused("no room on the drive", says="not enough room", asked=["/latest"])


def offline():
    refused("offline", says="nothing newer", server_="http://127.0.0.1:9")


def limited():
    GitHub.change = {"tag_name": None, "message": "API rate limit exceeded"}
    refused("rate limited", says="nothing newer")


def older():
    for tag in ("v0.7", "v0.8", "2026-12-30-abc"):
        GitHub.change = {"tag_name": tag}
        refused(f"{tag} on GitHub", says="nothing newer", asked=["/latest"])


def elsewhere():
    refused("a server that is not this PC", says="nothing newer", server_="http://localhost:9", asked=[])


def halfway():
    """The power goes after each step of the swap. The next start must mend it."""
    steps = [(PACK, OLD_PACK), (EXE, OLD_EXE), (f"{WORK}/{EXE}", EXE), (f"{WORK}/{PACK}", PACK)]
    for many in range(len(steps) + 1):
        folder = fresh()
        with zipfile.ZipFile(new_zip) as inside:
            inside.extractall(root / "new")
        (root / "new" / NAME).rename(folder / WORK)
        (folder / WORK / "update.cfg").write_text('[update]\n\nfrom="v0.8"\nto="v0.9"\n')
        for old, new in steps[:many]:
            (folder / old).rename(folder / new)
        if many == 4:                             # and what it wrote last never reached the disk
            (folder / PACK).write_bytes(b"\0" * 5_000_000)
        text = play(folder, "look", exe=EXE if (folder / EXE).exists() else OLD_EXE)
        check("v0.8: notice shown, v0.9" in text and holds(folder, old_zip), f"power cut after step {many}: v0.8 mended itself")


def pictures():
    folder = fresh()
    for size in ("1280x720", "1920x1080"):
        play(folder, "cancel", size=size)
    print("      pictures are in", root / "out")


everything = [install, new_exe, checksum, dies, cancel, later, no_digest, escape, locked, no_folder, no_room, offline, limited, older, elsewhere, halfway]
for case in [globals()[name] for name in sys.argv[2:]] or everything:
    print(case.__name__, flush=True)
    GitHub.zip, GitHub.change, GitHub.asset, GitHub.dies = new_zip, {}, {}, False
    case()
print("UPDATE TEST PASS" if not bad else f"UPDATE TEST FAIL: {bad}")
sys.exit(bool(bad))
