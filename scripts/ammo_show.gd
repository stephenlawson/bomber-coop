class_name AmmoShow
extends Node3D
## Everything you see and hear of ammo.gd: the boxes on the floor or in somebody's
## hands, the belts of the guns nobody works, and the clatter of loading.

const HELD := Vector3(0.0, -0.400, -0.520)     # before my own eyes

var ammo: Ammo
var _boxes: Array[Node3D] = []
var _plane: Hull
var _hands: Node3D
var _hands_up := 0.0
var _rattle: Dictionary = {}   # who loads -> seconds until the next sound
var _was_dry := false
var _click := AudioStreamPlayer.new()


func _ready() -> void:
	_click.stream = GunSound.click(0)
	_click.volume_db = -6.0
	_click.bus = "Battle"
	add_child(_click)


func _fit_plane() -> void:
	_plane = ammo.game.hull
	for box in _boxes:
		box.queue_free()
	_boxes.clear()
	for i in ammo.boxes.size():
		var box := Models.make("ammo_case")
		add_child(box)
		_boxes.append(box)


func update(delta: float) -> void:
	var game: Node = ammo.game
	if _plane != game.hull or _boxes.size() != ammo.boxes.size():
		_fit_plane()
	for i in _boxes.size():
		var box: Array = ammo.boxes[i]
		var belt: bool = ammo.plan.boxes[i].belt and box[4]
		_boxes[i].visible = box[3] == 0 and box[2] > 0 and not belt
		_boxes[i].transform = Transform3D(Basis(Vector3.UP, box[1]), box[0])
		if ammo.plan.boxes[i].belt:
			game.hull.show_cheek_belt(ammo.plan.boxes[i].at.x > 0.0, belt)
	_show_hands(delta)
	_hear_loading(delta)
	# A dead click when the trigger finds nothing to fire.
	var mine: CrewMember = game.me()
	var dry: bool = mine != null and mine.seated and mine.firing and ammo.seat_dry(mine.station)
	if dry and not _was_dry:
		_click.play()
	_was_dry = dry


func happened(what: int, turret: String, who: int) -> void:
	var game: Node = ammo.game
	if not game.crew.has(who):
		return
	var at: Vector3 = game.crew[who].shown_position() + Vector3(0, 0.6, 0)
	match what:
		Ammo.TAKEN: _play(GunSound.click(1), at, -4.0, 0.62)
		Ammo.DOWN: _play(GunSound.body(), at, 0.0, 1.25)
		Ammo.LOADED: _play(GunSound.click(2), ammo.plan.feeds[turret].spot, 0.0, 0.75)


func _play(stream: AudioStream, at: Vector3, loud: float, pitch: float) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.volume_db = loud
	voice.pitch_scale = pitch * randf_range(0.94, 1.06)
	voice.unit_size = 2.5
	voice.bus = "Battle"
	voice.position = at
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()


## The belt runs link by link into its can.
func _hear_loading(delta: float) -> void:
	for id: int in _rattle.keys():
		if not ammo.loading.has(id):
			_rattle.erase(id)
	for id: int in ammo.loading:
		_rattle[id] = _rattle.get(id, 0.25) - delta
		if _rattle[id] <= 0.0:
			_rattle[id] = randf_range(0.10, 0.24)
			_play(GunSound.click(1), ammo.plan.feeds[ammo.loading[id][0]].spot, -13.0, randf_range(1.1, 1.7))


func _show_hands(delta: float) -> void:
	var game: Node = ammo.game
	var mine: CrewMember = game.me()
	var up: bool = mine != null and mine.burden and not game.wounds.busy() and not mine.down
	if up and _hands == null:
		_hands = Models.make("ammo_case")
		for part: GeometryInstance3D in _hands.find_children("*", "GeometryInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game._camera.add_child(_hands)
	if _hands == null:
		return
	_hands_up = move_toward(_hands_up, 1.0 if up else 0.0, delta * 2.6)
	if _hands_up <= 0.0 and not up:
		_hands.queue_free()
		_hands = null
		return
	# Heavy: it swings with every step, and dips towards the gun while its rounds go in.
	var t := Net.now()
	var walk := clampf(mine.velocity.length() / 1.3, 0.0, 1.0) if mine else 0.0
	var loads: bool = mine != null and ammo.loading.has(mine.id)
	_hands.position = HELD + Vector3(sin(t * 4.0) * 0.012, absf(sin(t * 4.0)) * -0.018, 0.0) * walk + Vector3(0, -0.5 * (1.0 - smoothstep(0.0, 1.0, _hands_up)), 0) \
		+ (Vector3(sin(t * 9.0) * 0.004, 0.05, -0.05) if loads else Vector3.ZERO)
	# Level, however far I look down: it hangs from the arms, not from the eyes.
	var pitch := clampf(mine.look_pitch, -0.9, 0.5) if mine else 0.0
	_hands.rotation = Vector3(-pitch * 0.55 + (-0.35 if loads else 0.0), 0.0, sin(t * 4.0) * 0.02 * walk)
	_hands.basis = _hands.basis * Basis(Vector3.UP, -PI * 0.5)
