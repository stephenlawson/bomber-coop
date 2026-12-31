class_name Fires
extends Node
## Fires in the cabin, and the extinguishers to put them out with.
##
## The host decides where one breaks out, how it grows and whether the spray
## reaches it. A fire starts small, is a real blaze after most of a minute, burns
## whoever is right beside it and eats at the control cables. Somebody has to get
## up, take an extinguisher from the wall and spray. "Trigger down" of someone
## who carries one means spraying, so that travels with where they are.

const CHANCE := 0.0045         # that a bullet or splinter through the body starts one
const APART := 80.0            # seconds without a new one after that
const MOST := 2                # at once, and one more from hard on
const SMALL := 0.15            # how big a fire starts. 1 is a full blaze
const GROWS := 46.0            # seconds from small to full
const DAMAGES := 0.0036        # what a blaze does to the controls in a second
const WORST := 0.60            # and what fire alone can never exceed
const SPREADS := 22.0          # seconds of full blaze until it starts another
const CHARGE := 18.0           # seconds of spray in one extinguisher
const REFILLS := 12.0          # seconds on the wall until a used one is full again
const REACH := 2.7             # meters the spray carries
const TOOL_REACH := 1.25
const EVERY := 0.12

enum { STARTED, OUT, TAKEN, HUNG, SPREAD, BLAZE }

var game: Node
var plan: FirePlan
var burning: Dictionary = {}   # spot -> how big, up to 1
var held: Dictionary = {}      # who -> which extinguisher
var charge := PackedFloat32Array()     # of each extinguisher, from 1 to 0
var started := 0
var put_out := 0
var ages: Dictionary = {}      # spot -> seconds. Only the host's count

var _often := 1.0
var _quiet := 0.0              # seconds until the next one may start
var _full: Dictionary = {}     # spot -> seconds as a full blaze
var _heat: Dictionary = {}     # who -> how long the fire has been at them
var _told: Dictionary = {}     # spot -> the size the host last sent
var _send := 0.0
var _planned: Hull             # the plane the plan is for
var _show: FireShow


func _ready() -> void:
	_often = Args.number("fires", 1.0)
	_look_at_plane()
	if DisplayServer.get_name() != "headless":
		_show = FireShow.new()
		_show.fires = self
		add_child(_show)
	for text in Args.text("fire").split(",", false):       # for tests: where along the plane
		_start_for_test.call_deferred(float(text))


func _start_for_test(z: float) -> void:
	await get_tree().create_timer(1.0, false).timeout
	_begin(plan.nearest(Vector3(0, -0.5, z), burning.keys()), STARTED)
	if Args.has("fire-size"):
		for spot: int in burning:
			burning[spot] = Args.number("fire-size")


## The plane can change before the flight begins.
func _look_at_plane() -> void:
	if _planned != game.hull:
		_planned = game.hull
		plan = FirePlan.of(_planned)
		charge.resize(plan.tools.size())
		charge.fill(1.0)


func clear() -> void:
	burning.clear()
	held.clear()
	ages.clear()
	_full.clear()
	_heat.clear()
	_told.clear()
	charge.fill(1.0)
	started = 0
	put_out = 0
	_quiet = 0.0
	if _show:
		_show.clear()


func pack() -> Array:
	return [burning, held, charge, started, put_out]


func apply(data: Array) -> void:
	_look_at_plane()
	var now: Dictionary = data[0]
	for spot: int in now:
		_told[spot] = now[spot]
		if burning.has(spot):
			now[spot] = burning[spot]      # the picture catches up smoothly
	burning = now
	held = data[1]
	charge = data[2]
	started = data[3]
	put_out = data[4]


func report() -> String:
	if started == 0:
		return "None"
	return "%d, %s put out" % [started, "all" if put_out == started else str(put_out)]


func area_of(spot: int) -> String:
	return plan.areas[plan.spots[spot].area].name


## Who carries this extinguisher, or 0.
func holder(which: int) -> int:
	var who: Variant = held.find_key(which)
	return who if who != null else 0


## Who has an extinguisher they can use right now.
func can_spray(id: int) -> bool:
	return held.has(id) and charge[held[id]] > 0.0 and game.crew.has(id) and not game.crew[id].seated \
		and not game.wounds.down(id) and not game.wounds.helping.has(id)


func sprays(id: int) -> bool:
	return can_spray(id) and game.crew[id].firing


# --- the host's side ---------------------------------------------------------

