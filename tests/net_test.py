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
MISSION_SECONDS = 56
HIGH_LONGER = 72   # the bomb falls for 43 seconds, and the shock takes as long to come
PORT = int(os.environ.get("NET_TEST_PORT", 24600))
FOUR = ("fires", "ammunition", "pistol", "bay", "radio", "atomic", "reload")      # scenarios with a fourth player
LATE = 18          # seconds until the fourth player joins, where there is one
AT_ONCE = 4        # scenarios
WARP = 20  # covers ground 20 times faster, handles the same

BAD = ["--lag=100", "--jitter=40", "--loss=5"]
SCENARIOS = {
    "good connection": [],
    "bad connection": BAD,
    "bad, 3000 km out": BAD + ["--start-km=3000"],
    # Friends who start with the wrong plane must switch to the host's.
    "B-17, joiners set to B-29": ["--plane=b17", "--bloodied"],
    # Three gunners against a full wave.
    "a fight, bad connection": BAD + ["--scarred=40", "--first=2", "--fighters=6", "--pause=4", "--distance=1300"],
    # The same with an AI crew in the other six seats.
    "a fight with an AI crew, bad connection": BAD + ["--ai=1", "--first=2", "--fighters=6", "--pause=4", "--distance=1300"],
    # Most of them Ki-45s, which attack from below and with the big cannon.
    "a fight with Nicks, bad connection": BAD + ["--scarred=40", "--first=2", "--fighters=6", "--nicks=4", "--belly=1", "--pause=4", "--distance=900"],
    # One friend goes round treating the others, who are hit far more than usual.
    "medic, bad connection": BAD + ["--first=2", "--fighters=6", "--pause=2", "--distance=1300", "--wounds=6", "--test-wounds", "--bloodied"],
    # One friend puts out a fire and stands by the next, which still burns when a fourth
    # joins. Two engines burn as well, and the fourth puts out one of them.
    "fires, bad connection": BAD + ["--fighters=0", "--test-fires", "--puts-out=1", "--engines-out=1"],
    "fires in a B-17, bad connection": BAD + ["--plane=b17", "--fighters=0", "--test-fires", "--puts-out=1", "--engines-out=1"],
    # One friend fires until their gun is empty, one brings a box to the ball turret and
    # picks up the next. A fourth joins after that. Only the host asked for the limit.
    "ammunition in a B-17, bad connection": BAD + ["--plane=b17", "--fighters=0", "--ammo", "--belts=ball:0,top:60,right_gun:240"],
    # One friend fires a pistol through the wall and then shoots the pilot dead. A fourth
    # joins after that.
    "pistol, bad connection": BAD + ["--fighters=0"],
    "pistol in a B-17, bad connection": BAD + ["--plane=b17", "--fighters=0"],
    # One friend opens the round doors and falls out of the bomb bay. A fourth joins after that.
    "bay doors, bad connection": BAD + ["--mission", "--homeward", "--fighters=0", "--start=0,-22000,2500,0", "--opens-belly=9"],
    # One friend works the radio: warns of the wave and calls our fighters. A fourth joins
    # while they are here.
    "radio, bad connection": BAD + ["--mission", "--start=0,-12000,1219,0", "--fighters=3", "--first=14", "--pause=90"],
    "radio in a B-17, bad connection": BAD + ["--plane=b17", "--mission", "--start=0,-12000,1219,0", "--fighters=3", "--first=14", "--pause=90"],
    # The mission: one friend flies and one drops the bombs.
    "mission, bomb run": BAD + ["--mission", "--fighters=0", "--start=12563,-26820,1219,25"],
    # Only the host asks for these, so the friends have to be told.
    "mission, bomb run with 2,000 lb bombs": BAD + ["--mission", "--bombs=2000", "--fighters=0", "--start=12563,-26820,1219,25"],
    "mission, bomb run in a B-17": BAD + ["--plane=b17", "--mission", "--fighters=0", "--start=12563,-26820,1219,25"],
    # On two engines, the friend in the nose lets all the bombs go.
    "mission, bombs let go": BAD + ["--mission", "--fighters=0", "--start=3000,-7000,1219,25", "--engines=0,1,1,0", "--let-go=12"],
    # A friend flies and one jams the radar, and the AI crew's bombardier steers and drops from the host's PC.
    "mission, bomb run with an AI crew": BAD + ["--ai=1", "--mission", "--fighters=0", "--start=12563,-26820,1219,25"],
    # From 31,000 feet, until the shock wave has passed. A fourth joins while the bomb falls.
    "mission, high, atomic bomb": BAD + ["--mission", "--high", "--bombs=fat-man", "--start=9800,-200857,9449,265"],
    "mission, takeoff in a B-17": BAD + ["--plane=b17", "--mission", "--fighters=0"],
    # Standing at home with one of two targets done. A fourth joins while the ground crew
    # is at work, and then they take off for the other one.
    "mission, reload at base": BAD + ["--mission", "--plan=volcano", "--restock=0", "--service=23", "--fighters=0"],
    "mission, takeoff": BAD + ["--mission", "--fighters=0"],
    "smoothing off (must fail)": BAD + ["--no-smoothing"],
}


