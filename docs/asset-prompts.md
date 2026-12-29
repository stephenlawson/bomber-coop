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
| `gunner_sight.glb` | Not used any more. The game builds one after photographs of the real sight |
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
| `norden_bombsight` | Not needed. The new B-17 nose has its own |
| `ball_turret`, `top_turret` | Replaced by newer versions, see below |

## B-17 flight deck: how it went

`B17-flightdeck.glb` is in the B-17, and it is the best piece so far. Size, direction and all 46 hinges are right. The needles, wheels, throttles and horizons work. `python tools/prepare_deck.py assets/incoming` prepares it and keeps its textures.

The window frames and roof are left out. They stick out of the round nose by up to 30 cm, and the plane has windows of its own. `B17-batched.glb` is the same thing with the fixed parts joined, so it is not needed.

ChatGPT's second version fixed everything on our list: roof console on one bracket, a climb dial that also shows descent, turning horizons and a third altimeter needle. All of it works in the game. Nothing left to change.

## Airfield, harbor and B-17 rooms: how they went

All 12 are good and in the game. Sizes, directions, hinges and triangle counts are right, and nothing is loose or inside out. Nothing needs changing.

| File | Where it is |
|---|---|
| `fuel_truck`, `jeep`, `bomb_cart`, `work_stand`, `quonset_hut`, `control_tower` | On the airfield |
| `cargo_ship`, `dock_crane` | In the harbor at the target |
| `ball_turret`, `top_turret` | On the B-17. The new hinges and the inside work |
| `B17-nose` | In the B-17, without its floor, because the plane has one |
| `B17-tail` | In the B-17 at 68% size, because this plane's tail is narrower than a real one |

`python tools/prepare_scenery.py` and `python tools/prepare_b17_guns.py` turn them into game files. The game paints the airfield pieces itself, because the greens were a little too bright.

The second versions of `jeep` (lower windshield) and `quonset_hut` (real ribs, rust) are in the game too. Nothing left to change.

The originals are sorted into folders, see [assets/incoming](../assets/incoming/README.md).

## Trains, hangar and gun directors: how they went

All 11 came in December 2026 and are in the game. Sizes, directions and hinges are right. Nothing needs changing.

| File | Where it is |
|---|---|
| `boxcar`, `coal_wagon`, `tank_wagon`, `locomotive` | On the railway at the target. Far away the game draws simpler ones |
| `japanese_truck` | At the target |
| `gun_director`, `rangefinder` | In the middle of every anti-aircraft battery. They follow the plane |
| `hangar`, `fuel_tank`, `water_tower` | On the airfield |
| `b17_bomb_bay_doors` | On the B-17 |

## Next batch for ChatGPT

Delivered December 2026 and in the game: `aa_gun`, `searchlight`, `cargo_truck`, `power_cart`, `bomb_stack`, and the four files in `b17-asset-request.md`. The prompts below stay for reference.

Nothing here is needed to play. Paste this first, in the same chat that made the flight deck:

> Make more models in exactly the same style, quality and format as B17-flightdeck.glb: GLB, meters, Y up, front facing -Z, embedded textures, normals and tangents included, the same material names and the same worn green, black and steel paint. Every part that moves is its own node, with the node's origin exactly on its hinge. Bevel edges, model bolts, seams and latches. No loose or floating pieces, nothing inside out, no hidden inside parts. No people, no company names, no logos. Origin on the ground in the middle. Make one file at a time and show me a picture of each.

| File | Triangles | Ask for |
|---|---|---|
| `aa_gun.glb` | 15,000 | 1940s Japanese Army 88 mm heavy anti-aircraft gun (Type 99) on its five-legged ground mount, dark olive-brown paint. The turning upper part is one node, and the barrel that tilts is another node inside it. |
| `searchlight.glb` | 8,000 | 1940s Japanese 150 cm anti-aircraft searchlight on a four-wheeled carriage. The turning yoke is one node, and the drum that tilts is another node inside it. |
| `cargo_truck.glb` | 20,000 | 1943 US Army 2.5 ton 6x6 cargo truck with a canvas cover over the bed, olive drab, white star on the doors, 6.5 m long, 2.2 m wide, 2.7 m tall. Wheels are their own nodes. |
| `power_cart.glb` | 5,000 | US Army Air Forces gasoline generator cart for starting bombers, olive drab, two wheels and a tow bar, thick black cable coiled on top, 1.8 m long, 1.2 m wide, 1.2 m tall. |
| `bomb_stack.glb` | 10,000 | Stack of twelve 500 lb olive drab bombs with yellow bands, without tail fins, lying on wooden beams in two layers. |

The flak already works with guns built in code, so the first two are upgrades. Gemini's versions (28 December 2026) were turned down: too simple, and every cylinder lay the wrong way, so the barrel stood upright beside the gun. Add this for those two:

> If you build with trimesh, its cylinders and cones run along Z, not Y. Turn each one the way it should point and check it. The barrel must run straight from the breech to the muzzle along -Z. The gun is the Japanese Type 99 88 mm with five legs and no shield, not a Bofors. Give every part real UVs. Show me pictures from the front, side and above, with the barrel level and raised 60 degrees, before you call it done.

### Canvas cover for the B-17's tail guns

The early tail had a canvas cover that filled the opening round the guns. The game still has bare slots there. Optional, and it only shows from outside.

| File | Triangles | Prompt |
|---|---|---|
| `tail_gun_cover.glb` | 15,000 | Canvas weather cover that closes the tail gun opening of an early B-17G bomber (the "stinger" tail, not the Cheyenne turret). One dark brown-olive heavy canvas cover with deep, loose, irregular folds, sagging a little in the middle, as if draped and laced tight at the rim. Oval outline 0.72 m wide and 0.46 m tall, bulging 0.16 m towards +Z (backwards). The rim is flat, lies in the plane Z = 0, and is held by about 24 small round steel snap fasteners. Near the middle two round steel collars, each 0.13 m across with 8 rivets, their centers 0.194 m apart from side to side and at height Y = 0, joined by a small riveted plate. The holes in the collars are open, 0.075 m wide, and the gun barrels go through them. No guns, no aircraft skin, no glass. Origin midway between the two holes, in the plane of the rim. Name the parts `Canvas`, `Collars` and `Fasteners`, because the collars move with the guns. |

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
