class_name SceneryWorks
extends ScenerySite
## The engine works with its quay, ships and yard.


func _dress() -> void:
	_add_yard()
	_add_harbor()
	_add_trees()


func _add_yard() -> void:
	var stuff: Dictionary = {}
	for key: String in ["crates", "drums", "timber", "pipes", "truck", "heap", "lamp"]:
		stuff[key] = [] as Array[Transform3D]
	var shades := []
	var taken: Array[Vector3] = []
	# Things stand in rows, mostly along the walls.
	for i in 560:
		var x := _rng.randf_range(-322.0, 262.0)
		var z := _rng.randf_range(-262.0, 402.0)
		var along := _rng.randi() % 2 == 0
		if i % 5 == 0:                   # the storage ground in the east
			x = _rng.randf_range(272.0, 322.0)
			z = _rng.randf_range(-240.0, -10.0)
			along = false
		elif i % 5 < 4:
			var w: Array = site.works[_rng.randi() % 14]
			var side := _rng.randi() % 4
			var off := _rng.randf_range(4.0, 8.0)
			along = side >= 2
			x = w[0] + (_rng.randf_range(-0.5, 0.4) * w[2] if along else (w[2] * 0.5 + off) * (1.0 if side == 0 else -1.0))
			z = w[1] + (_rng.randf_range(-0.5, 0.4) * w[4] if not along else (w[4] * 0.5 + off) * (1.0 if side == 2 else -1.0))
		var kind: Array = [["crates", 5.4, 3.0, 4.4, 3.6], ["drums", 5.0, 2.6, 5.0, 1.0], ["timber", 4.4, 3.8, 3.3, 2.0], ["pipes", 4.2, 3.8, 3.2, 1.8], ["crates", 5.2, 3.0, 4.4, 3.6], ["truck", 3.6, 3.4, 2.2, 2.4], ["heap", 9.5, 4.2, 7.0, 1.6]][_rng.randi() % 7]
		var turned: bool = kind[0] in ["timber", "pipes", "truck"]
		for n in _rng.randi_range(1, 2 if kind[0] == "heap" else 7):
			var px: float = x + (n * kind[1] if along else _rng.randf_range(-0.15, 0.15))
			var pz: float = z + (n * kind[1] if not along else _rng.randf_range(-0.15, 0.15))
			var room: float = kind[2]
			if _rng.randf() < 0.12 or not _free(px, pz, room):
				continue
			var clash := false
			for t in taken:
				clash = clash or absf(t.x - px) + absf(t.y - pz) < t.z + room - 1.6 and t.z != room + i * 0.0001
			if clash:
				continue
			taken.append(Vector3(px, pz, room + i * 0.0001))
			var yaw := (0.0 if along == turned else PI * 0.5) + _rng.randf_range(-0.04, 0.04)
			var size := _rng.randf_range(0.7, 1.2) if kind[0] == "heap" else 1.0
			stuff[kind[0]].append(K.at(px, 0, pz, yaw, size))
			shades.append([px, pz, kind[3], 6.6 if turned else kind[3] * 0.62, kind[4], yaw])
	for x: float in [-119.0, 119.0, 321.0]:
		for i in 11:
			if _free(x, -240.0 + i * 60.0, 0.4):
				stuff.lamp.append(K.at(x, 0, -240.0 + i * 60.0, PI if x > 0.0 else 0.0))
	var prop := Scenery.prop()
	const SEEN := 9000.0
	const NEAR := 700.0
	Scenery.crowd(self, Props.crates(3, 1.5).mesh(), prop, stuff.crates, SEEN)
	Scenery.crowd(self, Props.drums(5, 6, 4).mesh(), prop, stuff.drums, SEEN)
	Scenery.crowd(self, Props.long_stack(2, false).mesh(), prop, stuff.timber, SEEN)
	Scenery.crowd(self, Props.long_stack(3, true).mesh(), prop, stuff.pipes, SEEN)
	Scenery.crowd(self, Props.works_truck().mesh(), prop, stuff.truck, NEAR, 100.0)
	Scenery.crowd(self, Props.works_truck_far().mesh(), prop, stuff.truck, SEEN, 100.0, NEAR)
	Scenery.crowd(self, Props.heap(4.0, 2.0, K.look(0.10, 0.085, 0.07, K.EARTH), 2).mesh(), prop, stuff.heap, SEEN)
	Scenery.crowd(self, Props.lamp_post().mesh(), prop, stuff.lamp, 4000.0)
	var still := K.new()
	# Coal for the power house.
	still.add(Props.heap(15.0, 7.0, K.look(0.016, 0.015, 0.015, K.EARTH), 1), K.at(74, 0, 34))
	still.add(Props.heap(9.0, 4.0, K.look(0.016, 0.015, 0.015, K.EARTH), 4), K.at(70, 0, 55))
	_add_pipes(still, shades)
	Scenery.put(self, still.mesh(), prop)
	shades.append([74.0, 34.0, 22.0, 0.0, 5.0])
	_add_huts(shades)
	_add_railway(shades)
	Scenery.shade(self, _to_sun, shades)