# "net_test.py fight 3" runs only scenarios with "fight" in the name, three of each.
# Anything after that goes to the game: "net_test.py fight 3 --throttle=32".
if len(sys.argv) > 1:
    SCENARIOS = {f"{title}{' ' * k}": extra + sys.argv[3:] for title, extra in SCENARIOS.items() if (title == sys.argv[1] if sys.argv[1] in SCENARIOS else sys.argv[1] in title)
                 for k in range(int(sys.argv[2]) if len(sys.argv) > 2 else 1)}


def start(name, port, folder, extra, role):
    # The host stays until last, otherwise it would end everyone's flight early.
    seconds = MISSION_SECONDS if "--mission" in extra else SECONDS
    if "--mission" in extra and not any(x.startswith("--start") for x in extra):
        seconds += 18            # a loaded plane needs its time to get off the ground
    if "--high" in extra or "--longer" in extra:
        seconds += HIGH_LONGER
    if any(x.startswith("--service") for x in extra):
        seconds += 14            # they take off later
    if name == "host":
        seconds += 6
    if name == "late":
        seconds -= LATE - 2      # still before the host, but not while the wheels are only starting to move
    cmd = [GODOT, "--headless", "--path", str(ROOT), "--", f"--name={name}", f"--port={port}",
           f"--report={folder / (name + '.json')}", f"--duration={seconds}", "--expect=3",
           f"--warp={1 if '--mission' in extra else WARP}", *role, *extra]
    log = open(folder / (name + ".log"), "w")
    return subprocess.Popen(cmd, stdout=log, stderr=subprocess.STDOUT)


def fight_problems(rows, aboard=3, extra=()):
    """Whether three gunners saw, and won, the same fight."""
    out = []
    host = rows[0][1]
    for name, r in rows:
        def need(ok, text):
            if not ok:
                out.append(f"{name}: {text}")
        need(r["crew"] == aboard, f"sees {r['crew']} crew, not {aboard}")
        need(r["fighters_seen"] >= 6, f"only saw {r['fighters_seen']} fighters")
        nicks = "--nicks=4" in extra          # that one is about them, not about the shooting
        need(nicks or r["fired"] > 20, f"only saw {r['fired']} rounds fired")
        need(nicks or abs(r["fired"] - host["fired"]) <= 15 + host["fired"] * 0.15, f"saw {r['fired']} rounds fired, the host {host['fired']}")
        need(abs(r["kills"] - host["kills"]) <= 1, f"counts {r['kills']} shot down, the host {host['kills']}")
        need(abs(r["bomber_hits"] - host["bomber_hits"]) <= 12, f"counts {r['bomber_hits']} hits on the bomber, the host {host['bomber_hits']}")
        need(abs(r["holes"] - host["holes"]) <= 12 and (r["holes"] >= 40 or "--scarred=40" not in extra), f"sees {r['holes']} holes in the plane, the host {host['holes']}")
        need(abs(r["glass"] - host["glass"]) <= 6 and all(x == y for x, y in zip(r["first_glass"], host["first_glass"])) and (r["glass"] >= 12 or "--scarred=40" not in extra), f"sees {r['glass']} marks on glass and turrets, the host {host['glass']}")
        need(r["fighter_slip_p99"] < 0.6, f"fighters slip, 99th percentile {r['fighter_slip_p99']:.2f} m")
        need(r["fighter_slip_max"] < 4.0, f"worst fighter slip {r['fighter_slip_max']:.2f} m")
        need(r["roll_jump_deg"] < 0.12, f"horizon jerks by {r['roll_jump_deg']:.2f} degrees")
        mine, theirs = r["nicks"], host["nicks"]
        if nicks:
            need(len(mine) >= 4 and sum(mine.values()) > 5, f"saw {len(mine)} Nicks, for {sum(mine.values()):.0f} s below")
            need(set(mine) ^ set(theirs) <= {max(mine | theirs)}, f"saw the Nicks {sorted(mine)}, the host {sorted(theirs)}")
            need(all(abs(mine[n] - theirs[n]) < 4.0 for n in mine if n in theirs), f"saw them below for {mine}, the host {theirs}")
            need(r["shells"] == host["shells"] or abs(r["shells"] - host["shells"]) <= 2, f"{r['shells']} big shells hit, the host {host['shells']}")
    if "--nicks=4" in extra:
        return out
    if host["kills"] < 1:
        out.append("nobody shot anything down")
    if not any(r["hit"] for _, r in rows[1:]):
        out.append("no friend hit anything")
    return out


