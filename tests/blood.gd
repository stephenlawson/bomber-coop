extends "res://tests/keys.gd"
## Blood: where it lands, who leaves a trail, and what a late joiner gets.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=blood --fighters=0 [--plane=b17]
## With a window it also looks at every mark (add --resolution 640x400 --position -5000,100).
## The functions at the top also set the scene for pictures, see shots.gd.

const SAM := 99


## Someone who can be hurt and moved about, standing or in a seat.
static func add_person(to: Node, id: int, at: Vector3, station := "") -> CrewMember:
	var roster: Dictionary = to.roster.duplicate()
	roster[id] = "Sam" if id == SAM else "Crew %d" % id
	to._apply_roster(roster)
	var member: CrewMember = to.crew[id]
	member.puppet = true
	member.place(at)
	member.crawling = to.hull.is_crawl(at)
	if station != "":
		to._give_seat(id, station)
	return member


## Walks them from place to place, as fast as someone hurt can.
static func walk(to: Node, member: CrewMember, places: Array[Vector3]) -> void:
	for place in places:
		if member.position.distance_to(place) > 3.0 and absf(member.position.y - place.y) > 0.6:
			member.place(place)          # a climb
		member.crawling = to.hull.is_crawl(place)
		while member.position.distance_to(place) > 0.02:
			await to.get_tree().physics_frame
			member.look_yaw = atan2(member.position.x - place.x, member.position.z - place.z)
			member.glide(member.position.move_toward(place, (CrewMember.CRAWL_SPEED if member.crawling else CrewMember.WALK_SPEED) * member.pace / 60.0))
	await to.get_tree().physics_frame


static func list(text: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for spec in text.split(" ", false):
		var n := spec.split_floats(",")
		out.append(Vector3(n[0], n[1], n[2]))
	return out


func _drops() -> int:
	return game.wounds.blood.stains.filter(func(s: Blood.Stain) -> bool: return s.kind == Blood.DROP).size()


func _pools() -> Array:
	return game.wounds.blood.stains.filter(func(s: Blood.Stain) -> bool: return s.kind == Blood.POOL)


func _run() -> void:
	await _wait(0.5)
	var w: Wounds = game.wounds
	var b: Blood = w.blood
	var b17: bool = game.hull.title == "b17"
	var from := Vector3(0.0, -0.72, -2.9) if b17 else Vector3(0.0, -0.67, -9.8)
	var to := Vector3(0.0, -0.72, -1.2) if b17 else Vector3(0.0, -0.67, -11.6)
	var sam := add_person(game, SAM, from)
	game._give_seat(1, "bombardier")      # out of the way
	await _wait(0.2)

	# A trail.
	await walk(game, sam, [to, from])
	await _wait(0.4)
	_check(b.stains.is_empty(), "nobody bleeds who is not hurt")
	w.wound(SAM, 15.0)
	await walk(game, sam, [to, from, to, from])
	await _wait(0.4)
	var few := _drops()
	_check(few >= 8, "a light wound leaves a trail, %d drops in %.1f m" % [few, from.distance_to(to) * 4.0])
	w.clear()
	_check(b.stains.is_empty(), "a new flight starts clean")
	w.wound(SAM, 60.0)
	w.of(SAM).bleed = 0.5
	await walk(game, sam, [to, from, to, from])
	await _wait(0.4)
	_check(_drops() > few * 1.5, "a bad one leaves a denser one, %d drops" % _drops())

	# Bandaged.
	w._treat(1, SAM)
	await _wait(0.4)
	var before := b.stains.size()
	await walk(game, sam, [to, from])
	await _wait(6.0)
	_check(b.stains.size() == before and before > 0, "it stops with the bandage, and what is there stays")

	# Pools.
	w.clear()
	w.wound(SAM, 40.0)
	await _wait(Blood.STILL - 1.0)
	_check(_pools().is_empty(), "no pool at once")
	await _wait(3.0)
	_check(_pools().size() == 1, "someone who stays put gets a pool")
	await _wait(8.0)
	var size: float = _pools()[0].size
	_check(size > Blood.SMALLEST and size <= Blood.LARGEST and _pools().size() == 1, "one that grows slowly, now %.2f m" % size)
	w._treat(1, SAM)
	await _wait(6.0)
	_check(_pools()[0].size == size, "but not after the bandage")
	w.clear()
	game._give_seat(SAM, "pilot")
	await _wait(0.1)
	w.wound(SAM, 200.0)
	await _wait(100.0 if DisplayServer.get_name() == "headless" else 8.0)
	_check(sam.seated and _pools().size() == 1 and _pools()[0].size <= Blood.LARGEST, "and one under someone slumped in a seat, %.2f m" % _pools()[0].size)
	game._give_seat(SAM, "")

	# A shot. Then someone who joins late gets the same.
	w.clear()
	w._often = 3.0
	sam.place(from)
	await _wait(0.1)
	w.pierce(from + Vector3(-1.0, 1.1, 0.0), Vector3(1.0, -0.2, 0.1), 40.0)
	_check(b.stains.size() == 1 and b.stains[0].kind == Blood.SPATTER, "a hit leaves a spatter")
	await walk(game, sam, [to, from])
	await _wait(6.0)
	var here := await _looks(b)
	var list_before := _names(b)
	var parcel: Array = bytes_to_var(var_to_bytes(w.pack()))
	w.apply(parcel)
	_check(_names(b) == list_before and b.stains.size() > 5, "someone who joins late gets the same %d" % b.stains.size())
	if here:
		var again := await _looks(b)
		_check(here == again, "and sees the same %d marks in the same places" % here.size())
		_check_places(b)

	# No more than so many.
	w.clear()
	for i in 2500:
		b._note(i % 40 / 39, from.lerp(to, fmod(i * 0.137, 1.0)) + Vector3(fmod(i * 0.71, 0.5) - 0.25, 0.0, 0.0), Vector3(0.5, -0.5, 0.0), 0.015)
	b._send()
	_check(b._used <= Blood.MOST and b._used > Blood.MOST - 20 and b.first + b.stains.size() == 2500, "never more than %d marks: %d after 2500 events" % [Blood.MOST, b._used])
	list_before = _names(b)
	var bytes := var_to_bytes(w.pack())
	w.apply(bytes_to_var(bytes))
	_check(_names(b) == list_before and b.first + b.stains.size() == 2500, "which fit in a message of %.1f kB" % (bytes.size() / 1024.0))
	here = await _looks(b)
	if here:
		_check(b._marks.visible_instance_count <= Blood.MOST and here.size() > 300, "%d of them to be seen" % here.size())
		_check_places(b)
	game.mission.begin(false)
	_check(b.stains.is_empty() and (await _looks(b)).is_empty(), "gone with a new flight")
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)