## Steam and oil pipes on trestles, from the power house through the yards.
func _add_pipes(k: SceneryKit, shades: Array) -> void:
	var line := [Vector3(98.5, 6.4, -222), Vector3(98.5, 6.4, 78), Vector3(80, 6.4, 78), Vector3(80, 6.4, 292), Vector3(268, 6.4, 292)]
	for i in line.size() - 1:
		var from: Vector3 = line[i]
		var to: Vector3 = line[i + 1]
		var way := (to - from).normalized()
		var side := way.cross(Vector3.UP)
		var long := from.distance_to(to)
		for p: Array in [[-0.9, 0.34, 0.30], [0.0, 0.24, 0.16], [0.7, 0.30, 0.22]]:
			k.paint = K.look(p[2], p[2] * 0.96, p[2] * 0.88)
			k.tube(from + side * p[0] + Vector3(0, p[1], 0), to + side * p[0] + Vector3(0, p[1], 0), p[1], -1.0, 8)
		k.paint = Props.steel * Color(0.35, 0.33, 0.30)
		for n in int(long / 11.0) + 1:
			var p := from + way * minf(n * 11.0 + 0.5, long)
			for s: float in [-1.3, 1.3]:
				k.box(Vector3(p.x, 3.1, p.z) + side * s, Vector3(0.28, 6.2, 0.28))
			k.box(Vector3(p.x, 6.2, p.z), Vector3(0.3 + absf(side.x) * 2.8, 0.3, 0.3 + absf(side.z) * 2.8))
		var middle := (from + to) * 0.5
		shades.append([middle.x, middle.z, 2.6 if way.x == 0.0 else long, long if way.x == 0.0 else 2.6, 7.0, 0.0, 5.8])


## Small workshops, offices and stores filling the gaps.
func _add_huts(shades: Array) -> void:
	var k := K.new()
	for spot: Array in [[296, 20, 16, 34, 0], [296, 66, 14, 26, 0], [300, 118, 18, 30, 0], [-300, -245 + 520, 40, 12, 1], [-215, 215, 22, 10, 1],
			[-35, 222, 18, 9, 1], [60, 196, 16, 12, 1], [170, 160, 44, 14, 1], [250, 160, 34, 12, 1], [-62, 40, 10, 40, 0], [-190, -2, 0, 0, 0],
			[380, -60, 18, 60, 0], [380, 40, 16, 44, 0], [420, -170, 22, 40, 0], [-372, -170, 14, 50, 0], [-372, -60, 14, 36, 0], [-376, 90, 16, 60, 0], [372, 170, 20, 34, 0], [20, 214, 26, 10, 1], [-160, 262, 50, 11, 1]]:
		if spot[2] == 0:
			continue
		var s := Vector3(spot[2], _rng.randf_range(4.5, 7.5), spot[3])
		var one := K.new()
		if _rng.randf() < 0.4 and s.x > 13.0:
			s.y = 8.6
			_office(one, s)
		else:
			_shed(one, s)
		k.add(one, K.at(spot[0], 0, spot[1]))
		shades.append([float(spot[0]), float(spot[1]), s.x, s.z, s.y * 0.85])
	var node := Scenery.put(self, k.mesh(), _mat)
	node.set_instance_shader_parameter("shift", 0.71)
	node.set_instance_shader_parameter("roof", Vector3(0.105, 0.088, 0.075))