def medic_problems(rows):
    """Whether everyone agrees on who was wounded, treated and passed out."""
    out = []
    host = rows[0][1]["wounds"]
    for name, r in rows:
        w = r["wounds"]
        if r["crew"] != 3:
            out.append(f"{name}: sees {r['crew']} crew, not 3")
        for key in ("hits", "faints", "treated", "times", "down", "dressed"):
            if w[key] != host[key]:
                out.append(f"{name}: {key} {w[key]}, the host {host[key]}")
    if host["hits"] < 2 or host["faints"] < 1 or host["treated"] < 2:
        out.append(f"too little happened: {host['hits']} wounds, {host['faints']} passed out, {host['treated']} treated")
    return out


def pistol_problems(rows):
    """Whether everyone agrees on the holes and on who was shot."""
    out = []
    host = rows[0][1]
    if [name for name, _ in rows] != ["host", "pilot", "walker", "late"]:
        out.append("somebody is missing")
    for name, r in rows:
        for key in ("dead", "down", "times"):
            if r["wounds"][key] != host["wounds"][key]:
                out.append(f"{name}: {key} {r['wounds'][key]}, the host {host['wounds'][key]}")
        if r["pistols"]["holes"] != host["pistols"]["holes"]:
            out.append(f"{name}: other holes than the host")
        if name != "walker" and not r["pistols"]["seen"]:
            out.append(f"{name}: never saw a pistol in anyone's hand")
        if r["pistols"]["watching"] != (name == "pilot"):
            out.append(f"{name}: watching others {r['pistols']['watching']}")
    walker = dict(rows).get("walker")
    if walker and host["pistols"]["used"] != [walker["pistols"]["mine"]]:
        out.append(f"the host counted {host['pistols']['used']} rounds, not {walker['pistols']['mine']}")
    if len(host["pistols"]["holes"]) < 4 or list(host["wounds"]["dead"].values()).count(True) != 1:
        out.append(f"too little happened: {len(host['pistols']['holes'])} holes, dead {host['wounds']['dead']}")
    return out


def blood_problems(rows, least):
    """Whether everyone has the same blood in the same places, also from before they joined."""
    out = []
    host = rows[0][1]["blood"]
    for name, r in rows[1:]:
        mine = r["blood"]
        other = [k for k in mine if k in host and mine[k] != host[k]]
        missing = [k for k in host if k not in mine and int(k) < max(map(int, mine), default=0)]
        if other or missing:
            out.append(f"{name}: {len(other)} marks of blood differ from the host's, {len(missing)} are missing")
        if len(mine) < least:
            out.append(f"{name}: only {len(mine)} marks of blood, expected {least}")
    return out


