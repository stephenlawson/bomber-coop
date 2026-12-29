class_name SceneryAirfield
extends Node3D
## The home field: bombers on their hardstands, tower, hangars, camp, stores
## and the palms around the clearing.

const K := preload("res://scripts/scenery_kit.gd")
const Props := preload("res://scripts/scenery_props.gd")
const OWN_SPOT := 7                  # this hardstand is the players' own
const WHEELS := 3.05

var _to_sun: Vector3
var _rng := RandomNumberGenerator.new()
var _shades: Array = []              # see Scenery.shade
var _spots: Array[Vector4] = []
var _taken: Array[Vector4] = []      # x, z, half sizes: nothing else goes here


func _ready() -> void:
	_to_sun = (get_parent() as OutsideWorld)._to_sun
	_rng.seed = 1945
	_add_bombers()
	_add_hangars()
	_add_camp()
	_add_stores()
	_add_hardstand_clutter()
	_add_poles()
	_add_people()
	_add_plants()
	Scenery.shade(self, _to_sun, _shades)
	Scenery.spots(self, _to_sun, _spots, 9000.0)


func _take(x: float, z: float, wide: float, long: float) -> void:
	_taken.append(Vector4(x, z, wide * 0.5, long * 0.5))


func _free(x: float, z: float, room: float) -> bool:
	for s: Array in Land.strips():
		if absf(x - s[0]) < s[2] + room and absf(z - s[1]) < s[3] + room:
			return false
	for t in _taken:
		if absf(x - t.x) < t.z + room and absf(z - t.y) < t.w + room:
			return false
	return true


# --- the bombers ------------------------------------------------------------

func _add_bombers() -> void:
	var parts: Array = []            # mesh, material, how far it is seen
	var small := SurfaceTool.new()
	var plane: Node3D = (load("res://assets/models/b29.glb") as PackedScene).instantiate()
	for part: MeshInstance3D in plane.find_children("*", "MeshInstance3D", true, false):
		var title := part.mesh.surface_get_material(0).resource_name
		if title.begins_with("gear_") or title.begins_with("turret_"):
			small.append_from(part.mesh, 0, Transform3D.IDENTITY)
		else:
			parts.append([part.mesh, _skin(title), 0.0])
	plane.free()
	parts.append([small.commit(), _skin("b29_parts"), 900.0])
	parts.append([_propellers().mesh(), Scenery.prop(), 2500.0])
	for i in 9:
		if i == OWN_SPOT:
			continue
		var spot := Node3D.new()
		add_child(spot)
		spot.transform = K.at(224.0 + _rng.randf_range(-1.5, 1.5), WHEELS, -1000.0 + i * 250.0 + _rng.randf_range(-1.0, 1.0), PI * 0.5 + _rng.randf_range(-0.05, 0.05))
		for part: Array in parts:
			Scenery.put(spot, part[0], part[1], Transform3D.IDENTITY, part[2])
		var at := spot.position
		var yaw := spot.rotation.y
		for b: Array in [[0.0, 0.0, 2.6, 29.0, 3.4], [0.0, -4.0, 42.0, 4.2, 3.6], [0.0, 12.2, 13.0, 2.8, 4.0], [0.0, 12.0, 0.8, 4.5, 8.6]]:
			var p := at + spot.basis * Vector3(b[0], 0, b[1])
			_shades.append([p.x, p.z, b[2], b[3], b[4], yaw])


