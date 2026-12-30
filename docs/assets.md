# Assets

**Short version:** plane exteriors, fighters, guns, textures and basic props are easy to get free. Interiors are not. The game uses a B-29 because a good free cockpit exists for it, and builds the rest.

The licenses below are what each page listed on 28 December 2026. Check again before using anything.

## The look

Target: **grounded and realistic, roughly PS3 to PS4 era.** Worn metal, canvas, leather, dim light through small windows. No blocky, toy-like or cartoon models.

Where the realism should come from, cheapest first:

1. **Lighting and fog.** Dark interior, bright windows, moving sun patches as the plane banks.
2. **Materials.** Scanned metal, paint and fabric textures. Scratches and grime.
3. **Sound.** Engine drone, wind, rattling metal, muffled radio voices.
4. **Model detail.** The most work, so it comes last.

Suggested detail limits: under 100k faces for the player's bomber exterior, about 20k to 40k for fighters up close, and much simpler versions far away.

## In the game now

Two bombers, a cockpit, an airman and equipment, listed with links and authors in [CREDITS](../CREDITS.md). Each has its own converter:

| Script | Makes |
|---|---|
| `tools/prepare_b29.py <downloads>` | B-29 outside and cockpit, fitted together |
| `tools/prepare_props.py assets/incoming` | Equipment for both planes made with ChatGPT, the B-17's wheels, bomb racks and bay doors |
| `tools/prepare_fighter.py <downloads>` | The Zero |
| `tools/prepare_deck.py assets/incoming` | The B-17's flight deck |
| `tools/prepare_b17_guns.py assets/incoming` | The guns of the B-17's top and ball turrets, its tail position, and from the nose room the bombsight, panel and drift meter. Its other guns and nose glass are built in `scripts/b17_guns.gd`, the rest of the nose room in `scripts/b17_nose.gd` |
| `tools/build_b17_turrets.py` | The shells of the B-17's top and ball turrets: metal with window openings cut in it, rolled edges, rivets and glass. Needs `numpy`. The window shapes are formulas at the top of the file |
| `tools/prepare_b17_tail.py` | The outlines of the B-17's tail windows, for the frames round them. Run it after `prepare_models.py` |
| `tools/build_b17_nose.py` | The B-17's staggered cheek gun windows, in the skin, its paint and its glass. Run it once after `prepare_models.py`. Needs `numpy` and Pillow. The windows' places are at the top of the file |
| `tools/paint_b29.py` | Bare metal over the B-29's black paint. Run it after `prepare_b29.py` |
| `tools/build_vehicles.py` | Jeep, cargo truck with and without canvas, fuel truck and Japanese truck, and a simple far version of each. `tools/vehicle_shapes.py` has its tools. Needs numpy |
| `tools/prepare_scenery.py assets/incoming` | Carts, trains, buildings, tanks, anti-aircraft guns, ship and cranes for the airfield and target |
| `tools/prepare_pistol.py <colt_1911.glb>` | The M1911 in five parts, the hands that hold and reload it, and the hands on the machine guns. Without a file it only makes the hands again. Needs `numpy` |
| `tools/draw_leaves.py`, `tools/draw_mustang.py`, `tools/draw_turret_panels.py` | The leaves of trees and bushes, the markings of our escort, and the switches and dials in the B-17's turrets. They need only Pillow |
| `tools/prepare_models.py <downloads>` | B-17, airman, helmet, bomb and small props |

Some models are built in code when the game starts: our escort, a P-51D (`scripts/mustang.gd`), the B-29's engines and all propeller blades (`scripts/b29_engine.gd`, `scripts/propeller.gd`), the trees and bushes (`scripts/scenery_plants.gd`), and the insides of the B-17's ball and top turrets (`scripts/ball_room.gd`, `scripts/top_room.gd`).

For example:

```
python tools/prepare_models.py <folder with the downloads> [bomber] [airman] [props]
```

They need Python with Pillow. The bomber scripts also measure the hull's shape and windows. `scripts/hull_b29.gd` and `scripts/hull_b17.gd` build the interiors from those measurements.

