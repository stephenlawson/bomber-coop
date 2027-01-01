class_name Radio
extends Node
## The radio operator's work, the same in both planes. Three things, and only the
## operator hears any of it:
##
## - The enemy's fighter controller talks to the next wave while it forms up. Tune in,
##   copy the message, and pass it on: how many, and from where. A crew that was
##   warned looks the right way and is quicker on the trigger.
## - Two times per mission our own fighters can be called with a few letters of Morse.
## - Over the target a radar lays the guns. A jammer on its frequency spoils their
##   aim, but the radar keeps changing it.
##
## The host decides what is on the air and what comes of it. Tuning, copying and
## keying happen on the operator's own PC, so none of it waits for the network.
## radio_set.gd draws the set, and Combat flies the fighters on both sides.

enum { NONE, COMING, HERE }                # our fighters
enum { RECEIVER, JAMMER }

const SEAT := "radio"
const NEAR := 0.018            # how close the needle must be, as a part of the dial
const FAINT := 0.075           # and to hear that there is something
const COPY := 2.8              # seconds of clear reception for the whole message
const ESCORT_AT := 0.72
const RADAR_EARLY := 2400.0    # the radar sees us this much further than its guns reach
const JAM_NEAR := 0.032
const CALLS := 2
const COMES := 9.0             # seconds until they are in sight
const STAYS := 60.0
const REGAIN := 240.0          # in free flight, which has no end, another call after this long
const DASH := 0.23             # a key held longer than this is a dash
const ALERT := 12.0            # how long a warning keeps the gunners sharp once they come
const CODES := ["KDR", "WGN", "FLU", "RDX", "GUN", "NKR", "DAW", "UFN"]
const MORSE := {"A": ".-", "B": "-...", "D": "-..", "F": "..-.", "G": "--.", "K": "-.-", "L": ".-..", "N": "-.", "R": ".-.", "U": "..-", "W": ".--", "X": "-..-"}

var game: Node
# What the host decides, the same on every PC.
var wave: Dictionary = {}      # number, at (on the dial), many, from (as in Fighter.SLOTS)
var due := -1.0                # seconds until it comes in, or below 0 while it is still forming up
var told := false              # the crew knows
var calls := CALLS
var escort := NONE
var code: String = CODES[0]
var jammed := false
# Only on the host.
var warnings := 0
var called := 0
var escort_kills := 0
var jam_seconds := 0.0
var alert := 0.0               # seconds a warned crew stays sharp

var _jam := 0.0                # how well the radar is jammed right now
var _level := 0.0              # and what the operator last reported
var _level_for := 0.0
var _left := 0.0
var _regain := 0.0
var _count := 0

# The operator's own set.
var listening := true          # headset on, eyes on the dials
var which := RECEIVER
var dials: Array[float] = [0.30, 0.50]
var copied := 0.0              # how much of the message, 0 to 1
var keyed := ""                # what was tapped so far, in dots and dashes
var key_down := false
var note := ""                 # the last thing worth a line on the pad
var view: RadioSet

var _copying := 0
var _key_for := 0.0
var _note_for := 0.0
var _send := 0.0
var _clock := randf() * 500.0
var _hop := 0.0
var _hops := 0.0
var _hop_in := 0.0
var _speakers: Dictionary = {}

var _mind_wave := 0            # the AI operator: which wave it works on
var _mind_wait := 0.0
var _mind_jam := 0.0
var _mind_call := 0.0


func clear() -> void:
	wave = {}
	due = -1.0
	told = false
	calls = CALLS
	escort = NONE
	jammed = false
	warnings = 0
	called = 0
	escort_kills = 0
	jam_seconds = 0.0
	alert = 0.0
	_jam = 0.0
	_level = 0.0
	_left = 0.0
	copied = 0.0
	keyed = ""
	note = ""
	_mind_wave = 0
	_mind_jam = 0.0
	_mind_call = 0.0


## Fresh for another flight, but the report covers them all.
func next_flight() -> void:
	var kept := [warnings, called, escort_kills, jam_seconds]
	clear()
	warnings = kept[0]
	called = kept[1]
	escort_kills = kept[2]
	jam_seconds = kept[3]


func pack() -> Array:
	return [wave, due, told, calls, escort, code, jammed]


func apply(data: Array) -> void:
	var before := [escort, jammed, told]
	wave = data[0]
	due = data[1]
	told = data[2]
	calls = data[3]
	escort = data[4]
	code = data[5]
	jammed = data[6]
	_news(before)


func _share(before: Array) -> void:
	_news(before)
	if Net.is_online():
		changed.rpc(pack())


@rpc("authority", "reliable")
func changed(data: Array) -> void:
	Net.receive(true, func() -> void: apply(data))


