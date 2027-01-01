class_name Escort
extends Fighter
## One of our own fighters, called by the radio operator. It flies and is sent over
## the network just like an enemy one, but hunts them instead of the bomber. When it
## has nobody to hunt it weaves above us.

const FIRST_NUMBER := 9000     # so nobody mixes them up
const FAST := 196.0
const GUNS_FROM := 480.0
const CLOSE := 620.0
const BITE := 46.0             # health per second an enemy loses in front of its guns
const FRIGHT := 0.35           # and how likely it is to give up, per second
## Where they fly while it is quiet, as in SLOTS.
const POSTS := [Vector3(-260.0, 130.0, -120.0), Vector3(280.0, 150.0, 40.0), Vector3(40.0, 210.0, 260.0), Vector3(-120.0, 190.0, 300.0)]

var prey: Fighter              # only on the host


func _make_model() -> Node3D:
	return Mustang.make()


func _propellers() -> Array[Vector4]:
	return [Vector4(0.0, 0.0, -3.05, 3.4)]


func next_round() -> Array:
	var out := super()
	out[2] = Shots.OURS
	return out


## picks: how many others already go after each enemy.
func choose(enemies: Array, picks: Dictionary) -> void:
	if prey and is_instance_valid(prey) and prey.phase in [FORM, RUN, BREAK, UNDER] and clock < 14.0:
		return
	if prey and is_instance_valid(prey):
		picks[prey.number] = picks.get(prey.number, 1) - 1
	prey = null
	clock = 0.0
	var least := 3200.0
	for f: Fighter in enemies:
		if f.phase in [FORM, RUN, BREAK, UNDER]:
			# Whoever is attacking first, and near.
			var cost: float = at.distance_to(f.at) - (500.0 if f.phase in [RUN, UNDER] else 0.0) + 700.0 * picks.get(f.number, 0)
			if cost < least:
				least = cost
				prey = f
	if prey:
		picks[prey.number] = picks.get(prey.number, 0) + 1


func fly(delta: float, bomber_speed: Vector3, nose: Basis, altitude: float) -> void:
	_start_step(delta, bomber_speed)
	firing = false
	var want: Vector3
	var fast := FAST
	var pull := 5.0
	if phase == LEAVE:
		want = course(Vector3(at.x, absf(at.x) * 0.05, at.z), _speed, bomber_speed)
		gone = at.length() > 3200.0 or clock > 18.0
	elif prey and is_instance_valid(prey) and prey.phase in [FORM, RUN, BREAK, UNDER]:
		phase = RUN
		pull = 7.0
		var way := prey.at - at
		var far := way.length()
		var ahead := prey.travel - bomber_speed
		# Cut the corner to where it will be, a little behind it, then point the guns.
		var guns := course(way + ahead * far / BULLET, _speed + BULLET, bomber_speed)
		var goal := way + ahead * minf(far / 260.0, 5.0) - prey.travel.normalized() * minf(far * 0.12, 120.0)
		want = guns if far < CLOSE else course(goal, _speed, bomber_speed)
		fast = FAST if far > 260.0 else prey.travel.length() + 8.0
		firing = far < GUNS_FROM and travel.normalized().angle_to(guns) < deg_to_rad(4.5) and fmod(clock, 1.5) < 1.2
	else:
		phase = FORM
		var post: Vector3 = nose * (POSTS[number % POSTS.size()] as Vector3) + Vector3(sin(clock * 0.5 + number) * 70.0, sin(clock * 0.33) * 20.0, 0.0)
		var gap := post - at
		fast = clampf(bomber_speed.length() + gap.dot(bomber_speed.normalized()) * 0.12, 95.0, FAST)
		want = (bomber_speed + gap.limit_length(400.0) * 0.12).normalized() if gap.length() < 700.0 else course(gap, _speed, bomber_speed)
	# Never through the bomber.
	var speed := travel - bomber_speed
	var soon := at + speed * clampf(-at.dot(speed) / maxf(speed.length_squared(), 1.0), 0.0, 2.5)
	if soon.length() < 75.0:
		want = (want + (soon.normalized() if soon.length() > 5.0 else Vector3.UP) * 0.9 + Vector3.UP * 0.4).normalized()
		firing = false
	_steer(delta, want, pull, fast, altitude)
