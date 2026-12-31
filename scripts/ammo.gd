class_name Ammo
extends Node
## Limited ammunition, if the host wants it: every gun has the rounds the real plane
## carried, and the B-17 has spare boxes that somebody can carry to a gun that runs
## low. The B-29's turrets are outside the pressure cabin, so nobody can get at
## them before the plane is home again.
##
## The host counts and decides, everyone else is told. A box is always somewhere: on
## the floor, or in somebody's hands. When its rounds are in a gun it is gone.

## Rounds for each gun. Six stations, 5,470 with the two guns in the nose that nobody works.
const B17 := {"chin": 365, "top": 400, "ball": 500, "tail": 565, "left_gun": 600, "right_gun": 600}
const B29 := 1000
const CHEEK := 305
const BOX := 200               # rounds in a spare box: about 60 pounds of them
const A_SECOND := 800.0 / 60.0 # rounds from one barrel while the trigger is down
const LOW := 0.25              # of a full load. Below this it shows in amber
const REACH := 1.25            # meters
const LOADING := 4.0           # seconds to link a box to what is left of the belt
const EVERY := 0.2

enum { TAKEN, DOWN, BEGUN, LOADED, GONE_DRY, FILLED }

static var limited := false

var game: Node
var plan: AmmoPlan
var left: Dictionary = {}      # turret -> rounds for each of its guns
var boxes: Array[Array] = []   # [where (its middle), turned, rounds, who holds it or 0, still where it was stowed]
var loading: Dictionary = {}   # who -> [turret, seconds so far]
var carried := 0               # boxes that ended up in a gun
var fired := 0.0               # rounds, by all guns
var ran_dry: Dictionary = {}   # turret -> how often. Only the host's count

var _planned: Hull
var _feet: Dictionary = {}     # who -> where somebody with a box last stood. Only on the host
var _send := 0.0
var _sent := PackedFloat32Array()
var _show: AmmoShow


func _ready() -> void:
	limited = Args.has("ammo")
	if DisplayServer.get_name() != "headless":
		_show = AmmoShow.new()
		_show.ammo = self
		add_child(_show)


## The plane can change before the flight begins.
func _look_at_plane() -> void:
	if _planned != game.hull:
		clear()


## Every gun full, and every box back where it belongs.
func clear() -> void:
	if _planned != game.hull:
		_planned = game.hull
		plan = AmmoPlan.of(_planned)
	left.clear()
	for turret: String in game.hull.turrets:
		left[turret] = full(turret)
	if Args.has("belts") and carried + int(fired) == 0:      # for tests: --belts=0.2 for all, or --belts=ball:0,top:90
		for part in Args.text("belts").split(","):
			if part.contains(":"):
				left[part.get_slice(":", 0)] = float(part.get_slice(":", 1))
			else:
				for turret: String in left:
					left[turret] = full(turret) * float(part)
	boxes.clear()
	for box: Dictionary in plan.boxes:
		boxes.append([box.at, box.turn, box.rounds, 0, true])
	loading.clear()
	carried = 0
	fired = 0.0
	ran_dry.clear()
	_sent.clear()


func full(turret: String) -> float:
	return float(B17[turret]) if game.hull.title == "b17" else float(B29)


func guns(turret: String) -> int:
	return 1 if game.hull.turrets[turret].get("hand", false) else 2


func share(turret: String) -> float:
	return clampf(left.get(turret, 0.0) / full(turret), 0.0, 1.0) if limited else 1.0


func dry(turret: String) -> bool:
	return limited and left.get(turret, 1.0) <= 0.0


func low(turret: String) -> bool:
	return limited and share(turret) < LOW


## Whether nothing at this seat fires any more.
func seat_dry(station: String) -> bool:
	var turrets: Array = game.hull.stations[station].get("turrets", []) if game.hull.stations.has(station) else []
	return not turrets.is_empty() and turrets.all(dry)


## How many rounds still fit, in all its guns together.
func room(turret: String) -> float:
	return (full(turret) - left[turret]) * guns(turret)


func title(turret: String) -> String:
	if plan.feeds.has(turret):
		return plan.feeds[turret].name
	return str(game.hull.turrets[turret].get("name", turret))


## The box in somebody's hands, or -1.
func held(id: int) -> int:
	for i in boxes.size():
		if boxes[i][3] == id:
			return i
	return -1


func holds(id: int) -> bool:
	return held(id) >= 0


## Rounds that are not in a gun yet.
func spare() -> int:
	var out := 0
	for box in boxes:
		out += int(box[2])
	return out


func pack() -> Array:
	return [limited, left, boxes, loading, carried, fired]


func apply(data: Array) -> void:
	_look_at_plane()
	limited = data[0]
	left = data[1]
	boxes.assign(data[2])
	loading = data[3]
	carried = data[4]
	fired = data[5]


