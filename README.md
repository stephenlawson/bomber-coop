# Bomber Co-op (working title)

A co-op multiplayer game where the whole team flies **one** WWII bomber, and every player has a different job. Nobody can do everything, so you have to talk to each other.

![A loop from the trailer: both bombers, the gunners, fighters going down, bombs and the mushroom cloud](docs/video/trailer.gif)

**[Download the whole trailer, with sound](https://github.com/stephenlawson/bomber-coop/raw/main/docs/video/trailer.mp4)** (40 seconds, 9 MB)

**Status:** first prototype. The host picks a B-29 or a B-17. You can host, join, fly, walk and crawl through the plane, and take nine crew seats in either plane. Japanese fighters attack in waves, the guns shoot back, and engines can be damaged or lost. There are five missions. The first one is short: take off from an island, bomb an engine works 21 miles away, and land again. Three more have two to four targets each, on a volcano island, in a mountain valley and on an atoll, and you land at base for more bombs and fuel in between. Anti-aircraft guns defend every target. The last one drops a single atomic bomb from 31,000 feet and has to get away from the shock wave. The crew can be wounded or killed, and crewmates patch each other up. An AI crew takes every seat without a player, so you can fly it alone too.

## Download

### [Download the game for Windows](https://github.com/stephenlawson/bomber-coop/releases/latest/download/Bomber-Co-op.zip) (about 270 MB)

1. Right-click the zip and pick **Extract All**.
2. Open the folder and double-click **Bomber Co-op.exe**. Nothing needs to be installed.
3. If Windows shows a blue warning, pick **More info**, then **Run anyway**.

**New versions:** the start screen says when there is one, and **Update now** fetches it and replaces the old one, so nothing piles up on your drive. Your version is in the lower right corner. v0.8 and older cannot do this yet: download the zip once more, then delete the old folder.

To play together, see [Play with friends](#play-with-friends). Do not use the green **Code** button for playing, it does not contain the exe.

![A Zero goes down in flames under the bomber](docs/images/shot_down.jpg)

### The fight

| ![The B-17's ball turret at work](docs/images/b17_ball_fight.jpg) | ![A Zero comes in on the B-17](docs/images/fight.jpg) |
|:---:|:---:|
| The B-17's ball turret at work | A Zero comes in on the B-17 |
| ![The B-17's top turret](docs/images/b17_top_fight.jpg) | ![The B-29's upper turret, steered from a sight in the cabin](docs/images/b29_turrets.jpg) |
| The B-17's top turret | The B-29's upper turret, steered from a sight in the cabin |
| ![Aiming two turrets from the left blister](docs/images/blister.jpg) | ![The top gunner's sight](docs/images/top_sight.jpg) |
| Aiming two turrets from the left blister | The top gunner's sight |
| ![Bombs away, in the middle of the flak](docs/images/bombs_away.jpg) | ![2,000 lb bombs on the engine works](docs/images/bombs_2000.jpg) |
| Bombs away, in the middle of the flak | 2,000 lb bombs on the engine works |

### The planes

| ![The B-29](docs/images/outside.jpg) | ![The B-17](docs/images/b17_outside.jpg) |
|:---:|:---:|
| The B-29 | The B-17 |
| ![The B-29's tail](docs/images/tail.jpg) | ![The B-17's nose and chin turret](docs/images/b17_nose_out.jpg) |
| The B-29's tail | The B-17's nose and chin turret |
| ![The home airfield](docs/images/airfield.jpg) | ![The harbor at the target](docs/images/harbor.jpg) |
| The home airfield | The harbor at the target |
| ![Our escort, a P-51D](docs/images/escort.jpg) | ![The ground crew at work](docs/images/reload.jpg) |
| Our escort, a P-51D | The ground crew at work |

### Inside

| ![The B-29's gunners' cabin](docs/images/gunners.jpg) | ![The B-29's cockpit](docs/images/cockpit.jpg) |
|:---:|:---:|
| The B-29's gunners' cabin | The B-29's cockpit |
| ![The B-17's nose](docs/images/b17_nose.jpg) | ![The B-17's radio room](docs/images/b17_radio_room.jpg) |
| The B-17's nose | The B-17's radio room |
| ![The B-17's waist](docs/images/b17_waist.jpg) | ![The waist gunner's view](docs/images/b17_waist_gun.jpg) |
| The B-17's waist | The waist gunner's view |
| ![Inside the ball turret](docs/images/b17_ball.jpg) | ![The B-29's tail gunner](docs/images/tail_gunner.jpg) |
| Inside the ball turret | The B-29's tail gunner |
| ![Inside the B-17's top turret](docs/images/b17_top.jpg) | ![The B-17's cockpit](docs/images/b17_cockpit.jpg) |
| Inside the B-17's top turret | The B-17's cockpit |
| ![The bombsight over the engine works](docs/images/bombsight.jpg) | ![The navigator's chart](docs/images/chart.jpg) |
| The bombsight over the engine works | The navigator's chart |

All pictures and the trailer were taken in the game.

The bomber, cockpit, airmen and bombs are free models by other artists, listed in [CREDITS](CREDITS.md). Much of the equipment was made with ChatGPT, and the rest of the interior is built in code to fit the hull.

## Play with friends

One person hosts, and up to five others join. Only the host has something to set up, and only once. Friends install nothing except the game.

### If you are joining

1. [Download the game](#download) and extract it. Everyone needs the same version. Yours is in the lower right corner of the start screen, or for v0.8 and older at the top of `How to play.txt`.
2. Start **Bomber Co-op.exe** and type your name.
3. Type the address the host sent you under **Host's address**.
4. Pick **Join a flight**. That's all.

### If you are hosting: the first time

First see if your router does the work for you:

1. Turn off any VPN.
2. Start the game, leave **Friends join over the internet** selected and pick **Host a flight**. If Windows asks about network access, allow it.
3. Wait a few seconds in the plane, then press **C**.
   - If it shows an address after **Over the internet**, you are done. Send friends that address.
   - If it says **Not over the internet yet**, open the way in yourself, as below. You do this once.

**Forward the port in your router.** Find "port forwarding" in your router's app or settings page and add a rule:

| Setting | Value |
|---|---|
| Device | The PC that hosts |
| Port, inside and outside | 24545 |
| Protocol | UDP. If there is only TCP/UDP, that works too |

If the router asks for the PC's address, it is the one after **On your network** when you press C.

**With an Xfinity gateway,** do it in the Xfinity app on your phone ([Xfinity's own guide](https://www.xfinity.com/support/articles/xfi-port-forwarding)):

1. Open **WiFi**, then **View WiFi equipment**.
2. Open **Advanced Settings**, then **Port forwarding**.
3. Pick **Add Port Forward**, then **Continue**.
4. Choose the PC that hosts.
5. Pick **Manual Setup**, enter port **24545** and protocol **UDP**, and save.

### If you are hosting: every time

1. Turn off any VPN, such as ProtonVPN.
2. Start the game and pick **Host a flight**. Friends can join from the start and during the flight.
3. Find the address to send:
   - Press **C**. If there is an address after **Over the internet**, use that one.
   - If you forwarded the port yourself, open [whatismyip.com](https://www.whatismyip.com) on the PC that hosts, and use the **IPv4** address, the one with three dots. It can change now and then, so look before each session.
4. Send friends the address, without the port.
5. Keep the game open. When the host quits, the flight ends for everyone.

Friends in the same house use the address after **On your network** instead.

**Try it out:** ask a friend to join from their own home. Joining your own internet address from inside your home often fails even when everything is right, so that is no test.

### If a friend cannot get in

| Check | Why |
|---|---|
| Is the host's VPN off? | Friends cannot get in through it |
| Did you send the internet address? | One that starts with 10. or 192.168. only works in your own house |
| Is the address still the same? | Your provider can change it |
| Does everyone have the same version? | Different versions do not work together, and the game does not say so |
| Does Windows let the game in? | Search Windows for "Allow an app through Windows Firewall" and tick both boxes for Bomber Co-op |
| Does the rule still point to the right PC? | With some routers it breaks when the PC gets a new address at home. Delete the rule and add it again |
| Does the Xfinity app say it blocked something? | Its Advanced Security can block a forwarded port. Allow access for that friend there |
| Does your router's page show another internet address than whatismyip.com? | Then your provider shares one address among many homes, and forwarding cannot work. Use Tailscale |

**The way without your router:** [Tailscale](https://tailscale.com/download) is free, but every friend has to install it too. [Share the host's PC](https://tailscale.com/docs/features/sharing) with them. They join at its Tailscale address, which C shows as well.

**Good to know:** the game has no password. Anyone who has your address can join while you host, so send it only to friends. You can delete the rule in the router whenever you like.

## Play it from this repo

To play from this repo instead of the [download](#download), you need [Godot 4.8](https://godotengine.org/download) (the standard version, not .NET) and [Git LFS](https://git-lfs.com/).

1. Clone this repo.
2. On Windows, double-click `play.cmd`. The first start can take a minute, later ones a few seconds. Or open the folder in Godot and press F5.

**Alone:** pick **Fly without other players**. The AI crew takes the other seats, see below.

**With friends:** see [Play with friends](#play-with-friends).

## Keys

| Key | Walking | Flying |
|---|---|---|
| Mouse | Look | Look |
| W / S | Walk forward / back | Nose down / up |
| A / D | Step left / right | Bank left / right |
| Shift | Hurry | More throttle |
| Ctrl | | Less throttle |
| G | Set down a box of ammunition | Raise or lower the wheels |
| Space | | Wheel brakes |
| J | | Hold for a second, as pilot or bombardier: let all the bombs go to save the plane |
| H | Hold beside a wounded crewmate to treat them, or to bandage yourself | Bandage yourself |
| 1 | Draw your pistol, or put it away | Same, but not at a gun |
| Tab | Show the briefing | Same |
| C | Crew list: who sits where. Press a number to change places with them | Same |
| E | Take the seat, or go through the doorway, that you look at. Names appear on everything close by, and the bright one with the E is the one you get | Leave the seat |
| P | Show or hide the outline of the plane | Same |
| M | Mark the fighters on your screen, or stop marking them | Same |
| F3 | Show speed and connection details | Same |
| F11 | Full screen on or off | Same |
| Esc | Menu: settings, leave the flight, quit. Alone, the flight waits meanwhile | Same |

## Settings

Pick **Settings** on the start screen, or press Esc in the plane. Every change works at once, and the game remembers it. **Check for updates**, under On screen, is the only thing the game asks the internet by itself. It sends nothing about you.

| Tab | What you can set |
|---|---|
| Sound | How loud everything is, and engines, guns and radio each on their own. Silence while you use another window |
| Picture | Full screen, V-Sync, frame limit, brightness, field of view, and the quality in one go or piece by piece |
| Mouse and flying | Mouse speed, also while aiming, up and down swapped for the mouse or the wheel, and how much the view shakes |
| On screen | Size of the texts, fighter markers, outline of the plane, names on seats, connection details |
| Keys | A list of all keys |

If the game stutters, set the quality to **Low**. In our test that made it about twice as fast. If you get motion sick, try a wider field of view and less shaking.

![The settings](docs/images/settings.jpg)

## The missions

The host picks a mission or free flight, and how hard it is, at the top of the start screen.

| Mission | Targets | Flying time |
|---|---|---|
| First mission | The engine works on the coast | 18 minutes |
| Volcano island | A fighter field, and a supply harbor in the cove on the other side of the mountain | 30 minutes |
| River valley | An oil refinery on the coast, and a railway yard between the mountains with two bridges | 35 minutes |
| The long day | A fuel depot on an atoll, then the airfield, the harbor and the railway yard | 1 hour |
| High mission | A city, with one atomic bomb from 31,000 feet. See [The high mission](#the-high-mission) | 8 minutes |

The times are for one good load of bombs on each target. The four targets of the long day may be bombed in any order: fly to another one, and the crew's chart and sight switch to it.

![The harbor below the volcano](docs/images/volcano.jpg)

| ![The railway yard in the valley](docs/images/valley.jpg) | ![The fuel depot on the atoll](docs/images/atoll.jpg) |
|---|---|
| The railway yard in the valley | The fuel depot on the atoll |

**Watch the mountains.** They reach 2,800 feet and are solid. The bombing height of 4,000 feet clears them all, but with engines out you may not.

### More bombs and fuel

One load is seldom enough for two targets. When the bombs are gone and a target still stands, fly home, land, and stop anywhere on the field. Stay aboard. The ground crew drives up and needs a minute:

- It loads bombs and fills the tanks. **L** picks another kind of bomb.
- It mends the engines, the skin and the tanks, and puts out every fire.
- The wounded are treated, and new men come for the dead. The report still counts those.

Then you stand at the start of the runway again. What was bombed stays bombed, and the sight is set for what still stands. The host can press **End** while the plane stands at home to finish the mission there. If the plane is lost, the mission is over.

![The ground crew at work](docs/images/reload.jpg)

### The first mission, step by step

1. **Take off.** Hold Shift for full power, keep straight with A and D, and pull back with S when the line at the top left says so, at about 125 mph in a fully loaded B-29. Then raise the wheels with G. She is heavy now and climbs slowly, so let the speed build up first.
2. **Fly to the target.** Steer 025 and climb to 4,000 feet, just under the clouds. Fighters come once you leave the island.
3. **Get through the flak.** Four batteries open fire about 4 miles out. They aim at where you will be, so weave and change height to throw them off. Bursts close by tear up the wings and tail, hole the tanks and stop engines.
4. **Bomb it.** Fly steady from about 2 miles out. The bombardier opens the doors, takes the sight and lines up the plane.
5. **Fly home and land.** Throttle back, lower the wheels with G and follow the line of advice at the top left. Touch down at about 110 mph in a B-29 and 80 in a B-17, then hold Space.

![Flak on the bomb run](docs/images/flak.jpg)

You can also land on the belly, but then nobody can load her again and the mission ends there. Hitting the ground hard, a wing first, or coming down in the sea ends the mission. The host presses Enter to fly again.

| Bombardier | What it does |
|---|---|
| F | Look through the bombsight, or go back to the guns |
| Mouse | Moves the sight over the ground. It holds on to the spot, however the plane leans |
| A / D | Turns the plane gently, as long as the pilot leaves the wheel alone |
| B | Bomb bay doors |
| Left button | Drops half the bombs where the mark is |
| L | On the ground before take-off, or while the ground crew is at work: loads other bombs. The host can do this from anywhere |

**Bombs.** The host picks a kind in the menu. The B-29's loads are those of the real one, for both bomb bays together. There is no figure for 250 lb bombs, so it takes as many as of the 500 lb ones.

| Bomb | B-17 | B-29 | Blast reaches | Good against |
|---|---|---|---|---|
| 100 lb M30 | 42 | 32 | 20 m | Guns and small buildings. Only pocks the roofs of big halls |
| 250 lb M57 | 24 | 40 | 29 m | Light buildings. Big halls stay standing |
| 500 lb M64 | 16 | 40 | 38 m | Factories |
| 500 lb E46 incendiary | | 32 | 16 m around each fire | Wide areas. Each cluster scatters and sets roofs on fire |
| 1,000 lb M65 | 8 | 12 | 53 m | Strong buildings |
| 1,600 lb AN-Mk 1 | 6 | 12 | 24 m | One direct hit flattens anything, but the blast is small |
| 2,000 lb M66 | 4 | 8 | 76 m | One flattens a hall and hurts its neighbors |
| 4,000 lb M56 | | 4 | 112 m | Whole blocks |
| 6,300 lb Pumpkin | | 1 | 155 m | One chance. The Fat Man's case with ordinary explosive, alone in the front bay |
| Little Boy | | 1 | miles | Atomic, as strong as 15,000 tons of TNT. From 4,000 feet nobody in the plane survives it either |
| Fat Man | | 1 | miles | Atomic, 21,000 tons |

![The works after the bombs](docs/images/target.jpg)

![A Pumpkin bomb, seen through the window in the door](docs/images/b29_pumpkin.jpg)

**The B-29's bomb bays.** A round door under each end of the tunnel leads to one. While bombs hang there, E only looks through its window. Once they are gone, E opens the door and you can climb in, stoop along the catwalk and crawl under the wing to the other bay. Beside the catwalk are only the bomb bay doors. Closed, they hold you. Open, they don't, and whoever steps off falls out and dies.

![The open bomb bay from the catwalk](docs/images/b29_bay.jpg)

### The radio operator

![The radio operator's set](docs/images/radio.jpg)

Sit down at the radio table, or press C and then 9. Only the operator hears any of this, so tell the others.

| Control | What it does |
|---|---|
| Mouse, or A / D | Turns the dial |
| Q | The other set: receiver or jammer |
| T | Tells the crew what you copied |
| Left button or Space | The Morse key |
| F | Headset off to look around, and on again |

- **Listen for fighters.** The enemy talks to the next wave while it forms up. Look for a voice on the receiver and stay on it until the message is written down, then press T. Everyone gets the number of fighters and the direction, an arrow points there, and the AI gunners are quicker on the trigger.
- **Call our own fighters.** Twice per mission. Tune to the ESCORT mark and tap the three letters shown on the pad. Three P-51s come after a few seconds and stay for up to a minute. They don't follow you into the flak.
- **Jam the gun radar.** Close to the target, switch to the jammer and hold it on the radar's frequency. It keeps moving. While you are on it, the flak aims much worse.

The navigator gets a chart with the plane's real position and the heading to steer (F folds it away). Everyone else has to ask.

**In a gunner's seat**

| Control | What it does |
|---|---|
| Mouse | Aims. A turret with a computer or a sight aims ahead for you: hold the fighter in the middle, inside the ring of dots. A gun you hold yourself, and the B-17's tail guns, shoot where they point, so aim ahead of a fighter that crosses |
| Left button | Fire |
| Right button | Look closer |
| Q | In the B-29: aim just one of your turrets, then the next, then all of them again |
| T | In the B-29's blisters: throw the switch for the turret you picked, or else for the rear belly turret |

In the B-29 nobody touches a gun. Everyone looks through a sight, and the turrets follow. Who gets which one is taken from the diagram in the plane's maintenance manual:

| B-29 seat | First call on (primary control) | Also gets, while those before them are not busy (secondary control) |
|---|---|---|
| Bombardier | Both front turrets | |
| Top gunner | Rear top turret | Front top turret |
| Left and right gunner, in the blisters | Rear belly turret | Front belly turret and tail guns |
| Tail gunner | The tail guns. Crawl there through the round door at the back of the gunners' cabin | |

**Busy** means shooting, or having a fighter in the sight. The turret then stays with whoever comes first, and passes on within a second or so once they let go.

**The outline of the plane** at the bottom left shows which turrets are yours: a filled mark with barrels is following you right now, a hollow one could be yours, and a name beside it says who has it instead. It works in both planes and shows more than that:

- **Everyone aboard,** without names: a green dot is fine, a red cross is bleeding or passed out, a gray X is dead. The white ring is you.
- **The plane:** how torn the wings and tail are, which engines are damaged, burning or out, and on a mission the fuel in both wings.

![The outline of the plane](docs/images/plane_outline.jpg)

**The switch box** stands on the floor between the blisters. Both gunners there can use the same three turrets, so each has a switch that says which blister comes first. Throw it with T from the seat, or walk up, look at the switch and press E. If an AI gunner sits opposite, they leave first call to you. The blisters' belly turrets only shoot level and downward, so leave what is above you to the top gunner.

![The switch box between the blisters](docs/images/switch_box.jpg)

Turrets stop before they point at your own plane. **The B-17's side guns do not:** nothing but your own care keeps them off your wings, engines and tail, and a few seconds of fire can cost you an engine.

**Finding fighters:** a frame marks each one in view, and an arrow points to the others, with the distance. Red ones are attacking. M, or the start screen, turns the marks off for a harder game. It only changes your own screen.

**Rounds that miss come down somewhere.** Low over the ground you see them hit: earth from grass, dust and sparks from the runway, splashes from the sea, and now and then one glances off.

![Rounds hitting a hangar at the home airfield](docs/images/impacts.jpg)

Every manned gun brings one more fighter, AI gunners included, so a full crew meets about ten at a time on normal. The host can press F2 to stop or restart them.

### The two kinds of fighter

| ![A Ki-45 comes past the B-29](docs/images/nick.jpg) | ![A Ki-45 under the B-29, its slanted guns pointing at the belly](docs/images/nick_below.jpg) |
|:---:|:---:|
| A Ki-45 "Nick" | One in its place under a B-29 |

Most are **Zeros**: quick, nimble, and gone after a dozen hits.

Some are **Kawasaki Ki-45s**, which the Allies called "Nick": heavy fighters with two engines and a crew of two. They take more than twice as many hits and turn slowly. They come in two ways:

- **With the 37 mm cannon in the nose.** It fires only two shells a second, but one shell tears a big hole, and three stop an engine. You hear it thump.
- **From below.** One creeps up under the bomber, stays there, and fires two 20 mm cannon that point up through its back. The screen says "Twin-engine fighter creeping up under us!"

**Against one below:** the belly guns should drop everything else. In the B-17 an AI ball gunner nearly always drives it off. In the B-29 a bit less than half of them get to fire. The pilot can help: it cannot aim while the bomber turns.

## The high mission

![Fat Man's cloud from the escape turn](docs/images/atomic_cloud.jpg)

Pick **High mission** at the top of the start screen. It takes about 8 minutes, only in the B-29. You start at 31,000 feet, 28 miles from a city on a river delta. The city is roughly the shape of Hiroshima, but not a copy of it. Up here there are no fighters and no flak. The bomb is the danger.

1. **The run.** Hold 265 degrees. The bombardier opens the doors and aims at the T-shaped bridge.
2. **The turn.** The bomb falls for about 43 seconds. The plane suddenly weighs five tons less. Turn hard right by 155 degrees at once, nose a little down, full power.
3. **The flash.** Do not look at it.
4. **The shock wave.** It spreads at about the speed of sound, so it takes most of a minute to catch up with you. About 10 miles out it throws the plane around at 2 to 3 g. A weaker one follows, thrown back by the ground. Fly on towards the burst and it tears the wings. Much closer, it breaks the plane apart.

The cloud passes your height within a few minutes. The tail gunner has the best view of it.

![Little Boy in the bomb bay](docs/images/little_boy.jpg)

![Little Boy leaves the bay](docs/images/released.jpg)

![The city through the bombsight](docs/images/city_sight.jpg)

**What it leaves out:** the heat, the radiation and the electromagnetic pulse, for now. The turrets stay on the plane, although the real ones were removed. How strong the blast is at each distance, how fast the bomb falls and how high the cloud climbs follow the [sources](docs/tech.md#sources).

**About the subject.** These two bombs killed well over a hundred thousand people, most of them civilians. The game keeps no score for it, and the report says what happened to the city.

## The Goblin

| ![The Goblin swinging out of the bay](docs/images/goblin.jpg) | ![The Goblin in the air, with its hook up](docs/images/goblin_away.jpg) |
|---|---|
| Swinging out of the rear bomb bay, the wings still folded | Away, with the hook up for the way back |

![The Goblin's cockpit, hanging on the trapeze](docs/images/goblin_seat.jpg)

The B-29 can carry its own fighter: the XF-85 Goblin, a jet small enough for a bomb bay. The host picks it at the start with **Rear bomb bay: Goblin jet fighter**. It takes the place of the bombs there, so the front bay still holds its half, or an atomic bomb. It weighs 5,600 lb and the trapeze 900, and hanging half out of the bay it slows the bomber down.

It needs a player. The AI crew does not fly it.

1. **Climb in** with E, at the round door in front of the gunners' cabin.
2. **Swing out** with G, once the bomber is 500 feet up. It takes seven seconds, and the wings unfold.
3. **Let go** with Space. The Goblin drops, so point the nose down a little and give it full power with Shift.
4. **Fight.** It flies with the same keys as the bomber: W and S for the nose, A and D to bank, Shift and Ctrl for the throttle. It only answers faster. The mouse can steer too, for fine aiming. Left click fires the four guns, and F shows the Goblin from behind. There are 1,200 rounds. One in three enemy fighters now goes for you.
5. **Come back.** The green mark shows the trapeze. Within 450 meters behind it, Space keeps station: the Goblin holds the bomber's speed and course by itself. Then Shift and Ctrl move you closer or back, W and S down or up, A and D left or right, and the mouse nudges.
6. **Hook on.** Come from behind and below. Up close, a small dial shows where the hook is: bring the dot onto the bar. The hook has to touch the bar at less than 8 mph. Any faster and it jumps off and damages the Goblin.
7. **G** lifts it back in, where it gets new rounds and repairs. Then E climbs out.

If you cannot hook on, land at the home field. There are no wheels, only a steel runner, so touch down gently and level. The ground crew hangs the Goblin up again when the bomber stops there for bombs. Hitting the bomber wrecks the Goblin, kills you and damages the bomber.

The real one flew in 1948, three years after the war, and never fought. Its pilot managed to hook on in only three of its seven flights, because of the rough air below the bomber. That air is in the game too, but milder.

## Difficulty

The host picks it on the start screen. C shows which one it is.

| Level | First fighters | Then every | Number | They stay | Damage and fires |
|---|---|---|---|---|---|
| Easy | after 20 s | 14 s | Fewer | Shortest | Least |
| Normal | 9 s | 11 s | About ten | Longer | A fire every few minutes of fighting |
| Hard | 6 s | 8 s | A quarter more | Much longer | More, up to three fires at once |
| Brutal | 4 s | 4 s | Half more | Longest | Most. Engines rarely last |

The times count from when fighters can come, or from when the last wave is gone. On a mission they also start closer to home on the harder levels. Normal is a good deal tougher than it was up to v0.5.

## Limited ammunition

| ![Carrying a box of ammunition through the B-17's waist](docs/images/ammo_carry.jpg) | ![Ammunition boxes in the B-17's radio room](docs/images/ammo_boxes.jpg) |
|---|---|
| On the way to a gun that runs low | Spare boxes in the radio room |

Usually the guns never run out. For a harder flight, the host picks **Ammunition: limited, as in the real planes** at the start. Then every gun has the rounds the real one had, and one of the crew can become the ammunition runner.

**The B-17** starts with 5,470 rounds at its guns, and 1,600 more in 8 boxes.

| Guns | Rounds each | Steady fire |
|---|---|---|
| Chin turret | 365 | 27 seconds |
| Top turret | 400 | 30 seconds |
| Ball turret | 500 | 38 seconds |
| Tail | 565 | 42 seconds |
| Waist, left and right | 600 | 45 seconds |

- **Where the boxes are:** four in the waist, three in the radio room and one under the navigator's table. The two guns in the sides of the nose, which nobody fires, have a belt of 305 rounds each. You can take those too.
- **E picks a box up.** It weighs about 60 pounds, so you walk slowly and have no hand free for the pistol or an extinguisher. G sets it down anywhere, for example next to a gun that will need it soon.
- **E at a gun loads it.** Stay there for 4 seconds. A box gives a turret 100 rounds for each gun, or a waist gun 200. The gunner can go on shooting meanwhile.
- **Where each gun is loaded:** the chin turret through the hatch in the floor of the nose, the top turret from the deck behind the pilots, the ball turret at the tall box beside it, the waist guns at their trays, and the tail guns at the long boxes in the crawlway.
- **Who needs some** shows at the top right, and as a ring around each turret on the outline of the plane. With a box in your hands, the names of the guns that run low show through the walls.
- **The AI crew** fires shorter bursts and brings boxes too, mostly the radio operator and the navigator. Once a player carries boxes they leave that job alone, unless a gun has been low for 25 seconds.

**The B-29** has 1,000 rounds for each gun, about 75 seconds of fire. Its turrets are outside the pressure cabin, so nobody can reload them in the air. When one is empty, Q picks another.

On missions with several targets, the ground crew fills up everything when you land for more bombs.

## Weight and power

![The pilot's line with speed, stalling speed, climb and weight](docs/images/heavy.jpg)

The planes fly on real forces: lift, drag, what the engines pull, and what the plane weighs at that moment. The pilot's line at the bottom shows the speed, the speed at which she stalls, the climb and the weight.

| | B-29 | B-17 |
|---|---|---|
| Full, with the usual 500 lb bombs | 127,000 lb | 59,200 lb |
| of that, bombs and fuel | 20,000 and 27,000 lb | 8,000 and 10,200 lb |
| Climbs, full | 910 feet a minute | 920 |
| One engine out, full | climbs 400 | climbs 380 |
| Two engines out, full | **sinks 100** | **sinks 80** |
| Two engines out, bombs gone | climbs 220 | climbs 170 |
| One engine left, light | sinks 300 | sinks 320 |

- **Bombs, burnt fuel and leaks make her lighter.** She then climbs better, needs less power and flies slower before she stalls. When the bombs leave, she jumps up a little.
- **A damaged engine pulls less, a dead one nothing.** The plane leans to that side, most of all when she is slow, and the propeller that stands still is a brake.
- **A tank that has run dry on one side** makes her lean to the other.
- **Wheels, flaps, open bomb doors and torn wings** slow her down. The copilot sets the flaps with the wheels.
- **The last resort:** when she can't hold her height, the pilot or the bombardier holds **J** for a second. The doors open and all the bombs go at once. They fall safe and don't explode, so it is no way to hit a target. The AI pilot does it too, when it could not get home otherwise.
- **She lets you know.** Close to the stalling speed the nose sinks by itself. Give it more power or let it down. Pulling back all the way anyway stalls her.

## Damage and fuel

![Fuel streaming from a holed wing](docs/images/leak.jpg)

![The engineer's fire lamps and red button](docs/images/engine_fire.jpg)

Damage adds up over the whole flight, and nothing on the wings or tail gets repaired in the air. Only the ground crew at home can do that.

| Hit | What it does |
|---|---|
| Engine | Loses power with every hit, then stops for good. Any of them can stop. One that is badly shot up can catch fire |
| Wing | That side drops, the plane answers slower, flies slower and stalls sooner |
| Tail | The nose gets heavy and answers slower |
| Fuel tank, in each wing | Leaks. Small holes seal themselves, big ones do not |

- **The outline at the bottom left** shows engines, wings, tail and fuel to everyone.
- **The engineer** (in the B-17 the top gunner, while not shooting) mends damaged engines and slows the leaks. An engine that has stopped stays stopped.
- **An engine on fire** loses health until it stops, and then the wing behind it burns. Nobody can mend it meanwhile. X at the flight engineer's seat (the top gunner's in the B-17) puts it out. There are only three engine extinguishers for the whole flight. Without one, the fire goes out by itself after up to two minutes.
- **Fuel:** a flight to the engine works and back uses a little more than half, much more at full throttle. When one tank is dry, all engines drink from the other. When both are dry, they stop.
- **How hard it is:** missions flown by a trained AI crew alone, with "succeeded" meaning the works badly damaged and the plane home:

| Level | B-29 succeeded | B-29 came home | B-17 succeeded |
|---|---|---|---|
| Normal | 3 of 5 | 5 of 5 | 4 of 5 |
| Hard | 4 of 10 | 7 of 10 | 4 of 5 |
| Brutal | 0 of 5 | 4 of 5 | not tried |

Most of the B-29s that came home without a success had lost two or three engines on the way out and let their bombs go.

In free flight there is no fuel to watch, and two engines always keep running.

## The AI crew

![AI gunners at the side guns of the B-17](docs/images/ai_crew.jpg)

Every seat without a player goes to an AI crewmate, alone and with friends. The host picks how good they are on the start screen, or turns them off.

| Crew | Rounds that hit | Fighters they shoot down |
|---|---|---|
| Green | About 4% | A quarter |
| Trained | About 7% | Half |
| Veteran | About 11% | Three quarters |

- **Taking a seat from them:** press E at the seat, or C and a number from anywhere. They look for another job. From the list, they get your old seat.
- **Takeoff:** the AI pilot waits until every player has sat down, or 75 seconds at most.
- **Gunners** need a moment to notice a fighter, swing after it, aim a little off, and guess how far to aim ahead.
- **First aid:** the nearest one who can be spared goes to help whoever is hurt, you included. With nobody near, they bandage themselves.
- **Empty posts:** when the pilot passes out, somebody moves them aside and flies. Other posts are filled by whoever has the least to do.
- **Cover:** those without guns keep their heads down under fire, and are hit less often.
- **When a friend joins,** one of them leaves. When a friend leaves, one takes the seat at once.

## Getting hurt

![An unconscious pilot](docs/images/slumped.jpg)

Bullets and flak splinters that come through the cabin can hit the crew. A wound bleeds until somebody bandages it, and leaves a trail of blood on the floor. Without help, it kills.

- **Help a friend:** stand beside them and hold H. It takes 4 seconds, or 6 to bring round someone who passed out. The top right of the screen lists who needs help.
- **Alone:** hold H to bandage yourself. It takes 9 seconds and leaves you weaker.
- **Being hurt** makes you slow and unsteady, and weaker at the controls.
- **Losing too much blood** means passing out. You slump in your chair, or fall if you were standing. Somebody now has 60 to 80 seconds to reach you, or you bleed to death. If you only have burns, you come to by yourself after 75 seconds.
- **An unconscious pilot:** the plane holds its course. Bring them round with H, or press E to move them aside and take the controls. That works for every seat.

### Broken turrets

| ![The tail gunner's window after a few hits](docs/images/broken_tail.jpg) | ![A B-29's side window with a piece shot out](docs/images/broken_blister.jpg) |
|---|---|
| The tail gunner's window after a few hits | A B-29's side window with a piece shot out |

Nearly half of the attacks go for a gunner: the ball, top and tail turrets of the B-17, or the B-29's dome, side windows and tail.

- **Glass:** the first round leaves a hole with cracks round it. More rounds near the same place knock out whole pieces, and you hear the wind.
- **Bulletproof glass:** the pane in front of the B-17's tail gunner only cracks.
- **Metal:** a turret's shell gets holes that let daylight in.
- **Repairs:** new glass is waiting when you land to reload.

### Dying

You can die from too many hits (four or five), from staying in a fire, from bleeding with nobody to help, or from falling out of an open bomb bay. Then you watch the others:

| Control | What it does |
|---|---|
| Left and right click | The next or previous crewmate who is still alive, through their eyes |
| Space | A camera outside the plane, or back to the crew |
| Mouse, WASD, R and F | Fly that camera round the plane, R up and F down. Shift is faster |

On a mission the dead stay dead, and it is over when nobody is left. The report counts them. In free flight a new crewman steps in after 30 seconds.

## Your pistol

![The M1911 in the front cabin of the B-29](docs/images/pistol.jpg)

Everybody carries a Colt M1911 with 7 rounds in it and two spare magazines, 21 rounds for the whole flight.

| Control | What it does |
|---|---|
| 1 | Draw it, or put it away |
| Left click | Fire, one round for each click |
| Right click | Aim |
| R | Put in a full magazine with your left hand. What is left in the old one is kept |

- **It needs your hands,** so not at a gun, with an extinguisher, or while treating somebody. The pilot, navigator and engineer can draw it in their seats.
- **Crewmates:** two or three rounds knock somebody out, and one in the head kills. Everyone is told who did it.
- **The plane:** a round that goes through the skin leaves a real hole. It can cut control cables, start a fire, or hit your own wing or engine.
- **Fighters:** you can hit them from a window, but it takes more than 60 rounds to bring one down. The last round of a fight still counts as yours.
- **The AI crew** never use theirs.

## Fires on board

Bullets and flak splinters can also start a fire in the cabin. Somebody has to leave their gun and put it out.

![Spraying a fire in the gunners' cabin](docs/images/fire.jpg)

| Control | What it does |
|---|---|
| E, at an extinguisher | Takes it off the wall. E at its bracket hangs it back |
| Left button, with one in your hands | Sprays. Aim at the bottom of the flames, from up to 3 yards away |

- **Finding one:** the top right of the screen says where it burns and where the nearest extinguisher hangs. The B-29 has one at the back of the front cabin, one at the front of the gunners' cabin and one in the tail. The B-17 has one in the cockpit and one in the waist.
- **Be quick:** a small fire takes about 3 seconds of spraying, a blaze 6. It is a blaze after 45 seconds. Then it burns the control cables, and later it spreads. Standing right beside it hurts, but burns don't bleed.
- **An extinguisher lasts 18 seconds,** and fills up again on the wall. It goes back by itself when you sit down or pass out.
- **The AI crew** sends one of them to each fire, never the pilot. They give a player in the same cabin some time to go first.

## The B-17

![The B-17 on the runway](docs/images/b17_airfield.jpg)

![The ball turret from outside](docs/images/b17_ball_out.jpg)

![The tail gunner, looking along the ring and pin](docs/images/b17_tail_gunner.jpg)

![B-17 cockpit](docs/images/b17_cockpit.jpg)

The host picks the plane on the start screen, and everyone who joins gets the same one. The B-17 flies the same mission. Its seats:

| Seat | Where | Job |
|---|---|---|
| Pilot | Cockpit | Flies |
| Bombardier | In the nose. Look down into the opening between the pilots' seats, press E, and walk forward along the plank and through the doorway | Chin turret, bomb doors, bombsight |
| Navigator | In the nose | Chart |
| Top gunner | Right behind the pilots | Top turret. Damaged engines mend while they hold their fire |
| Radio operator | In the radio room behind the bomb bay | The [radio](#the-radio-operator) |
| Ball turret gunner | In the floor behind the radio room | Ball turret |
| Left and right waist gunner | At the side windows | The gun at the window |
| Tail gunner | Crawl there from the back of the waist (E) | Tail guns |

The two small guns in the nose windows are only there to be seen. The nose is a little too low to stand upright, so you walk bent there.

![The way to the nose, between the pilots' seats](docs/images/b17_passage.jpg)

## Where things stand

| Question | Current answer |
|---|---|
| Engine | Godot 4.8 (free, MIT licensed). See [tech](docs/tech.md) |
| Players | Aim for 4, playable with 2 to 6, AI fills empty seats (built) |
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
