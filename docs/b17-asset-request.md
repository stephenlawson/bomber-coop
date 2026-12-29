# B-17 models for ChatGPT

All four are delivered and in the game.

None of these are needed to play. The game uses simple shapes built in code until they arrive.

**How to use this:** paste everything below the line into ChatGPT, best in the same chat that made the flight deck. Put the finished `.glb` files straight into `assets/incoming/`.

| File | What for | Worth it? |
|---|---|---|
| `b17_main_gear.glb` | Main wheels. Seen on every takeoff and landing | Most |
| `b17_tail_wheel.glb` | Small wheel under the tail | Most |
| `b17_bomb_rack.glb` | What the bombs hang from, seen from the catwalk | Nice to have |
| `first_aid_kit.glb` | For patching up injured crew, in both planes | Nice to have |

---

Make four models for a WWII B-17G bomber game. The look is serious and realistic, like a PS4 game, never toy-like or blocky. Use the same style, quality and format as `B17-flightdeck.glb`.

## Rules for every file

- GLB, in meters, real-world size. Y is up and the front of the plane faces **-Z**. +X is the plane's right side.
- Embedded textures with real UVs, normals and tangents. Metal and roughness maps, 2K at most.
- Every part named below is its own node with exactly that name. Its origin sits exactly on its hinge or axle, with no leftover rotation or scale.
- Beveled edges. Model the bolts, seams, clamps and hoses that you would see from two meters away.
- No loose or floating pieces, nothing inside out, and no hidden parts inside.
- Worn 1944 US Army Air Forces equipment: chipped paint, scuffs, oil and dust. No people, company names, logos or readable text.
- If you build with trimesh, its cylinders run along Z, not Y. Turn each one the way it should point and check it.
- Make one file at a time. Show me pictures from the front, the side and three-quarter view before you call it done. List the size, triangle count and node names.

## 1. `b17_main_gear.glb` (up to 20,000 triangles)

The left main landing gear of a B-17G, shown **down and locked**. One leg with one big tire. I mirror it for the right side, so keep it nearly symmetrical.

**The file's origin (0, 0, 0) is the hinge** at the top of the leg, inside the engine housing. The leg slopes down and forward from there. To fold up, it swings forward and up around the X axis by 55 degrees.

| Node | Origin | What it is |
|---|---|---|
| `Leg` | (0, 0, 0) | Thick shock-absorber leg with a short crossbar at the hinge, a bright polished piston low down, and a fork or axle that holds the wheel. Brake hose clipped along it. |
| `Wheel` (inside `Leg`) | (0, -1.69, -0.95) | Tire, wheel hub and brake drum. It spins around the X axis. |
| `Brace_Tube` | (0, 0.05, 1.00) | Outer half of a brace that slides like a telescope. It starts here, behind the hinge, and points at the leg. |
| `Brace_Rod` (inside `Leg`) | (0, -0.93, -0.52) | Inner half of that brace. It starts here on the leg, points back at `Brace_Tube` and slides into it. |

- Tire: 1.42 m tall, 0.42 m wide, black worn rubber with fat rounded sides and a low block tread. Its lowest point is at Y = -2.40.
- The brace is 1.81 m long from hinge to hinge when the gear is down, and 2.07 m when it is up. The two halves must still overlap at 2.07 m.
- Nothing may be wider than 1.2 m in total, or it will not fit into the engine housing.
- Colors: dull aluminum and gray paint, black tire, bright steel piston, grease around the joints.
- No doors and no engine housing. The plane has its own.

## 2. `b17_tail_wheel.glb` (up to 8,000 triangles)

The tail wheel of a B-17G, shown **down**. **The file's origin is the hinge** inside the tail. The arm slopes down and back.

| Node | Origin | What it is |
|---|---|---|
| `Arm` | (0, 0, 0) | Short, sturdy arm with a small shock absorber. It folds around the X axis. |
| `Fork` (inside `Arm`) | (0, -0.25, 0.45) | Fork that holds the wheel. It turns left and right around the Y axis. |
| `Tail_Wheel` (inside `Fork`) | (0, -0.60, 0.45) | Tire and hub. It spins around the X axis. |

- Tire: 0.60 m tall, 0.22 m wide. Its lowest point is at Y = -0.90.
- Nothing wider than 0.40 m in total.
- Same colors as the main gear.

## 3. `b17_bomb_rack.glb` (up to 12,000 triangles)

The bomb rack on the **right** side of a B-17G's bomb bay, **without bombs**. I mirror it for the left side. The origin is on the floor, in the middle of the rack's length.

- Two upright beams, 2.2 m tall and 1.9 m apart along Z, standing at X = 0. They are pressed aluminum with round weight-saving holes, joined by light crossbars at the top and bottom.
- Six bomb hooks (shackles) above each other between the beams, 0.38 m apart, the lowest one 0.19 m above the floor. Each sits on its own crossbar and reaches 0.20 m out towards +X. A bomb 0.36 m thick hangs right below each hook, so keep that space free.
- Name the hooks `Hook_1` (lowest) to `Hook_6`, each its own node with its origin where the bomb hangs.
- Thin release cables and an electric wire running up one beam.
- Colors: worn green interior paint, bare steel hooks.
- Nothing wider than 0.30 m along X.

## 4. `first_aid_kit.glb` (up to 5,000 triangles)

A 1940s US Army Air Forces first aid kit, as it hung on the wall of a bomber: an olive canvas pouch with a flap, two snap fasteners and a red cross on a plain white patch. 0.25 m wide, 0.20 m tall, 0.10 m deep.

| Node | Origin | What it is |
|---|---|---|
| `Pouch` | (0, 0, 0) | The bag. Its flat back is at Z = 0 against the wall, and it sticks out towards +Z. The origin is in the middle of the back. |
| `Flap` | On its fold, at the top front edge | It opens upwards around the X axis. |
| `Bandage` | In its own middle | A rolled white gauze bandage, 0.09 m long and 0.05 m thick, half visible under the open flap. |
| `Packet` | In its own middle | A folded field dressing in plain brown wrapping, 0.10 x 0.07 x 0.03 m. |

Soft folds, stitched seams and worn corners. It must look like cloth, not like a box.