# --- the host's side ---------------------------------------------------------

## A turret has just fired this long.
func spend(turret: String, seconds: float) -> void:
	if not limited or not Net.is_host() or left.get(turret, 0.0) <= 0.0:
		return
	var out := minf(seconds * A_SECOND, left[turret])
	left[turret] -= out
	fired += out * guns(turret)
	if left[turret] <= 0.0:
		ran_dry[turret] = ran_dry.get(turret, 0) + 1
		_tell(GONE_DRY, turret)


func _tell(what: int, turret := "", who := 0) -> void:
	news.rpc(pack(), what, turret, who)


func _physics_process(delta: float) -> void:
	if not game._aboard:
		return
	_look_at_plane()
	if not limited or not Net.is_host():
		return
	for i in boxes.size():
		var id: int = boxes[i][3]
		if id == 0:
			continue
		if not game.crew.has(id):      # they left the game, and the box stays where they stood
			boxes[i][3] = 0
			if _feet.has(id):
				boxes[i][0] = _feet[id] + Vector3(0, AmmoPlan.TALL * 0.5, 0)
			_feet.erase(id)
			_tell(DOWN)
			continue
		if game.crew[id].falling:      # out of the plane, and the box with them
			boxes[i][2] = 0
			boxes[i][3] = 0
			_tell(DOWN)
			continue
		_feet[id] = game.crew[id].shown_position()
		if game.crew[id].seated or game.wounds.down(id) or game.wounds.helping.has(id):
			set_down(id)
	for id: int in loading.keys():
		var turret: String = loading[id][0]
		if not holds(id) or not at_feed(id, turret, 0.3) or room(turret) < 1.0:
			loading.erase(id)
			_tell(BEGUN)
			continue
		loading[id][1] += delta
		if loading[id][1] >= LOADING:
			_put_in(id, turret)
	_send += delta
	if _send >= EVERY and Net.is_online():
		_send = 0.0
		var data := PackedFloat32Array()
		for turret: String in left:
			data.append(left[turret])
		if data != _sent:
			_sent = data
			counts.rpc(data)


func _put_in(id: int, turret: String) -> void:
	var box: Array = boxes[held(id)]
	var many := minf(box[2], room(turret))
	left[turret] += many / guns(turret)
	box[2] -= ceili(many)
	loading.erase(id)
	if box[2] <= 10:
		box[2] = 0
		box[3] = 0
	carried += 1
	_tell(LOADED, turret, id)


## Whether somebody stands where these guns are fed.
func at_feed(id: int, turret: String, slack := 0.0) -> bool:
	if not plan.feeds.has(turret) or not game.crew.has(id) or game.crew[id].seated:
		return false
	return _close(game.crew[id].shown_position(), plan.feeds[turret].stand, slack)


func _close(at: Vector3, there: Vector3, slack: float) -> bool:
	return game.hull.is_crawl(at) == game.hull.is_crawl(there) and game.hull.level(at) == game.hull.level(there) \
		and Vector2(at.x - there.x, at.z - there.z).length() < REACH + slack


func near_box(id: int, which: int, slack := 0.0) -> bool:
	return game.crew.has(id) and not game.crew[id].seated and _close(game.crew[id].shown_position(), _foot(which), slack)


## The floor under a box. In the crawlway everything counts as crawling.
func _foot(which: int) -> Vector3:
	return plan.boxes[which].stand if boxes[which][4] else boxes[which][0] - Vector3(0, AmmoPlan.TALL * 0.5 - 0.02, 0)


func take(id: int, which: int) -> bool:
	if not limited or which < 0 or which >= boxes.size() or boxes[which][3] != 0 or boxes[which][2] <= 0 or holds(id) \
			or game.fires.held.has(id) or game.wounds.down(id) or not near_box(id, which, 0.4):
		return false
	boxes[which][3] = id
	boxes[which][4] = false
	_tell(TAKEN, "", id)
	return true


## On the floor where they stand, a little ahead if there is room.
func set_down(id: int) -> void:
	var which := held(id)
	if which < 0:
		return
	loading.erase(id)
	var member: CrewMember = game.crew[id]
	var at: Vector3 = game.hull.stations[member.station].exit if member.seated else member.shown_position()
	var way := Basis(Vector3.UP, member.look_yaw)
	var out := at
	if not member.seated and not game.hull.is_crawl(at):
		var space := member.get_world_3d().direct_space_state
		for far: float in [0.45, 0.25]:
			var there := at - way.z * far
			var over := there + Vector3(0, 0.5, 0)
			var floor_at := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 1.0, 1))
			var clear_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.12, 0), there - way.z * 0.12 + Vector3(0, 0.12, 0), 1)).is_empty()
			if clear_ and floor_at and absf(floor_at.position.y - at.y) < 0.06:
				out = floor_at.position
				break
	boxes[which][0] = Vector3(out.x, out.y + AmmoPlan.TALL * 0.5, out.z)
	boxes[which][1] = member.look_yaw
	boxes[which][3] = 0
	_tell(DOWN, "", id)