## The skin for a parked plane, whose windows are dark.
func _skin(title: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/parked.gdshader")
	var paint := title.replace("skin_", "")
	m.set_shader_parameter("noise", Materials.noise())
	m.set_shader_parameter("haze", OutsideWorld.HAZE)
	m.set_shader_parameter("all_glass", title == "b29_dome")
	for map: String in ["color", "rough", "normal"]:
		var picture := Models.texture("%s_%s" % [paint, map])
		if picture:
			m.set_shader_parameter(map + "_map", picture)
	if title.begins_with("b29_skin_"):
		m.set_shader_parameter("windows", true)
		m.set_shader_parameter("glass_map", Models.texture("b29_cut"))
		m.set_shader_parameter("tail_map", Models.texture("b29_tail_cut"))
	return m


## Four propellers at rest, and the guns.
func _propellers() -> SceneryKit:
	var one := K.new()
	for blade in 4:
		var rows: Array[PackedVector3Array] = []
		var turn := Basis(Vector3.BACK, blade * PI * 0.5)
		for step: Array in [[0.22, 0.09, 0.075, 1.35], [0.55, 0.13, 0.055, 1.10], [1.0, 0.175, 0.036, 0.80], [1.6, 0.185, 0.024, 0.56], [2.15, 0.165, 0.016, 0.42], [2.40, 0.12, 0.011, 0.37], [2.52, 0.05, 0.006, 0.35]]:
			var row := PackedVector3Array()
			var pitch := Basis(Vector3.UP, step[3])
			for i in 8:
				var a := i * TAU / 8.0
				row.append(turn * (pitch * Vector3(cos(a) * step[1], 0, sin(a) * step[2]) + Vector3(0, step[0], 0)))
			rows.append(row)
		one.paint = K.look(0.020, 0.020, 0.021)
		one.loft(rows.slice(0, 5) as Array[PackedVector3Array])
		one.paint = K.look(0.45, 0.30, 0.03)
		one.loft(rows.slice(4) as Array[PackedVector3Array])
	one.paint = K.look(0.20, 0.20, 0.20, K.METAL)
	one.lathe(PackedVector2Array([Vector2(0.20, -0.25), Vector2(0.23, 0.0), Vector2(0.20, 0.22), Vector2(0.10, 0.36), Vector2(0.0, 0.40)]), 14, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))
	var k := K.new()
	for hub: Array in [[-4.27, -0.22, -8.99, 0.3], [4.27, -0.22, -8.99, 0.9], [-9.42, 0.44, -8.64, 0.1], [9.42, 0.44, -8.64, 1.2]]:
		k.add(one, Transform3D(Basis(Vector3.BACK, hub[3]), Vector3(hub[0], hub[1], hub[2])))
	k.paint = K.look(0.035, 0.035, 0.036, K.METAL)
	for gun: Array in [[1.37, -10.65, -1.0], [-1.79, -10.50, -1.0], [1.35, 3.17, 1.0], [-0.66, 8.90, 1.0], [0.47, 14.70, 1.0]]:
		for x: float in [-0.12, 0.12]:
			k.tube(Vector3(x, gun[0], gun[1]), Vector3(x, gun[0] + 0.02, gun[1] + gun[2] * 1.30), 0.026, -1.0, 7)
	return k


# --- buildings --------------------------------------------------------------

func _add_hangars() -> void:
	var mat := Scenery._with_noise(preload("res://shaders/building.gdshader"))
	var shape := _hangar().mesh()
	var walls := [Vector3(0.150, 0.150, 0.128), Vector3(0.105, 0.112, 0.082), Vector3(0.165, 0.158, 0.138)]
	var spots := [K.at(536, 0, -162, PI * 0.5), K.at(536, 0, -92, PI * 0.5), K.at(392, 0, -222, PI)]
	for i in 3:
		var node := Scenery.put(self, shape, mat, spots[i])
		node.set_instance_shader_parameter("shift", 0.17 + i * 0.31)
		node.set_instance_shader_parameter("wall", walls[i])
		node.set_instance_shader_parameter("roof", Vector3(0.150, 0.146, 0.132) if i != 1 else Vector3(0.095, 0.100, 0.075))
		var p: Vector3 = spots[i].origin
		_shades.append([p.x, p.z, 58.0, 44.0, 12.5, spots[i].basis.get_euler().y])
		_take(p.x, p.z, 50.0 if i < 2 else 64.0, 62.0 if i < 2 else 50.0)
	Scenery.put(self, Props.tower().mesh(), Scenery.prop(), K.at(299, 0, -122, PI * 0.5))
	_shades.append([299.0, -122.0, 5.0, 5.0, 10.0])
	_take(299, -122, 13, 13)


