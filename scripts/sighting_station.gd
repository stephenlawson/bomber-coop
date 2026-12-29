class_name SightingStation
extends RefCounted
## The B-29's pedestal sight, after photographs of the General Electric one:
## a cast base, a U-shaped yoke with two gyros in bell housings, and between its
## arms the sight itself, with a glass, a lamp housing on top and a round grip on
## either side. The base stays put, the yoke turns, and the sight tilts in it.
## Measured in meters from the hinge the sight tilts on. The gunner is at +Z.

const RISE := 0.105         # from the hinge up to the middle of the glass
const BASE := -0.335        # the underside of the base
const GLASS := Vector2(0.084, 0.074)


static func _kit(hull: Hull) -> MeshKit:
	var kit := MeshKit.new()
	kit.material("cast", Materials.painted(Color(0.060, 0.058, 0.055), 0.16, 0.25, 0.52))
	kit.material("dark", Materials.painted(Color(0.030, 0.030, 0.031), 0.05, 0.10, 0.60))
	kit.material("steel", Materials.painted(Color(0.42, 0.41, 0.39), 0.25, 0.75, 0.40))
	kit.material("cable", Materials.painted(Color(0.032, 0.030, 0.028), 0.0, 0.0, 0.62))
	kit.material("plate", Materials.painted(Color(0.60, 0.58, 0.50), 0.10, 0.10, 0.60))
	kit.material("red", Materials.painted(Color(0.45, 0.05, 0.03), 0.0, 0.0, 0.40))
	kit.material("olive", hull._kit.look("olive"))
	return kit


## A pot with a rounded lid, along an axis.
static func _bell(kit: MeshKit, from: Vector3, to: Vector3, r: float) -> void:
	var way := (to - from).normalized()
	kit.tube("cast", from, to - way * r * 0.35, r, -1.0, 28)
	kit.tube("cast", to - way * r * 0.35, to - way * r * 0.08, r, r * 0.80, 28)
	kit.tube("cast", to - way * r * 0.08, to + way * r * 0.10, r * 0.80, r * 0.42, 28)
	kit.tube("steel", to, to + way * r * 0.20, r * 0.16, -1.0, 10)
	kit.tube("steel", from.lerp(to, 0.30), from.lerp(to, 0.30) + way * r * 0.12, r * 1.05, -1.0, 28)


