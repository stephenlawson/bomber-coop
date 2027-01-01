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
- The network library normally drops quick updates when reply times wobble. Its pattern could hide the fighters from one player for seconds, so that is switched off (`scripts/net.gd`). `net_test.py fight 3 --throttle=32` brings the fault back.

**A limit to plan around:** the ground is flat, with no hills. You can land on the runway, on grass or on roads, and crash anywhere (`scripts/flight_model.gd`). `scripts/land.gd` decides what is land, sea, paving and target.

## Shooting

- The host flies the fighters and decides when the bomber is hit.
- There are two kinds of enemy. `scripts/fighter.gd` flies the Zero, and `scripts/nick.gd` adds what a Ki-45 does differently: its strength, speed, guns, hit boxes and the attack from below (phase `UNDER`). Everyone tells them apart by their number, from 5001 up. `scripts/nick_model.gd` builds its shape in code, measured from a three-view drawing, and `shaders/nick.gdshader` paints it.
- `Combat.HEAVY` is how much more a Nick's shells do. `nicks` in `scripts/difficulty.gd` is how many of a wave they can be. Two come in place of three Zeros, so a wave is about as dangerous as before. Only one is below at a time, because they all want the same place.
- `--nicks=3` sets how many come in each wave, and `--belly=1` makes them all try from below. `--solo --keys=nick --fighters=0 [--plane=b17]` tests both attacks, `python tests/net_test.py "fight with Nicks"` tests them between three PCs, and `--ai-watch` reports how many got to fire.
- **Each gunner's own PC decides what they hit**, and tells the host. What you see is what counts, even with lag.
- The turrets aim ahead of a fighter for you once it is near the middle of the sight. The real B-29 had a computer that did this. Guns aimed by eye (`by_eye` in `scripts/hull.gd`) only get a nudge of up to 1.2 degrees, so the tracers always leave where the barrel points.
- The first round of every burst is a tracer. Ours go dark after 0.55 seconds, so old ones don't hang about while you swing the gun. `--keys=tracers` measures all of this.
- Bullets that reach the ground, the sea or a building are found by `Land.first_hit`, on the same map the ground is drawn from. `scripts/ground_hits.gd` shows what they kick up, depending on what they hit. Each PC does that for the rounds it sees, so nothing about it is sent. A round from the bomber flies up to 1.9 seconds when it is on its way down. `--keys=impacts --mission` tests it, and `--strafe` in `tests/shots.gd` takes pictures of it.
- `hull.grips(station)` says where the grips of a gun or sight are. `grasp` in `scripts/crew_avatar.gd` puts the hands there and bends the arms to fit. `--keys=hands` (needs a window) checks every seat over the whole range of its gun.
- The B-29's sights (`scripts/sighting_station.gd`) follow photographs of the real pedestal sight: the base stays put, the yoke turns, the sight tilts, and the gunner's head moves round behind it. The ring of dots closes round the fighter's wings.
- E picks the seat or passage you look at most directly, out of those within reach (`choices` in `scripts/game.gd`).
- Wear on the wings and tail, fuel and leaks are in `scripts/damage.gd`. The host works them out and sends them with every battle update. How hard each hit is stands at the top of `scripts/combat.gd`, and what torn wings do to the handling is in `FlightModel.step`.
- Who gets a turret is decided by `who_aims` in `scripts/hull.gd`, the same way on every PC. It follows the primary and secondary control diagram in the B-29's maintenance manual: each turret has an `order`, and the first in it who shoots or has a fighter in the sight has the turret. With nobody busy, whoever picked just that turret with Q has it, then the first in the `order`. A gunner who looks where the turret cannot point does not count as busy.
- `scripts/turret_switches.gd` is the switch box between the blisters, which decides between those two gunners. The host keeps the switches (`first` in `scripts/hull.gd`), and friends who join later get them too.
- `scripts/way_in.gd` asks the host's router for a way in (UPnP) on a separate thread, on each real network card so a VPN cannot swallow the question. It lists the addresses for the crew table. In tests, `--host --internet` does the same and prints the result.
- Guns marked `loose` (the B-17's side guns) have no cutoff. Their rounds are checked against the plane's real model (`own_hit`), and the gunner's PC reports hits to the host. AI gunners hold their fire there.
- Smoke, tracers and flak are drawn outside the hull only: `shaders/outside_only.gdshaderinc` drops every pixel inside the skin, whose shape `hull.gd` hands to the shaders at the start.
- Every turret knows which directions point at its own plane or a gunner's dome, and rides over them (`keep_clear` in `scripts/hull.gd`).
- The two cheek guns in the B-17's nose are only there to be seen: the bombardier fires the chin turret. They are staggered as on the real plane, the left one further forward. `scripts/b17_nose.gd` builds the room, and `assets/models/b17_nose.json` has the exact shape of the skin there.
- The B-17's tail sight follows photographs of the early tail: a flat ring on a fork outside the rear window, with a rod out to a pin. It turns with the guns, and the gunner's eyes always stay in line with the ring and the pin (`eye` in `scripts/hull_b17.gd`). The room round the gunner is `scripts/b17_tail_room.gd`.
- Holes in the fuselage are real (`scripts/bullet_holes.gd`): the skin's shaders leave out every pixel inside one, so you can see and be seen through it. Up to 128 at once, looked up through a coarse grid, so each pixel tests only a few. The sun gets a beam and a bright spot through each hole it can reach. Beams are worked out again a few per frame as the sun moves. Hits on the wings and tail stay flat marks. Friends who join later get the host's holes.
- The B-29's side windows are blown blisters (`on_blister` in `scripts/hull_b29.gd` gives their shape). `--keys` swings both sights as far as they go and checks that nothing touches the glass or the wall.
- Bullets and fighters are measured from the bomber, not from the map, so distance flown does not matter.

## The AI crew

- `scripts/crew_ai.gd` runs on the host only. Twice a second it sorts out who does what: `_worth` says how much each seat matters right now, and the nearest person doing something less important takes an empty one.
- AI crewmates are ordinary entries in the crew, with numbers below zero. So seats, wounds and drawing need nothing special, and other PCs get their places in one message, `ai_update`.
- `scripts/gunner.gd` works a gun within the same limits as a player. All its mistakes hang on one number, `skill`.
- `scripts/auto_pilot.gd` flies, for the AI crew and the test bots alike.
- They walk along `walkway` in the hull files. It has no obstacles in it, so they need no path finding.
- `--ai` adds an AI crew to any test (`--ai=0` to `2` for skill). `--solo --ai --mission --ai-watch` flies a whole mission and reports hits, wounds and empty seats. `--ai-watch=rules --fighters=0` checks seats, first aid and cover one by one. `--ai --keys=crew` takes seats from them with real keys.

## The radio

- `scripts/radio.gd` is the work, `scripts/radio_set.gd` draws the set and `scripts/radio_sound.gd` makes what is heard. The host decides what is on the air and what comes of it. Tuning, copying and Morse happen on the operator's PC, so lag never costs a dash.
- `scripts/combat.gd` gives each wave its orders as soon as the last one is dealt with, well before it comes, which gives the operator something to hear. Our own P-51s (`scripts/escort.gd`, `scripts/mustang.gd`) fly with the same code as the enemy.
- `--keys=radio --mission --start=0,-12000,1219,0 --fighters=5` works the set with a real mouse and keys, `--bot=radio` does it over the network.

## Difficulty and the outline of the plane

- `scripts/difficulty.gd` holds one table with all numbers of the four levels. `--level=0` to `3` picks one in tests.
- `scripts/plane_card.gd` draws the outline. Its four pictures come from the 3D models: `godot --path . -- --solo --shots=<folder> --triangles=<file>` writes the triangles and `tools/draw_plane_card.py` draws them.

## The mission

- `scripts/mission.gd` holds the steps: take off, fly out, bomb run, fly home, land, report. The host decides them and tells everyone. Late joiners get the whole state in one message.
- The bombardier's PC works out when to let go, and the host works out where the bombs land and what they break.
- `scripts/bombs.gd` lists the bombs: how many hang in each bay of each plane, harm, reach, crater and size. It also finds room for them in the bays and draws them. A heavy bomb flattens a hall with one hit, and 100 and 250 lb bombs cannot flatten the biggest halls at all. `--bombs=2000`, `--bombs=incendiary` or `--bombs=pumpkin` picks one for tests, and `--keys=bombs --mission` checks them.
- `scripts/bay_doors.gd` is the round doors to the B-29's bomb bays. The host decides whether one opens. The floor of a bay is only solid while its doors are closed (`hold_floor` in `scripts/hull_b29.gd`). The PC of whoever falls notices it and tells the host, who lets them die. `stoop` in the hull files says how low the roof is. `--solo --mission --homeward --start=0,-20000,3000,0 --keys=bay` tests all of it.
- The bombsight holds one spot on the ground, however the plane leans (`scripts/bomb_sight.gd`). Its mark shows where bombs would land if dropped now.
- Fighters stay away near the airfield, so nobody is attacked while taking off or landing.
- The airfield, harbor and factory are in `scripts/scenery*.gd`. Everything is one paint shader with its colors in the mesh, so a whole truck is one draw call.

## The atomic bombs

- `scripts/atom_burst.gd` is the burst: when and where it was, how strong, and how old. The host decides when it goes off and tells everyone. Whoever joins later gets its age. Every PC works out the shock for itself from the same formula, and only the host counts damage.
- `AtomBurst.pressure(meters, kilotons)` runs through three known points for 20 kilotons: 20 psi at 0.6 km, 5 psi at 1.7 km and 1 psi at 4.7 km. Other strengths scale with the cube root. The front starts faster than sound and slows down to it. A second front, thrown back by the ground, follows.
- From 0.26 psi the shock tears the plane, and from 0.76 psi it breaks it up. Turned away in time, the plane gets less than that.
- `shaders/mushroom.gdshader` draws the cloud: a ray for every pixel through a rolling ring with a dome on it, the stem and the dust on the ground. `scripts/mushroom_cloud.gd` puts the sheet it is drawn on in front of the eye. It costs about 0.15 ms on an RTX 3080 at 1920x1080.
- `scripts/city.gd` is the high mission's land, 200 km north of the airfield. `tools/build_city_map.py` makes its three maps in `assets/textures`: 192 km of bay and hills, and 16 km around the city in two finer ones.
- `--mission --high` flies it, with `--bombs=little-boy` or `fat-man`. Both also work in the first mission. `--keys=atom --high` checks the rules, `net_test.py "mission, high, atomic bomb"` flies it with four PCs, and `--burst=0.5,20,90` in `tests/shots.gd` takes pictures of the cloud at those ages.

## The Goblin

`scripts/goblin.gd` is the flying, the trapeze and the network part, `scripts/goblin_model.gd` the shape and the trapeze (built in code, like the P-51), `scripts/goblin_cockpit.gd` the cockpit, whose dials, stick and levers move, and `shaders/goblin.gdshader` its skin and markings. `Goblin.wanted` is the host's choice and travels with the mission's state. `Bombs.aboard` then gives the rear bay nothing, and `HullB29.carry_fighter` takes out its racks, catwalk and doors and adds the seat `goblin`.

The host keeps the state: in the bay, on the trapeze, free, landed or lost. The pilot's PC flies it and asks the host for each change. Everyone else plays its position back 0.15 s late, like the bomber's. Positions are measured from the bomber along the world's axes, so hooking on compares two things on the same PC, and lag does not matter.

The flight model is small: thrust, drag that grows with lift, a limit on how hard the wings can pull, and a stall. "Keep station" turns the keys into speeds measured from the bomber.

Test arguments: `--goblin`, `--goblin-out=1` (on the trapeze), `--goblin-at=x,y,z` (in the air there, for pictures). `--keys=goblin` flies all of it with real keys, with `--mission --start=0,-3000,900,0` it lands, with `--hunted` it is chased. `python tests/goblin_net.py` flies it over a bad connection while the host and a late friend watch (under a minute).

## Flak

- `scripts/flak.gd`. The host fires for four batteries (`Land.BATTERIES`). Each salvo aims at where the plane will be when the shells arrive. `aim` grows from 0 to 1 over 30 seconds of steady flying and drops when the plane turns or climbs. Extra shells burst ahead of the plane, for show.
- A salvo is one reliable message with every shell's time and place. Each PC starts it as many seconds in as its own view of the plane is ahead, so bursts sit in the same place around the plane for everyone.
- The host throws splinters at `hull.hit_boxes` and sends the hits in one message. A crater within 32 m silences a battery.
- Sounds are made while the game loads (`GunSound.prepare`). Making them on first use froze the picture for a moment. The pilot's PC also stamps updates with an even clock, so a short freeze there no longer makes the plane jump for the others.
- `--flak=0` switches it off. `--mission --bot=mission --watch=flak --fighters=0 --start=9985,-21290,1219,25` flies one run over the target and prints the damage. Add `--weave` to dodge.

## Hard problem 3: a believable world, cheaply

From bombing altitude the ground is far away, so it can be simple: map-like textures, fields, rivers, clouds. Only the home airfield needs detail. This saves a huge amount of art.

Real missions lasted many hours. Shrink the map and speed up the clock so a mission takes about 30 minutes.

## Flight model

Keep it simple: heavy, slow to respond, affected by dead engines, damage, bomb weight and ice. A full simulation such as JSBSim is overkill, because only one player ever feels it.

`scripts/flight_model.gd` works with real forces, in newtons and kilograms:

- **Lift and stall:** the stalling speed follows from weight, wing area, height and bank. The B-29's matches the table in its [pilot's notes](https://airpages.ru/eng/mn/b29_03.shtml) within 1 mph from 80,000 to 140,000 lb, with and without flaps.
- **Drag:** the clean plane, wheels, flaps, bomb doors, dead propellers, torn skin, flying sideways on uneven engines, and the drag that comes with lift.
- **Pull:** engine power times what the propeller makes of it, so it fades with speed.
- **Weight:** the plane with crew and guns, plus the bombs and the fuel still aboard. `Flight.weigh()` works it out on every PC from what the host already sends, so nothing new goes over the network.
- **Result:** both planes climb about 900 feet a minute fully loaded, close to the real ones, and nothing had to be bent for that. The drag figures are the commonly quoted ones and were not checked against the original report.
- **Simplified on purpose:** fuel burns about ten times too fast, because the mission is that much shorter than a real one. The flaps look after themselves. The nose points where the plane goes, without the few degrees more it needs when slow. No wind and no ice.
- `Flight.margin` is the best climb the plane could still manage. Below 0 the crew is told, and `Mission.too_heavy()` decides for the AI pilot when to let the bombs go.
- `--keys=weight --mission --start=0,-12000,1219,0 --fighters=0` checks all of it. `--engines=0,1,1,0` starts with two dead engines.

## Settings

- `scripts/prefs.gd` (autoloaded as `Prefs`) holds every setting in one table: tab, name, usual value, what it can be. `scripts/settings_panel.gd` builds the window from that table, so a new setting is one line there plus the place that uses it. `Prefs.changed` tells who has to act.
- They are kept in `user://settings.cfg`, in the Godot app data of the player. Tests neither read nor write it. Values that make no sense are ignored.
- There are three sound buses besides the main one: Engines, Battle and Radio. New sounds should pick one.
- `scripts/pause_menu.gd` is the Esc menu. A flight alone really stops: the tree is paused and `Net.now()` stands still, so use that clock and not the one of the PC for anything in the game. With friends the flight goes on.
- `--keys=settings --mission` tests all of it, `--out=folder` saves a picture of every tab, and `--prefs=quality:low,fov:90` tries values in any other test.
- On a B-29 with 48 bullet holes at 1920x1080, Low takes 1.2 to 1.5 ms on the graphics card, Medium 1.8 to 2.4, High 2.5 to 3.8 and Very high 2.6 to 4.4.

## Broken glass and turrets

- `scripts/glass_damage.gd` finds every pane and turret shell once the plane is built, by its shader or name. `strike(a, b)` looks up what a round hits first, on the real shapes and with the turrets where they point now. Only the host decides. It sends the marks in the turret's own space, in order, so every PC and everyone who joins later gets the same holes.
- `shaders/cracks.gdshaderinc` draws them for all five glass shaders, at most 16 holes for each pane. Holes near each other grow until pieces are gone.
- `Hull.gun_spots` says where the gunners are. `Fighter.AT_GUNNERS` is how often an attack goes for one of them, and then its rounds scatter less.
- Without a screen the plane is not built, except for these parts.
- `--keys=glass [--plane=b17]` tests it. `--ai --keys=gunners --minutes=2` counts who gets hit where, with nobody shooting back. `--rounds=6` in pictures puts that many rounds into each gunner's place.

## How people get the game

The goal is a free download from the Git repo. There are two audiences:

| Who | How | What they need |
|---|---|---|
| **Players** | Download a ready-to-run zip from the repo's **Releases** page | Nothing else |
| **Developers** | Clone the repo and open it in Godot | Godot and Git LFS |

Releases suit players better than "clone and run", because they skip installing Godot.

**The zip:** push a version tag (`git tag v0.2`, `git push origin v0.2`) and GitHub builds it, tries it and publishes it with instructions (`.github/workflows/release.yml`, `.github/release-notes.md`). `python tools/build.py` makes the same zip on this PC in `build/`. The exe is Godot's own program under another name, with the game in a `.pck` file beside it. That avoids downloading the large export templates, and keeps Godot's signature valid. The cost is a bigger exe, since it still contains the Godot editor. Test arguments work on it as usual, after `--`.

**New versions:** the game updates itself (`scripts/updates.gd` asks and downloads, `scripts/update_files.gd` checks and swaps, `scripts/update_notice.gd` is the sheet on the start screen). v0.8 and older cannot, so those players replace the folder by hand once.

- `tools/build.py` puts the version into the `.pck` as `version.txt`. Only builds named like `v0.9` ever ask. Running from the source, `--headless` and any option after `--` switch the check off.
- It asks GitHub's API for the latest release, once per start and only on the start screen. The release needs `Bomber-Co-op.zip` with GitHub's SHA-256, or the player is sent to the download page. The "New in" part of the release notes is shown as it is.
- The zip must hold just the exe, the `.pck` and the three texts. More `.txt` files are ignored. **Any other new file makes every older version refuse the update**, so then players have to download by hand.
- Windows lets a running game rename its files. The old `.pck` becomes `Bomber Co-op.exe.pck`, a name Godot also tries when `Bomber Co-op.pck` is missing or broken. So after a power cut halfway the old version starts and puts itself back. The exe is only swapped if it changed, which means a new Godot. The old files go 20 seconds after the new version started.
- `--keys=update` tests all rules without a network. `python tests/update_test.py <folder>` updates a real packed game from a pretend GitHub on this PC, and breaks it in every way: wrong checksum, lost connection, full drive, power cut. It needs two builds, made with `VERSION=v0.8` and `VERSION=v0.9`.

**Where assets live:** in the repo, through Git LFS (large-file storage). The free plan covers 10 GiB stored and 10 GiB downloaded a month. Every clone uses up that download allowance, which is another reason to send players to Releases.

**S3 is a fallback, not the starting point.** It costs money per download, and the game would need a separate step to fetch and version its assets. Consider it only if the assets outgrow the free allowance.

**Gotcha:** GitHub's green "Download ZIP" button can leave out LFS files and give tiny placeholder files instead. There is a repo setting to include them. Point players to Releases either way.

## Testing without needing five friends every time

- Godot can launch several copies of the game at once on one PC.
- Test bots for each seat are in `scripts/bot.gd`.
- Fake lag is built in: `--lag=100 --jitter=40 --loss=5`.
- `python tests/net_test.py` flies twenty-three sessions of three players and checks that everyone sees the same. Two are fights, one tests first aid, two test fires and two the radio, with a fourth player who joins late, and six are parts of the mission. On a busy PC, run a few at a time (`net_test.py mission 1`), or they fail from the load. One has smoothing switched off on purpose and must fail, which proves the test can see jitter. `net_test.py fight 5` repeats just the fight.
- `godot --headless --path . -- --solo --keys` presses real keys to walk, sit, fly and shoot. It also measures that no gun touches its window, points at the plane or goes through a dome. `--keys=tail` does the same for the tail: crawl there, sit, look everywhere, crawl back.
- `godot --headless --fixed-fps 60 --path . -- --solo --bot=top --battle=400` plays a long fight in a few seconds and reports how it went.
- `godot --headless --fixed-fps 60 --path . -- --solo --mission --bot=mission --watch` flies the whole mission in about 10 seconds. `--watch=rules` checks bad landings, dead engines and starting over. `--keys=mission` does it with real keys.
- `--start=x,z,height,heading` starts a mission in the air, and `--homeward` starts it after the bombs are gone.
- `godot --path . -- --solo --mission --bot=mission --snap=<folder>/f#.jpg --count=8 --every=5` takes pictures of what a player sees. Add `--from="x,y,z,yaw,pitch,fov"` to see it from outside.
- `--foes=1.5` sends more fighters in tests, like the start screen's "many". `--damaged=left wing,right wing,tail,left fuel,right fuel,left leak,right leak` starts with a broken plane (all 0 to 1). `--no-marks` hides the fighter markers.
- `--keys=turrets --ai` checks the B-29's turret sharing, and `--plane=b17 --keys=own` that the side guns can hit their own plane. `--bot=top --pick=2` holds one turret, and `--flak-near="x,y,z"` puts bursts in the `--shots` pictures.
- `--solo --bot=stand --stand=x,y,z,turn,tilt --snap=file.jpg --at=3` shows what a player standing there sees, names included. `--bot=tail --face=turn,tilt` holds a gunner's view still.
- `godot --path . -- --solo --fighters=0 --keys=inside [--plane=b17]` measures that no part of the cabin sticks out through the skin. Anything that would is pushed back in when the plane is built (`_tuck_in` in `scripts/hull.gd`).
- `godot --path . -- --solo --fighters=0 --plane=b17 --keys=nose_sight` swings the B-17 bombardier's gunsight and its arm in 91 directions and measures that they touch nothing, above all not the bombsight.
- `godot --path . --resolution 1920x1080 -- --solo --fighters=0 --speed [--plane=b17] [--holes=48]` measures the frame rate from three or four spots, with that many bullet holes.
- `godot --path . -- --solo --motion=<folder> --seat=left --from=eye` takes pictures while the guns swing. `--from` can also be `top`, `left`, `right`, `rear`, `tail` or `front`.

Fights can be changed with `--fighters=6` (0 for none), `--first=20` (seconds until the first wave) and `--pause=25` (seconds between waves), which override the level. Tests run without sound. Add `--mute` to silence a normal game.

- `python tools/take_pictures.py <folder>` takes the README's pictures again. Those from a fight come as a series, pick the best and copy it to `docs/images`.
- `python tools/make_trailer.py film <folder>`, then `look`, then `cut`, films and cuts the trailer with Godot's Movie Maker and ffmpeg. The drums and the drone in it are made by the script, so no music had to be licensed. `docs/video` holds the small version and the silent loop.

## Wounds

`scripts/wounds.gd` holds everything. The host follows each bullet or splinter that hits the body on through the cabin, and wounds whoever is within 0.32 m of its path. It also counts the bleeding and the treatment. Everyone else gets a reliable message whenever somebody's state changes, and late joiners get the whole list. `--wounds=2` doubles the chance of being hit, 0 switches it off.

Below zero, health still falls while somebody bleeds, and at -40 they are dead (`DEAD_BELOW`). Treatment stops that clock. The dead keep their place in the crew, but their seat counts as empty, so the AI crew fills it.

`scripts/spectator.gd` is what a dead player sees. It only moves the camera, so no other PC has to know who is watching whom.

- `--keys=deaths` tests dying and watching, on either plane.
- `--keys=wounds` tests first aid with real keys, on either plane.
- `python tests/net_test.py medic 1` tests it between three PCs.
- `--solo --mission --bot=mission --watch --crew=top,left,right,tail,engineer` flies a whole mission with a test crew (`ball` instead of `engineer` in the B-17). Expect about 3 wounds per mission.

### Blood

`scripts/blood.gd` belongs to the wounds. A shot spatters what is behind and below the person, anyone who bleeds leaves drops as they move, and a pool grows under those who stay put for 4 seconds. A bandage stops all of it. The marks stay, dry and turn brown until a new flight starts.

- The host only sends places ("a drop here", "a shot this way from here"). Every PC looks up the surfaces itself, and the place alone settles the look, so all see the same. Late joiners get the list with the rest of the wounds, 9 kB when it is full.
- All marks are one MultiMesh with 640 slots, and the oldest go first. Looking up surfaces uses the list `bullet_holes.gd` has made of the cabin, a little in each frame.
- Nothing lands on glass, bomb bay doors, turrets, bombs or other things that move. The shader also leaves out whatever would reach past the skin.
- `--keys=blood` tests it on either plane. With a window it also checks that every mark lies on something. `net_test.py medic` and `joiners` compare the places between PCs.
- `--shots=<folder> --look=... --bleed="x,y,z x,y,z"` lets someone wounded walk there first, `--shoot="left,-0.7,-0.2,0.3"` hits whoever sits at the left window, `--blood-wait=20` lets pools grow and `--blood-age=400` shows old blood. `--speed --blood` measures it with every slot in use.

## Limited ammunition

`scripts/ammo.gd` holds everything, and only the host counts. `Ammo.limited` is the host's choice in the menu (`--ammo` in tests). A turret has a number of rounds for each of its guns, and while its trigger is down it loses 800 a minute. That is the real rate of the .50 caliber guns, a little more than the game draws. The numbers go to everybody five times a second, unreliably. Everything else, such as a box that is picked up, set down or used, sends the whole state in a reliable message, like the fires.

- **A box** is a place, a turn, the rounds in it and who holds it. It never moves otherwise, so there is no physics to keep in step. Passing out, sitting down or bandaging somebody sets it down.
- **`ammo_plan.gd`** has the B-17's boxes and the places where its guns are fed. An order of the 303rd Bomb Group from October 1944 puts the spare cases in the nose and the radio room. The B-29 has neither, so the same code only counts there.
- **`ammo_runner.gd`** sends the AI crew. In a fight only those with little else to do go, when a gun is under a third. In quiet stretches others go too, at about half.
- **`ammo_show.gd`** draws the boxes and makes the sounds.
- `--solo --keys=ammo --ammo --fighters=0` tests it with real keys on either plane, with `--ai --plane=b17` the AI crew fills six empty guns, and `python tests/net_test.py ammunition` tests it between four PCs, one of which joins late. `--belts=0.2` or `--belts=ball:0,top:90` is what the guns start with.

## The pistol

`scripts/sidearm.gd` has the rules, `scripts/pistol.gd` the moving parts.

- The shooter's PC follows the round: a person first, then the skin, then our own wings and engines (`own_hit`), and otherwise on as a slow bullet that can graze a fighter. It reports all of that in one message. The host checks where the shooter stands and that nobody fires more than 21 rounds, does the harm and tells everyone.
- `tools/prepare_pistol.py` splits the model into frame, slide, hammer, trigger and magazine. It also bends the airman's open right hand round the grip, joint by joint. There are two: `colt_hand` for the airmen, and `colt_arm` with a bent wrist and a sleeve for the player's own view. The left hand that brings the new magazine (`colt_left`) and the closed hands on the guns (`grip_…`) come from there too.
- `--keys=pistol` tests it on either plane, and `python tests/net_test.py pistol` between four PCs, one of which joins late.
- `--snap=file.jpg --at=5 --pistol [--zoom]` takes a picture of it. `--pistol=fire`, `reload` or `empty` does that first, and `--reload-at=0.5` holds the reload halfway.

## Fires

`scripts/fires.gd` holds everything, and only the host decides. A fire is a place from a fixed list and a size from 0 to 1. A bullet or splinter through the body starts one at the nearest place on the list. The list (`fire_plan.gd`) has only places that somebody on the aisle can reach, so none in the bomb bays, the tunnel or the B-17's nose.

- Everyone gets a reliable message with the whole state whenever a fire starts, ends or spreads, or an extinguisher changes hands. Late joiners get the same. Sizes and what is left in the extinguishers follow eight times a second, and may get lost.
- Spraying is "trigger down" while carrying one, so it travels with where people look. The host checks the angle, the distance and that no wall is in between.
- `fire_fighter.gd` sends the AI crew. `fire_show.gd`, `fire_look.gd` and `cabin_smoke.gd` draw it, and `fire_sound.gd` makes the sounds.
- `--fires=2` doubles how often they start, 0 switches them off. `--fire=-10,2.6` starts some at those places along the plane, and `--fire-size=0.8` sets how big.
- `--solo --keys=fires --fighters=0` tests it with real keys, `--ai --ai-watch=fires --fighters=0` lets the AI crew put out one at every place, and `python tests/net_test.py fires 1` tests it between four PCs, one of which joins late. All work on either plane.

### Engine fires

`scripts/engine_fires.gd`. An engine under half its health can catch fire when it is hit again, about every fifth one that gets shot to pieces. The host counts the damage and the three extinguishers. A new fire, a press of the button and late joiners all get the whole state in a reliable message. `--engine-fire=2,3` lights those engines, `--fires=0` switches these fires off too, and `--solo --keys=engines --fighters=0` tests the button. The network test for fires covers them as well.

## Sources

- The atomic bombs, from Wikipedia: [Little Boy](https://en.wikipedia.org/wiki/Little_Boy), [Fat Man](https://en.wikipedia.org/wiki/Fat_Man), [the bombings](https://en.wikipedia.org/wiki/Atomic_bombings_of_Hiroshima_and_Nagasaki), [Enola Gay](https://en.wikipedia.org/wiki/Enola_Gay), [Silverplate](https://en.wikipedia.org/wiki/Silverplate), [effects of nuclear explosions](https://en.wikipedia.org/wiki/Effects_of_nuclear_explosions) and [mushroom clouds](https://en.wikipedia.org/wiki/Mushroom_cloud). The sources disagree on how long Little Boy fell, from 44 to 53 seconds. The angle of the escape turn and the 2 to 3 g are from memory and not checked.
- [GitHub Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases)
- [Git LFS allowance](https://docs.github.com/en/billing/concepts/product-billing/git-lfs)
- [Godot releases](https://github.com/godotengine/godot/releases) (4.8 stable, 10 December 2026)
- [Godot: large world coordinates](https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html)
- [Godot forum: walking inside vehicles](https://forum.godotengine.org/t/walking-inside-vehicles-is-much-easier-than-you-think/140301)
- [Unreal license](https://www.unrealengine.com/license) (read through search excerpts only)
- [Unity Personal](https://unity.com/products/unity-personal)