def bay_problems(rows):
    """Whether everyone agrees that the walker opened both doors and fell out."""
    out = []
    host = rows[0][1]
    if [name for name, _ in rows] != ["host", "pilot", "walker", "late"]:
        out.append("somebody is missing")
    for name, r in rows:
        if r["bay"]["open"] != [True, True]:
            out.append(f"{name}: doors {r['bay']['open']}")
        if r["bay"]["first"] != {"lower_front": "right", "lower_back": "right", "tail": "right"}:
            out.append(f"{name}: turret switches {r['bay']['first']}")
        if r["wounds"]["dead"] != host["wounds"]["dead"]:
            out.append(f"{name}: dead {r['wounds']['dead']}, the host {host['wounds']['dead']}")
        if name in ("host", "pilot") and not 30.0 < r["bay"]["fell"] < 1200.0:
            out.append(f"{name}: saw the walker fall {r['bay']['fell']:.0f} m")
        if name in ("host", "pilot") and r["bay"]["hop"] > 12.0:
            out.append(f"{name}: the walker jumps {r['bay']['hop']:.1f} m in one frame")
        if r["bay"]["blood"]:
            out.append(f"{name}: blood in the bay")
    if list(host["wounds"]["dead"].values()).count(True) != 1:
        out.append(f"dead: {host['wounds']['dead']}")
    return out


def fire_problems(rows):
    """Whether everyone sees the same fires, and who has which extinguisher."""
    out = []
    host = rows[0][1]["fires"]
    for name, r in rows:
        f = r["fires"]
        if r["crew"] != 4:
            out.append(f"{name}: sees {r['crew']} crew, not 4")
        for key in ("started", "put_out", "held", "shown", "engines", "bottles", "engines_started"):
            if f[key] != host[key]:
                out.append(f"{name}: {key} {f[key]}, the host {host[key]}")
        if f["burning"].keys() != host["burning"].keys() or any(abs(f["burning"][k] - v) > 0.05 for k, v in host["burning"].items()):
            out.append(f"{name}: burning {f['burning']}, the host {host['burning']}")
        if any(abs(a - b) > 0.05 for a, b in zip(f["charge"], host["charge"])):
            out.append(f"{name}: extinguishers {f['charge']}, the host {host['charge']}")
        if not f["seen_spray"] and name != "late":
            out.append(f"{name}: never saw anybody spray")
    if len(rows) != 4 or host["put_out"] != 1 or len(host["burning"]) != 1 or host["held"].keys() != {"walker"} \
            or len(host["engines"]) != 1 or host["bottles"] != 2:
        out.append(f"not what should have happened: {host}")
    return out


def ammo_problems(rows):
    """Whether everyone sees the same rounds and boxes."""
    out = []
    host = rows[0][1]["ammo"]
    for name, r in rows:
        f = r["ammo"]
        if r["crew"] != 4:
            out.append(f"{name}: sees {r['crew']} crew, not 4")
        for key in ("limited", "boxes", "carried", "shown"):
            if f[key] != host[key]:
                out.append(f"{name}: {key} {f[key]}, the host {host[key]}")
        if any(abs(f["left"].get(k, -99) - v) > 3 for k, v in host["left"].items()):
            out.append(f"{name}: left {f['left']}, the host {host['left']}")
        if name == "pilot" and not 100 < r["fired"] < 260:
            out.append(f"{name}: fired {r['fired']} times with 240 rounds")
    if len(rows) != 4 or host["left"]["right_gun"] != 0 or host["left"]["ball"] != 100 or host["left"]["top"] != 60 or host["carried"] != 1 \
            or [b[4] for b in host["boxes"]].count("walker") != 1 or host["shown"] != 1:
        out.append(f"not what should have happened: {host}")
    return out