## 58 m wide, 44 m deep, its doors half open to -z.
func _hangar() -> SceneryKit:
	const W := preload("res://scripts/scenery_works.gd")
	var k := K.new()
	const HALF := 29.0
	const DEEP := 22.0
	const EAVE := 9.2
	const TOP := 13.6
	var arch := PackedVector2Array()
	for i in 17:
		var t := i / 8.0 - 1.0
		arch.append(Vector2(t * HALF, TOP - (TOP - EAVE) * pow(absf(t), 2.2)))
	for i in 16:
		var a := arch[i]
		var b := arch[i + 1]
		k.paint = W.face(W.ROOF, 0.60)
		k.quad(Vector3(b.x, b.y, DEEP + 0.5), Vector3(b.x, b.y, -DEEP - 0.5), Vector3(a.x, a.y, -DEEP - 0.5), Vector3(a.x, a.y, DEEP + 0.5))
		k.paint = W.face(W.PLAIN, 0.17)
		k.quad(Vector3(a.x, a.y - 0.15, DEEP), Vector3(a.x, a.y - 0.15, -DEEP), Vector3(b.x, b.y - 0.15, -DEEP), Vector3(b.x, b.y - 0.15, DEEP))
		# The arched end walls above the doors, and the whole back.
		for z: float in [-DEEP, DEEP]:
			var foot := 8.4 if z < 0.0 else 0.0
			var p := [Vector3(a.x, foot, z), Vector3(b.x, foot, z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z)]
			k.paint = W.face(W.PLAIN, 0.5)
			var inner := W.face(W.PLAIN, 0.15)
			if z > 0.0:
				k.quad(p[0], p[1], p[2], p[3])
				k.paint = inner
				k.quad(p[1], p[0], p[3], p[2])
			else:
				k.quad(p[1], p[0], p[3], p[2])
				k.paint = inner
				k.quad(p[0], p[1], p[2], p[3])
	for side: float in [-1.0, 1.0]:
		var p := [Vector3(side * HALF, 0, DEEP), Vector3(side * HALF, 0, -DEEP), Vector3(side * HALF, EAVE, -DEEP), Vector3(side * HALF, EAVE, DEEP)]
		for out in 2:
			k.paint = W.face(W.WALL, 0.5) if out == 0 else W.face(W.PLAIN, 0.16)
			if (side > 0.0) == (out == 0):
				k.quad(p[0], p[1], p[2], p[3])
			else:
				k.quad(p[1], p[0], p[3], p[2])
		k.paint = W.face(W.STEEL, 0.7)
		for i in 7:
			k.box(Vector3(side * (HALF + 0.15), EAVE * 0.5, -DEEP + i * DEEP / 3.0), Vector3(0.35, EAVE, 0.3))
		# Workshops along the side, lower.
		k.paint = W.face(W.WALL, 0.56)
		k.box(Vector3(side * (HALF + 2.6), 1.9, 4.0), Vector3(5.0, 3.8, 30.0))
		k.paint = W.face(W.ROOF, 0.55)
		k.box(Vector3(side * (HALF + 2.6), 4.15, 4.0), Vector3(5.7, 0.12, 31.0), Basis(Vector3.BACK, -side * 0.13))
	# Roof trusses, seen from inside.
	k.paint = W.face(W.STEEL, 0.55)
	for f in 7:
		var z := -DEEP + 1.2 + f * (DEEP * 2.0 - 2.4) / 6.0
		for i in 16:
			var a := Vector3(arch[i].x, arch[i].y - 0.4, z)
			var b := Vector3(arch[i + 1].x, arch[i + 1].y - 0.4, z)
			var low_a := Vector3(a.x * 0.985, maxf(a.y - 1.6, EAVE - 0.6), z)
			var low_b := Vector3(b.x * 0.985, maxf(b.y - 1.6, EAVE - 0.6), z)
			k.bar(a, b, 0.16)
			k.bar(low_a, low_b, 0.14)
			k.bar(a if i % 2 else low_a, low_b if i % 2 else b, 0.09)
		for side: float in [-1.0, 1.0]:
			k.box(Vector3(side * (HALF - 0.4), EAVE * 0.5, z), Vector3(0.35, EAVE, 0.3))
	# Tall doors on rails: four leaves each side, two of them pushed back.
	for side: float in [-1.0, 1.0]:
		for i in 4:
			var x := side * (HALF - 3.6 - i * 2.9)
			var z := -DEEP - 0.35 - 0.3 * i
			k.paint = W.face(W.PLAIN, 0.42 + 0.05 * i)
			k.box(Vector3(x, 4.2, z), Vector3(7.1, 8.3, 0.12))
			k.paint = W.face(W.STEEL, 0.7)
			for dx: float in [-3.45, 0.0, 3.45]:
				k.box(Vector3(x + dx, 4.2, z - 0.08), Vector3(0.16, 8.3, 0.08))
			for y: float in [0.2, 2.9, 5.6, 8.2]:
				k.box(Vector3(x, y, z - 0.08), Vector3(7.0, 0.16, 0.08))
			k.paint = W.face(W.GLASS, 0.6)
			k.box(Vector3(x, 6.9, z - 0.07), Vector3(6.2, 1.6, 0.05))
	k.paint = W.face(W.STEEL, 0.5)
	k.box(Vector3(0, 8.55, -DEEP - 0.9), Vector3(HALF * 2.0 + 9.0, 0.35, 1.9))
	k.paint = W.face(W.CONCRETE, 0.42)
	k.quad(Vector3(-HALF, 0.05, DEEP), Vector3(HALF, 0.05, DEEP), Vector3(HALF, 0.05, -DEEP - 1.5), Vector3(-HALF, 0.05, -DEEP - 1.5))
	# Roof vents, and some work going on inside.
	k.paint = W.face(W.STEEL, 1.0)
	for i in 5:
		k.lathe(PackedVector2Array([Vector2(0.5, 0.0), Vector2(0.5, 0.8), Vector2(0.85, 0.9), Vector2(0.85, 1.4), Vector2(0.0, 1.8)]), 10, K.at(0, TOP - 0.1, -16.0 + i * 8.0))
	for i in 9:
		k.paint = W.face(W.STEEL, _rng.randf_range(0.6, 1.6))
		k.box(Vector3(_rng.randf_range(-22.0, 22.0), 0.7, _rng.randf_range(8.0, 19.0)), Vector3(_rng.randf_range(1.5, 4.0), 1.4, _rng.randf_range(0.9, 1.8)))
	return k