func _add_railway(shades: Array) -> void:
	var kinds: Array = [[], [], [], []]
	for track in 3:
		var x := -420.0 + track * 9.0
		var z := -760.0 + track * 47.0
		while z < 720.0:
			var count := _rng.randi_range(4, 13)
			var kind := _rng.randi() % 3
			if _rng.randf() < 0.3 and count > 6:
				kinds[3].append(K.at(x, 0.12, z - 11.2))
			for i in count:
				var clear := true
				for road: float in [-250.0, 0.0, 240.0]:
					clear = clear and absf(z - road) > 13.0
				if clear:
					kinds[kind if _rng.randf() < 0.8 else _rng.randi() % 3].append(K.at(x, 0.12, z))
					shades.append([x, z, 2.7, 10.2, 3.6])
				z += 11.4
			z += _rng.randf_range(40.0, 150.0)
	for kind in 4:
		var typed: Array[Transform3D] = []
		typed.assign(kinds[kind])
		Scenery.crowd(self, Props.wagon(kind).mesh(), Scenery.prop(), typed, 700.0, 100.0)
		Scenery.crowd(self, Props.wagon_far(kind).mesh(), Scenery.prop(), typed, 12000.0, 100.0, 700.0)


# --- the water --------------------------------------------------------------

func _add_harbor() -> void:
	var shades := []
	var k := K.new()
	var edge := Land.BASIN.position.y          # where the quay ends
	k.paint = face(CONCRETE, 0.72)
	k.box(Vector3(14, 0.25, edge - 0.6), Vector3(812, 0.9, 1.4))
	for i in 3:
		var x := -280.0 + i * 280.0
		var z0 := edge - 2.0
		var z1 := 810.0
		k.paint = face(CONCRETE, 0.62)
		k.box(Vector3(x, 0.1, (z0 + z1) * 0.5), Vector3(32.0, 2.2, z1 - z0))
		k.quad(Vector3(x - 16, 0.02, z0 - 14), Vector3(x + 16, 0.02, z0 - 14), Vector3(x + 16, 1.2, z0), Vector3(x - 16, 1.2, z0))
		k.quad(Vector3(x + 16, 0.02, z0 - 14), Vector3(x - 16, 0.02, z0 - 14), Vector3(x - 16, 1.2, z0), Vector3(x + 16, 1.2, z0))
		k.paint = face(STEEL, 0.6)
		for side: float in [-1.0, 1.0]:
			for n in int((z1 - z0) / 7.0):
				k.box(Vector3(x + side * 16.2, 0.4, z0 + 3.5 + n * 7.0), Vector3(0.5, 2.2, 0.5))
				if n % 3 == 0:
					k.lathe(PackedVector2Array([Vector2(0.22, 1.2), Vector2(0.18, 1.55), Vector2(0.32, 1.65), Vector2(0.0, 1.75)]), 8, K.at(x + side * 15.0, 0, z0 + 3.5 + n * 7.0))
			k.paint = face(STEEL, 0.35)
			for rail: float in [3.9, 5.1]:
				k.box(Vector3(x + side * rail, 1.23, (z0 + z1) * 0.5), Vector3(0.14, 0.14, z1 - z0 - 8.0))
			k.paint = face(STEEL, 0.6)
		var hut := K.new()
		_shed(hut, Vector3(11.0, 6.5, 46.0))
		k.add(hut, K.at(x, 1.2, 745.0))
		shades.append([x, 745.0, 11.0, 46.0, 7.0])
	var node := Scenery.put(self, k.mesh(), _mat)
	node.set_instance_shader_parameter("shift", 0.42)

	var ships: Array[Transform3D] = [K.at(-254.4, 0, 612, 0.0), K.at(-25.6, 0, 628, PI), K.at(305.6, 0, 594, 0.0)]
	Scenery.crowd(self, Props.ship().mesh(), Scenery.prop(), ships)
	for at in ships:
		shades.append([at.origin.x, at.origin.z, 15.0, 104.0, 5.5])
		shades.append([at.origin.x, at.origin.z - 1.0, 13.0, 15.0, 12.0])
	var cranes: Array[Transform3D] = []
	for spot: Array in [[-280.0, 560.0, PI * 0.5], [-280.0, 652.0, PI * 0.5], [0.0, 590.0, -PI * 0.5], [0.0, 676.0, -PI * 0.5 + 0.25], [280.0, 540.0, PI * 0.5], [280.0, 632.0, PI * 0.5 - 0.2]]:
		cranes.append(K.at(spot[0], 1.2, spot[1], spot[2]))
		shades.append([spot[0], spot[1], 6.0, 6.0, 16.0, 0.0, 10.0])
	for x: float in [-190.0, 120.0]:
		cranes.append(K.at(x, 0.0, edge - 9.0))
		shades.append([x, edge - 9.0, 6.0, 6.0, 16.0, 0.0, 10.0])
	Scenery.crowd(self, Props.crane().mesh(), Scenery.prop(), cranes, 12000.0)
	var cargo: Array[Transform3D] = []
	var barrels: Array[Transform3D] = []
	for i in 3:
		for n in 12:
			var spot := K.at(-280.0 + i * 280.0 + _rng.randf_range(8.0, 12.5) * (1.0 if _rng.randf() < 0.5 else -1.0), 1.2, _rng.randf_range(440.0, 710.0), PI * 0.5 * (_rng.randi() % 2))
			(cargo if _rng.randf() < 0.6 else barrels).append(spot)
	Scenery.crowd(self, Props.crates(8, 1.2).mesh(), Scenery.prop(), cargo, 9000.0)
	Scenery.crowd(self, Props.drums(9, 5, 4).mesh(), Scenery.prop(), barrels, 9000.0)
	Scenery.shade(self, _to_sun, shades)


