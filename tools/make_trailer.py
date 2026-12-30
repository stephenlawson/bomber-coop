"""Films and cuts the trailer in the game itself.

    python tools/make_trailer.py film <folder> [names...]    films the takes, 1920x1080
    python tools/make_trailer.py look <folder> [names...]    a sheet with a picture every half second of each
    python tools/make_trailer.py cut <folder>                puts CUTS together, with sound and titles

Needs Godot (GODOT, or "godot" on the path), a graphics card, ffmpeg, numpy and Pillow.
Fights never go the same way twice. After filming those again, look at the sheets and
change the seconds in CUTS.
"""
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT") or shutil.which("godot") or "godot"
FPS = 30
AT_ONCE = 3
B17 = "--plane=b17"
FIGHT = "--ai=2 --first=1 --pause=2 --distance=1100 --wounds=0 --fires=0 --fighters=8 --until=40"
CALM = "--ai=2 --fighters=0"
WORKS = "--mission --fighters=0"

# name: (camera, everything else)
TAKES = {
    "takeoff": (["--fly=-17,-1.7,-27,-143,5,46 -13,-1.5,-20,-135,6,46", "--fly-at=24", "--fly-for=4"], "--mission --bot=mission --fighters=0"),
    "b17_outside": (["--fly=-10,1.2,-19,-150,-3,46 -14,0.4,-14,-128,0,46"], f"{B17} {CALM}"),
    "b29_outside": (["--fly=-13,4.0,-27,-153,-8,46 -20,1.5,-22,-133,-2,46"], CALM),
    "b17_nose": (["--fly=-0.10,0.72,-9.85,-4,-8,80 0.05,0.62,-10.25,3,-5,74"], f"{B17} {CALM}"),
    "b17_waist": (["--fly=0,0.90,4.0,0,-8,78 0,0.90,2.9,0,-6,74"], f"{B17} {FIGHT} --fly-at=16 --fly-for=8"),
    "cockpit": (["--fly=0,0.94,-9.2,0,-10,78 0,0.90,-11.3,0,-8,74"], CALM),
    "gunners": (["--fly=0,0.75,4.0,0,-10,78 0,0.75,2.9,0,-8,74"], CALM),
    "zero": (["--hunt=chase,17,3.4,46"], FIGHT),
    "zero_b17": (["--hunt=chase,16,3.2,46"], f"{B17} {FIGHT}"),
    "down": (["--hunt=chase,24,4,50", "--when=down"], FIGHT),
    "down_b17": (["--hunt=chase,24,4,50", "--when=down"], f"{B17} {FIGHT}"),
    "upper": (["--hunt=gun:upper,2.8,0.75,0.8,46"], FIGHT),
    "ball": (["--hunt=gun:ball,2.5,0.5,1.7,58"], f"{B17} {FIGHT}"),
    "top": (["--hunt=gun:top,3.0,0.9,1.0,46"], f"{B17} {FIGHT}"),
    "sight": (["--fly=", "--fly-at=5", "--fly-for=30"], f"--bot=top {FIGHT}"),
    "waist_gun": (["--fly=", "--fly-at=5", "--fly-for=30"], f"{B17} --bot=left {FIGHT}"),
    "bombs_away": (["--fly=7,-4.5,8,32,12,58 5,-5.5,5,32,16,58", "--fly-at=18", "--fly-for=16"], "--mission --bot=mission --fighters=0 --start=12563,-26820,1219,25"),
    "hit_500": (["--fly=0,-6,0,-2,-26,38 0,-6,0,2,-24,33", "--bombed=0.3", "--bombs=500"], f"{WORKS} --place=13790,-29560,230,25,0,0"),
    "hit_2000": (["--fly=0,-6,0,3,-17,44 0,-6,0,-2,-15,40", "--bombed=0.3", "--bombs=2000"], f"{WORKS} --place=14250,-29650,150,320,0,0"),
    "hit_4000": (["--fly=0,-6,0,-3,-11,48 0,-6,0,2,-9,44", "--bombed=0.3", "--bombs=4000"], f"{WORKS} --place=13650,-29700,105,47,0,0"),
    "little_boy": (["--fly=0.60,0.10,-8.6,160,-14,78 0.55,0.02,-7.9,166,-9,74"], "--mission --high --doors --fighters=0 --place=6000,-200600,9449,265,0,0"),
    "released": (["--fly=6,-4.4,5,33,2,60 6,-4.4,5,33,-20,60", "--fly-at=20", "--fly-for=4"], "--high --bot=mission --fighters=0 --start=9000,-200787,9449,265"),
    "flash": (["--fly=-13,6,-46,180,-9,60 -13,6,-46,180,-9,60", "--burst=-0.8"], "--mission --high --bombs=fat-man --fighters=0 --place=7600,-207500,8300,30,0,0"),
    "cloud": (["--fly=-12,7,-44,180,-9,62 -15,9,-56,180,-4,58", "--fly-for=9", "--burst=8", "--burst-speed=20"], "--mission --high --bombs=fat-man --fighters=0 --place=7600,-207500,8300,30,0,0"),
}


