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
| `instrument_panel`, `control_column`, `throttle_stand`, `pilot_seat`, `radio_desk` | In the B-17 |
| `tail_gunner_station` | Good, but not used. The plane has no tail gunner's room yet |
| `norden_bombsight` | Good, but not used. The B-17 has no bombardier's seat yet |
| `ball_turret`, `top_turret` | Not used. The B-17's outside already has both, and theirs are over the triangle limit |

## Next batch for ChatGPT

Paste this first, then one item at a time:

> Make another static prop in exactly the same style and format as the B-29 props you made before: GLB, meters, Y up, front facing +Z, origin on the floor in the middle, real-world size, normals included. Use one mesh per material and reuse the same material names: green, edge, steel, rim, ink, black, wood, brown, belt, cloth, yellow, red, brass, ivory, blued, alloy. Every part that moves must be its own node, and that node's origin must sit exactly on its hinge, not at 0,0,0. Bevel the edges and model the bolts, seams and latches. No textures needed, no text or logos, no loose or floating pieces, nothing hidden inside. Stay under 20,000 triangles.

| File | Ask for |
|---|---|
| `waist_gun.glb` | Update the B-17 waist gun you made. Keep its look and size. Three nodes: Post (fixed), Yoke (turns left and right), Gun (tilts, a child of Yoke). Put the origins of Yoke and Gun at the hinge, 0.4225 m above the base. Remove the ammo box on the floor and its long belt. Instead hang a small ammo can on the left side of the receiver, 0.10 m wide, 0.15 m tall and 0.19 m long, with a short belt into the gun, as part of the Gun node. Nothing on the Gun node may be more than 0.19 m from its center line. Plain dark brown wooden grips without stripes. |
| `turret.glb` | B-29 remote-controlled gun turret, as fitted on the roof. Low, round, polished aluminum dome, exactly circular, 1.24 m wide and 0.36 m tall, with panel lines and flush rivets, on a thin fixed ring. Two .50 caliber barrels with perforated cooling jackets, 0.24 m apart, reaching 1.32 m from the middle of the dome. Each barrel leaves through a narrow slot running from the front edge to just past the top, with a dark rubber seal, so the guns can tilt from level to 85 degrees up. Four nodes: Ring (fixed), Dome (turns), Guns (tilts, a child of Dome, hinge 0.17 m above the base on the center line), and Seals. The barrels must continue inside the dome to the hinge. |
| `tail_turret.glb` | B-29 tail gun mount: a rounded metal housing 0.40 m wide and 0.30 m tall that closes the end of the fuselage, with two .50 caliber barrels side by side, 0.20 m apart, reaching 0.85 m past the housing. Guns as their own node with the hinge inside the housing. Flexible dark cover where the barrels come out. |

### Only if the B-17 gets more seats

> Update these B-17 models. Keep their look and size. Move each moving node's origin onto its hinge: Wheel in control_column, all twelve levers in throttle_stand, Eyepiece in norden_bombsight, Crown in top_turret, Ball in ball_turret. Bring ball_turret (39,260 triangles) and top_turret (29,248) under 20,000 by simplifying small bolts and hidden inside parts, not the outline. Paint ball_turret the same olive green as the other pieces instead of light gray. In throttle_stand, join the fixed pieces that share a material into one mesh.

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
| `pilot_seat.glb` | 8,000 | WWII bomber pilot seat, olive green stamped steel bucket seat with a tall armored back plate, worn brown leather cushion, canvas lap belt, mounted on a short steel pedestal. |
| `control_column.glb` | 6,000 | WWII heavy bomber control column, black steel post rising from the floor, topped with a black half-circle control wheel open at the top, two grips with worn paint, small center hub. |
| `throttle_stand.glb` | 8,000 | WWII four-engine bomber throttle pedestal, black wrinkle-painted metal box with rows of levers on top, four throttle levers with round black knobs side by side, smaller colored levers below. |
| `instrument_panel.glb` | 10,000 | WWII bomber cockpit instrument panel, wide black wrinkle-painted metal plate with rounded top, twelve empty round holes for gauges, toggle switches and small lamps between them, visible screws. |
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
