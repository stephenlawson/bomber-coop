# Bomber Co-op (working title)

A co-op multiplayer game where the whole team flies **one** WWII bomber, and every player has a different job. Nobody can do everything, so you have to talk to each other.

**Status:** first prototype. The plane is a B-29. You can host, join, fly it, crawl through its tunnel and into the tail, and take seven crew seats: pilot, bombardier, engineer, and top, left, right and tail gunner. Japanese fighters attack in waves, the guns shoot back, and engines can be damaged or lost. There is no mission yet, and the bomber cannot be shot down.

![The bomber](docs/images/outside.jpg)

![Fighters attacking](docs/images/fight.jpg)

![A side gunner firing](docs/images/side_gun.jpg)

![The tail gunner's view](docs/images/tail_gunner.jpg)

![The tail from outside](docs/images/tail.jpg)

![Gunners' cabin](docs/images/gunners.jpg)

![Cockpit](docs/images/cockpit.jpg)

The bomber, cockpit, airmen and bombs are free models by other artists, listed in [CREDITS](CREDITS.md). Much of the equipment was made with ChatGPT, and the rest of the interior is built in code to fit the hull.

## Play it

You need [Godot 4.8](https://godotengine.org/download) (the standard version, not .NET) and [Git LFS](https://git-lfs.com/).

1. Clone this repo.
2. On Windows, double-click `play.cmd`. Or open the folder in Godot and press F5.
3. One person picks **Host a flight**. The others type the host's address and pick **Join a flight**.

To try it alone, double-click `play.cmd` twice, host in one window, and join `127.0.0.1` in the other.

**Playing over the internet:** the easiest free way is [Tailscale](https://tailscale.com/). Everyone installs it, the host shares their PC, and friends join using the host's Tailscale address. Without it, the host must forward UDP port 24545 on their router. Windows may ask the host to allow Godot through the firewall.

| Key | Walking | Flying |
|---|---|---|
| Mouse | Look | Look |
| W / S | Walk forward / back | Nose down / up |
| A / D | Step left / right | Bank left / right |
| Shift | Hurry | More throttle |
| Ctrl | | Less throttle |
| E | Sit down, or climb into the tunnel or the tail (when close) | Leave the seat |
| F3 | Show speed and connection details | Same |
| Esc | Free the mouse, again to quit | Same |

**In a gunner's seat**

| Control | What it does |
|---|---|
| Mouse | Aims. Hold the fighter in the middle of the sight, and the guns lead it for you |
| Left button | Fire |
| Right button | Look closer |

| Seat | Guns |
|---|---|
| Left and right gunner | The gun at the window. The belly turret follows along, and the tail guns too if nobody sits there |
| Top gunner | Both top turrets, plus the tail guns if nobody sits there |
| Tail gunner | The tail guns. Crawl there through the round door at the back of the gunners' cabin |
| Bombardier | Both front turrets |

When two gunners could use the same turret, it goes to whoever is shooting. Guns stop before they point at your own plane. An engineer in their seat slowly nurses the worst engine back to health.

The first fighters arrive after 20 seconds. More gunners bring bigger waves. The host can press F2 to stop or restart them.

![B-17 cockpit](docs/images/b17_cockpit.jpg)

**The B-17 is still here.** The host can fly it instead by starting with `--plane=b17`, and everyone who joins switches to it. Only its pilot's seat works so far, so no fighters come for it.

```
godot --path . -- --plane=b17
```

## Where things stand

| Question | Current answer |
|---|---|
| Engine | Godot 4.8 (free, MIT licensed). See [tech](docs/tech.md) |
| Players | Aim for 4, playable with 2 to 6, AI fills empty seats |
| Networking | One player hosts, friends join. No paid servers |
| Getting the game | Free download from this repo. Not planned for sale or Steam |
| Tone | Serious (decided) |
| Look | Grounded and realistic, roughly PS3 to PS4 era. Never blocky or cartoony (decided) |
| Biggest rival | The Brave Few, released 30 Nov 2026. See [competition](docs/competition.md) |
| First goal | Two people, one flying plane. Built, waiting for a real test with friends |

Rows marked "decided" are settled. The rest are recommendations.

## Docs

- [Crew roles](docs/crew-roles.md): what each real crew member did, and how to turn that into game jobs
- [Competition](docs/competition.md): what already exists and what its players complain about
- [Tech](docs/tech.md): engine choice, networking, voice and the hard technical problems
- [Assets](docs/assets.md): free models, sounds and textures, and which licenses to avoid
- [Asset prompts](docs/asset-prompts.md): prompts for generating the models nobody has made
- [Issues and roadmap](docs/issues-and-roadmap.md): things that could sink the project, and the build order

## License

Not chosen yet. Until one is added, the code is all rights reserved by default, so pick one before making this repo public.

The 3D models keep their own license, CC BY 4.0. See [CREDITS](CREDITS.md).
