The source model is B17-flightdeck.glb. It retains the original deck scale, seat positions and coordinate system. Six airframe nodes and the misplaced windscreen in Pedals-1 were removed. RoofConsole is 346 mm wide and hangs on a single central bracket.

For bomber-coop, replace the existing source at assets/incoming/assets/incoming/B17-flightdeck.glb. Keep only one file of that name under assets/incoming. The original prepare_deck.py drops RoofConsole and both overhead pointers. The old hull_b17.gd overlays the artificial horizons and uses a climb-only scale.

Optional integration for the inspected game version
Copy B17-instruments.patch to the bomber-coop root. From that folder run
git apply --check B17-instruments.patch
git apply B17-instruments.patch
python tools/prepare_deck.py assets/incoming

Alternatively the included b17_deck.glb is the already converted output for assets/models/b17_deck.glb. The script changes are still needed for movement and subsequent imports. The patch was tested on copies of the scripts and the conversion ran successfully. Godot runtime behavior has not been tested.

L1_HORIZON and R1_HORIZON are centered on the moving discs. The gold aircraft and outer ticks remain fixed. Rotate around local Z for bank and shift the material V offset for pitch (limit +/-0.047).
L0_ALTITUDE10K and R0_ALTITUDE10K share the existing long needles' pivots. One turn equals 100,000 feet, or 10,000 feet per numeral. The long needles make one turn per 10,000 feet.
L3_CLIMB and R3_CLIMB use 100 feet per minute per tick. Zero is left. The range extends 150 degrees clockwise to +2,000 and 150 degrees counterclockwise to -2,000.