func _add_trees() -> void:
	var places: Array[Array] = [[], [], []]
	var spots: Array[Vector4] = []
	var clumps := FastNoiseLite.new()
	clumps.seed = 5
	clumps.frequency = 0.006
	for i in 5200:
		var x := _rng.randf_range(-1000.0, 1050.0)
		var z := _rng.randf_range(-900.0, 900.0)
		if absf(x) < 440.0 and absf(z - 80.0) < 400.0:
			continue
		if clumps.get_noise_2d(x, z) < 0.13 + _rng.randf_range(-0.12, 0.12):
			continue
		if not _free(x, z, 5.0) or Land.BASIN.grow(12.0).has_point(Vector2(x, z)) or not Land.is_land(x + Land.TARGET.x, z + 70.0 + Land.TARGET.y):
			continue
		var size := _rng.randf_range(0.7, 1.45)
		places[_rng.randi() % 3].append(K.at(x, 0, z, _rng.randf() * TAU, size))
		spots.append(Vector4(x, z, 7.0 * size, 5.0 * size))
	for i in 3:
		var typed: Array[Transform3D] = []
		typed.assign(places[i])
		Scenery.crowd(self, SceneryPlants.tree(70 + i), Scenery.leaves(), typed, 14000.0, 700.0)
	Scenery.spots(self, _to_sun, spots, 14000.0)