Downloaded but not used. These are German, so they suit the B-17 over Europe: [Bf 109](https://sketchfab.com/3d-models/bf109-109ef10964dc404089507fc33aad2982) and [Fw 190](https://sketchfab.com/3d-models/fw190-caee99786e61472181325e81051e5316), both by manilov.ap, CC BY. The Fw 190 has a swastika on its tail, which has to be painted out first.

Still missing: US flight clothing. See [asset prompts](asset-prompts.md).

## Bombers

| Model | License | Size | Notes |
|---|---|---|---|
| **[B-17 "Midland Dime", by Alex K Greenberg 3D](https://sketchfab.com/models/68660bbb4dd14d07b8fd0f3a7f80d7a9)** | CC BY | 200k | **In the game** as the second plane. Outside only |
| **[B-29 "Hawg Wild", by mgg8](https://sketchfab.com/3d-models/f3ac8db7269f4f61a8713143505b918c)** | CC0 | 244k used | **In the game.** Outside only |
| [B-17, by helijah](https://sketchfab.com/3d-models/boeing-b-17-flying-fortress-927f07f6ddcf470ab0387ce5829024d5) | CC BY | 394k faces | Popular. Tagged FlightGear, see warning below |
| [B-17, by manilov.ap](https://sketchfab.com/3d-models/b17-15d99f2396f7464cb2fb4098f2c234af) | CC BY | 77k | Lighter, good for planes in formation |
| [B-17, by maykel-bv](https://sketchfab.com/3d-models/boeing-b-17-flying-fortress-473f99fba3cb44ef97d0e40100e89d72) | CC BY | 85k | Author says it was built from blueprints |
| [B-17G "Mary Alice", by mgg8](https://sketchfab.com/3d-models/b-17g-flying-fortress-mary-alice-bf5fc68669524279aaa9c8f2ac75e3a6) | CC0 | 229k | Made with AI help. Same author has a Lancaster, B-24, B-25 and P-51 |
| [Lancaster, by helijah](https://sketchfab.com/3d-models/avro-lancaster-2f15889043d84b09835aea5fa47ac0af) | CC BY | 94k | Tagged FlightGear |

## Interiors and equipment

| Model | License | Use |
|---|---|---|
| [B-17 interior 3D scan](https://sketchfab.com/3d-models/boeing-b-17-flying-fortress-matterport-61b5923c02f94db8842c7697877bff8b) | CC BY | Great **reference** for building our own. Scans are too messy to use directly |
| [B-29 cockpit with Norden bombsight](https://sketchfab.com/3d-models/boeing-b-29-superfortress-cockpit-3b28aa07472b484592b21afd75dcf095) | CC BY | **In the game.** No textures, so the game paints it |
| [Aircraft knobs and dials](https://sketchfab.com/3d-models/aircraft-knobs-and-dials-57a2d1021915495bac14cd880d52390e) | CC BY | Station controls |
| [AN/M2 .50 cal](https://sketchfab.com/3d-models/anm2-browning-50-cal-aircraft-machine-gun-83d967f5d3ea4fe18603514741c781d5) | CC BY | Waist guns. 219k faces, needs simplifying |

## Fighters

- **[A6M5 Zero, by mgg8](https://sketchfab.com/3d-models/mitsubishi-a6m5-zero-61-120-d4c7c301d2754e9da0a37e9992886a2a): CC0, 192k used. In the game**
- [Bf 109, by manilov.ap](https://sketchfab.com/3d-models/bf109-109ef10964dc404089507fc33aad2982): CC BY, 30k faces
- [Fw 190, by manilov.ap](https://sketchfab.com/3d-models/fw190-caee99786e61472181325e81051e5316): CC BY, 244k faces, needs simplifying
- [P-51D, by mgg8](https://sketchfab.com/3d-models/p-51d-mustang-north-american-71c8215f3295450992867ce3df5ea008): CC0, 243k faces, made with AI help

## Everything else

| Need | Source | License |
|---|---|---|
| Realistic textures, skies, some models | [Poly Haven](https://polyhaven.com/license) | CC0 |
| More realistic textures (metal, fabric, ground) | [ambientCG](https://docs.ambientcg.com/license/) | CC0 |
| Realistic people | [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox) | MIT. 115 rigged characters, but the full set is about 4 GB, so take only a few |
| Prototype sounds and icons only | [Kenney](https://kenney.nl/support) | CC0. Its 3D models are too toy-like for this game |
| Engine, gun and radio sounds | [Freesound](https://freesound.org/) | Varies per sound. Filter to CC0 or Attribution |

## License traps

The game is free and not planned for sale, but its files will be shared in the repo. So every asset needs a license that allows **passing the file on**, not just using it in a game.

| License | Use it? |
|---|---|
| CC0 | Yes, no strings |
| CC BY | Yes, but credit the author in the game |
| CC BY-SA | Usable. Changed versions must be shared under the same terms |
| Anything **NC** (non-commercial) | Usable while the game is free, but avoid if there is another choice. It would block ever selling, and does not fit an open source license |
| Anything **ND** (no derivatives) | No. You cannot modify it |
| "Editorial", "personal use" or "royalty free" store models | No. These usually ban sharing the file itself, even if the model was free |

Watch out for:

- **Ripped models.** Several Fw 190s on Sketchfab have "War Thunder" in the title but are marked CC BY. An uploader cannot give away another company's work. Skip anything named after a game.
- **FlightGear models.** FlightGear is a GPL project, so models tagged with it may also exist under GPL terms. Confirm with the author before relying on one.
- **AI-made assets.** Fine to use, but say so in the credits.

**Rule:** every outside file gets a line in a `CREDITS.md` with its author, link, license and date, on the day it is added.

## Making the interior

1. Build it from plain boxes in Godot first. Get the gameplay right.
2. Learn just enough Blender (free) to model the final fuselage, using the scan as reference.
3. Reuse a small kit of parts: ribs, panels, pipes, dials, switches, crates.

## Making mixed assets match

Realistic models by different authors tend to clash. To fix that, throw away most of their original textures and repaint everything with one shared set: the same metal, green paint, canvas and grime.

## Crew characters

Realistic faces are hard, and slightly wrong ones look creepy. History helps: at altitude, crews wore oxygen masks, goggles, helmets and heavy flight suits. That covers nearly the whole face and is accurate. No ready-made free WWII bomber crew model turned up on Sketchfab, so expect to dress a base character ourselves.
