class_name Bombs
extends RefCounted
## The bombs a plane can carry: how many fit, what each does to the ground, and
## what they look like. The B-29's loads are those of its manuals. A bomb that weighs eight times as much reaches about twice
## as far. The armor piercing one is mostly steel: it goes through a roof, but its
## small charge does little to the neighbors.

## b17, b29: how many in each bomb bay. Without a list the plane cannot take them.
## weighs: in pounds, where that is not its name. short: how long it is in the B-29, whose bays are a little shorter here than the real ones.
## alone: hangs in the middle of its bay, this high, and the racks come out for it.
## scatters: into how many patches of fire it breaks up. nose: how blunt it is, as a part of its length.
## direct: what one does to the building it lands on, where 1 flattens it.
## reach: how many meters from a wall it still does harm. crater: meters of burnt ground.
## heavy: 1 breaks a big hall as easily as a shed.
## kilotons, burst: an atomic bomb, and how many meters up it goes off. See atom_burst.gd.
## halls: how badly it can wreck the biggest halls, however many hit. Less than 1 leaves them standing.
const KINDS := [
	{"pounds": 100, "model": "M30", "b17": [42], "b29": [16, 16], "direct": 0.20, "reach": 20.0, "crater": 5.0, "blast": 0.55, "heavy": 0.0, "halls": 0.4, "wide": 0.208, "long": 0.98, "use": "airfields, trucks and guns in the open"},
	{"pounds": 250, "model": "M57", "b17": [24], "b29": [20, 20], "direct": 0.37, "reach": 29.0, "crater": 7.0, "blast": 0.78, "heavy": 0.0, "halls": 0.7, "wide": 0.277, "long": 1.20, "use": "supply depots and light buildings"},
	{"pounds": 500, "model": "M64", "b17": [16], "b29": [20, 20], "direct": 0.62, "reach": 38.0, "crater": 9.0, "blast": 1.00, "heavy": 0.0, "halls": 1.0, "wide": 0.360, "long": 1.50, "short": 1.42, "use": "factories and rail yards"},
	{"pounds": 1000, "model": "M65", "b17": [8], "b29": [6, 6], "direct": 1.05, "reach": 53.0, "crater": 12.5, "blast": 1.35, "heavy": 0.3, "halls": 1.0, "wide": 0.478, "long": 1.77, "use": "strong buildings and bridges"},
	{"pounds": 1600, "model": "AN-Mk 1", "b17": [6], "b29": [6, 6], "direct": 1.60, "reach": 24.0, "crater": 8.0, "blast": 0.90, "heavy": 1.0, "halls": 1.0, "wide": 0.356, "long": 2.10, "use": "warships and concrete. Goes deep, with a small blast", "pierces": true},
	{"pounds": 2000, "model": "M66", "b17": [4], "b29": [4, 4], "direct": 1.60, "reach": 76.0, "crater": 17.0, "blast": 1.80, "heavy": 0.6, "halls": 1.0, "wide": 0.590, "long": 2.30, "use": "forts, submarine pens and big halls"},
	{"pounds": 500, "name": "incendiary", "model": "E46", "b29": [16, 16], "direct": 0.13, "reach": 16.0, "crater": 7.0, "blast": 0.40, "heavy": 0.0, "halls": 1.0, "wide": 0.370, "long": 1.50, "short": 1.42, "nose": 0.10, "use": "setting wide areas on fire. Each cluster scatters 38 napalm bomblets", "scatters": 7},
	{"pounds": 4000, "model": "M56", "b29": [2, 2], "direct": 2.30, "reach": 112.0, "crater": 19.0, "blast": 2.40, "heavy": 0.5, "halls": 1.0, "wide": 0.800, "long": 2.75, "nose": 0.13, "use": "whole blocks. A thin case full of explosive"},
	{"pounds": 6300, "weighs": 10300, "name": "Pumpkin", "model": "Pumpkin", "b29": [1, 0], "direct": 3.20, "reach": 155.0, "crater": 27.0, "blast": 3.00, "heavy": 1.0, "halls": 1.0, "wide": 1.290, "long": 2.75, "alone": -0.605, "use": "one great blast. The case of the Fat Man, filled with ordinary explosive"},
	{"pounds": 9700, "name": "Little Boy", "model": "Mk 1", "b29": [1, 0], "kilotons": 15.0, "burst": 580.0, "direct": 9.0, "reach": 1700.0, "crater": 1650.0, "blast": 3.00, "heavy": 1.0, "halls": 1.0, "wide": 0.711, "long": 3.05, "short": 2.78, "alone": -0.420, "use": "a whole city. A uranium bomb as strong as 15,000 tons of TNT"},
	{"pounds": 10300, "name": "Fat Man", "model": "Mk 3", "b29": [1, 0], "kilotons": 21.0, "burst": 503.0, "direct": 9.0, "reach": 1900.0, "crater": 1850.0, "blast": 3.00, "heavy": 1.0, "halls": 1.0, "wide": 1.290, "long": 2.75, "alone": -0.605, "use": "a whole city. A plutonium bomb as strong as 21,000 tons of TNT"},
]
const LITTLE_BOY := 9
const FAT_MAN := 10
const ORDER: Array[int] = [0, 1, 2, 6, 3, 4, 5, 7, 8, 9, 10]      # by weight
const USUAL := 2
const APART := 0.012           # between two bombs in the racks