## Something went through the body here.
static func most() -> int:
	return MOST + (1 if Difficulty.level >= 2 else 0)


func struck(place: Vector3) -> void:
	if _quiet <= 0.0 and burning.size() < most() and randf() < CHANCE * _often * float(Difficulty.now().fires):
		_begin(plan.nearest(place, burning.keys()), STARTED)


func _begin(spot: int, how: int) -> void:
	if spot < 0 or burning.size() >= most():
		return
	burning[spot] = SMALL
	ages[spot] = 0.0
	_full[spot] = 0.0
	started += 1
	_quiet = APART / maxf(_often * float(Difficulty.now().fires), 0.01)
	_tell(how, spot)


func _tell(what: int, spot := -1, who := 0) -> void:
	news.rpc(pack(), what, spot, who)


func _physics_process(delta: float) -> void:
	if not game._aboard or not Net.is_host() or game.mission.step == Mission.OVER and game.mission.on:
		return
	_quiet -= delta
	var wet := {}
	for id: int in held.keys():
		if not game.crew.has(id) or game.crew[id].seated or game.wounds.down(id):
			put_back(id)
		elif sprays(id):
			charge[held[id]] = maxf(charge[held[id]] - delta / CHARGE, 0.0)
			for spot: int in burning:
				if reaches(id, spot):
					wet[spot] = id
					_smother(spot, delta)
	for i in charge.size():
		if holder(i) == 0:
			charge[i] = minf(charge[i] + delta / REFILLS, 1.0)
	for spot: int in burning.keys():
		if burning[spot] <= 0.0:
			burning.erase(spot)
			put_out += 1
			_tell(OUT, spot, wet.get(spot, 0))
			continue
		ages[spot] += delta
		if not wet.has(spot):
			_burn(spot, delta)
	_scorch_people(delta)
	_send += delta
	if _send >= EVERY and Net.is_online() and (not burning.is_empty() or not held.is_empty()):
		_send = 0.0
		var data := charge.duplicate()
		for spot: int in burning:
			data.append_array(PackedFloat32Array([spot, burning[spot]]))
		sizes.rpc(data)


## A small fire takes about 3 seconds of good spraying, a blaze 6.
func _smother(spot: int, delta: float) -> void:
	burning[spot] -= (0.04 + 0.40 * burning[spot]) * delta


func _burn(spot: int, delta: float) -> void:
	var before: float = burning[spot]
	burning[spot] = minf(before + (1.0 - SMALL) / GROWS * delta, 1.0)
	if burning[spot] > 0.5:
		var torn: PackedFloat32Array = game.combat.damage.torn
		torn[2] = maxf(torn[2], minf(torn[2] + DAMAGES * (burning[spot] - 0.5) * 2.0 * delta, WORST))
		game.combat.damage.torn = torn
	if burning[spot] < 1.0:
		return
	if before < 1.0 and _full[spot] == 0.0:
		_tell(BLAZE, spot)
	var long: float = _full[spot]
	_full[spot] = long + delta
	if long < SPREADS and _full[spot] >= SPREADS:
		_begin(plan.nearest(plan.spots[spot].at, burning.keys()), SPREAD)


## Whether somebody standing here gets burned by a fire this big.
func is_in(at: Vector3, spot: int, size: float) -> bool:
	var fire: Vector3 = plan.spots[spot].at
	return size > 0.25 and Vector2(at.x - fire.x, at.z - fire.z).length() < 0.28 + 0.42 * size and absf(at.y - fire.y) < 1.5


## Standing in it or right beside it hurts. Walking past quickly hardly does.
func _scorch_people(delta: float) -> void:
	for id: int in game.crew:
		var near := 0.0
		var at: Vector3 = game.crew[id].shown_position()
		for spot: int in burning:
			if is_in(at, spot, burning[spot]):
				near = maxf(near, burning[spot])
		if near == 0.0 or game.wounds.dead(id):
			_heat[id] = maxf(_heat.get(id, 0.0) - delta, 0.0)
			continue
		_heat[id] = _heat.get(id, 0.0) + near * delta
		if _heat[id] > 1.6:
			_heat[id] = 0.0
			game.wounds.wound(id, (5.0 + 5.0 * near) * (0.6 if game.wounds.down(id) else 1.0), Wounds.BURNED)


## Where someone's eyes are. Only your own PC knows whether you crawl.
func eyes(id: int) -> Vector3:
	var at: Vector3 = game.crew[id].shown_position()
	return at + Vector3(0, CrewMember.CRAWL_EYE if game.hull.is_crawl(at) else CrewMember.EYE, 0)