func _add_camp() -> void:
	var prop := Scenery.prop()
	# Three columns of huts along the road, with paths between.
	var huts: Array = [[], [], []]
	for col in 3:
		for row in 8:
			if col == 2 and row == 3:
				continue            # the open square
			var x := 366.0 + col * 27.0 + _rng.randf_range(-0.5, 0.5)
			var z := 82.0 + row * 23.5 + _rng.randf_range(-0.8, 0.8)
			huts[(row + col * 2) % 3].append(K.at(x, 0, z, PI * 0.5 + _rng.randf_range(-0.02, 0.02) + PI * float(_rng.randi() % 2)))
			_shades.append([x, z, 14.6, 6.1, 2.9])
	for i in 3:
		var typed: Array[Transform3D] = []
		typed.assign(huts[i])
		Scenery.crowd(self, Props.quonset(i + 1).mesh(), prop, typed)
	_take(393, 165, 78, 205)
	# The crews' tents, in blocks.
	var tents: Array = [[], [], []]
	for col in 9:
		for row in 14:
			if row == 6 or col == 4 or _rng.randf() < 0.05:
				continue
			var x := 505.0 + col * 11.5 + _rng.randf_range(-0.7, 0.7)
			var z := 80.0 + row * 12.0 + _rng.randf_range(-0.7, 0.7)
			tents[_rng.randi() % 3].append(K.at(x, 0, z, PI * 0.5 * float(_rng.randi() % 2) + _rng.randf_range(-0.06, 0.06)))
			_shades.append([x, z, 4.6, 4.6, 2.3])
	for i in 3:
		var typed: Array[Transform3D] = []
		typed.assign(tents[i])
		Scenery.crowd(self, Props.tent(i + 3).mesh(), prop, typed, 5000.0)
	_take(551, 158, 112, 184)
	Scenery.put(self, Props.water_tower().mesh(), prop, K.at(478, 0, 62))
	_shades.append([478.0, 62.0, 4.4, 0.0, 9.0])
	_take(478, 62, 8, 8)
	var bags: Array[Transform3D] = []
	for t in [Vector3(299, -122, 0)]:
		for side in 4:
			if side != 1:
				bags.append(K.at(t.x, 0, t.y) * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Basis(Vector3.UP, side * PI * 0.5) * Vector3(0, 0, -5.6)))
	Scenery.crowd(self, Props.sandbags(6.5, 5).mesh(), prop, bags, 1500.0)


# --- stores and vehicles ----------------------------------------------------