static var _meshes: Dictionary[int, ArrayMesh] = {}


static func title(kind: int) -> String:
	if atomic(kind):
		return KINDS[kind].name
	return ("%s lb" % ("%d,%03d" % [KINDS[kind].pounds / 1000, KINDS[kind].pounds % 1000] if KINDS[kind].pounds >= 1000 else str(KINDS[kind].pounds))) + (" " + str(KINDS[kind].name) if KINDS[kind].has("name") else "")


static func atomic(kind: int) -> bool:
	return KINDS[kind].has("kilotons")


## Pounds of one bomb. The Pumpkin is known by the explosive inside.
static func weight(kind: int) -> float:
	return KINDS[kind].get("weighs", KINDS[kind].pounds)


static func pounds(many: float) -> String:
	var n := roundi(many)
	return "%d,%03d pounds" % [n / 1000, n % 1000] if n >= 1000 else "%d pounds" % n


## How many of them hang in each bay of this plane.
static func aboard(plane: String, kind: int) -> Array:
	var out: Array = KINDS[kind].get(plane, [0])
	return [out[0], 0] if Goblin.aboard(plane) and out.size() > 1 else out       # it hangs in the rear bay


static func total(plane: String, kind: int) -> int:
	return aboard(plane, kind).reduce(func(sum: int, n: int) -> int: return sum + n, 0)


## The next kind this plane can take.
static func after(plane: String, kind: int) -> int:
	var at := ORDER.find(kind)
	for i in ORDER.size():
		at = (at + 1) % ORDER.size()
		if total(plane, ORDER[at]) > 0:
			break
	return ORDER[at]


static func length(plane: String, kind: int) -> float:
	return KINDS[kind].get("short", KINDS[kind].long) if plane == "b29" else KINDS[kind].long


## The kind that a test asks for: its weight, or a name such as incendiary.
static func named(what: String) -> int:
	for i in KINDS.size():
		if str(KINDS[i].get("name", "")).to_lower() == what.to_lower().replace("-", " ") and what != "":
			return i
	return weighing(int(what)) if what.is_valid_int() else USUAL


## Which kind weighs that much, or the usual one.
static func weighing(pounds: int) -> int:
	for i in KINDS.size():
		if KINDS[i].pounds == pounds:
			return i
	return USUAL


## Seconds between two bombs of one drop. A drop covers about the same ground with every kind.
static func every(many: int) -> float:
	return clampf(1.2 / maxi(many, 1), 0.04, 0.35)


## What a bomb does to a building of that many square meters, if it lands gap meters from its wall.
static func harm(kind: int, area: float, gap: float) -> float:
	var k: Dictionary = KINDS[kind]
	if gap >= k.reach:
		return 0.0
	# Small buildings fall sooner than the big halls.
	var small := clampf(14000.0 / area, 0.85, 1.7)
	small = maxf(small, lerpf(0.0, 1.2, k.heavy))
	return k.direct * small * (1.0 if gap <= 0.0 else (0.25 if k.has("pierces") else 0.6) * (1.0 - gap / k.reach))


## The worst that kind can do to a building of that many square meters.
static func worst(kind: int, area: float) -> float:
	return lerpf(1.0, KINDS[kind].halls, clampf((area - 5000.0) / 9000.0, 0.0, 1.0))


# --- how they hang ---------------------------------------------------------------

## Where all of them hang, in the order they fall: from the bottom up, left and right in
## turn, one bay after the other.
static func hung(hull: Hull, kind: int) -> Array[Vector3]:
	var each: Array[Array] = []
	var counts := aboard(hull.title, kind)
	for i in counts.size():
		var list: Array[Vector3] = []
		if KINDS[kind].has("alone"):
			if counts[i] > 0:
				list.append(Vector3(0.0, KINDS[kind].alone, hull.bays[i]))
		else:
			for at in places(hull, kind, hull.bays[i], int(counts[i]) / 2):
				list.append(at * Vector3(-1, 1, 1))
				list.append(at)
		each.append(list)
	var out: Array[Vector3] = []
	for n in each.map(func(list: Array) -> int: return list.size()).max():
		for list in each:
			if n < list.size():
				out.append(list[n])
	return out


