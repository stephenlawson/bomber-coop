extends Node
## Puts a crewman at every gun and sight, points it everywhere it can go, and checks
## that the hands stay on the grips and the arms stay in the plane.
## Needs a window: without one nobody has a body.
##   godot --path . -- --solo --keys=hands --fighters=0 [--plane=b17]

const OUT := 0.05            # an elbow is this thick

var game: Node


func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var hull: Hull = game.hull
	game.set_process(false)
	var bad := 0
	var seen := 0
	for station: String in hull.stations:
		if hull.grips(station).is_empty():
			continue
		seen += 1
		var place: Dictionary = hull.stations[station]
		var person := CrewAvatar.new()
		game.add_child(person)
		person.position = place.seat
		person.standing = place.get("stand", false)
		person.cramped = place.get("cramped", false)
		person.low = place.get("low", false)
		person.tucked = place.get("tucked", false)
		var face: float = place.get("face", 0.0)
		var worst := 0.0
		var poke := 0.0
		var where := Vector2.ZERO
		for i in 9:
			for k in 5:
				var turns := minf(place.get("turns", INF), PI)
				var look := Vector2(face + lerpf(-turns, turns, i / 8.0), lerpf(place.get("down", -0.8), place.get("up", 0.6), k / 4.0))
				var aims := {}
				for turret: String in place.get("turrets", []):
					aims[turret] = station
				var eyes := hull.eye(station, look)
				var ahead := Basis.from_euler(Vector3(look.y, look.x, 0)) * Vector3(0, 0, -400)
				for turn in 12:
					hull.update_stations({station: look}, {station: eyes + ahead}, aims, station, 0.25)
				var body := look.x if place.get("swivel", false) else face
				person.stoop = maxf(place.seat.y + CrewMember.EYE - eyes.y, 0.0) if person.standing else 0.0
				person.animate(look.x, look.y, body, not person.standing, false, 0.0, 0.016)
				person.grasp(hull.grips(station))
				if person.missed > worst:
					worst = person.missed
					where = look
				for elbow in person.elbows:
					var angle := atan2(elbow.x, elbow.y - hull.middle(elbow.z))
					var skin := hull.skin(elbow.z, angle)
					var middle := Vector2(0, hull.middle(elbow.z))
					# In the B-17's top turret they are above the roof, inside the ring.
					if hull is HullB17 and station == "top" and elbow.y > hull.middle(elbow.z):
						poke = maxf(poke, Vector2(elbow.x, elbow.z - B17Guns.TOP.z).length() + OUT - HullB17.HOLE)
					elif not hull.is_window(elbow.z, angle, 2) and not hull._by_turret(elbow):
						poke = maxf(poke, Vector2(elbow.x, elbow.y).distance_to(middle) + OUT - Vector2(skin.x, skin.y).distance_to(middle))
		var good := worst < 0.012 and poke < 0.01
		bad += 0 if good else 1
		print("%s  %-11s hands at most %.1f cm off the sleeve (at %.0f, %.0f degrees), elbows %s" % ["PASS" if good else "FAIL", station, worst * 100.0,
			rad_to_deg(angle_difference(face, where.x)), rad_to_deg(where.y), "inside" if poke < 0.01 else "%.1f cm out of the plane" % (poke * 100.0)])
		person.queue_free()
	print("KEYS %s" % ["PASS" if bad == 0 and seen > 2 else "FAIL"])
	get_tree().quit(0 if bad == 0 and seen > 2 else 1)