## What everybody aboard notices.
func _news(before: Array) -> void:
	if escort != before[0]:
		keyed = ""
		if escort == HERE and game._hud:
			game._hud.notice("Our fighters are here")
		elif escort == NONE and before[0] == HERE and game._hud:
			game._hud.notice("Our fighters turn for home")


func _state() -> Array:
	return [escort, jammed, told]


## "7 fighters forming up, 3 o'clock high"
func message() -> String:
	if wave.is_empty():
		return ""
	var out := "%d fighter%s " % [wave.many, "" if wave.many == 1 else "s"]
	if due < 0.0:
		return out + "forming up, " + Combat.bearing(wave.from)
	return out + "coming in, %s" % Combat.bearing(wave.from) + (", in %d seconds" % (roundi(due / 5.0) * 5) if due > 7.0 else ", any moment")


## Where a crew that was warned looks, as in Fighter.SLOTS, or zero.
func expected() -> Vector3:
	return wave.from if told and not wave.is_empty() else Vector3.ZERO


## Whether their radar is on the air.
func radar_on() -> bool:
	var s: FlightState = game.flight.shown
	if not game.flak.on or not game.mission.on or game.mission.step == Mission.OVER or s.ground != FlightState.FLYING or s.altitude < Flak.LOWEST:
		return false
	if Land.guns_distance(s) > Flak.REACH + RADAR_EARLY:
		return false
	for i in Land.guns.size():
		if Vector2(s.x, s.z).distance_to(Land.guns[i]) < Flak.REACH + RADAR_EARLY + 1500.0 and not game.flak.silenced(i):
			return true
	return false


## What the flak feels of it, 0 to 1. Only on the host.
func jamming() -> float:
	return _jam


func may_call() -> bool:
	return calls > 0 and escort == NONE and game.mission.fighters_may_come()


# --- the host's side -------------------------------------------------------

## The next wave gets its orders.
func wave_forms(many: int, from: Vector3) -> void:
	_count += 1
	# Anywhere on the dial but near our own fighters.
	var at := randf_range(0.06, 0.62) if randf() < 0.78 else randf_range(0.82, 0.95)
	var before := _state()
	wave = {"number": _count, "at": at, "many": many, "from": from}
	due = -1.0
	told = false
	_share(before)


func wave_ordered(seconds: float) -> void:
	due = maxf(seconds, 0.1)
	_share(_state())


## It is in sight now, or was called off.
func wave_gone(launched: bool) -> void:
	if wave.is_empty():
		return
	if told and launched:
		alert = ALERT
	wave = {}
	due = -1.0
	told = false
	_share(_state())


func _operator() -> int:
	var id: int = game.seats.get(SEAT, 0)
	return id if id != 0 and game.crew.has(id) and not game.wounds.down(id) else 0


@rpc("any_peer", "call_local", "reliable")
func ask_tell(number: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and sender == _operator() and wave.get("number", 0) == number:
			tell(sender))


func tell(id: int) -> void:
	if told or wave.is_empty():
		return
	told = true
	warnings += 1
	game.ai._say(id, message())
	_share(_state())