func _names(b: Blood) -> Array:
	return b.stains.map(func(s: Blood.Stain) -> String: return "%d %.3v %.3v %.3f" % [s.kind, s.at, s.way, s.size])


## Every mark that can be seen, once they are all there. Nothing without a screen.
func _looks(b: Blood) -> Array[String]:
	var out: Array[String] = []
	if b._marks == null:
		return out
	var worst := 0.0
	while not b._todo.is_empty() or not b._growing.is_empty():
		await get_tree().process_frame
		worst = maxf(worst, get_process_delta_time())
	for i in b._marks.visible_instance_count:
		var mark := b._marks.get_instance_transform(i)
		if mark.basis.x.length() > 0.0001:
			out.append("%.3v %.3v %.3v %.4f" % [mark.origin, mark.basis.x, mark.basis.z, b._marks.get_instance_custom_data(i).r])
	out.sort()
	return out


## Every mark must lie on something, and inside the plane.
func _check_places(b: Blood) -> void:
	var loose := 0
	var outside := 0
	var glass := 0
	for i in b._marks.visible_instance_count:
		var mark := b._marks.get_instance_transform(i)
		if mark.basis.x.length() <= 0.0001:
			continue
		var out := mark.basis.y.normalized()
		var at := mark.origin - out * 0.002
		if not b._touches(at, out):
			loose += 1
			print("      in the air: %.3v facing %.2v, shape %d" % [at, out, b._marks.get_instance_custom_data(i).b])
		outside += int(not game.hull.is_within(mark.origin))
		var angle := atan2(at.x, at.y - game.hull.middle(at.z))
		glass += int(game.hull.is_window(at.z, angle, 0) and at.distance_to(game.hull.skin(at.z, angle)) < 0.03)
	_check(loose == 0 and outside == 0 and glass == 0, "all of it lies on something: %d in the air, %d outside, %d on glass" % [loose, outside, glass])
