"""Takes the pictures for the README again, after the game has changed.

    python tools/take_pictures.py <new folder> [names...]

Needs Godot in GODOT, or as "godot" on the path, and a graphics card. Most names give one
picture. The ones from a real fight ("hunt" and "series") give several that end in _00, _01
and so on: pick the best one. Nothing in docs/images changes until you copy it there.
"""
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "godot"
SIZE = "1600x900"
AT_ONCE = 3
B17 = "--plane=b17"
FIGHT = "--ai=2 --first=1 --pause=2 --distance=1100 --wounds=0 --fires=0"

# name: (what the picture is of, how to take it)
PICTURES = {}


def look(name, view, args=""):
    """From a spot outside or inside the plane: x,y,z,yaw,pitch,field of view,bank."""
    PICTURES[name] = f"--shots=FOLDER --look={view} --fighters=0 {args}".split()


def seat(name, station, args="", at=6):
    """What the player in this seat sees."""
    PICTURES[name] = f"--bot={station} --snap=FOLDER/{name}.jpg --at={at} {args}".split()


def hunt(name, camera, args="", many=8, fighters=8):
    """A camera that follows fighters in a real fight, with an AI crew at the guns."""
    PICTURES[name] = f"--hunt={camera} --snap=FOLDER/{name}_#.jpg --count={many} --until=55 {FIGHT} --fighters={fighters} {args}".split()


def series(name, station, args="", many=8, fighters=8):
    """What a gunner sees while firing."""
    PICTURES[name] = f"--bot={station} --snap=FOLDER/{name}_#.jpg --count={many} --every=1.1 --when-firing --at=6 {FIGHT} --fighters={fighters} {args}".split()


SEA = "--mission --place=3000,-9000,2900,25,0,0"
RUN = "--mission --fighters=0 --start=12563,-26820,1219,25"

# Fights.
hunt("fight", "chase,17,3.4,46", "--near=210 --every=0.35")
hunt("shot_down", "chase,24,4,50", "--when=down --near=260 --every=0.6")
hunt("b29_turrets", "gun:upper,2.8,0.75,0.8,46")
hunt("b29_belly", "gun:lower,2.9,0.6,1.2,50")
hunt("b29_tail_guns", "gun:tail,3.2,1.4,1.3,52")
hunt("b17_ball_fight", "gun:ball,2.5,0.5,1.7,58", B17)
hunt("b17_top_fight", "gun:top,3.0,0.9,1.0,46", B17)
hunt("b17_fight", "chase,16,3.2,46", f"{B17} --near=210 --every=0.35")
hunt("nick", "chase,15,3.5,46", "--nicks=5 --near=330 --every=0.4 --distance=700", fighters=5)
hunt("nick_below", "chase,16,-3,52", "--nicks=1 --belly=1 --below --near=190 --every=1.3", fighters=1)
PICTURES["nick_below"] = [a.replace("--ai=2", "--ai=0").replace("--until=55", "--until=90") for a in PICTURES["nick_below"]]
series("blister", "left")
series("tail_gunner", "tail")

# Limited ammunition. The first one is what somebody with a box in hand sees.
seat("ammo_carry", "stand", f"{B17} --ammo --fighters=0 --carry=box --stand=0,-0.72,0.9,180,-12 --belts=ball:0,top:90,left_gun:140,tail:300")
look("ammo_boxes", "-0.35,0.75,-1.75,-42,-32,70", f"{B17} --ammo --empty --people=0,-0.75,-3.05,200,box")
series("top_sight", "top")
series("b17_ball", "ball", B17)
series("b17_top", "top", B17)
series("b17_waist_gun", "left", B17)
series("b17_tail_gunner", "tail", B17)

# Outside.
look("outside", "-19,1.0,-25,-139,-2,46,12", SEA)
look("tail", "13,4.5,25,33,-10,50,-10", SEA)
look("b17_outside", "-12,0.8,-17,-140,-2,48,12", f"{SEA} {B17}")
look("b17_ball_out", "-2.0,-2.5,-2.3,-133,18,55", f"{SEA} {B17} --guns=-75,-18")
look("b17_nose_out", "4.2,1.2,-15.2,137,-9,55", f"{SEA} {B17} --guns=15,10")
look("escort", "0,1.2,-18.5,-4,-3,44", f"{SEA} --escort=0,0,-31,215,8")
look("goblin", "-6.8,-4.6,-8.6,-122,9,46", f"{SEA} --goblin --goblin-out=1")
look("goblin_seat", "0,-4.03,0.5,0,-30,78", "--goblin --goblin-out=1")
look("goblin_away", "6.5,-7.4,-13.5,140,8,48", f"{SEA} --goblin --goblin-out=1 --goblin-at=0,-7.5,-6")
look("airfield", "-19,1.5,-25,-141,3,52", "--mission")
look("b17_airfield", "12,0.8,-17,145,4,52", f"--mission {B17}")