@rpc("any_peer", "call_local", "reliable")
func ask_escort(letters: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(true, func() -> void:
		if Net.is_host() and sender == _operator() and letters == code:
			call_escort(sender))


func call_escort(id: int) -> void:
	if not may_call():
		return
	var before := _state()
	calls -= 1
	called += 1
	escort = COMING
	_left = COMES
	code = CODES.filter(func(c: String) -> bool: return c != code).pick_random()
	game.ai._say(id, "Our fighters answer. They are on their way")
	_share(before)


## The operator's PC says how well the jammer sits on the radar, several times a second.
@rpc("any_peer", "call_local", "unreliable")
func jam(level: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	Net.receive(false, func() -> void:
		if Net.is_host() and sender == _operator():
			_jam_with(level))


func _jam_with(level: float) -> void:
	_level = clampf(level, 0.0, 1.0) if is_finite(level) else 0.0
	_level_for = 0.6


func _physics_process(delta: float) -> void:
	if not game._aboard:
		return
	if due > 0.0:
		due = maxf(due - delta, 0.1)
	if not Net.is_host():
		return
	alert -= delta
	_operate(delta)
	_level_for -= delta
	var on := radar_on()
	_jam = move_toward(_jam, _level if _level_for > 0.0 and on else 0.0, delta * 0.9)
	jam_seconds += delta * _jam
	if jammed != (_jam > (0.35 if jammed else 0.55)):
		var before := _state()
		jammed = not jammed
		_share(before)
	_lead_escort(delta)


func _lead_escort(delta: float) -> void:
	if escort != NONE:
		_left -= delta
		if escort == HERE and not game.mission.fighters_may_come():
			_left = 0.0        # they stay clear of the flak, and of our own field
		if _left <= 0.0:
			var before := _state()
			if escort == COMING:
				escort = HERE
				_left = STAYS
				game.combat.send_escort()
			else:
				escort = NONE
				game.combat.recall_escort()
			_share(before)
	elif calls < CALLS and not game.mission.on:
		_regain += delta
		if _regain > REGAIN:
			_regain = 0.0
			calls += 1
			_share(_state())


# --- an AI operator --------------------------------------------------------

func _operate(delta: float) -> void:
	var id := _operator()
	if not CrewAI.is_ai(id) or not game.ai.minds.has(id) or game.wounds.helping.has(id):
		_mind_wave = 0
		_mind_jam = 0.0
		return
	var skill: float = game.ai.minds[id].gunner.skill
	if not wave.is_empty() and not told:
		if _mind_wave != wave.number:
			_mind_wave = wave.number
			# Some they never find in all that noise.
			_mind_wait = lerpf(17.0, 6.0, skill) * randf_range(0.7, 1.4) if randf() < lerpf(0.45, 0.95, skill) else INF
		_mind_wait -= delta
		if _mind_wait <= 0.0:
			tell(id)
	if radar_on():
		_mind_jam += delta
		if _mind_jam > lerpf(12.0, 4.0, skill):
			# Loses it now and then when it hops.
			_jam_with(clampf(lerpf(0.25, 0.75, skill) + 0.30 * sin(_mind_jam * 0.55) + 0.15 * sin(_mind_jam * 1.7), 0.0, 1.0))
	else:
		_mind_jam = 0.0
	# Not at the first sight of trouble, and one call is kept for the way home.
	var keep := 1 if game.mission.on and game.mission.step < Mission.HOMEWARD else 0
	if calls > keep and may_call() and _in_trouble():
		_mind_call += delta
		if _mind_call > lerpf(15.0, 7.0, skill):
			_mind_call = 0.0
			call_escort(id)
	else:
		_mind_call = 0.0


func _in_trouble() -> bool:
	var close := 0
	for f: Fighter in game.combat.fighters.values():
		close += int(f.phase in [Fighter.FORM, Fighter.RUN, Fighter.BREAK, Fighter.UNDER] and f.at.length() < 1800.0)
	var hurt := 0
	for id: int in game.crew:
		hurt += int(game.wounds.down(id) or game.wounds.of(id).bleed > 0.0)
	return close >= 5 or close >= 3 and (hurt > 0 or game.combat.engines[0] * game.combat.engines[1] * game.combat.engines[2] * game.combat.engines[3] < 0.3)


# --- the operator's own set ------------------------------------------------

## Whether I sit there, awake.
func mine() -> bool:
	var me: CrewMember = game.me()
	return me != null and me.station == SEAT and not game.wounds.down(me.id)


## Whether my mouse and keys go to the set.
func open() -> bool:
	return listening and mine() and not game.sidearm.drawn and not game._report_open


func set_listening(yes: bool) -> void:
	listening = yes
	press(false)
	var me: CrewMember = game.me()
	if yes and me:
		me.look_yaw = game.hull.stations[SEAT].get("face", 0.0)
		me.look_pitch = -0.20


func switch_set() -> void:
	which = JAMMER if which == RECEIVER else RECEIVER
	press(false)
	_play_once(GunSound.click(0))


## Turns the dial in use.
func turn(by: float) -> void:
	dials[which] = clampf(dials[which] + by, 0.0, 1.0)


static func clear_at(off: float, near: float) -> float:
	return exp(-pow(off / near, 2.0))


## How strong the enemy controller comes in: 0 to 1, and very little from further off.
func strength() -> float:
	if which == JAMMER:
		return 0.40 * clear_at(dials[JAMMER] - radar_at(), FAINT) + 0.60 * clear_at(dials[JAMMER] - radar_at(), JAM_NEAR) if radar_on() else 0.0
	if wave.is_empty():
		return 0.0
	var off: float = dials[RECEIVER] - wave.at
	return 0.40 * clear_at(off, FAINT) + 0.60 * clear_at(off, NEAR)


## Where on the jammer's dial the radar is now. Only the operator's PC needs to know.
func radar_at() -> float:
	return clampf(0.5 + 0.21 * sin(_clock * 0.13) + 0.10 * sin(_clock * 0.31 + 1.0) + _hop, 0.04, 0.96)


func on_escort_mark() -> bool:
	return which == RECEIVER and absf(dials[RECEIVER] - ESCORT_AT) < NEAR


## The whole call in dots and dashes, and where each letter starts.
func to_key() -> String:
	var out := ""
	for letter in code:
		out += MORSE[letter]
	return out


## The Morse key goes down or up.
func press(down: bool) -> void:
	if down == key_down:
		return
	key_down = down
	if down:
		_key_for = 0.0
		return
	if not open():
		return
	if not on_escort_mark():
		_write("Tune to the ESCORT mark first" if which == RECEIVER else "The key is on the receiver's side (Q)")
		return
	if not may_call():
		_write("They are coming" if escort != NONE else ("No calls left" if calls <= 0 else "They won't come here"))
		return
	keyed += "." if _key_for < DASH else "-"
	if not to_key().begins_with(keyed):
		# Back to the start of the letter.
		var start := 0
		for letter in code:
			if start + MORSE[letter].length() >= keyed.length():
				break
			start += MORSE[letter].length()
		_write("Slip of the hand. Again from %s" % code[_letter_at(start)])
		keyed = keyed.left(start)
	elif keyed == to_key():
		ask_escort.rpc_id(1, code)
		_write("Sent")


func _letter_at(element: int) -> int:
	var start := 0
	for i in code.length():
		start += MORSE[code[i]].length()
		if element < start:
			return i
	return 0


func _write(text: String) -> void:
	note = text
	_note_for = 4.0


## T passes on what was copied.
func pass_on() -> void:
	if mine() and not wave.is_empty() and copied >= 1.0 and not told:
		ask_tell.rpc_id(1, wave.number)


## Every frame, on every PC.
func update(delta: float) -> void:
	_clock += delta
	_hop_in -= delta
	if _hop_in <= 0.0:
		_hop_in = randf_range(7.0, 12.0)
		_hops = randf_range(-0.20, 0.20)
	_hop = move_toward(_hop, _hops, delta * 0.22)
	_note_for -= delta
	if _note_for <= 0.0:
		note = ""
	if _copying != wave.get("number", 0):
		_copying = wave.get("number", 0)
		copied = 0.0
	var working := open()
	if key_down:
		_key_for += delta
		if not working:
			key_down = false
	if working:
		if which == RECEIVER and not wave.is_empty() and clear_at(dials[RECEIVER] - wave.at, NEAR) > 0.40:
			copied = minf(copied + delta / COPY, 1.0)
		_send += delta
		if which == JAMMER and _send > 0.12:
			_send = 0.0
			if radar_on():
				jam.rpc_id(1, clear_at(dials[JAMMER] - radar_at(), JAM_NEAR))
	if view:
		view.visible = working
		if working:
			view.show_state(self, delta)
	_listen(working)


# --- what is in the headset ------------------------------------------------

func _listen(working: bool) -> void:
	if DisplayServer.get_name() == "headless" or not working and _speakers.is_empty():
		return
	var s := strength() if working else 0.0
	var voice := which == RECEIVER
	_hear("hiss", RadioSound.hiss, 0.16 * (1.0 - 0.75 * s) if working else 0.0)
	_hear("voice", RadioSound.voice, 0.55 * s * s if voice else 0.0)
	_hear("whistle", RadioSound.whistle, 0.10 * s * (1.0 - s) * 4.0 if voice else 0.0)
	_hear("radar", RadioSound.radar, 0.42 * s * s if not voice else 0.0)
	_hear("tone", RadioSound.tone, 0.30 if working and key_down else 0.0)


func _hear(what: String, make: Callable, loud: float) -> void:
	if not _speakers.has(what):
		if loud <= 0.0:
			return
		var speaker := AudioStreamPlayer.new()
		speaker.stream = make.call()
		speaker.bus = "Radio"
		add_child(speaker)
		_speakers[what] = speaker
	var player: AudioStreamPlayer = _speakers[what]
	player.volume_db = linear_to_db(maxf(loud, 0.0001))
	if loud > 0.0 and not player.playing:
		player.play()
	elif loud <= 0.0 and player.playing:
		player.stop()


func _play_once(stream: AudioStream) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var speaker := AudioStreamPlayer.new()
	speaker.stream = stream
	speaker.bus = "Radio"
	speaker.volume_db = -8.0
	add_child(speaker)
	speaker.finished.connect(speaker.queue_free)
	speaker.play()


# --- lines for the others --------------------------------------------------

func help() -> String:
	return "F put the headset on   E leave seat"


func report() -> String:
	var out: Array[String] = []
	if warnings > 0:
		out.append("%d warning%s" % [warnings, "" if warnings == 1 else "s"])
	if jam_seconds >= 1.0:
		out.append("radar jammed %d s" % roundi(jam_seconds))
	if called > 0:
		out.append("escort called %s, %d shot down" % ["once" if called == 1 else "twice" if called == 2 else "%d times" % called, escort_kills])
	return ", ".join(out) if out else "silent"
