# Crew roles

## The real crews

**B-17 (US, day bombing): 10 people.** Most of these duties come from the 1943 B-17 pilot training manual.

| Position | Real job |
|---|---|
| Pilot | Flies, and commands the crew |
| Copilot | Second pilot. Watches the engines, keeps the performance log |
| Navigator | Always knows the exact position. Uses landmarks, dead reckoning, radio and stars |
| Bombardier | Runs the bombsight. During the bomb run he is "in absolute command" of the plane |
| Flight engineer | Knows every system. First person the pilot turns to in an emergency. Also top turret gunner |
| Radio operator | Position report every 30 minutes, helps the navigator get fixes, keeps a log. Also a gunner, and often the photographer |
| Ball turret gunner | Guards below |
| Left and right waist gunners | Guard the sides |
| Tail gunner | Guards behind |

**B-29 (US, against Japan): 11 people. This is the plane in the game.** Aircraft commander, pilot, bombardier, navigator, flight engineer, radio operator, radar operator, top gunner, left and right gunners, tail gunner.

What makes it a good co-op plane:

- The flight engineer has a full station with the engine gauges and throttles, so the pilot depends on them.
- The top gunner and bombardier do not touch their guns. They aim sights, and turrets elsewhere on the plane follow. One gunner can control several turrets.
- The side gunners work that way too, behind their glass blisters. A switch box between them says which of the two comes first on each turret they share. (Until v0.4 the game gave them a hand-held gun at an open window.)
- The crew is split into two cabins joined by a long crawl tunnel, so helping someone at the other end takes real time.

In the game so far: pilot, bombardier, navigator, engineer, radio operator, top, left, right and tail gunner have seats. The radar has its equipment but no seat yet. The radio operator copies the enemy's orders to warn of fighters, calls our own by Morse and jams the gun radar. Bearings for the navigator were left out: the chart already shows the real position, so nobody would need them. The tail guns follow the other gunners while nobody sits in the tail.

**Lancaster (British, night bombing): 7 people.** Pilot, flight engineer, navigator, bomb aimer (also front gunner), wireless operator, mid-upper gunner, rear gunner. There is no copilot; the engineer handles throttles at takeoff.

## What the original idea was missing

You had pilot, gunners, bombardier and communications. The missing ones:

1. **Navigator.** The biggest gap. Somebody has to work out where the plane is.
2. **Flight engineer.** Engines, fuel, fire, damage and repairs.
3. **Copilot.** Real, but weak as a game job. Better as a backup seat anyone can take if the pilot is hurt.
4. **Jobs without a seat:** first aid, oxygen, clearing gun jams, carrying ammo, arming the bombs, spotting and calling out fighters.

## The problem: real jobs come in bursts

Real crews were busy at different times. In a game, that means bored players.

| Role | Takeoff | Cruise | Fighters | Bomb run | Trip home |
|---|---|---|---|---|---|
| Pilot | busy | medium | busy | light (bombardier steers) | busy |
| Navigator | light | **busy** | light | light | **busy** |
| Bombardier | idle | idle | light | **busy** | idle |
| Engineer | medium | medium | busy | medium | **busy** |
| Radio | light | medium | light | light | medium |
| Gunner | idle | idle | **busy** | medium (flak) | medium |

These ratings are design estimates. They need playtesting.

## Suggested game roles

Combine jobs so everyone has a main task and a fallback task. This is historically fair, since the real engineer, radio operator and bombardier all handled guns.

| Role | Main job | When that is quiet |
|---|---|---|
| **Pilot** | Fly, hold formation, dodge flak, land | Commands the crew |
| **Bombardier / nose gunner** | Bombsight, bomb doors, arming bombs | Nose gun, reading landmarks for the navigator |
| **Navigator / radio** | Plot position, give headings, get radio fixes, call escorts | Spare gun |
| **Engineer / top turret** | Engines, fuel, fires, repairs | Top turret |
| **Gunner** (5th and 6th players) | Ball, waist or tail guns | First aid, ammo, calling out fighters |

With 4 players, use the first four roles and let AI run the remaining guns.

## The core design idea: nobody has the full picture

Splitting up buttons is not enough. Splitting up **information** is what forces people to talk.

- The **pilot** sees the sky and instruments, but has no map and cannot see the target.
- The **navigator** has the map, but almost no view outside.
- The **bombardier** sees the ground straight ahead, but must be told the wind and drift.
- The **engineer** sees the gauges, but has to ask gunners which engine is smoking.
- The **gunners** each see one slice of sky, and call fighters by clock position ("two o'clock high").

Real procedures already work this way. In a 303rd Bomb Group procedure, the bombardier gets the exact drift from the navigator just before the start of the bomb run, takes control of the aircraft, and hands it back at bombs away. That handover is a great multiplayer moment.

## Example mission (about 30 minutes)

1. **Briefing (2 min).** See the route, pick roles.
2. **Takeoff (3 min).** Pilot and engineer work together.
3. **Flight out (8 min).** Navigator leads. Clouds hide landmarks. Small faults appear.
4. **Fighters (6 min).** Gunners call and shoot. Engineer fights damage.
5. **Bomb run (3 min).** Bombardier steers. The plane has to hold steady through flak.
6. **Trip home (6 min).** Damaged plane, hurt crew, fuel running low, maybe lost.
7. **Landing (2 min).** Possibly on two engines.

## Sources

- [B-17 crew duties, 303rd Bomb Group](https://www.303rdbg.com/crew-duties.html), from the 1943 pilot training manual
- [Bombardier procedures, 303rd Bomb Group](https://www.303rdbg.com/sop-bombardier.html)
- [B-17 autopilot and bombsight, 398th Bomb Group](https://398th.org/Research/B17_AFCE.html)
- [RAF aircrew trades, IBCC Digital Archive](https://ibccdigitalarchive.lincoln.ac.uk/omeka/roles-and-trades)
- [Who's who in an RAF bomber crew, Imperial War Museums](https://www.iwm.org.uk/history/whos-who-in-an-raf-bomber-crew) (read through search excerpts only)