def mission_problems(title, rows):
    """Whether everyone flew the same mission."""
    aboard = 9 if "AI crew" in title else len(rows)
    out = []
    host = rows[0][1]["mission"]
    host_atom = rows[0][1]["atom"]
    for name, r in rows:
        def need(ok, text):
            if not ok:
                out.append(f"{name}: {text}")
        m = r["mission"]
        need(r["crew"] == aboard, f"sees {r['crew']} crew, not {aboard}")
        need(m["on"], "is not on a mission")
        for key in ["step", "bombs", "craters", "flat", "kind", "widest", "plan", "at", "sortie", "to_do", "land"]:
            need(m[key] == host[key], f"{key} is {m[key]}, the host has {host[key]}")
        need(all(abs(a - b) < 0.001 for a, b in zip(m["harm"], host["harm"])), "sees other damage than the host")
        need(r["outside_frames"] == 0, f"{r['outside_frames']} frames with someone outside the hull")
        need(r["roll_jump_deg"] < 0.12, f"horizon jerks by {r['roll_jump_deg']:.2f} degrees")
        need(r["heading_jump_deg"] < 0.12, f"heading jerks by {r['heading_jump_deg']:.2f} degrees")
        need(r["height_jump_m"] < 0.06, f"height jerks by {r['height_jump_m']:.3f} m")
        need(r["ground_skip_m"] < 0.3, f"ground skips by {r['ground_skip_m']:.2f} m")
        need(m["kind"] == (5 if "2,000" in title else 10 if "atomic" in title else 2), f"carries bombs of kind {m['kind']}")
        if "atomic" in title:
            a, b = r["atom"], host_atom
            need(a["high"], "is not on the high mission")
            need(m["bombs"] == 0 and a["on"], "the bomb never went off")
            need(abs(a["x"] - b["x"]) < 1 and abs(a["z"] - b["z"]) < 1, f"it went off at {a['x']:.0f}, {a['z']:.0f}, for the host at {b['x']:.0f}, {b['z']:.0f}")
            need(a["felt"] == 2, f"felt {a['felt']} shocks")
            need(abs(a["felt_at"] - b["felt_at"]) < 250, f"felt it {a['felt_at']:.0f} m away, the host {b['felt_at']:.0f}")
            need(a["dead"] == 0, f"{a['dead']} dead")
            need(m["step"] == 3, f"is on step {m['step']}, not on the way home")
        elif "let go" in title:
            need(m["bombs"] == 0 and m["let_go"] == 40, f"{m['bombs']} bombs left, {m['let_go']} let go")
            need(m["craters"] == 0 and m["flat"] == 0, "the bombs went off")
            need(abs(m["pounds"] - host["pounds"]) < 60 and m["pounds"] < 110000, f"weighs {m['pounds']:.0f} lb, for the host {host['pounds']:.0f}")
            need(m["climb"] > 0.2, f"cannot climb without the bombs, {m['climb']:.2f} m/s")
            need(m["step"] in (3, 4), f"is on step {m['step']}, not on the way home")
        elif "bomb" in title:
            need(m["bombs"] == 0, f"{m['bombs']} bombs left")
            need(m["falling_seen"] >= (3 if "2,000" in title else 6 if "B-17" in title else 8), f"only saw {m['falling_seen']} bombs fall at once")
            need(m["flat"] >= 1, "no building was destroyed")
            need(m["shells"] > 60 and abs(m["shells"] - host["shells"]) <= 40, f"saw {m['shells']} flak shells, the host {host['shells']}")
            need(abs(m["hits"] - host["hits"]) <= 12, f"counts {m['hits']} hits, the host {host['hits']}")
            need(all(abs(a - b) < 0.4 for a, b in zip(m["engines"], host["engines"])), "sees other engine damage than the host")
            need(m["step"] == 3, f"is on step {m['step']}, not on the way home")
        else:
            need(m["step"] == 1 and m["altitude"] > 40, f"never got away: step {m['step']}, {m['altitude']:.0f} m up")
            need(m["gear"] < 0.9, "the wheels never came up")
        if "reload" in title:
            need(m["sortie"] == 2 and m["bombs"] == 40, f"flight {m['sortie']} with {m['bombs']} bombs")
            need(m["at"] == 1 and m["to_do"] == 1 and m["flat"] == 22, f"target {m['at']} is next, {m['to_do']} left, {m['flat']} buildings flat")
            need(min(m["fuel"]) > 0.90, f"fuel {m['fuel']}")
    return out