def film(name, folder):
    camera, rest = TAKES[name]
    into = folder / f"{name}.avi"
    cmd = [GODOT, "--path", str(ROOT), "--resolution", "1920x1080", "--position", "-5000,100", "--fixed-fps", str(FPS),
           "--write-movie", str(into), "--", "--solo", "--shots=.", *rest.split(), *camera]
    try:
        out = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=170).stdout.decode(errors="replace")
    except subprocess.TimeoutExpired:
        return f"{name}: took too long"
    bad = [line for line in out.splitlines() if "SCRIPT ERROR" in line or "SHADER ERROR" in line]
    return f"{name}: {into.stat().st_size // 1000000 if into.exists() else 0} MB {bad[0] if bad else ''}"


def look(folder, names):
    for name in names:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(folder / f"{name}.avi"), "-vf",
                        r"fps=2,scale=320:-1,drawtext=text='%{pts\:flt}':x=4:y=4:fontsize=22:fontcolor=yellow:box=1:boxcolor=black,tile=8x10", "-frames:v", "1", str(folder / f"{name}.jpg")])


# (take, from second, for how long, how loud, words on the screen)
CUTS = [
    ("takeoff", 25.6, 2.0, 0.8, ""),
    ("b17_outside", 4.8, 1.7, 0.6, "TWO BOMBERS"),
    ("b17_nose", 5.0, 1.6, 0.5, ""),
    ("b29_outside", 2.0, 1.7, 0.6, ""),
    ("gunners", 5.9, 1.6, 0.5, "UP TO SIX CREW"),
    ("cockpit", 6.1, 1.3, 0.5, ""),
    ("zero", 21.0, 1.4, 0.7, ""),
    ("top", 21.2, 1.7, 0.8, ""),
    ("waist_gun", 13.0, 1.1, 0.8, ""),
    ("sight", 26.2, 1.3, 0.8, ""),
    ("ball", 34.6, 1.4, 0.8, ""),
    ("down", 29.0, 1.9, 0.8, ""),
    ("down_b17", 36.0, 1.7, 0.8, ""),
    ("bombs_away", 27.0, 2.2, 0.8, ""),
    ("hit_500", 4.2, 1.6, 0.8, ""),
    ("hit_2000", 4.2, 1.4, 0.9, ""),
    ("hit_4000", 4.2, 1.9, 1.0, ""),
    ("little_boy", 3.6, 1.7, 0.25, ""),
    ("released", 20.75, 1.6, 0.3, ""),
    ("flash", 4.2, 2.3, 0.3, ""),
    ("cloud", 5.4, 7.0, 0.3, "BOMBER CO-OP|A crew of friends. One bomber.|Free on GitHub"),
]
LOOP = [
    ("b29_outside", 2.0, 1.1), ("top", 21.5, 1.4), ("b17_outside", 5.0, 1.0), ("b17_nose", 5.2, 0.9), ("ball", 34.8, 1.0), ("down", 29.2, 1.4),
    ("bombs_away", 26.9, 1.3), ("hit_2000", 4.3, 1.1), ("released", 20.85, 1.2), ("cloud", 6.5, 3.2),
]
# Which cut falls silent, and which one is the flash. The drums stop at the first.
QUIET = "little_boy"
FLASH = "flash"
FONT = os.environ.get("TRAILER_FONT", "C\\:/Windows/Fonts/bahnschrift.ttf")      # any bold one will do
FADE_OUT = 1.6