## Whether the spray would hit the fire, looking the way this person looks.
func reaches(id: int, spot: int) -> bool:
	var from := eyes(id)
	var member: CrewMember = game.crew[id]
	var look := -Basis.from_euler(Vector3(member.look_pitch, member.look_yaw, 0)).z
	var size: float = burning.get(spot, SMALL)
	var low: Vector3 = plan.spots[spot].at
	var high := low + Vector3(0, plan.spots[spot].tall * maxf(size * 0.7, 0.12), 0)
	var on_it := Geometry3D.get_closest_points_between_segments(from, from + look * REACH * 1.4, low, high)[1]
	var way := on_it - from
	if way.length() > REACH + 0.3 or look.angle_to(way) > 0.13 + atan((0.16 + 0.24 * size) / maxf(way.length(), 0.1)):
		return false
	return in_the_open(from, on_it)


## Nothing solid in between. The solid shapes are rough boxes around the
## furniture, so whatever is close to the fire itself does not count.
func in_the_open(from: Vector3, to: Vector3) -> bool:
	var way := to - from
	var far := way.length() - 0.70
	if far <= 0.0:
		return true
	return (game.hull as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way.normalized() * far, 1)).is_empty()


## Whether this person could pick an extinguisher from the wall.
func in_reach(id: int, which: int, slack := 0.0) -> bool:
	if not game.crew.has(id) or game.crew[id].seated:
		return false
	var at: Vector3 = game.crew[id].shown_position()
	var tool := plan.tools[which]
	return game.hull.is_crawl(at) == tool.crawl and Vector2(at.x - tool.at.x, at.z - tool.at.z).length() < TOOL_REACH + slack


func take(id: int, which: int) -> bool:
	if which < 0 or which >= plan.tools.size() or held.has(id) or holder(which) != 0 or game.ammo.holds(id) or game.wounds.down(id) or not in_reach(id, which, 0.4):
		return false
	held[id] = which
	_tell(TAKEN, -1, id)
	return true


func put_back(id: int) -> void:
	if held.erase(id):
		_tell(HUNG, -1, id)


## Takes an extinguisher off the wall, or hangs mine back when the number is -1.
@rpc("any_peer", "call_local", "reliable")
func ask_for_tool(which: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not game.crew.has(sender):
			return
		if which >= 0:
			take(sender, which)
		elif held.has(sender) and in_reach(sender, held[sender], 0.4):
			put_back(sender))


# --- messages from the host --------------------------------------------------

@rpc("authority", "call_local", "reliable")
func news(state: Array, what: int, spot: int, who: int) -> void:
	if Net.is_host():
		_announce(what, spot, who)
	else:
		Net.receive(true, func() -> void:
			apply(state)
			_announce(what, spot, who))


@rpc("authority", "unreliable")
func sizes(data: PackedFloat32Array) -> void:
	Net.receive(false, func() -> void:
		var many := charge.size()
		if data.size() < many or (data.size() - many) % 2 != 0:
			return
		charge = data.slice(0, many)
		for i in range(many, data.size(), 2):
			_told[int(data[i])] = data[i + 1])


func _announce(what: int, spot: int, who: int) -> void:
	if _show and what == OUT:
		_show.douse(spot)
	if game._hud == null:
		return
	match what:
		STARTED: game._hud.notice("Fire in %s!" % area_of(spot))
		SPREAD: game._hud.notice("The fire has spread to %s!" % area_of(spot))
		BLAZE: game._hud.notice("The fire in %s is out of control. It is burning the control cables" % area_of(spot))
		OUT:
			var by := " by %s" % ("you" if who == Net.my_id() else str(game.roster.get(who, "a crewmate"))) if who != 0 else ""
			game._hud.notice("The fire in %s was put out%s" % [area_of(spot), by])


# --- every frame, on every PC --------------------------------------------------

func update(delta: float) -> void:
	_look_at_plane()
	if not Net.is_host():
		for spot: int in burning:
			burning[spot] = lerpf(burning[spot], _told.get(spot, burning[spot]), 1.0 - exp(-delta * 6.0))
	for id: int in game.crew:
		game.crew[id].carrying = held.has(id) and not game.crew[id].seated
	if _show:
		_show.update(delta)