## Where one side of a bomb bay holds its bombs, lowest first, on the right side of the plane.
static func places(hull: Hull, kind: int, bay: float, many: int) -> Array[Vector3]:
	var k: Dictionary = KINDS[kind]
	var edge := hull.bay_space.x
	var low := hull.bay_space.y
	var high := hull.bay_space.z
	var size := length(hull.title, kind)
	var r: float = k.wide * 0.5
	var step := size + 0.05
	var along := maxi(int((hull.bay_space.w - size) / step) + 1, 1)
	var out: Array[Vector3] = []
	for column in 3:
		var x: float = edge + r + column * (k.wide + 0.006)
		var y: float = low + r
		while y + r <= high and out.size() < many:
			if _fits(hull, bay, x, y, r, along * step * 0.5):
				for i in along:
					if out.size() < many:
						out.append(Vector3(x, y, bay + (i - (along - 1) * 0.5) * step))
				y += k.wide + APART
			else:
				y += 0.02
	out.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y - 0.001 or absf(a.y - b.y) <= 0.001 and a.x < b.x)
	return out


static func _fits(hull: Hull, bay: float, x: float, y: float, r: float, half: float) -> bool:
	for z: float in [bay - half, bay, bay + half]:
		var middle := hull.middle(z)
		for i in 12:
			var p := Vector2(x, y - middle) + Vector2.from_angle(i * TAU / 12.0) * r
			var skin := hull.skin(z, atan2(p.x, p.y), 0.032)
			if p.length() > Vector2(skin.x, skin.y - middle).length():
				return false
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:      # of the square fins
			var p := Vector2(x, y - middle) + corner * r
			var skin := hull.skin(z, atan2(p.x, p.y), 0.012)
			if p.length() > Vector2(skin.x, skin.y - middle).length():
				return false
	return true


# --- how they look ---------------------------------------------------------------

## The nose points to -Z. The middle of the bomb is at zero.
static func mesh(kind: int) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var k: Dictionary = KINDS[kind]
	var r: float = k.wide * 0.5
	var long: float = k.long
	var body := SurfaceTool.new()
	var bands := SurfaceTool.new()
	var steel := SurfaceTool.new()
	for st: SurfaceTool in [body, bands, steel]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == LITTLE_BOY:
		return _little_boy()
	if k.has("alone"):
		return _pumpkin(kind)
	var nose: float = 0.36 if k.has("pierces") else k.get("nose", 0.24)       # how much of its length is the nose
	var profile: Array[Vector2] = []                     # how far back, how wide
	for i in 11:
		var t := i / 10.0
		profile.append(Vector2(t * nose, sqrt(maxf(1.0 - pow(1.0 - t, 2.0 if k.has("pierces") else 2.3), 0.0)) if i > 0 else 0.0))
	if k.has("pierces"):
		for i in range(1, 10):                           # a long pointed nose
			profile[i].y = sin(profile[i].x / nose * PI * 0.5)
	else:
		profile[0].y = 0.16
	profile.append_array([Vector2(0.62, 1.0), Vector2(0.66, 0.985), Vector2(0.71, 0.90), Vector2(0.78, 0.68), Vector2(0.84, 0.46), Vector2(0.87, 0.34), Vector2(0.97, 0.30), Vector2(0.97, 0.0)])
	_turned(body, profile, r, long)
	for at: float in [nose + 0.035, 0.585]:
		_turned(bands, [Vector2(at, 0.99), Vector2(at, 1.004), Vector2(at + 0.022, 1.004), Vector2(at + 0.022, 0.99)], r, long)
	if not k.has("pierces"):                             # the fuze with its little propeller
		_turned(steel, [Vector2(-0.030, 0.0), Vector2(-0.030, 0.10), Vector2(-0.012, 0.17), Vector2(0.004, 0.17)], r, long)
		for i in 2:
			_box(steel, Vector3(0, 0, -0.035 * long), Vector3(r * 0.62, r * 0.07, 0.004), Basis(Vector3.BACK, i * PI * 0.5))
	# The box of fins, as wide as the bomb.
	var fin := Vector2(0.80, 0.995)
	var mid := (fin.x + fin.y) * 0.5 - 0.5
	for i in 4:
		var turn := Basis(Vector3.BACK, i * PI * 0.5)
		_box(body, turn * Vector3(0, r * 0.70, (mid + 0.035) * long), Vector3(r * 1.42, 0.004, (fin.y - fin.x - 0.07) * long), turn)
		var slant := Basis(Vector3.BACK, i * PI * 0.5 + PI * 0.25)
		_box(body, slant * Vector3(0, r * 0.66, mid * long), Vector3(0.004, r * 0.66, (fin.y - fin.x) * long), slant)
	for z: float in [-0.10, 0.10]:                       # the lugs it hangs from
		_box(steel, Vector3(0, r + 0.010, z * long), Vector3(0.016, 0.034, 0.040), Basis.IDENTITY)
	var out := ArrayMesh.new()
	var fire := k.has("scatters")
	var paints := [Materials.painted(Color(0.36, 0.375, 0.36) if fire else Color(0.225, 0.235, 0.130), 0.10, 0.10, 0.60), Materials.painted(Color(0.33, 0.10, 0.22) if fire else Color(0.60, 0.42, 0.07), 0.05, 0.05, 0.55), Materials.painted(Color(0.36, 0.36, 0.36), 0.05, 0.6, 0.45)]
	for i in 3:
		var st: SurfaceTool = [body, bands, steel][i]
		st.index()
		st.commit(out)
		out.surface_set_material(i, paints[i])
	_meshes[kind] = out
	return out


