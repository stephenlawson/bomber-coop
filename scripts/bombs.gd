class_name Bombs
extends RefCounted
## The bombs a plane can carry: how many fit, what each does to the ground, and
## what they look like. A bomb that weighs eight times as much reaches about twice
## as far. The armor piercing one is mostly steel: it goes through a roof, but its
## small charge does little to the neighbors.

## load: for each bomb bay. The B-17 has one, the B-29 two.
## direct: what one does to the building it lands on, where 1 flattens it.
## reach: how many meters from a wall it still does harm. crater: meters of burnt ground.
## heavy: 1 breaks a big hall as easily as a shed.
## halls: how badly it can wreck the biggest halls, however many hit. Less than 1 leaves them standing.
const KINDS := [
	{"pounds": 100, "model": "M30", "load": 42, "direct": 0.20, "reach": 20.0, "crater": 5.0, "blast": 0.55, "heavy": 0.0, "halls": 0.4, "wide": 0.208, "long": 0.98, "use": "airfields, trucks and guns in the open"},
	{"pounds": 250, "model": "M57", "load": 24, "direct": 0.37, "reach": 29.0, "crater": 7.0, "blast": 0.78, "heavy": 0.0, "halls": 0.7, "wide": 0.277, "long": 1.20, "use": "supply depots and light buildings"},
	{"pounds": 500, "model": "M64", "load": 16, "direct": 0.62, "reach": 38.0, "crater": 9.0, "blast": 1.00, "heavy": 0.0, "halls": 1.0, "wide": 0.360, "long": 1.50, "use": "factories and rail yards"},
	{"pounds": 1000, "model": "M65", "load": 8, "direct": 1.05, "reach": 53.0, "crater": 12.5, "blast": 1.35, "heavy": 0.3, "halls": 1.0, "wide": 0.478, "long": 1.77, "use": "strong buildings and bridges"},
	{"pounds": 1600, "model": "AN-Mk 1", "load": 6, "direct": 1.60, "reach": 24.0, "crater": 8.0, "blast": 0.90, "heavy": 1.0, "halls": 1.0, "wide": 0.356, "long": 2.10, "use": "warships and concrete. Goes deep, with a small blast", "pierces": true},
	{"pounds": 2000, "model": "M66", "load": 4, "direct": 1.60, "reach": 76.0, "crater": 17.0, "blast": 1.80, "heavy": 0.6, "halls": 1.0, "wide": 0.590, "long": 2.30, "use": "forts, submarine pens and big halls"},
]
const USUAL := 2
const APART := 0.012           # between two bombs in the racks

static var _meshes: Dictionary[int, ArrayMesh] = {}


static func title(kind: int) -> String:
	return "%s lb" % ("%d,%03d" % [KINDS[kind].pounds / 1000, KINDS[kind].pounds % 1000] if KINDS[kind].pounds >= 1000 else str(KINDS[kind].pounds))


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

## Where one side of a bomb bay holds its bombs, lowest first, on the right side of the
## plane. edge: how far out the rack is, low and high: the space there is.
static func places(hull: Hull, kind: int, bay: float, edge: float, low: float, high: float, long: float) -> Array[Vector3]:
	var k: Dictionary = KINDS[kind]
	var many := int(k.load) / 2
	var r: float = k.wide * 0.5
	var step: float = k.long + 0.05
	var along := maxi(int((long - k.long) / step) + 1, 1)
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
	var nose := 0.36 if k.has("pierces") else 0.24       # how much of its length is the nose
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
	var paints := [Materials.painted(Color(0.225, 0.235, 0.130), 0.10, 0.10, 0.60), Materials.painted(Color(0.60, 0.42, 0.07), 0.05, 0.05, 0.55), Materials.painted(Color(0.36, 0.36, 0.36), 0.05, 0.6, 0.45)]
	for i in 3:
		var st: SurfaceTool = [body, bands, steel][i]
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
