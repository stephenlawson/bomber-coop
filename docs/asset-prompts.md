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

> Single object, centered, entire object visible with space around it. Three-quarter view from slightly above. Plain light gray background, soft even studio lighting, no harsh shadows, no reflections of a room. Realistic 1943 US Army Air Forces equipment, worn but working, chipped paint, scuffed edges, light grime. Matte, physically accurate materials. No people, no text, no logos, no labels, no motion blur, no depth of field. Sharp focus everywhere.

If the 3D tool accepts several pictures, follow up with: *"Same object, same lighting and background, seen straight from the front"*, then *left side* and *back*.

## The crewman (most important)

File: `crewman.glb`, up to 40,000 triangles.

> Full-body character reference of a World War II US bomber crewman, standing upright in a symmetrical A-pose, arms held straight and 45 degrees away from the body, palms facing down, fingers slightly apart, legs shoulder-width apart, facing the camera directly. He wears a brown sheepskin B-3 flying jacket with cream fleece collar and cuffs, matching A-3 sheepskin trousers, heavy sheepskin flying boots, brown leather gloves, a tan parachute harness, and a yellow life vest. Brown leather flying helmet with built-in earphones, dark flight goggles over the eyes, and a dark green rubber oxygen mask covering the nose and mouth, with its short hose clipped to the chest. No skin visible except a little of the cheeks. Realistic proportions, realistic worn leather and fleece. Plain light gray background, soft even lighting, no shadows, no weapon, no text, whole body visible including the boots.

Then ask for: *"Same man, same pose, same outfit, seen directly from behind"*, and *from the left side*.

The A-pose matters. Arms touching the body get melted together, and then he cannot be animated.

## Equipment

Put each prompt in front of the shared ending.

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

- **The whole interior.** These tools make one solid lump. You could not walk inside it or line up the windows. The walls stay built in code, and get realistic metal textures from Poly Haven or ambientCG.
- **The whole plane.** Free handmade ones already look better.
- **Working gauges.** The needles have to move, so the game draws them. That is why the panel has empty holes.
