class_name TurretSwitches
extends Node
## The switch box on the floor between the B-29's blister gunners. Both can use the
## front belly turret, the rear belly turret and the tail guns, and one switch for
## each says which of them comes first. The host decides, and everyone sees the
## switches move. Hull.who_aims does the rest.

const REACH := 0.95

var game: Node


func pack() -> Dictionary:
	return game.hull.first


func apply(data: Dictionary) -> void:
	game.hull.first = data
	game.hull.throw_switches(true)


## Whether this gunner comes before the one at the other blister.
func has_first(station: String, turret: String) -> bool:
	return game.hull.first.get(turret, "") == station


## Which switch T throws from the seat: that of the turret they picked, or else the
## rear belly turret's.
func mine_to_throw(mine: CrewMember) -> String:
	if not mine.seated or not mine.station in game.hull.first.values() + ["left", "right"] or game.hull.first.is_empty():
		return ""
	var guns: Array = game.hull.stations[mine.station].turrets
	return guns[mine.pick - 1] if mine.pick > 0 else guns[0]


## What T does, for the line of keys.
func help(mine: CrewMember) -> String:
	var turret := mine_to_throw(mine)
	if turret == "":
		return ""
	return "T %s first call on the %s   " % ["give up" if has_first(mine.station, turret) else "take", game.hull.turrets[turret].name]


## An AI gunner leaves first call to a person who sits down at the other blister.
## Only on the host.
func sat_down(id: int, station: String) -> void:
	if game.hull.first.is_empty() or not station in ["left", "right"] or CrewAI.is_ai(id):
		return
	var other: int = game.seats.get("right" if station == "left" else "left", 0)
	if other != 0 and not CrewAI.is_ai(other):
		return
	for turret: String in game.hull.first.keys():
		if game.hull.first[turret] != station:
			switch_thrown.rpc(turret, station, true)


## What E can do here for someone on their feet, in the same form as Game.choices.
func choices(mine: CrewMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if mine.crawling:
		return out
	var at := mine.shown_position()
	for turret: String in game.hull.first:
		var spot: Vector3 = game.hull.switch_at(turret)
		var away := Vector2(at.x - spot.x, at.z - spot.z).length()
		var other := "right" if game.hull.first[turret] == "left" else "left"
		out.append({"switch": turret, "spot": spot, "name": "", "away": away, "near": away < REACH,
			"label": "%s: give first call to the %s blister" % [(game.hull.turrets[turret].name as String).capitalize(), other]})
	return out


func throw(turret: String) -> void:
	if game.hull.first.has(turret):
		ask_switch.rpc_id(1, turret, "right" if game.hull.first[turret] == "left" else "left")


@rpc("any_peer", "call_local", "reliable")
func ask_switch(turret: String, station: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and game.crew.has(sender) and not game.wounds.down(sender) and game.hull.first.has(turret) and station in ["left", "right"]:
			switch_thrown.rpc(turret, station))


@rpc("authority", "call_local", "reliable")
func switch_thrown(turret: String, station: String, quiet := false) -> void:
	var show := func() -> void:
		if not game.hull.first.has(turret):
			return
		game.hull.first[turret] = station
		game.hull.throw_switches()
		if quiet:
			return
		game.combat._play_at(GunSound.click(0), game.hull.switch_at(turret), -2.0, 3.0)
		var mine: CrewMember = game.me()
		if game._hud and mine and mine.station in ["left", "right"]:
			game._hud.notice("%s first call on the %s" % ["You have" if mine.station == station else "The other blister has", game.hull.turrets[turret].name])
	if Net.is_host():
		show.call()
	else:
		Net.receive(true, show)