func _add_stores() -> void:
	var prop := Scenery.prop()
	# Fuel, well away from everything else.
	var tanks: Array[Transform3D] = []
	for i in 6:
		var x := 384.0 + (i % 3) * 24.0
		var z := -420.0 + (i / 3) * 26.0
		tanks.append(K.at(x, 0, z, PI * 0.5 * (i % 4)))
		_shades.append([x, z, 7.2, 0.0, 5.4])
	Scenery.crowd(self, Props.fuel_tank().mesh(), prop, tanks)
	_take(408, -407, 72, 52)
	# Bombs in long rows, each between banks of earth.
	var bombs: Array[Transform3D] = []
	var banks: Array[Transform3D] = []
	for row in 5:
		var z := 560.0 + row * 34.0
		for n in 9:
			if _rng.randf() < 0.85:
				bombs.append(K.at(385.0 + n * 6.4 + _rng.randf_range(-0.3, 0.3), 0, z + _rng.randf_range(-0.4, 0.4), PI * float(_rng.randi() % 2)))
				_shades.append([385.0 + n * 6.4, z, 2.6, 1.5, 1.2])
		banks.append(K.at(410.0, 0, z + 17.0))
	Scenery.crowd(self, Props.bomb_stack().mesh(), prop, bombs, 260.0, 40.0)
	Scenery.crowd(self, Props.bomb_stack_far().mesh(), prop, bombs, 1600.0, 40.0, 260.0)
	var bank := Props.kit(K.look(0.175, 0.155, 0.095, K.EARTH))
	var rows: Array[PackedVector3Array] = []
	for i in 21:
		var line := PackedVector3Array()
		var ends := sqrt(1.0 - pow(absf(i / 10.0 - 1.0), 6.0))
		for p: Vector2 in [Vector2(-4.0, -0.1), Vector2(-2.6, 1.1), Vector2(-1.0, 2.1), Vector2(0.0, 2.3), Vector2(1.0, 2.1), Vector2(2.6, 1.1), Vector2(4.0, -0.1)]:
			line.append(Vector3((i - 10) * 3.1, p.y * ends * (0.9 + 0.12 * sin(i * 1.9 + p.x)) - 0.05, p.x * (0.6 + 0.4 * ends) + 0.25 * sin(i * 1.3)))
		rows.append(line)
	bank.loft(rows, false)
	Scenery.crowd(self, bank.mesh(), prop, banks)
	_take(410, 630, 76, 190)
	# Crates and drums in the supply yard south of the camp.
	var boxes: Array = [[], []]
	var barrels: Array = [[], []]
	for i in 90:
		var x := _rng.randf_range(350.0, 480.0)
		var z := _rng.randf_range(345.0, 440.0)
		if not _free(x, z, 2.6):
			continue
		(boxes if _rng.randf() < 0.55 else barrels)[_rng.randi() % 2].append(K.at(x, 0, z, PI * 0.5 * float(_rng.randi() % 2) + _rng.randf_range(-0.1, 0.1)))
		_take(x, z, 5.0, 4.0)
		_shades.append([x, z, 4.0, 2.6, 1.3])
	for spot: Array in [[503, -196, 0], [503, -52, 0], [350, -207, 1], [352, -236, 1], [318, -96, 0], [292, -104, 1], [500, -60, 1]]:
		(boxes if spot[2] == 0 else barrels)[_rng.randi() % 2].append(K.at(spot[0], 0, spot[1], _rng.randf_range(-0.2, 0.2)))
	for i in 2:
		var typed: Array[Transform3D] = []
		typed.assign(boxes[i])
		Scenery.crowd(self, Props.crates(20 + i).mesh(), prop, typed, 1800.0)
		typed = []
		typed.assign(barrels[i])
		Scenery.crowd(self, Props.drums(30 + i, 6 - i * 2, 4, true).mesh(), prop, typed, 1800.0)