def music(path, starts, total):
    """A low drone and a drum on every cut, then only wind, then the bomb. Made here, so it belongs to nobody else."""
    import wave

    import numpy as np
    rate = 48000
    t = np.arange(int(total * rate)) / rate
    dice = np.random.default_rng(1945)
    names = [c[0] for c in CUTS]
    quiet = starts[names.index(QUIET)]
    flash = starts[names.index(FLASH)] + 0.8

    def low(x, hz):                                      # a soft low-pass
        n = np.fft.rfft(x)
        f = np.fft.rfftfreq(len(x), 1 / rate)
        return np.fft.irfft(n / (1 + (f / hz) ** 4), len(x))

    def strike(out, at, loud, deep=42.0, long=0.55):
        n = min(int(long * 5 * rate), len(out) - int(at * rate))
        if n <= 0:
            return
        u = np.arange(n) / rate
        body = np.sin(2 * np.pi * (deep * u + 55 * 0.045 * (1 - np.exp(-u / 0.045)))) * np.exp(-u / long)
        skin = low(dice.standard_normal(n), 900) * np.exp(-u / 0.05) * 1.6
        out[int(at * rate):int(at * rate) + n] += loud * (body + skin)

    drone = sum(np.sin(2 * np.pi * hz * t + k) / (1 + 0.5 * k) for k, hz in enumerate([49.0, 49.37, 73.5, 98.2, 146.6]))
    rise = np.clip(t / quiet, 0, 1) ** 1.5
    drone = low(np.tanh(drone * (0.6 + 1.8 * rise)), 260) * (0.10 + 0.20 * rise)
    drone *= np.clip((quiet - t) / 0.12, 0, 1)
    out = drone
    for i, at in enumerate(starts):
        if at < quiet:
            strike(out, at, 0.42 + 0.25 * at / quiet)
            if at > quiet * 0.35:                        # twice as fast later on
                strike(out, at + CUTS[i][2] * 0.5, 0.26, 55.0, 0.25)
    wind = low(dice.standard_normal(len(t)), 420) * (0.8 + 0.3 * np.sin(t * 1.3))
    out += wind * 0.10 * np.clip((t - quiet) / 0.6, 0, 1) * np.clip((flash - t) / 0.05, 0, 1)
    # Nothing at all for a moment, then all of it.
    boom = flash + 0.9
    for k in range(5):
        strike(out, boom + k * 0.07, 0.75 - 0.1 * k, 30.0 + 3 * k, 1.9)
    u = np.clip(t - boom, 0, None)
    out += low(dice.standard_normal(len(t)), 130) * 3.0 * np.where(t > boom, np.exp(-u / 3.2) * (1 - np.exp(-u / 0.03)), 0)
    out += low(np.tanh(np.sin(2 * np.pi * 36.7 * t) + np.sin(2 * np.pi * 55.0 * t)), 200) * 0.22 * np.clip((t - boom) / 2.5, 0, 1)
    out = np.tanh(out * 1.15) * 0.8 * np.clip((total - t) / FADE_OUT, 0, 1)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(rate)
        f.writeframes((out * 32000).astype("<i2").tobytes())