## The part that tilts. Its middle is the middle of the glass.
static func head(hull: Hull, size: float) -> Node3D:
	var kit := _kit(hull)
	var hinge := Vector3(0, -RISE, 0)
	# The guard round the glass: a bent tube, open to the back.
	for z: float in [-0.022, 0.012]:
		var line := PackedVector3Array()
		for p: Array in [[-0.054, -0.070], [-0.054, 0.034], [-0.050, 0.046], [-0.040, 0.052], [0.040, 0.052], [0.050, 0.046], [0.054, 0.034], [0.054, -0.070]]:
			line.append(Vector3(p[0], p[1], z))
		kit.hose("dark", line, 0.0050, 10)
	for side: float in [-1.0, 1.0]:
		kit.box("dark", Vector3(0.0465 * side, 0.0, -0.005), Vector3(0.007, 0.082, 0.026))
		kit.tube("steel", Vector3(0.0510 * side, 0.026, 0.012), Vector3(0.0510 * side, 0.026, 0.0185), 0.0032, -1.0, 8)
		kit.tube("steel", Vector3(0.0510 * side, -0.026, 0.012), Vector3(0.0510 * side, -0.026, 0.0185), 0.0032, -1.0, 8)
	kit.box("dark", Vector3(0, 0.0425, -0.005), Vector3(0.094, 0.008, 0.030))
	# The lamp housing on top: a drum seen from its end, in a strap.
	kit.tube("cast", Vector3(0, 0.090, -0.034), Vector3(0, 0.090, 0.010), 0.040, -1.0, 36)
	kit.tube("cast", Vector3(0, 0.090, 0.010), Vector3(0, 0.090, 0.017), 0.040, 0.034, 36)
	kit.tube("dark", Vector3(0, 0.090, 0.017), Vector3(0, 0.090, 0.019), 0.018, -1.0, 24)
	kit.tube("steel", Vector3(0, 0.090, 0.019), Vector3(0, 0.090, 0.024), 0.006, -1.0, 6)
	for i in 3:
		var a := i * TAU / 3.0 + PI * 0.5
		var at := Vector3(cos(a) * 0.027, 0.090 + sin(a) * 0.027, 0.016)
		kit.tube("steel", at, at + Vector3(0, 0, 0.004), 0.0030, -1.0, 8)
	kit.box("cast", Vector3(0, 0.056, -0.012), Vector3(0.060, 0.022, 0.034))
	# The box under the glass, with the knob for the fighter's wing span.
	kit.box("cast", hinge + Vector3(0, 0.024, -0.010), Vector3(0.094, 0.078, 0.066))
	kit.box("cast", hinge + Vector3(0, -0.024, -0.010), Vector3(0.076, 0.024, 0.060))
	kit.tube("cast", hinge + Vector3(-0.047, 0.060, -0.010), hinge + Vector3(0.047, 0.060, -0.010), 0.012, -1.0, 16)
	kit.box("plate", hinge + Vector3(0, 0.046, 0.0235), Vector3(0.046, 0.013, 0.001))
	kit.tube("dark", hinge + Vector3(0, 0.014, 0.023), hinge + Vector3(0, 0.014, 0.029), 0.017, -1.0, 28)
	kit.box("dark", hinge + Vector3(0, 0.014, 0.035), Vector3(0.007, 0.028, 0.013), Basis(Vector3.BACK, -0.6))
	kit.box("plate", hinge + Vector3(0.0045, 0.0205, 0.0418), Vector3(0.0018, 0.012, 0.0008), Basis(Vector3.BACK, -0.6))
	for x: float in [-0.040, 0.040]:
		for y: float in [-0.006, 0.054]:
			kit.tube("steel", hinge + Vector3(x, y, 0.022), hinge + Vector3(x, y, 0.0262), 0.0032, -1.0, 8)
	# Hinge, range drum and grips. The right hand turns the drum for the range.
	for side: float in [-1.0, 1.0]:
		var step := func(from: float, to: float, r: float, r2: float, key: String) -> void:
			kit.tube(key, hinge + Vector3(from * side, 0, 0), hinge + Vector3(to * side, 0, 0), r, r2, 32)
		step.call(0.040, 0.100, 0.014, -1.0, "steel")
		step.call(0.128, 0.140, 0.030, 0.034, "cast")
		step.call(0.140, 0.158, 0.034, -1.0, "cast")
		step.call(0.158, 0.163, 0.034, 0.028, "cast")
		step.call(0.163, 0.180, 0.011, -1.0, "steel")
		# The mushroom that sits in the palm.
		step.call(0.180, 0.187, 0.017, 0.026, "dark")
		step.call(0.187, 0.194, 0.026, -1.0, "dark")
		step.call(0.194, 0.200, 0.026, 0.014, "dark")
		for i in 28:
			var a := i * TAU / 28.0
			kit.box("cast", hinge + Vector3(0.149 * side, sin(a) * 0.0345, cos(a) * 0.0345), Vector3(0.016, 0.0034, 0.0030), Basis(Vector3.RIGHT, -a))
		# The trigger, under the thumb.
		kit.box("cast", hinge + Vector3(0.143 * side, 0.036, 0.006), Vector3(0.020, 0.012, 0.022))
		kit.tube("red", hinge + Vector3(0.143 * side, 0.040, 0.014), hinge + Vector3(0.143 * side, 0.046, 0.020), 0.0055, -1.0, 14)
	return _done(kit, size)


