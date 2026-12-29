B-17G inspired flight deck | Godot placement

Choose one GLB
B17-batched.glb groups the fixed parts into Cabin and Equipment. Start here for gameplay.
B17-flightdeck.glb keeps 74 named nodes for editing, including separate floor, window assemblies, seats and consoles.
Both have 175,664 triangles and six embedded textures. Both keep 46 control pivots. No external dependencies.

Placement
Copy one GLB into the Godot project, for example under res://assets/models/.
Import it directly as a scene to keep the embedded materials, transparent panes and pivots. The prop conversion script flattens moving parts and replaces materials.
Instance under HullB17 at Vector3(0, HullB17.DECK, -8.60) with identity rotation and unit scale.
Local -Z points toward the nose. The local origin sits between the seat posts at deck height, with the pilot at x = -0.44 m and copilot at x = +0.44 m.
Use as a replacement for the visual geometry from _add_cockpit(). Preserve the existing collision, player seating and gameplay logic. Check overlap with the original hull, floor, bulkhead, ribs and window cutouts in the editor before removing any old visuals.
For the preview viewpoint, place a camera at cockpit-local (0, 1.24, 0.75), pitch -10.1 degrees and vertical FOV 60 degrees at 3:2.

Controls
Rotate ColumnPilotWheel and ColumnCopilotWheel about local Z.
Rotate QuadrantPower1 through 4, QuadrantProp1 through 4 and QuadrantMixture1 through 4 about local X.
The 32 pointer nodes use local Z. Names include L2_AIRSPEED, R0_ALTITUDE, Engine1_RPM and Engine4_MANIFOLD. The two artificial horizons and the dash compass have fixed graphics.
Pointer starting angles are illustrative. Bind the nodes to your flight data and calibrate them in the game. The model contains no scripted controls, collisions or light sources.

Reference and scope
An original game interpretation of restored Flying Fortress interiors, including Liberty Belle and Sentimental Journey. The dashboard and cockpit dimensions are adapted for the game. The dial artwork, control labels, colors and switch positions are illustrative. No museum photographs are embedded.
The PNGs are software previews of the detailed GLB with a sky backdrop and simplified materials. The wide cutaway omits roof components for visibility. Godot lighting and reflections will differ.
Both files were read back through prepare_models.Glb and checked for index bounds, normals, finite vertex data, texture decoding and triangle counts. Fit and performance in Godot remain untested.