def cut(folder):
    starts, at = [], 0.0
    for c in CUTS:
        starts.append(at)
        at += c[2]
    music(folder / "music.wav", starts, at)
    cmd = ["ffmpeg", "-v", "error", "-y"]
    parts = []
    font = f"fontfile='{FONT}':fontcolor=white:shadowcolor=black@0.7:shadowx=3:shadowy=3"
    for i, (name, begin, lasts, loud, words) in enumerate(CUTS):
        cmd += ["-ss", str(begin), "-t", str(lasts), "-i", str(folder / f"{name}.avi")]
        picture = f"[{i}:v]fps={FPS},scale=1920:1080,eq=contrast=1.07:saturation=1.08,format=yuv420p,setsar=1"
        for k, line in enumerate(words.split("|") if words else []):
            size = 140 if "|" in words and k == 0 else 84 if "|" not in words else 54
            y = "h*0.80" if "|" not in words else f"h*{0.09 + 0.125 * k + (0.02 if k else 0)}"
            picture += f",drawtext={font}:text='{line}':fontsize={size}:x=(w-text_w)/2:y={y}:alpha='clip((t-{0.15 if '|' not in words else 1.7 + 0.6 * k})/0.35,0,1)'"
        parts.append(picture + f"[v{i}]")
        parts.append(f"[{i}:a]aresample=48000,aformat=channel_layouts=stereo,volume={loud},apad,atrim=0:{lasts},afade=t=in:d=0.03,afade=t=out:st={lasts - 0.05}:d=0.05[a{i}]")
    n = len(CUTS)
    cmd += ["-i", str(folder / "music.wav")]
    parts.append("".join(f"[v{i}][a{i}]" for i in range(n)) + f"concat=n={n}:v=1:a=1[v][game]")
    parts.append(f"[v]fade=t=in:d=0.5,fade=t=out:st={at - FADE_OUT}:d={FADE_OUT}[film]")
    parts.append(f"[{n}:a]aformat=channel_layouts=stereo[music];[game]afade=t=out:st={at - FADE_OUT}:d={FADE_OUT}[g];[g][music]amix=inputs=2:normalize=0,alimiter=limit=0.89:level=0[sound]")
    whole = folder / "trailer.mp4"
    subprocess.run(cmd + ["-filter_complex", ";".join(parts), "-map", "[film]", "-map", "[sound]", "-c:v", "libx264", "-preset", "slow", "-crf", "21",
                          "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", "-movflags", "+faststart", str(whole)], check=True, cwd=ROOT)
    small = folder / "trailer_720.mp4"                    # under 10 MB: as much as GitHub takes when dragged into a page
    rate = f"{int(9.3e6 * 8 / at / 1000) - 128}k"
    for go in ("1", "2"):
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(whole), "-vf", "scale=1280:720", "-c:v", "libx264", "-preset", "slow", "-b:v", rate, "-pass", go,
                        "-passlogfile", str(folder / "pass"), *(["-an", "-f", "null", "-"] if go == "1" else ["-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", str(small)])], check=True)
    # The loop on top of the page: no sound, no titles, only the best second of some of them.
    shots = [(folder / f"{name}.avi", begin, lasts) for name, begin, lasts in LOOP]
    cmd, parts = ["ffmpeg", "-v", "error", "-y"], ""
    for i, (path, begin, lasts) in enumerate(shots):
        cmd += ["-ss", str(begin), "-t", str(lasts), "-i", str(path)]
        parts += f"[{i}:v]fps=12,scale=640:-1:flags=lanczos,eq=contrast=1.07:saturation=1.08,setsar=1[l{i}];"
    parts += "".join(f"[l{i}]" for i in range(len(shots))) + f"concat=n={len(shots)}:v=1[l];[l]split[x][y];[x]palettegen=max_colors=128:stats_mode=diff[p];[y][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle"
    loop = folder / "trailer.gif"
    subprocess.run(cmd + ["-filter_complex", parts, str(loop)], check=True)
    print(f"{small}  {small.stat().st_size / 1e6:.1f} MB\n{loop}  {loop.stat().st_size / 1e6:.1f} MB")
    print(f"{whole}  {at:.1f} s  {whole.stat().st_size / 1e6:.1f} MB")


def main():
    if len(sys.argv) < 3 or sys.argv[1] not in ("film", "look", "cut"):
        sys.exit(__doc__)
    folder = Path(sys.argv[2]).resolve()
    names = sys.argv[3:] or list(TAKES)
    folder.mkdir(parents=True, exist_ok=True)
    if sys.argv[1] == "film":
        with ThreadPoolExecutor(AT_ONCE) as pool:
            for line in pool.map(lambda n: film(n, folder), names):
                print(line, flush=True)
    elif sys.argv[1] == "look":
        look(folder, names)
    else:
        cut(folder)


if __name__ == "__main__":
    main()