func _add_hardstand_clutter() -> void:
	var kinds: Dictionary = {}
	for key: String in ["jeep", "cargo", "open", "fuel", "cart", "stand", "power", "drums", "crates"]:
		kinds[key] = [] as Array[Transform3D]
	for i in 9:
		var z := -1000.0 + i * 250.0
		var flip := 1.0 if i % 2 else -1.0
		if i == OWN_SPOT:        # keep the players' own spot clear
			kinds.jeep.append(K.at(272.0, 0, z - 19.0, 0.4))
			kinds.crates.append(K.at(273.0, 0, z + 14.0, 1.4))
			continue
		kinds.drums.append(K.at(270.5, 0, z + flip * 13.0 + _rng.randf_range(-2.0, 2.0), PI * 0.5))
		kinds.crates.append(K.at(271.0, 0, z - flip * 12.0, PI * 0.5 + 0.1))
		kinds.stand.append(K.at(219.2, 0, z + flip * 4.6, PI * 0.5 + _rng.randf_range(-0.1, 0.1)))
		if i % 2:
			kinds.stand.append(K.at(219.6, 0, z - flip * 9.8, PI * 0.5 + 0.2))
		kinds.power.append(K.at(214.0, 0, z - 3.4, 2.2))
		if i % 3 != 1:
			kinds.cart.append(K.at(236.0, 0, z + flip * 8.5, PI * 0.5 + _rng.randf_range(-0.3, 0.3)))
			kinds.cart.append(K.at(243.5, 0, z + flip * 9.5, PI * 0.5 + _rng.randf_range(-0.2, 0.2)))
		if i % 3 == 0:
			kinds.fuel.append(K.at(228.0, 0, z - flip * 15.5, PI * 0.5 + 0.06))
		if i % 4 == 2:
			kinds.cargo.append(K.at(249.0, 0, z - flip * 14.0, -PI * 0.5 + 0.12))
		if i % 2 == 0:
			kinds.jeep.append(K.at(255.0, 0, z + flip * 17.0, _rng.randf() * TAU))
	# Round the tower, the hangars, the camp and the fuel dump.
	for spot: Array in [["jeep", 309, -112, 0.1], ["jeep", 309, -116.5, 0.05], ["fuel", 344, -214, 1.5], ["cargo", 500, -186, 0.02], ["cargo", 500, -176, -0.03], ["open", 498, -70, PI],
			["fuel", 366, -372, 1.57], ["fuel", 366, -378, 1.6], ["fuel", 381.5, -372, 1.55], ["jeep", 345, 76, 0.0], ["jeep", 345, 82, 0.05], ["cargo", 344, 140, 0.0], ["open", 344, 152, 0.02], ["cargo", 344, 163, 0.0],
			["open", 362, 545, 1.5], ["cart", 372, 548, 1.6], ["cart", 380, 548, 1.6], ["cart", 388, 548, 1.55], ["cargo", 420, 540, 1.6], ["jeep", 470, 170, 1.0], ["cargo", 326.8, 300, PI], ["cargo", 333.2, -640, 0.0], ["jeep", 326.8, 620, PI], ["open", 700, 38.3, -PI * 0.5]]:
		kinds[spot[0]].append(K.at(spot[1], 0, spot[2], spot[3]))
	var prop := Scenery.prop()
	var makes := {"jeep": Props.jeep(), "cargo": Props.army_truck(), "open": Props.army_truck(false), "fuel": Props.fuel_truck(), "cart": Props.bomb_cart(), "stand": Props.work_stand(), "power": Props.power_cart(), "drums": Props.drums(7, 5, 3), "crates": Props.crates(12)}
	var sizes := {"jeep": [1.5, 3.3, 1.1], "cargo": [2.2, 6.4, 2.3], "open": [2.2, 6.4, 1.6], "fuel": [2.3, 12.6, 2.6], "cart": [1.6, 3.6, 1.0]}
	for key: String in makes:
		Scenery.crowd(self, (makes[key] as SceneryKit).mesh(), prop, kinds[key], 2200.0, 1400.0)
		if sizes.has(key):
			for at: Transform3D in kinds[key]:
				_shades.append([at.origin.x, at.origin.z, sizes[key][0], sizes[key][1], sizes[key][2], at.basis.get_euler().y])