## The part that only turns: the yoke with its gyros, on the base.
static func yoke(hull: Hull, size: float) -> Node3D:
	var kit := _kit(hull)
	for side: float in [-1.0, 1.0]:
		var arm := PackedVector3Array()
		for i in 13:
			var t := i / 12.0
			arm.append(Vector3(lerpf(0.0, 0.114, sin(t * PI * 0.5)) * side, lerpf(-0.178, 0.0, 1.0 - cos(t * PI * 0.5)), -0.004))
		kit.hose("cast", arm, 0.0145, 14)
		kit.tube("cast", Vector3(0.100 * side, 0, 0), Vector3(0.128 * side, 0, 0), 0.023, -1.0, 28)
		kit.tube("steel", Vector3(0.100 * side, 0, 0), Vector3(0.0985 * side, 0, 0), 0.011, -1.0, 16)
	kit.tube("cast", Vector3(0, -0.215, -0.004), Vector3(0, -0.165, -0.004), 0.030, 0.024, 28)
	# The gyros, one for each way the sight can move.
	_bell(kit, Vector3(-0.122, -0.074, -0.070), Vector3(-0.122, -0.074, 0.006), 0.036)
	_bell(kit, Vector3(0.112, -0.118, -0.070), Vector3(0.112, -0.118, 0.006), 0.036)
	kit.box("cast", Vector3(-0.092, -0.078, -0.030), Vector3(0.034, 0.030, 0.034))
	kit.box("cast", Vector3(0.082, -0.112, -0.030), Vector3(0.034, 0.030, 0.034))
	# A switch box on the left.
	kit.box("cast", Vector3(-0.120, -0.156, -0.004), Vector3(0.048, 0.078, 0.036))
	for y: float in [-0.130, -0.166]:
		kit.box("plate", Vector3(-0.120, y, 0.0145), Vector3(0.034, 0.008, 0.001))
		kit.tube("steel", Vector3(-0.120, y - 0.014, 0.013), Vector3(-0.120, y - 0.010, 0.026), 0.0026, -1.0, 8)
	# Wires, tied along the arms.
	for run: Array in [
			[Vector3(-0.122, -0.036, -0.030), Vector3(-0.142, -0.010, -0.036), Vector3(-0.128, 0.020, -0.036), Vector3(-0.092, 0.024, -0.034)],
			[Vector3(-0.122, -0.196, -0.004), Vector3(-0.112, -0.226, 0.000), Vector3(-0.084, -0.246, 0.004), Vector3(-0.060, -0.256, 0.010)],
			[Vector3(0.112, -0.155, -0.030), Vector3(0.124, -0.186, -0.026), Vector3(0.108, -0.222, -0.012), Vector3(0.072, -0.256, 0.008)],
			[Vector3(0.112, -0.080, -0.036), Vector3(0.146, -0.056, -0.040), Vector3(0.138, 0.018, -0.040), Vector3(0.092, 0.024, -0.034)]]:
		var bend := Curve3D.new()
		for i in run.size():
			var along: Vector3 = (run[mini(i + 1, run.size() - 1)] - run[maxi(i - 1, 0)]) * 0.18
			bend.add_point(run[i], -along, along)
		bend.bake_interval = 0.008
		kit.hose("cable", bend.get_baked_points(), 0.0042, 8)
	return _done(kit, size)


## What it stands on. This part does not move.
static func base(hull: Hull, size: float) -> Node3D:
	var kit := _kit(hull)
	kit.tube("cast", Vector3(0, -0.240, -0.004), Vector3(0, -0.212, -0.004), 0.040, 0.034, 32)
	for side: float in [-1.0, 1.0]:
		_bell(kit, Vector3(0.050 * side, -0.300, 0.004), Vector3(0.050 * side, -0.226, 0.004), 0.027)
	kit.box("cast", Vector3(0, -0.312, 0), Vector3(0.170, 0.034, 0.120))
	kit.box("cast", Vector3(0, -0.331, 0), Vector3(0.194, 0.008, 0.140))
	for x: float in [-0.052, -0.017, 0.017, 0.052]:
		kit.tube("steel", Vector3(x, -0.312, 0.060), Vector3(x, -0.312, 0.070), 0.0085, 0.0075, 14)
	for x: float in [-0.088, 0.088]:
		for z: float in [-0.060, 0.060]:
			kit.tube("steel", Vector3(x, -0.327, z), Vector3(x, -0.322, z), 0.0050, -1.0, 6)
	return _done(kit, size)


static func _done(kit: MeshKit, size: float) -> Node3D:
	var out := Node3D.new()
	kit.finish(out)
	out.scale = Vector3.ONE * size
	for part: MeshInstance3D in out.get_children():
		part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return out
