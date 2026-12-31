"""A friend flies the Goblin over a bad connection while the host and a late friend watch.

    python tests/goblin_net.py          (needs GODOT set, or godot on PATH)
"""
import json, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT") or shutil.which("godot") or sys.exit("Set GODOT to the Godot console exe.")
PORT = int(os.environ.get("NET_TEST_PORT", 24680))
FOLDER = Path(tempfile.mkdtemp(prefix="goblin_net_"))
BAD = ["--lag=60", "--jitter=30", "--loss=5"]


def start(name, *args):
    log = open(FOLDER / name, "w", encoding="utf8")
    return subprocess.Popen([GODOT, "--headless", "--path", str(ROOT), "--", f"--name={name}", *args, f"--port={PORT}", "--keys=goblin", "--fighters=0", *BAD],
                            stdout=log, stderr=subprocess.STDOUT)


# Only the host asks for the Goblin, so the friends have to be told.
host = start("host", "--host", "--goblin", "--goblin-watch=80")
time.sleep(3)
flyer = start("flyer", "--join=127.0.0.1")
time.sleep(19)
late = start("late", "--join=127.0.0.1", "--goblin-watch=58")
texts = {}
for name, one in (("flyer", flyer), ("late", late), ("host", host)):
    one.wait()         # each of them ends by itself
    texts[name] = (FOLDER / name).read_text(encoding="utf8", errors="replace")
bad = []
for name, text in texts.items():
    bad += [f"{name}: {line.strip()}" for line in text.splitlines() if "SCRIPT ERROR" in line or line.startswith("FAIL")]
if "KEYS PASS" not in texts["flyer"]:
    bad.append("flyer: did not finish")
for name in ("host", "late"):
    line = next((x for x in texts[name].splitlines() if x.startswith("WATCH ")), None)
    if line is None:
        bad.append(f"{name}: saw nothing")
        continue
    r = json.loads(line[6:])
    print(name, r)
    if not r["here"] or not r["seat"]:
        bad.append(f"{name}: no Goblin aboard")
    whole = [0, 1, 2, 1, 2, 4]       # in, on the trapeze, away, hooked, away, lost
    if r["states"] != whole if name == "host" else r["states"] != whole[-len(r["states"]):] or len(r["states"]) < 4:
        bad.append(f"{name}: saw it go through {r['states']}")
    if not 0.0 <= r["slip"] < 0.5:
        bad.append(f"{name}: it slips by {r['slip']:.2f} m")
    if not r["dead"] or r["weight"] != 900:
        bad.append(f"{name}: did not notice the end")
if bad:
    print("\n".join(texts["flyer"].splitlines()[-25:]))
print("\n".join(bad) or "all good")
print("GOBLIN NET", "FAIL" if bad else "PASS")
sys.exit(1 if bad else 0)