func _add_poles() -> void:
	var prop := Scenery.prop()
	var poles: Array[Transform3D] = []
	var wires := PackedVector3Array()
	var last := Vector3.INF
	for i in 47:
		var z := -1120.0 + i * 48.0
		if absf(z - 40.0) < 9.0:
			z += 12.0
		var at := Vector3(338.5, 0, z)
		if absf(z + 125.0) < 74.0:          # the apron is in the way
			last = Vector3.INF
			continue
		poles.append(K.at(at.x, 0, at.z, _rng.randf_range(-0.03, 0.03)))
		_spots.append(Vector4(at.x, at.z, 0.9, 6.0))
		if last != Vector3.INF:
			for h: Array in [[-1.0, 8.4], [-0.62, 8.4], [0.62, 8.4], [1.0, 8.4], [-1.0, 7.8], [1.0, 7.8]]:
				for n in 8:
					for t: float in [n / 8.0, (n + 1) / 8.0]:
						wires.append(last.lerp(at, t) + Vector3(h[0], h[1] - 0.62 * 4.0 * t * (1.0 - t), 0.12))
		last = at
	Scenery.crowd(self, Props.pole().mesh(), prop, poles, 3000.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = wires
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var line := StandardMaterial3D.new()
	line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line.albedo_color = Color(0.03, 0.03, 0.03, 0.5)
	line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	line.distance_fade_max_distance = 40.0
	line.distance_fade_min_distance = 420.0
	Scenery.put(self, mesh, line).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lights: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		for i in 44:
			lights.append(K.at(side * 35.5, 0, -1290.0 + i * 60.0))
		for i in 9:
			lights.append(K.at(-32.0 + i * 8.0, 0, side * 1304.0))
	Scenery.crowd(self, Props.runway_light().mesh(), prop, lights, 1500.0)
	# The wind blows the way the smoke goes, see plume.gdshader.
	Scenery.put(self, Props.windsock().mesh(), prop, K.at(-62, 0, 1010, atan2(3.4, 1.6)), 3000.0)
	Scenery.put(self, Props.windsock().mesh(), prop, K.at(120, 0, -880, atan2(3.4, 1.6)), 3000.0)


# --- people -----------------------------------------------------------------

func _add_people() -> void:
	var poses := [
		{"hip_l": 0.05, "hip_r": -0.05, "shoulder_l": 0.05, "shoulder_r": 0.05, "elbow_l": 0.1, "elbow_r": 0.15},
		{"hip_l": 0.0, "hip_r": 0.12, "shoulder_l": 0.55, "shoulder_r": 0.5, "elbow_l": 1.5, "elbow_r": 1.45, "trunk": 0.06},
		{"hip_l": 0.45, "hip_r": -0.35, "knee_r": -0.35, "shoulder_l": -0.35, "shoulder_r": 0.4, "elbow_l": 0.2, "elbow_r": 0.45, "trunk": -0.05},
		{"hip_l": 0.1, "hip_r": -0.1, "shoulder_l": 2.3, "shoulder_r": 1.9, "elbow_l": 0.6, "elbow_r": 0.8, "trunk": -0.08},
	]
	var where: Array = [[], [], [], []]
	for i in 9:
		var z := -1000.0 + i * 250.0
		if i == OWN_SPOT:
			where[0].append(K.at(268.0, 0, z - 14.0, 1.4))
			where[1].append(K.at(268.6, 0, z - 12.6, 2.4))
			continue
		var flip := 1.0 if i % 2 else -1.0
		where[3].append(K.at(218.1, 3.02, z + flip * 4.6 + 0.4, -PI * 0.5 + 0.2))      # on the stand, at an engine
		where[1].append(K.at(212.0, 0, z - 6.4, _rng.randf() * TAU))
		where[2].append(K.at(233.0 + _rng.randf_range(-3.0, 3.0), 0, z + flip * 12.5, _rng.randf() * TAU))
		if i % 2:
			where[0].append(K.at(240.0, 0, z + flip * 11.2, 0.3))
			where[0].append(K.at(241.2, 0, z + flip * 12.2, 3.6))
	for spot: Array in [[0, 311, -113, 1.6], [1, 312, -115, -0.6], [2, 330, -130, 0.4], [0, 300, -119.0, PI * 0.5, 8.83], [2, 372, 74, 1.0], [2, 440, 60, -1.0], [1, 500, -100, 1.6], [0, 501, -101.5, 0.2], [2, 480, -120, 1.7], [0, 383, 551, 0.0], [1, 385, 552, 3.0]]:
		where[spot[0]].append(K.at(spot[1], spot[4] if spot.size() > 4 else 0.0, spot[2], spot[3]))
	var body: Node3D = Models.make("airman")
	var head: Node3D = Models.make("airman_head")
	add_child(body)
	add_child(head)
	var bones: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var cap := K.new()
	cap.paint = K.look(0.105, 0.095, 0.055, K.CANVAS)
	cap.lathe(PackedVector2Array([Vector2(0.104, 0.145), Vector2(0.108, 0.185), Vector2(0.092, 0.250), Vector2(0.055, 0.282), Vector2(0.0, 0.290)]), 14, Transform3D(Basis.from_scale(Vector3(0.95, 1, 1.16)), Vector3(0, 0.0, -0.012)))
	cap.box(Vector3(0, 0.158, -0.155), Vector3(0.15, 0.010, 0.095), Basis(Vector3.RIGHT, 0.25))
	for i in poses.size():
		for bone in bones.get_bone_count():
			bones.reset_bone_pose(bone)
		for key: String in poses[i]:
			var turn := Basis(Vector3.RIGHT, poses[i][key])
			if key.begins_with("shoulder"):
				turn = turn * Basis(Vector3.BACK, CrewAvatar.ARM_DROP * (1.0 if key.ends_with("l") else -1.0) * (1.0 if poses[i][key] < 1.6 else 0.45))
			bones.set_bone_pose_rotation(bones.find_bone(key), turn.get_rotation_quaternion())
		var places: Array[Transform3D] = []
		places.assign(where[i])
		var parts: Array = []
		for part: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			if part.name != "airman_straps":
				parts.append([_posed(part, bones), part.get_surface_override_material(0)])
		var neck := bones.get_bone_global_pose(bones.find_bone("head"))
		for part: MeshInstance3D in head.find_children("*", "MeshInstance3D", true, false):
			if part.name in ["airman_face", "airman_skin"]:
				parts.append([_moved(part.mesh, neck), part.get_surface_override_material(0)])
		var own := K.new()
		own.add(cap, neck)
		parts.append([own.mesh(), Scenery.prop()])
		for part: Array in parts:
			if part[1] is StandardMaterial3D:
				part[1] = part[1].duplicate()
				part[1].disable_fog = true
			Scenery.crowd(self, part[0], part[1], places, 450.0, 600.0)
	body.queue_free()
	head.queue_free()


## A skinned mesh frozen in the pose its bones have now.
func _posed(part: MeshInstance3D, bones: Skeleton3D) -> ArrayMesh:
	var arrays := part.mesh.surface_get_arrays(0)
	var turns: Array[Transform3D] = []
	for i in part.skin.get_bind_count():
		var bone := part.skin.get_bind_bone(i)
		if bone < 0:
			bone = bones.find_bone(part.skin.get_bind_name(i))
		turns.append(bones.get_bone_global_pose(bone) * part.skin.get_bind_pose(i))
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var which: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var much: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := which.size() / points.size()
	for v in points.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for k in each:
			var w := much[v * each + k]
			if w > 0.0:
				var turn := turns[which[v * each + k]]
				p += turn * points[v] * w
				n += turn.basis * normals[v] * w
		points[v] = p
		normals[v] = n.normalized()
	return _again(arrays, points, normals)


func _moved(mesh: Mesh, turn: Transform3D) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	return _again(arrays, turn * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array), Transform3D(turn.basis, Vector3.ZERO) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))