## What E could do with the extinguishers here, for game.choices().
func choices(mine: CrewMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if game.ammo.holds(mine.id):
		return out
	var have: int = held.get(mine.id, -1)
	for i in plan.tools.size():
		var tool := plan.tools[i]
		if tool.crawl != mine.crawling or game.hull.level(tool.at) != game.hull.level(mine.shown_position()) or (i != have if have >= 0 else holder(i) != 0):
			continue
		var at := mine.shown_position()
		var away := Vector2(at.x - tool.at.x, at.z - tool.at.z).length()
		out.append({"tool": i, "spot": tool.at, "name": "Fire extinguisher" if have < 0 else "Extinguisher bracket", "away": away, "near": away < TOOL_REACH,
			"label": "Take the fire extinguisher" if have < 0 else "Hang the extinguisher back", "urgent": have < 0 and not burning.is_empty() and away < 12.0})
	return out


## Pressing E on one of those.
func use(mine: CrewMember, which: int) -> void:
	ask_for_tool.rpc_id(1, -1 if held.has(mine.id) else which)


## Fires to point out while walking about, like game._marks().
func marks(camera: Camera3D) -> Array:
	var out := []
	for spot: int in burning:
		var at: Vector3 = plan.spots[spot].at + Vector3(0, 0.35, 0)
		if not camera.is_position_behind(at):
			out.append([camera.unproject_position(at), "Fire", false, 0.85])
	return out


## What to tell me at the bottom of the screen, or nothing.
func prompt(mine: CrewMember) -> String:
	if game.wounds.down(mine.id):
		return ""
	if held.has(mine.id) and not mine.seated:
		var left: float = charge[held[mine.id]]
		if left <= 0.0:
			return "The extinguisher is empty. Hang it back and it refills"
		var bars := ceili(left * 10.0)
		return "Extinguisher   %s%s   %s" % ["|".repeat(bars), ".".repeat(10 - bars), "Hold the left button to spray the bottom of the fire" if not burning.is_empty() else "No fire left. Hang it back, or just sit down"]
	if burning.is_empty() or not mine.seated or mine.station == "pilot" or _is_fought():
		return ""
	var at := mine.shown_position()
	if burning.keys().any(func(spot: int) -> bool: return plan.spots[spot].area == plan.area_at(at, game.hull.is_crawl(at))):
		return "Fire in here! E to get up and fetch an extinguisher"
	return ""


func _is_fought() -> bool:
	return held.keys().any(func(id: int) -> bool: return game.crew.has(id) and charge[held[id]] > 0.0)


## Every fire, who is on it, and where the nearest extinguisher hangs.
func alarm(mine: CrewMember) -> String:
	if burning.is_empty():
		return ""
	var out: Array[String] = []
	for spot: int in burning:
		var size: float = burning[spot]
		out.append("%s in %s" % ["Blaze" if size > 0.75 else ("Fire" if size > 0.35 else "Small fire"), area_of(spot)])
	var others: Array = held.keys().filter(func(id: int) -> bool: return id != mine.id)
	for id: int in others:
		out.append("%s has an extinguisher" % game.roster.get(id, "A crewmate"))
	if not held.has(mine.id) and mine.station != "pilot":
		var best := nearest_tool(mine.shown_position())
		if best >= 0:
			out.append("Extinguisher: " + _where_is(plan.tools[best], mine))
	return "\n".join(out) + "\n"


## The closest one still on the wall. In another compartment counts as far.
func nearest_tool(from: Vector3, least_charge := 0.0) -> int:
	var here := plan.area_at(from, game.hull.is_crawl(from))
	var best := -1
	var least := INF
	for i in plan.tools.size():
		var away: float = from.distance_to(plan.tools[i].at) + (0.0 if plan.tools[i].area == here else 5.0)
		if holder(i) == 0 and charge[i] >= least_charge and away < least:
			least = away
			best = i
	return best


func _where_is(tool: Dictionary, mine: CrewMember) -> String:
	var from := mine.shown_position()
	var way: Vector3 = tool.at - from
	var yards := maxi(roundi(way.length() * 1.0936), 1)
	if plan.area_at(from, game.hull.is_crawl(from)) != tool.area:
		return "in %s, %d yd" % [plan.areas[tool.area].name, yards]
	var turn := angle_difference(mine.look_yaw, atan2(-way.x, -way.z))
	var side := "ahead" if absf(turn) < 0.6 else ("behind you" if absf(turn) > 2.3 else ("on your left" if turn > 0.0 else "on your right"))
	return "%s, %d yd" % [side, yards]