## The Little Boy: a dark gun barrel in a casing, with a blunt nose, a thin tail and a box of fins.
static func _little_boy() -> ArrayMesh:
	var k: Dictionary = KINDS[LITTLE_BOY]
	var r: float = k.wide * 0.5
	var long: float = k.long
	var body := SurfaceTool.new()
	var seams := SurfaceTool.new()
	var steel := SurfaceTool.new()
	for st: SurfaceTool in [body, seams, steel]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.0, 0.40), Vector2(0.004, 0.52)]
	for i in 9:                                          # the blunt nose
		var a := i / 8.0 * PI * 0.5
		profile.append(Vector2(0.004 + 0.066 * (1.0 - cos(a)), 0.52 + 0.48 * sin(a)))
	profile.append_array([Vector2(0.50, 1.0), Vector2(0.52, 0.985), Vector2(0.66, 0.70), Vector2(0.72, 0.60), Vector2(0.94, 0.56), Vector2(0.94, 0.0)])
	_turned(body, profile, r, long)
	for at: float in [0.075, 0.215, 0.500]:              # where the pieces of the casing are bolted together
		_turned(seams, [Vector2(at, 0.99), Vector2(at + 0.001, 1.012), Vector2(at + 0.013, 1.012), Vector2(at + 0.014, 0.99)], r, long)
	for i in 12:                                         # the bolts round the nose
		var out_ := Vector3.UP.rotated(Vector3.BACK, i * TAU / 12.0)
		_box(steel, out_ * r * 1.006 + Vector3(0, 0, (0.145 - 0.5) * long), Vector3(0.022, 0.012, 0.022), Basis(Vector3.BACK, i * TAU / 12.0))
	for i in 4:
		var turn := Basis(Vector3.BACK, i * PI * 0.5)
		var slant := Basis(Vector3.BACK, i * PI * 0.5 + PI * 0.25)
		_box(body, turn * Vector3(0, r * 0.70, 0.415 * long), Vector3(r * 1.41, 0.008, 0.165 * long), turn)
		_box(body, slant * Vector3(0, r * 0.72, 0.360 * long), Vector3(0.008, r * 0.56, 0.270 * long), slant)
		# The radar antennas that measure its height above the ground.
		var side := Basis(Vector3.BACK, (i / 2) * PI + (0.62 if i % 2 else -0.62) + PI * 0.5)
		_box(steel, side * Vector3(0, r + 0.050, (0.34 - 0.5) * long), Vector3(0.010, 0.100, 0.010), side)
		_box(steel, side * Vector3(0, r + 0.098, (0.34 - 0.5) * long), Vector3(0.008, 0.008, 0.340), side)
	_box(steel, Vector3(0, r + 0.022, -0.045 * long), Vector3(0.030, 0.060, 0.110), Basis.IDENTITY)      # the one lug it hangs from
	for x: float in [-0.055, 0.055]:                     # the plugs pulled when it falls
		_box(steel, Vector3(x, r + 0.006, 0.055 * long), Vector3(0.034, 0.020, 0.034), Basis.IDENTITY)
	var out := ArrayMesh.new()
	var paints := [Materials.painted(Color(0.098, 0.108, 0.098), 0.14, 0.10, 0.62), Materials.painted(Color(0.060, 0.066, 0.060), 0.05, 0.2, 0.55), Materials.painted(Color(0.30, 0.30, 0.29), 0.05, 0.6, 0.45)]
	for i in 3:
		var st: SurfaceTool = [body, seams, steel][i]
		st.index()
		st.commit(out)
		out.surface_set_material(i, paints[i])
	_meshes[LITTLE_BOY] = out
	return out