def problems(name, r, plane):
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
    need(r["below_floor"] < 0.05, f"someone sank {r['below_floor']:.2f} m into the floor")
    need(r["plane"] == plane, f"is in a {r['plane']}, not a {plane}")
    need(r["crawled_s"] > 3, f"only saw {r['crawled_s']:.1f} s of crawling")
    # Half of the B-17's round trip is a slow crawl, to the nose and to the tail.
    need(r["walked_m"] > (15 if plane == "b17" else 20), f"others only walked {r['walked_m']:.0f} m")
    # Walking speed is 1.7 m/s. Anything well above that is a visible skip.
    need(r["walk_speed_p99"] < 2.1, f"walkers skip, 99th percentile {r['walk_speed_p99']:.1f} m/s")
    need(r["walk_speed_max"] < 4.0, f"worst walker skip {r['walk_speed_max']:.1f} m/s")
    need(r["roll_jump_deg"] < 0.12, f"horizon jerks by {r['roll_jump_deg']:.2f} degrees at {r['roll_jump_at']:.1f} s")
    need(r["heading_jump_deg"] < 0.12, f"heading jerks by {r['heading_jump_deg']:.2f} degrees")
    # One meter of ground is under a third of a pixel from bombing height.
    need(r["ground_skip_m"] < 1.0, f"ground skips by {r['ground_skip_m']:.2f} m")
    return out


def radio_problems(rows):
    """Whether everyone sees what the friend at the radio did."""
    out = []
    host = rows[0][1]["radio"]
    for name, r in rows:
        f = r["radio"]
        for key in ("calls", "escort", "code", "wave", "told", "ours"):
            if f[key] != host[key]:
                out.append(f"{name}: {key} {f[key]}, the host {host[key]}")
        if not f["heard"] and name != "late":
            out.append(f"{name}: never got the warning")
    if len(rows) != 4 or host["warnings"] < 1 or host["calls"] != 1 or host["escort"] != 2 or host["ours"] < 1:
        out.append(f"not what should have happened: {host}")
    return out