func begin_loading(id: int, turret: String) -> bool:
	if not limited or not holds(id) or loading.has(id) or not at_feed(id, turret, 0.3) or room(turret) < 20.0 or game.wounds.down(id):
		return false
	loading[id] = [turret, 0.0]
	_tell(BEGUN, turret, id)
	return true


## The ground crew fills everything up.
func refill() -> void:
	clear()
	_tell(FILLED)


enum { TAKE, PUT, LOAD }

## what: TAKE with the number of a box, PUT, or LOAD with a turret.
@rpc("any_peer", "call_local", "reliable")
func ask(what: int, which: int, turret: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if not Net.is_host() or not game.crew.has(sender) or not limited:
			return
		_do(sender, what, which, turret))


func _do(id: int, what: int, which: int, turret: String) -> void:
	match what:
		TAKE: take(id, which)
		PUT: set_down(id)
		LOAD: begin_loading(id, turret)


# --- messages from the host --------------------------------------------------

@rpc("authority", "call_local", "reliable")
func news(state: Array, what: int, turret: String, who: int) -> void:
	if Net.is_host():
		_announce(what, turret, who)
	else:
		Net.receive(true, func() -> void:
			apply(state)
			_announce(what, turret, who))


@rpc("authority", "reliable")
func catch_up(state: Array) -> void:
	Net.receive(true, func() -> void: apply(state))


@rpc("authority", "unreliable")
func counts(data: PackedFloat32Array) -> void:
	Net.receive(false, func() -> void:
		if data.size() != left.size():
			return
		var i := 0
		for turret: String in left:
			left[turret] = data[i]
			i += 1)


func _announce(what: int, turret: String, who: int) -> void:
	if _show:
		_show.happened(what, turret, who)
	if game._hud == null or not limited:
		return
	match what:
		GONE_DRY: game._hud.notice("%s is out of ammunition" % title(turret))
		LOADED: game._hud.notice("%s loaded %s" % ["You" if who == Net.my_id() else str(game.roster.get(who, "A crewmate")), title(turret).to_lower()])
		FILLED: game._hud.notice("The guns are loaded again")


# --- every frame, on every PC --------------------------------------------------

## After fires.gd, which says who carries an extinguisher.
func update(delta: float) -> void:
	_look_at_plane()
	for id: int in game.crew:
		var member: CrewMember = game.crew[id]
		member.burden = limited and holds(id) and not member.seated
		member.carrying = member.carrying or member.burden
	if not Net.is_host():
		for id: int in loading:
			loading[id][1] += delta
	if _show:
		_show.update(delta)


func _text(which: int) -> String:
	return "Ammunition, %d rounds" % boxes[which][2]