# Inside.
look("b17_nose", "0,0.62,-9.9,0,-6,80", f"{SEA} {B17} --empty")
look("b17_cockpit", "0,1.6,-7.3,0,-11,78", f"{SEA} {B17} --empty")
look("b17_passage", "0,1.55,-7.25,0,-34,78", f"{SEA} {B17} --empty")
look("b17_radio_room", "0.1,0.88,-0.9,0,-7,78", f"{SEA} {B17} --empty")
look("b17_waist", "0,0.88,3.9,0,-8,78", f"{SEA} {B17} --empty")
look("cockpit", "-0.70,0.44,-12.35,-14,-8,78,12", SEA)
look("gunners", "0,0.75,3.5,0,-11,78", f"{SEA} --people=-0.84,-1.12,1.75,90,seat 0.84,-1.12,1.75,-90,seat 0,-0.13,1.47,200,seat")

# The bombing.
seat("bombsight", "mission", RUN, 14)
seat("chart", "navigator", "--mission --fighters=0 --start=6000,-14000,1219,25", 8)
look("target", "0,-6,0,0,-40,62", "--mission --bombs=2000 --place=13720,-29330,520,25,0,0 --bombed=2.0")
look("harbor", "0,-6,0,0,-9,55", "--mission --place=13850,-29000,120,25,0,0")
seat("flak", "mission", f"{RUN} --from=-19,7,24,-38,-14,55", 24)

# The other lands, and the ground crew.
look("volcano", "20,9,46,20,-9,58", "--mission --plan=volcano --place=-19500,-20500,520,200,0,0")
look("valley", "-20,10,48,-20,-13,58", "--mission --plan=valley --place=-12300,-35500,620,5,0,0")
look("atoll", "20,11,48,20,-15,58", "--mission --plan=long --place=22800,-7300,560,0,0,0 --bombed=3")
look("reload", "-21,2.2,-22,-136,-3,58", "--mission --plan=volcano --restock=0.5 --service=900")

# The high mission.
PICTURES["leak"] = "--shots=FOLDER --look=13,4,16,30,-12,60 --fighters=0 --damaged=0.62,0.3,0.4,0.7,0.35,0.05,0.9 --mission --start=2000,-9000,1219,25".split()
PICTURES["slumped"] = f"--snap=FOLDER/slumped.jpg --at=6 --fighters=0 {B17} --friend=0,0,1 --friend-seat=pilot --from=0.38,1.6,-7.65,35,-15,65".split()
PICTURES["pistol"] = "--snap=FOLDER/pistol.jpg --at=5 --fighters=0 --pistol".split()
look("atomic_cloud", "-14,8,-50,180,-6,58,5", "--mission --high --bombs=fat-man --place=7600,-207500,8300,30,0,0 --burst=170")
look("little_boy", "0.55,0,-8.1,165,-8,75", "--mission --high --doors --bombs=little-boy --place=6000,-200600,9449,265,0,0")
seat("city_sight", "mission", "--high --fighters=0 --start=9000,-200787,9449,265", 14)


def take(name, folder):
    into = folder / name
    into.mkdir(parents=True, exist_ok=True)
    args = [a.replace("FOLDER", str(into)) for a in PICTURES[name]]
    joined = []                      # "--people=a b c" was split at its spaces
    for a in args:
        if a.startswith("--") or not joined:
            joined.append(a)
        else:
            joined[-1] += " " + a
    cmd = [GODOT, "--path", str(ROOT), "--resolution", SIZE, "--position", "-5000,100", "--", "--solo", *joined]
    try:
        out = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=110).stdout.decode(errors="replace")
    except subprocess.TimeoutExpired:
        return f"{name}: took too long"
    for shot in sorted(into.glob("*.jpg")):
        shot.replace(folder / (shot.name if shot.name.startswith(name) else f"{name}.jpg"))
    into.rmdir()
    bad = [line for line in out.splitlines() if "SCRIPT ERROR" in line or "SHADER ERROR" in line]
    return f"{name}: {len(list(folder.glob(name + '.jpg')) + list(folder.glob(name + '_[0-9]*.jpg')))} {bad[0] if bad else ''}"


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    folder = Path(sys.argv[1]).resolve()
    names = sys.argv[2:] or list(PICTURES)
    unknown = [n for n in names if n not in PICTURES]
    if unknown:
        sys.exit(f"No such picture: {', '.join(unknown)}. There are: {', '.join(PICTURES)}")
    folder.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(AT_ONCE) as pool:
        for line in pool.map(lambda n: take(n, folder), names):
            print(line, flush=True)


if __name__ == "__main__":
    main()