def fly(scenarios):
    """Flies a few scenarios at once and says whether any of them failed."""
    base = Path(tempfile.mkdtemp(prefix="bomber-net-"))
    running = {}
    for i, (title, extra) in enumerate(scenarios.items()):
        folder = base / str(i)
        folder.mkdir()
        port = PORT + i
        running[title] = (folder, [
            start("host", port, folder, extra, ["--host", "--bot=left" if "fight" in title or "medic" in title or "fires" in title else "--bot=walker"])])
    time.sleep(1.5)
    for i, (title, extra) in enumerate(scenarios.items()):
        folder, procs = running[title]
        join = "--join=127.0.0.1"
        extra = ["--longer" if x == "--high" else x for x in extra if not x.startswith(("--plane", "--bombs", "--plan=", "--restock", "--ammo", "--belts"))]
        if "ammunition" in title:
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=right", "--face=0,-5", "--trigger"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=runner"]))
            continue
        if "radio" in title:
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=mission"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=radio"]))
            continue
        if "mission" in title:
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=mission"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=radio" if "AI crew" in title else "--bot=bomber" if "bomb" in title else "--bot=walker"]))
            continue
        if "fires" in title:
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=pilot"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=fireman"]))
            continue
        if "pistol" in title:
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=pilot"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=gunman"]))
            continue
        if "bay" in title:
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=pilot"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=jumper"]))
            continue
        if "medic" in title:
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=top"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=medic"]))
            continue
        if "fight" in title:
            # A friend gets the busiest seat, so their hits always get tested.
            procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=top"]))
            procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=tail"]))
            continue
        procs.append(start("pilot", PORT + i, folder, extra, [join, "--bot=pilot", "--from=2", "--until=11", "--again=17"]))
        procs.append(start("walker", PORT + i, folder, extra, [join, "--bot=walker"]))
    if any(any(x in title for x in FOUR) for title in scenarios):
        time.sleep(LATE)
        for i, (title, extra) in enumerate(scenarios.items()):
            if any(x in title for x in FOUR):
                running[title][1].append(start("late", PORT + i, running[title][0], ["--longer" if x == "--high" else x for x in extra if not x.startswith(("--plane", "--bombs", "--plan=", "--restock", "--ammo", "--belts"))], ["--join=127.0.0.1", "--bot=engineer"]))
    failed = False
    for title, (folder, procs) in running.items():
        for p in procs:
            try:
                p.wait(MISSION_SECONDS + 60 + (HIGH_LONGER if "atomic" in title else 0))
            except subprocess.TimeoutExpired:
                p.kill()
        found, rows = [], []
        plane = "b17" if "--plane=b17" in scenarios[title] else "b29"
        for name in ["host", "pilot", "walker"] + ["late"] * (any(x in title for x in FOUR)):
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
            if r["let_through"] < 1:
                found.append(f"{name}: the network library held messages back, down to {r['let_through']:.0%}")
            if not any(x in title for x in ("fight", "mission", "medic", "fires", "pistol", "bay", "radio", "ammunition")):
                found += problems(name, r, plane)
        if "fight" in title and len(rows) == 3:
            found += fight_problems(rows, 9 if "AI crew" in title else 3, scenarios[title])
        if "medic" in title and len(rows) == 3:
            found += medic_problems(rows)
            found += blood_problems(rows, 63)      # 62 from before they joined
        if "pistol" in title:
            found += pistol_problems(rows) if rows else []
        if "bay" in title:
            found += bay_problems(rows) if rows else []
        if "joiners" in title and len(rows) == 3:
            found += blood_problems(rows, 62)
        if "radio" in title:
            found += radio_problems(rows) if rows else []
        if "mission" in title and "AI crew" in title and rows:
            if rows[0][1]["radio"]["jam_seconds"] < 3 or not all(r["radio"]["jammed"] for _, r in rows):
                found.append(f"the radar was not jammed for all: {[r['radio'] for _, r in rows]}")
        if "ammunition" in title:
            found += ammo_problems(rows) if rows else []
        if "fires" in title:
            found += fire_problems(rows) if rows else []
        if "mission" in title and len(rows) >= 3:
            found += mission_problems(title, rows)
        must_fail = "must fail" in title
        good = bool(found) if must_fail else not found
        failed |= not good
        print(f"\n{'PASS' if good else 'FAIL'}  {title}")
        for name, r in rows:
            print(f"   {name:7} {r['flown_km']:5.1f} km  walk p50/p99/max {r['walk_speed_p50']:.2f}/{r['walk_speed_p99']:.2f}/{r['walk_speed_max']:.2f}"
                  f"  roll jerk {r['roll_jump_deg']:.3f}  heading jerk {r['heading_jump_deg']:.3f}"
                  f"  ground skip {r['ground_skip_m']:.2f} m  slow frames {r['long_frames']}/{r['frames']}  let through {r['let_through']:.0%}")
            if r["fighters_seen"]:
                print(f"           fighters {r['fighters_seen']}  slip p99/max {r['fighter_slip_p99']:.2f}/{r['fighter_slip_max']:.2f} m"
                      f"  Nicks {len(r['nicks'])}, {sum(r['nicks'].values()):.0f} s below, {r['shells']} shells"
                      f"  fired {r['fired']}  own hits {r['hit']}  seated {r['seated']:.0f} s  trigger {r['trigger']:.1f} s  shot down {r['kills']}  bomber hit {r['bomber_hits']}")
            if "medic" in title:
                w = r["wounds"]
                print(f"           wounds {w['times']}  passed out {w['faints']}  treated {w['treated']}  own time passed out {w['flown_down']:.0f} s")
            if "pistol" in title:
                print(f"           rounds fired {r['pistols']['mine']}  holes {len(r['pistols']['holes'])}  dead {r['wounds']['dead']}")
            if "bay" in title:
                print(f"           doors {r['bay']['open']}  saw a fall of {r['bay']['fell']:.0f} m, {r['bay']['hop']:.1f} m a frame at most  dead {r['wounds']['dead']}")
            if "--bloodied" in scenarios[title]:
                print(f"           blood in {len(r['blood'])} places")
            if "radio" in title:
                print(f"           radio {r['radio']}")
            if "ammunition" in title:
                print(f"           {r['ammo']}")
            if "atomic" in title:
                print(f"           {r['atom']}")
            if "fires" in title:
                f = r["fires"]
                print(f"           fires {f['started']}  put out {f['put_out']}  burning {f['burning']}  held {f['held']}  engines burning {f['engines']}  engine extinguishers {f['bottles']}")
        for line in list(dict.fromkeys(found))[:9]:
            print(f"   {'(expected) ' if must_fail else ''}{line}")
    print("\nReports:", base, flush=True)
    return failed


def main():
    # Each scenario is three or four copies of the game. More of them at once overload
    # the PC, and then copies lag or never get to report. The long ones go together.
    left = sorted(SCENARIOS.items(), key=lambda one: "--mission" in one[1])
    failed = False
    while left:
        failed = fly(dict(left[:AT_ONCE])) or failed
        left = left[AT_ONCE:]
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
