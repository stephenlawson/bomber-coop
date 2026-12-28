"""Flies real multiplayer sessions on this PC and checks that they look smooth.

Each scenario starts three separate copies of the game: a host, a pilot and a
walker. They talk over the network with a simulated bad connection. Halfway
through, the pilot leaves the seat and later takes it back.

    python tests/net_test.py            (needs GODOT set, or godot on PATH)
"""
import json, os, shutil, subprocess, sys, tempfile, time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT") or shutil.which("godot") or sys.exit("Set GODOT to the Godot console exe.")
SECONDS = 30
WARP = 20  # covers ground 20 times faster, handles the same

BAD = ["--lag=100", "--jitter=40", "--loss=5"]
SCENARIOS = {
    "good connection": [],
    "bad connection": BAD,
    "bad, 3000 km out": BAD + ["--start-km=3000"],
    "smoothing off (must fail)": BAD + ["--no-smoothing"],
}


def start(name, port, folder, extra, role):
    # The host stays until last, otherwise it would end everyone's flight early.
    seconds = SECONDS + 6 if name == "host" else SECONDS
    cmd = [GODOT, "--headless", "--path", str(ROOT), "--", f"--name={name}", f"--port={port}",
           f"--report={folder / (name + '.json')}", f"--duration={seconds}", "--expect=3",
           f"--warp={WARP}", *role, *extra]
    log = open(folder / (name + ".log"), "w")
    return subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT)


def problems(name, r):
    """What a player would notice, as a list of complaints."""
    out = []
    def need(ok, text):
        if not ok:
            out.append(f"{name}: {text}")
    need(r["crew"] == 3, f"sees {r['crew']} crew, not 3")
    need(r["flown_km"] >= 30, f"only flew {r['flown_km']:.1f} km")
    need(len(r["pilots_seen"]) >= 2, "never saw the pilot change")
    need(r["falls"] == 0, f"fell out of the plane {r['falls']} times")
    need(r["outside_frames"] == 0, f"{r['outside_frames']} frames with someone outside the hull")
    need(r["lowest_y"] > -0.80, f"someone sank to {r['lowest_y']:.2f} m")
    need(r["walked_m"] > 25, f"others only walked {r['walked_m']:.0f} m")
    # Walking speed is 1.7 m/s. Anything well above that is a visible skip.
    need(r["walk_speed_p99"] < 2.1, f"walkers skip, 99th percentile {r['walk_speed_p99']:.1f} m/s")
    need(r["walk_speed_max"] < 4.0, f"worst walker skip {r['walk_speed_max']:.1f} m/s")
    need(r["roll_jump_deg"] < 0.12, f"horizon jerks by {r['roll_jump_deg']:.2f} degrees at {r['roll_jump_at']:.1f} s")
    need(r["heading_jump_deg"] < 0.12, f"heading jerks by {r['heading_jump_deg']:.2f} degrees")
    # One meter of ground is under a third of a pixel from bombing height.
    need(r["ground_skip_m"] < 1.0, f"ground skips by {r['ground_skip_m']:.2f} m")
    return out


def main():
    base = Path(tempfile.mkdtemp(prefix="bomber-net-"))
    running = {}
    for i, (title, extra) in enumerate(SCENARIOS.items()):
        folder = base / str(i)
        folder.mkdir()
        port = 24600 + i
        running[title] = (folder, [
            start("host", port, folder, extra, ["--host", "--bot=walker"])])
    time.sleep(1.5)
    for i, (title, extra) in enumerate(SCENARIOS.items()):
        folder, procs = running[title]
        join = "--join=127.0.0.1"
        procs.append(start("pilot", 24600 + i, folder, extra, [join, "--bot=pilot", "--from=2", "--until=11", "--again=17"]))
        procs.append(start("walker", 24600 + i, folder, extra, [join, "--bot=walker"]))
    failed = False
    for title, (folder, procs) in running.items():
        for p in procs:
            try:
                p.wait(SECONDS + 25)
            except subprocess.TimeoutExpired:
                p.kill()
        found, rows = [], []
        for name in ["host", "pilot", "walker"]:
            path = folder / (name + ".json")
            log = (folder / (name + ".log")).read_text(errors="replace")
            for line in log.splitlines():
                # Godot says this once when a friend quits while a message is on its way.
                if "ERROR" in line and "Unable to send packet on channel 0" not in line:
                    found.append(f"{name}: {line.strip()[:200]}")
            if not path.exists():
                found.append(f"{name}: no report. Log ends: {log[-300:]}")
                continue
            r = json.loads(path.read_text())
            rows.append((name, r))
            found += problems(name, r)
        must_fail = "must fail" in title
        good = bool(found) if must_fail else not found
        failed |= not good
        print(f"\n{'PASS' if good else 'FAIL'}  {title}")
        for name, r in rows:
            print(f"   {name:7} {r['flown_km']:5.1f} km  walk p50/p99/max {r['walk_speed_p50']:.2f}/{r['walk_speed_p99']:.2f}/{r['walk_speed_max']:.2f}"
                  f"  roll jerk {r['roll_jump_deg']:.3f}  heading jerk {r['heading_jump_deg']:.3f}"
                  f"  ground skip {r['ground_skip_m']:.2f} m  slow frames {r['long_frames']}/{r['frames']}")
        for line in list(dict.fromkeys(found))[:9]:
            print(f"   {'(expected) ' if must_fail else ''}{line}")
    print("\nReports:", base)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
