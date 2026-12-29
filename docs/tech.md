# Tech

## Engine: Godot 4.8

| Engine | Cost | Open source? | Verdict |
|---|---|---|---|
| **Godot 4.8** | Free, no royalties | Yes (MIT) | **Pick this** |
| Unreal 5 | Free, then 5% royalty after $1M lifetime revenue per game | No. Source is viewable under Epic's license | Best graphics and strong built-in multiplayer, but heavy and breaks the open source rule |
| Unity | Personal plan is free under $200K a year | No | Capable, but also breaks the rule |
| O3DE | Free | Yes | Far smaller community and fewer tutorials |

Why Godot fits:

- It is the only popular one that is really free and open source.
- Its language, GDScript, looks a lot like Python.
- Scenes and scripts are plain text files, so they work well in Git and Claude can read and edit them directly.
- It is a small download, and the RTX 3080 in this PC is more than enough.

What you give up: Unreal's ready-made visuals and more mature multiplayer tools. The target is a PS3 to PS4 era look, which Godot can reach, and the game is co-op only, so that is an acceptable trade.

Stay on standard Godot with GDScript. Avoid the C# version unless a real need shows up.

## Add-ons to evaluate

| Need | Option | License | Notes |
|---|---|---|---|
| Voice chat | [TwoVoIP](https://github.com/goatchurchprime/two-voip-godot-4) | MIT | Active. Its author calls the current version's interface unstable, so pin a version |
| Joining friends | [noray](https://github.com/foxssake/noray) through [netfox](https://github.com/foxssake/netfox) | MIT | Gets players connected without port forwarding. Needs a small server running somewhere |
| Terrain | [Terrain3D](https://github.com/TokisanGames/Terrain3D) | MIT | Version 1.1 supports Godot 4.8. Up to 65.5 km across |
| AI behavior | [LimboAI](https://github.com/limbonaut/limboai) | MIT | For fighters and AI crew |
| Physics | Built in (Jolt) | MIT | Nothing to install |

None of these have been tried together yet.

## Networking plan

- **One player hosts.** The host's PC runs the mission and everyone else connects. No server bill.
- **Trust the players.** It is co-op with friends, so skip anti-cheat. If a gunner sees a hit on their own screen, it counts. That makes shooting feel good even with lag, and avoids the hardest part of shooter networking.
- **The pilot's PC controls the plane's movement**, so steering never feels delayed.
- **Send seat actions, not physics.** "Fuel valve 2 closed" is tiny and reliable.
- **Test over Tailscale first.** It is already installed on this PC. Friends can join as if they were on the same network, for free, before any joining system exists.

## Hard problem 1: walking around inside a moving plane

This normally causes jitter, falling through floors and stuttering players.

**Plan:** keep the plane's interior in its own still, level space where walking and collisions happen. Draw the outside world as if the plane were moving through it. Players are only ever positioned *relative to the plane*, so network lag cannot make them slide through walls.

This works especially well here because everybody is in the same plane.

## Hard problem 2: big distances

Godot's normal numbers lose precision as you get far from the center of the map. Its docs recommend staying within about **4 km** for first-person games. At roughly 75 m/s, a bomber covers that in under a minute.

- **Option A (recommended):** the plane stays near the center and the world moves past. Godot's docs warn this adds complexity in multiplayer, but one shared plane keeps it manageable.
- **Option B:** a special double-precision build of Godot. It means compiling the engine yourself and rebuilding add-ons to match. Keep as a fallback.

Problems 1 and 2 have the same solution. **The first prototype does this, and it works.**

- The plane never moves. The outside world turns and slides past it (`scripts/outside_world.gd`).
- The position is kept in 64-bit numbers and never turned into a 32-bit map position. A test 3000 km out is as smooth as at the start.
- One PC flies at a time: the pilot's, or the host's when the seat is empty (`scripts/flight.gd`).
- Everyone else sees motion about 0.15 seconds late, so lost or uneven messages can be smoothed over (`scripts/snapshot_buffer.gd`).

**A limit to plan around:** the ground is a flat pattern, so there is nothing to crash into or land on yet.

## Shooting

- The host flies the fighters and decides when the bomber is hit.
- **Each gunner's own PC decides what they hit**, and tells the host. What you see is what counts, even with lag.
- The guns aim ahead of a fighter for you once it is near the middle of the sight. The real B-29 had a computer that did this.
- Every turret knows which directions point at its own plane or a gunner's dome, and rides over them (`keep_clear` in `scripts/hull.gd`).
- A side gunner's eyes move with the gun, so the ring sight always lines up (`eye` in `scripts/hull_b29.gd`).
- Bullets and fighters are measured from the bomber, not from the map, so distance flown does not matter.

## Hard problem 3: a believable world, cheaply

From bombing altitude the ground is far away, so it can be simple: map-like textures, fields, rivers, clouds. Only the home airfield needs detail. This saves a huge amount of art.

Real missions lasted many hours. Shrink the map and speed up the clock so a mission takes about 30 minutes.

## Flight model

Keep it simple: heavy, slow to respond, affected by dead engines, damage, bomb weight and ice. A full simulation such as JSBSim is overkill, because only one player ever feels it.

## How people get the game

The goal is a free download from the Git repo. There are two audiences:

| Who | How | What they need |
|---|---|---|
| **Players** | Download a ready-to-run zip from the repo's **Releases** page | Nothing else |
| **Developers** | Clone the repo and open it in Godot | Godot and Git LFS |

Releases suit players better than "clone and run", because they skip installing Godot.

**Where assets live:** in the repo, through Git LFS (large-file storage). The free plan covers 10 GiB stored and 10 GiB downloaded a month. Every clone uses up that download allowance, which is another reason to send players to Releases.

**S3 is a fallback, not the starting point.** It costs money per download, and the game would need a separate step to fetch and version its assets. Consider it only if the assets outgrow the free allowance.

**Gotcha:** GitHub's green "Download ZIP" button can leave out LFS files and give tiny placeholder files instead. There is a repo setting to include them. Point players to Releases either way.

## Testing without needing five friends every time

- Godot can launch several copies of the game at once on one PC.
- Write simple bots for each seat early. They become the AI crew later.
- Fake lag is built in: `--lag=100 --jitter=40 --loss=5`.
- `python tests/net_test.py` flies six three-player sessions at once and takes about 40 seconds. One is a fight. One has smoothing switched off on purpose and must fail, which proves the test can see jitter. `net_test.py fight 5` repeats just the fight.
- `godot --headless --path . -- --solo --keys` presses real keys to walk, sit, fly and shoot. It also measures that no gun touches its window, points at the plane or goes through a dome. `--keys=tail` does the same for the tail: crawl there, sit, look everywhere, crawl back.
- `godot --headless --fixed-fps 60 --path . -- --solo --bot=top --battle=400` plays a long fight in a few seconds and reports how it went.
- `godot --path . -- --solo --motion=<folder> --seat=left --from=eye` takes pictures while the guns swing. `--from` can also be `top`, `left`, `right`, `rear`, `tail` or `front`.

Fights can be changed with `--fighters=6` (0 for none), `--first=20` (seconds until the first wave) and `--pause=25` (seconds between waves). Tests run without sound. Add `--mute` to silence a normal game.

## Sources

- [GitHub Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)
- [Git LFS allowance](https://docs.github.com/en/billing/concepts/product-billing/git-lfs)
- [Godot releases](https://github.com/godotengine/godot/releases) (4.8 stable, 10 December 2026)
- [Godot: large world coordinates](https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html)
- [Godot forum: walking inside vehicles](https://forum.godotengine.org/t/walking-inside-vehicles-is-much-easier-than-you-think/140301)
- [Unreal license](https://www.unrealengine.com/license) (read through search excerpts only)
- [Unity Personal](https://unity.com/products/unity-personal)