## What E could do with a box here, for game.choices().
func choices(mine: CrewMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not limited or plan == null or loading.has(mine.id):
		return out
	var at := mine.shown_position()
	if holds(mine.id):
		for turret: String in plan.feeds:
			var feed: Dictionary = plan.feeds[turret]
			if game.hull.is_crawl(at) != game.hull.is_crawl(feed.stand) or game.hull.level(at) != game.hull.level(feed.stand):
				continue
			var full_ := room(turret) < 20.0
			var away := Vector2(at.x - feed.stand.x, at.z - feed.stand.z).length()
			out.append({"feed": turret, "spot": feed.spot, "name": "%s: %s" % [feed.name, "full" if full_ else "%d left" % ceili(left[turret])], "away": away,
				"near": away < REACH and not full_, "label": "Load %s" % (feed.name as String).to_lower(), "urgent": low(turret)})
		return out
	if game.fires.held.has(mine.id):
		return out
	var wanted := left.keys().any(low)
	var nearest := nearest_box(at)
	for i in boxes.size():
		if boxes[i][3] != 0 or boxes[i][2] <= 0:
			continue
		var foot := _foot(i)
		if game.hull.is_crawl(at) != game.hull.is_crawl(foot) or game.hull.level(at) != game.hull.level(foot):
			continue
		var away := Vector2(at.x - foot.x, at.z - foot.z).length()
		# Of a stack, the one on top.
		if range(boxes.size()).any(func(k: int) -> bool: return k != i and boxes[k][3] == 0 and boxes[k][2] > 0 and boxes[k][0].y > boxes[i][0].y + 0.05 \
				and Vector2(boxes[k][0].x - boxes[i][0].x, boxes[k][0].z - boxes[i][0].z).length() < 0.15):
			continue
		out.append({"box": i, "spot": boxes[i][0], "name": _text(i), "away": away, "near": away < REACH, "label": "Pick up the ammunition, %d rounds" % boxes[i][2],
			"urgent": wanted and i == nearest and away < 12.0})
	return out


## Pressing E on one of those.
func use(what: Dictionary) -> void:
	if what.has("feed"):
		ask.rpc_id(1, LOAD, 0, what.feed)
	else:
		ask.rpc_id(1, TAKE, what.box, "")


func put_down() -> void:
	ask.rpc_id(1, PUT, 0, "")


## The closest box nobody holds, or -1. Behind a doorway counts as further.
func nearest_box(from: Vector3) -> int:
	var best := -1
	var least := INF
	for i in boxes.size():
		if boxes[i][3] != 0 or boxes[i][2] <= 0:
			continue
		var foot := _foot(i)
		var away := from.distance_to(foot) + (0.0 if game.hull.level(from) == game.hull.level(foot) else 4.0) + (0.0 if game.hull.is_crawl(from) == game.hull.is_crawl(foot) else 4.0)
		if away < least:
			least = away
			best = i
	return best


## With a box in my hands: the guns that run low, through the walls.
func marks(mine: CrewMember, camera: Camera3D) -> Array:
	var out := []
	if not limited or mine.seated or not holds(mine.id):
		return out
	var here: Array = choices(mine).map(func(c: Dictionary) -> String: return c.get("feed", ""))
	for turret: String in plan.feeds:
		if low(turret) and not turret in here and not camera.is_position_behind(plan.feeds[turret].spot):
			out.append([camera.unproject_position(plan.feeds[turret].spot), "%s: %d left" % [plan.feeds[turret].name, ceili(left[turret])], false, 0.85])
	return out


## What to tell me at the bottom of the screen, or nothing.
func prompt(mine: CrewMember) -> String:
	if not limited or game.wounds.down(mine.id):
		return ""
	if loading.has(mine.id):
		var bars := clampi(roundi(loading[mine.id][1] / LOADING * 10.0), 0, 10)
		return "Loading %s   %s%s   Stay here" % [title(loading[mine.id][0]).to_lower(), "|".repeat(bars), ".".repeat(10 - bars)]
	if not mine.seated:
		return "" if not holds(mine.id) else "%s   Carry it to a gun that runs low   G sets it down" % _text(held(mine.id))
	var mine_: Array = _mine(mine)
	if mine_.is_empty() or not mine_.all(dry):
		return ""
	if plan.feeds.is_empty():
		var others: Array = game.hull.stations[mine.station].turrets
		return "Out of ammunition, and nobody can reload this turret in the air" + ("   Q picks another one" if others.any(func(t: String) -> bool: return not dry(t)) else "")
	for id: int in game.crew:
		if holds(id):
			return "Out of ammunition! %s has a box in hand" % game.roster.get(id, "A crewmate")
	if nearest_box(mine.shown_position()) < 0:
		return "Out of ammunition, and no spare boxes are left"
	return "Out of ammunition! E to get up and fetch a box, or wait for the ammunition runner"


## The turrets that follow me now, or else those I could have.
func _mine(mine: CrewMember) -> Array:
	var all: Array = game.hull.stations[mine.station].get("turrets", []) if mine.seated else []
	var now := all.filter(func(t: String) -> bool: return game.combat.aims.get(t, "") == mine.station)
	return now if now else all


## For the line at the bottom: what is left in the guns I have.
func count_line(mine: CrewMember) -> String:
	if not limited:
		return ""
	var all := _mine(mine)
	var out: Array[String] = []
	for turret: String in all:
		out.append(("%s %s" % [title(turret).trim_suffix(" turret").to_lower(), _rounds(turret)]) if all.size() > 1 else _rounds(turret))
	return "    rounds a gun: " + ", ".join(out) if out else ""


func _rounds(turret: String) -> String:
	return str(ceili(left[turret])) if left[turret] > 0.0 else "none"


## Every gun that needs a box, for whoever could bring one.
func alarm(mine: CrewMember) -> String:
	if not limited or plan == null or plan.feeds.is_empty() or mine.station == "pilot":
		return ""
	var out: Array[String] = []
	for turret: String in left:
		if low(turret):
			out.append("%s: %s" % [title(turret), "no rounds" if dry(turret) else "%d rounds a gun" % ceili(left[turret])])
	if out.is_empty() and not holds(mine.id):
		return ""
	for id: int in game.crew:
		if id != mine.id and holds(id):
			out.append("%s carries ammunition" % game.roster.get(id, "A crewmate"))
	var many := boxes.filter(func(b: Array) -> bool: return b[2] > 0).size()
	out.append("Spare ammunition: %s" % ("%d boxes" % many if many != 1 else "1 box") if many else "No spare ammunition left")
	return "\n".join(out) + "\n"