## The Fat Man's egg with its square tail, painted mustard yellow, its seams black.
static func _pumpkin(kind: int) -> ArrayMesh:
	var k: Dictionary = KINDS[kind]
	var r: float = k.wide * 0.5
	var long: float = k.long
	var body := SurfaceTool.new()
	var seams := SurfaceTool.new()
	var steel := SurfaceTool.new()
	for st: SurfaceTool in [body, seams, steel]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var egg := func(t: float) -> float:
		return sqrt(maxf(1.0 - pow(absf(t - 0.33) / 0.33, 2.15), 0.0)) if t < 0.33 else cos((t - 0.33) * 1.92)
	var profile: Array[Vector2] = []
	for i in 29:
		var t := 0.80 * pow(i / 28.0, 1.35)
		profile.append(Vector2(t, egg.call(t)))
	profile.append(Vector2(0.80, 0.0))
	_turned(body, profile, r, long)
	for t: float in [0.105, 0.33, 0.60]:                 # sealed with black tar
		var w: float = egg.call(t)
		_turned(seams, [Vector2(t - 0.010, w * 0.985), Vector2(t - 0.008, w + 0.006), Vector2(t + 0.008, w + 0.006), Vector2(t + 0.010, w * 0.985)], r, long)
	for i in 4:
		var turn := Basis(Vector3.BACK, i * PI * 0.5)
		# The box, and the plates that hold it.
		_box(body, turn * Vector3(0, r * 0.70, 0.355 * long), Vector3(r * 1.41, 0.010, 0.290 * long), turn)
		_box(body, turn * Vector3(0, r * 0.46, 0.290 * long), Vector3(0.010, r * 0.50, 0.400 * long), turn)
		_box(body, turn * Vector3(0, r * 0.53, 0.440 * long), Vector3(r * 1.06, r * 0.34, 0.010), turn)
		var fuze := turn * Basis(Vector3.BACK, PI * 0.25) * Vector3(0, r * 0.30, -0.485 * long)
		_box(steel, fuze, Vector3(0.050, 0.050, 0.060), turn)
	for side: float in [-1.0, 1.0]:
		_box(steel, Vector3(0.030 * side, r + 0.030, -0.17 * long), Vector3(0.020, 0.090, 0.130), Basis.IDENTITY)
	var out := ArrayMesh.new()
	var paints := [Materials.painted(Color(0.37, 0.262, 0.062), 0.12, 0.04, 0.60), Materials.painted(Color(0.030, 0.030, 0.030), 0.0, 0.0, 0.75), Materials.painted(Color(0.36, 0.36, 0.36), 0.05, 0.6, 0.45)]
	for i in 3:
		var st: SurfaceTool = [body, seams, steel][i]
		st.index()
		st.commit(out)
		out.surface_set_material(i, paints[i])
	_meshes[kind] = out
	return out


static func _turned(st: SurfaceTool, profile: Array[Vector2], r: float, long: float) -> void:
	const SIDES := 32
	for i in profile.size() - 1:
		var a := Vector2((profile[i].x - 0.5) * long, profile[i].y * r)
		var b := Vector2((profile[i + 1].x - 0.5) * long, profile[i + 1].y * r)
		var lean := Vector2(b.y - a.y, b.x - a.x).normalized()      # along the axis, and outward
		for k in SIDES:
			var t0 := k * TAU / SIDES
			var t1 := (k + 1) * TAU / SIDES
			for corner: Array in [[a, t0], [b, t0], [b, t1], [a, t0], [b, t1], [a, t1]]:
				var p: Vector2 = corner[0]
				var t: float = corner[1]
				st.set_normal(Vector3(cos(t) * lean.y, sin(t) * lean.y, -lean.x))
				st.set_uv(Vector2(t / TAU, p.x))
				st.add_vertex(Vector3(cos(t) * p.y, sin(t) * p.y, p.x))


static func _box(st: SurfaceTool, at: Vector3, size: Vector3, turn: Basis) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		st.set_normal(turn * (arrays[Mesh.ARRAY_NORMAL][i] as Vector3))
		st.set_uv(arrays[Mesh.ARRAY_TEX_UV][i])
		st.add_vertex(at + turn * (arrays[Mesh.ARRAY_VERTEX][i] as Vector3))
