# Asset prompts

For models that nobody shares for free. Check [assets](assets.md) first, since a good handmade model beats a generated one.

## How it works

An image model only makes flat pictures. You need two steps:

1. **Image model** (any good one): makes a clean picture of one object, using a prompt below.
2. **Image-to-3D tool**: turns that picture into a 3D model.

| Image-to-3D tool | Cost | License of what you make |
|---|---|---|
| [Meshy](https://www.meshy.ai/) | Free plan | CC BY 4.0. Fine for us, but we must credit Meshy |
| [TRELLIS.2](https://github.com/microsoft/TRELLIS.2) | Free, open source | MIT code. Needs more graphics memory than an RTX 3080 has at full quality, so use an online demo |

**Settings to pick:** GLB format, textures on, PBR on (metal and roughness maps), 2K textures, and the triangle limit listed for each item.

**Hand over:** put the files in `assets/incoming/` using the file names below. Rough edges, wrong size and wrong direction are fine. Those get fixed on import.

## Ending to add to every object prompt

> Single object, centered, entire object visible with space around it. Three-quarter view from slightly above. Plain light gray background, soft even studio lighting, no harsh shadows, no reflections of a room. Realistic 1945 US Army Air Forces equipment, worn but working, chipped paint, scuffed edges, light grime. Matte, physically accurate materials. No people, no text, no logos, no labels, no motion blur, no depth of field. Sharp focus everywhere.

If the 3D tool accepts several pictures, follow up with: *"Same object, same lighting and background, seen straight from the front"*, then *left side* and *back*.

## First B-29 batch: how it went

Made with ChatGPT on 28 December 2026. It builds shapes with code instead of from a picture, which suits equipment and does not suit people.

| File | Result |
|---|---|
| `gunner_sight.glb` | In the game. A lens behind the glass blocked the view, so the converter removes it |
| `top_gunner_chair.glb` | In the game. Seat turns with the gunner |
| `engineer_panel.glb` | In the game, with working gauges on top of its painted ones |
| `radar_station.glb`, `radio_station.glb` | In the game |
| `oxygen_bottle.glb` | In the game |
| `crewman.glb` | **Not used.** Smooth, rounded limbs and flat cloth look like a toy next to the current airman. See below |

`python tools/prepare_props.py assets/incoming` turns them into game files. It drops their textures, because the game paints every piece with its own worn metal and canvas.

## Second B-29 batch and first B-17 batch: how they went

All 14 have the right size and direction. The B-17 batch looks the best so far.

| File | Result |
|---|---|
| `side_gunner_seat`, `navigator_table`, `crew_bunk`, `bomb_500lb` | In the B-29 |
| `waist_gun` | In both planes. The B-29's turrets use its barrel too |
| `radio_desk` | In the B-17 |
| `instrument_panel`, `control_column`, `throttle_stand`, `pilot_seat` | Replaced by the flight deck below |
| `tail_gunner_station` | In the game. The seat's legs were cut off, because the tail is too low for them |
| `norden_bombsight` | Good, but not used. The B-17 has no bombardier's seat yet |
| `ball_turret`, `top_turret` | Not used. The B-17's outside already has both, and theirs are over the triangle limit |

## B-17 flight deck: how it went

`B17-flightdeck.glb` is in the B-17, and it is the best piece so far. Size, direction and all 46 hinges are right. The needles, wheels, throttles and horizons work. `python tools/prepare_deck.py assets/incoming` prepares it and keeps its textures.

The window frames and roof are left out. They stick out of the round nose by up to 30 cm, and the plane has windows of its own. `B17-batched.glb` is the same thing with the fixed parts joined, so it is not needed.

ChatGPT's second version fixed everything on our list: roof console on one bracket, a climb dial that also shows descent, turning horizons and a third altimeter needle. All of it works in the game. Nothing left to change.

## Next batch for ChatGPT

Paste this first, in the same chat that made the flight deck:

> Make more models in exactly the same style, quality and format as B17-flightdeck.glb: GLB, meters, Y up, front facing -Z, embedded textures, normals and tangents included, the same material names and the same worn green, black and steel paint. Every part that moves is its own node, with the node's origin exactly on its hinge. Bevel edges, model bolts, seams and latches. No loose or floating pieces, nothing inside out, no hidden inside parts. No people, no company names, no logos. Leave out the airplane's skin, windows, roof and window frames, because the airplane has its own. Make one file at a time and show me a picture of each.

### 1. Airfield, for the first mission (most useful now)

These stand around while you take off and land. The game has simple versions built in code, and good models would replace them.

| File | Triangles | Ask for |
|---|---|---|
| `fuel_truck.glb` | 25,000 | 1943 US Army fuel semi-trailer truck for refueling heavy bombers, olive drab, white star on the doors, 13.0 m long, 2.4 m wide, 2.8 m tall. Origin on the ground in the middle. Wheels are their own nodes. |
| `jeep.glb` | 15,000 | 1943 US Army 1/4 ton open utility car, olive drab, windshield up, 3.36 m long, 1.57 m wide, 1.8 m tall. Origin on the ground in the middle. Wheels and steering wheel are their own nodes. |
| `bomb_cart.glb` | 12,000 | US Army M5 bomb trailer carrying four 500 lb olive drab bombs with yellow bands on wooden chocks, 4.5 m long, 2.0 m wide. Origin on the ground in the middle. |
| `control_tower.glb` | 20,000 | Wooden airfield control tower on a Pacific island, 1945: open timber frame, stairs with rails, square cabin with windows all round and a balcony, radio antennas, weathered bare wood and olive paint. 7 m square, 14 m tall. Origin on the ground in the middle. |
| `quonset_hut.glb` | 6,000 | Corrugated steel half-round hut with a door and two windows in each end wall, vents on the roof, rust streaks, sandbags along the sides. 6.1 m wide, 14.6 m long, 3.05 m tall, long side along Z. Origin on the ground in the middle. |
| `work_stand.glb` | 8,000 | Rolling steel maintenance stand for aircraft engines, with steps, rails and a platform 3.0 m up, a toolbox and an oil drum beside it, yellow paint mostly worn off. Origin on the ground in the middle. |

### 2. Target, seen from high up

| File | Triangles | Ask for |
|---|---|---|
| `cargo_ship.glb` | 25,000 | 1940s steam freighter, dark hull, rust, white superstructure in the middle, one funnel, four cargo holds with hatches, masts with loading booms. 110 m long, 15 m wide. Bow facing -Z. Origin at the waterline in the middle, hull reaching 5 m below it. No flag. |
| `dock_crane.glb` | 12,000 | 1930s riveted steel harbor crane on four legs on rails, 24 m tall, jib 22 m long. The upper part that turns is its own node. Origin on the ground in the middle. |

### 3. B-17 rooms (only needed when the B-17 gets more seats)

The front, tail and turrets of the B-17 are still empty inside. The B-29's rooms are all filled.

| File | Triangles | Ask for |
|---|---|---|
| `B17-nose.glb` | 120,000 | B-17G nose compartment for the bombardier and navigator, 2.0 m long. Origin on the floor, in the middle, at the back wall; the room runs toward -Z. Wooden floor. Bombardier's small seat and a Norden bombsight at the front (eyepiece as its own node), bomb control panel on the left wall with switches and a bomb release lever (own node), chin turret control yoke that swings away to the right (own node). Navigator's desk with a map, dividers and lamp on the left at the back, stool, drift meter, compass, ammo boxes and oxygen hoses. Room to walk down the middle, 0.45 m wide. The hull is round and narrows to the front: nothing may be further from the center line than 0.85 m at the back wall and 0.55 m at the front end, measured 0.6 m above the floor, and 0.55 m and 0.35 m at floor level. Nothing taller than 1.45 m at the back and 1.0 m at the front. Leave the front end open. |
| `B17-tail.glb` | 60,000 | B-17G tail gunner's position (Cheyenne turret), 1.9 m long. Origin on the floor, in the middle, at the front end; the gunner faces +Z, to the rear. Bicycle style seat, two padded knee rests, twin .50 caliber gun grips with a reflector sight (guns and sight as one node that turns and tilts at the gun mount), armor plate, ammo boxes and feed chutes along both sides, oxygen regulator and hose. Nothing further from the center line than 0.45 m, nothing taller than 1.2 m. |

For the turrets, update the two you already made:

> Update ball_turret.glb and top_turret.glb. Keep the look and size. Move each moving node's origin onto its hinge: Ball in ball_turret, Crown in top_turret, and make both guns one node that tilts. Give both the same textured paint as B17-flightdeck.glb: ball turret in worn bare aluminum with olive bands, top turret in olive with clear glass between thin metal frames. Add the inside that the gunner sees: seat, foot rests, hand grips with triggers and gun sight. Stay under 40,000 triangles each.

### Crewman, if you want a better one

The current airman is good enough, so this is optional. **Do not ask ChatGPT for a 3D file of a person.** Ask it for a *picture* with the prompt below, then turn the picture into 3D with Meshy.

- Meshy settings: GLB, textures on, PBR on, 2K, about 40,000 triangles, A-pose.
- Reference for the clothing only, not his face: [B-29 right gunner, June 1945](https://twinbeech.com/images/TURRETS/cfc/J.%20Vest%20Rt%20Gunner.jpg).

> Full-body character reference of a World War II US bomber gunner in 1945, standing upright in a symmetrical A-pose, arms held straight and 45 degrees away from the body, palms facing down, fingers slightly apart, legs shoulder-width apart, facing the camera directly. He wears a khaki cotton flying suit, a heavy olive canvas flak vest, a tan parachute harness, brown leather gloves and brown leather boots. Brown leather flying helmet with built-in earphones, goggles over the eyes, and a dark rubber oxygen mask covering the nose and mouth with a short ribbed hose clipped to the chest. An invented person, not a real one. Photograph, not a 3D render or illustration. Deep cloth folds at the elbows, knees and waist, visible stitching and fabric weave, creased cracked leather, dirt and oil stains. Realistic proportions, realistic worn cloth and leather. Plain light gray background, soft even lighting, no shadows, no weapon, no text, whole body visible including the boots.

Then ask for: *"Same man, same pose, same outfit, seen directly from behind"*, and *from the left side*.

The A-pose matters. Arms touching the body get melted together, and then he cannot be animated.

## B-17 list

The B-17 is kept as a possible second plane. Its models are already good enough, so nothing here is needed now. Put each prompt in front of the shared ending.

| File | Triangles | Prompt |
|---|---|---|
| `norden_bombsight.glb` | 15,000 | Norden-style WWII bombsight, black and bare metal precision instrument, round gyro housing on top, angled eyepiece, knurled adjustment knobs on the right side, mounted on a flat stabilizer base. |
| `top_turret.glb` | 20,000 | WWII bomber top gun turret, round clear dome with a metal frame, two heavy machine guns side by side pointing out, gunner's sight between them, ring gear and support column underneath. |
| `ball_turret.glb` | 20,000 | WWII bomber ball turret, spherical olive aluminium turret with a round front window, two heavy machine guns on either side, curved yoke arms holding it, small oval hatch on the back. |
| `waist_gun.glb` | 15,000 | WWII aircraft machine gun for a bomber waist window, black metal receiver, long perforated barrel jacket, two wooden spade grips at the back, ring sight, mounted on a swivel post. |
| `radio_desk.glb` | 12,000 | WWII bomber radio operator station, small plywood desk with three stacked black radio sets, round dials, knobs, headphones on a hook, a Morse key and a notepad. |
| `oxygen_bottle.glb` | 2,000 | WWII aircraft low-pressure oxygen bottle, yellow painted steel cylinder with rounded ends, two steel straps, brass valve and small gauge. |

## Not worth generating

- **Pilot seats, control columns, instrument panels, bombsight for the B-29.** The cockpit model already has them.
- **The crew tunnel, bulkheads, floors and tables.** They are plain shapes that must fit the hull exactly, so the game builds them.
- **The whole interior.** These tools make one solid lump. You could not walk inside it or line up the windows.
- **The whole plane.** Free handmade ones already look better.
- **Working gauges.** The needles have to move, so the game draws those.
