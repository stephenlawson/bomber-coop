# Bomber Co-op (working title)

A co-op multiplayer game where the whole team flies **one** WWII bomber, and every player has a different job. Nobody can do everything, so you have to talk to each other.

**Status:** first prototype. The plane is a B-29. You can host, join, fly it, crawl through its tunnel and into the tail, and take eight crew seats: pilot, bombardier, navigator, engineer, and top, left, right and tail gunner. Japanese fighters attack in waves, the guns shoot back, and engines can be damaged or lost. The first mission works from start to finish: take off from an island, bomb an engine works 21 miles away, and land again. Anti-aircraft guns defend the works. The crew cannot be hurt yet.

![The bomber](docs/images/outside.jpg)

![The airfield](docs/images/airfield.jpg)

![The bombsight over the engine works](docs/images/bombsight.jpg)

![The navigator's chart](docs/images/chart.jpg)

![Flak on the bomb run](docs/images/flak.jpg)

![The works after the bombs](docs/images/target.jpg)

![The harbor at the target](docs/images/harbor.jpg)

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
| G | | Raise or lower the wheels |
| Space | | Wheel brakes |
| Tab | Show the briefing | Same |
| E | Sit down, or climb into the tunnel or the tail (when close) | Leave the seat |
| F3 | Show speed and connection details | Same |
| Esc | Free the mouse, again to quit | Same |

## The first mission

The host picks the mission or free flight on the start screen. It takes about 18 minutes, and one person can do it alone by changing seats, because the plane flies level when nobody holds the controls.

1. **Take off.** Hold Shift for full power, keep straight with A and D, and pull back with S at 110 mph. Then raise the wheels with G.
2. **Fly to the target.** Steer 025 and climb to 4,000 feet, just under the clouds. Fighters come once you leave the island.
3. **Get through the flak.** Four batteries open fire about 4 miles out. They aim at where you will be, so weave and change height to throw them off. Bursts close by tear holes and damage engines.
4. **Bomb it.** Fly steady from about 2 miles out. The bombardier opens the doors, takes the sight and lines up the plane.
5. **Fly home and land.** Throttle back, lower the wheels with G and follow the line of advice at the top left. Touch down at about 110 mph, then hold Space.

You can also land on the belly. Hitting the ground hard, a wing first, or coming down in the sea ends the mission. The host presses Enter to fly again.

| Bombardier | What it does |
|---|---|
| F | Look through the bombsight, or go back to the guns |
| Mouse | Moves the sight over the ground. It holds on to the spot, however the plane leans |
| A / D | Turns the plane gently, as long as the pilot leaves the wheel alone |
| B | Bomb bay doors |
| Left button | Drops 8 bombs where the mark is. You have 16 |

The navigator gets a chart with the plane's real position and the heading to steer (F folds it away). Everyone else has to ask.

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

In free flight, the first fighters arrive after 20 seconds. More gunners bring bigger waves. The host can press F2 to stop or restart them.

![B-17](docs/images/b17_outside.jpg)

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