func _again(old: Array, points: PackedVector3Array, normals: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = old[Mesh.ARRAY_TEX_UV]
	arrays[Mesh.ARRAY_INDEX] = old[Mesh.ARRAY_INDEX]
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


# --- plants -----------------------------------------------------------------

func _add_plants() -> void:
	var groves := FastNoiseLite.new()
	groves.seed = 8
	groves.frequency = 0.0075
	var palms: Array = [[], [], []]
	var low: Array = [[], []]
	var trees: Array[Transform3D] = []
	for i in 27000:
		var x := _rng.randf_range(-430.0, 1080.0)
		var z := _rng.randf_range(-1780.0, 1780.0)
		# How far outside the clearing. Its edge wanders.
		var out := maxf(maxf(-104.0 - x, x - 690.0), absf(z) - 1400.0) + groves.get_noise_2d(x * 2.0, z * 2.0) * 60.0
		var grove := groves.get_noise_2d(x, z)
		var chance := 0.0
		if out > 0.0:
			chance = clampf(0.42 + grove * 1.9, 0.06, 1.0) * clampf(1.4 - out / 330.0, 0.0, 1.0)
		elif x > 345.0:
			chance = 0.42 if grove > 0.18 else 0.015
		if _rng.randf() > chance:
			continue
		if absf(x) < 96.0 and absf(z) < 1364.0 or not _free(x, z, 5.0) or not Land.is_land(x + signf(x) * 160.0, z + signf(z) * 160.0):
			continue
		if out > 25.0 and _rng.randf() < 0.36:
			var tall := _rng.randf_range(0.75, 1.25)
			trees.append(K.at(x, 0, z, _rng.randf() * TAU, tall))
			_spots.append(Vector4(x, z, 7.0 * tall, 5.0 * tall))
		elif _rng.randf() < 0.62:
			var size := _rng.randf_range(0.82, 1.22)
			palms[_rng.randi() % 3].append(K.at(x, 0, z, _rng.randf() * TAU, size))
			_spots.append(Vector4(x, z, 6.4 * size, 7.6 * size))
		for n in _rng.randi_range(1, 4):
			var bx := x + _rng.randf_range(-7.0, 7.0)
			var bz := z + _rng.randf_range(-7.0, 7.0)
			if _free(bx, bz, 2.5) and absf(bx) > 94.0:
				low[_rng.randi() % 2].append(K.at(bx, 0, bz, _rng.randf() * TAU, _rng.randf_range(0.7, 1.9) * (1.0 if out < 10.0 else 1.5)))
	var mat := Scenery.leaves()
	Scenery.crowd(self, SceneryPlants.tree(60), mat, trees, 9000.0, 700.0)
	for i in 3:
		var typed: Array[Transform3D] = []
		typed.assign(palms[i])
		Scenery.crowd(self, SceneryPlants.palm(40 + i, true), mat, typed, 520.0, 260.0)
		Scenery.crowd(self, SceneryPlants.palm(40 + i, false), mat, typed, 9000.0, 520.0, 520.0)
	for i in 2:
		var typed: Array[Transform3D] = []
		typed.assign(low[i])
		Scenery.crowd(self, SceneryPlants.fern(50) if i == 0 else SceneryPlants.bush(51), mat, typed, 1100.0, 550.0)
