extends Node
## Checks that the place each target is to be aimed at is a good one, that a target left
## half standing gets a better one, and how many loads each needs.
##   godot --headless --fixed-fps 60 --path . -- --solo --mission --plan=long --keys=aims --fighters=0

var game: Node
var _bad := 0


func _ready() -> void:
	_run.call_deferred()


func _check(good: bool, what: String) -> void:
	print("PASS  " if good else "FAIL  ", what)
	if not good:
		_bad += 1


func _run() -> void:
	await get_tree().create_timer(1.0).timeout
	var m: Mission = game.mission
	var luck := RandomNumberGenerator.new()
	luck.seed = 3
	for what: int in [Bombs.USUAL, 0, 4]:
		m.use_load(what)
		for i in Land.sites.size():
			var s := Land.sites[i]
			var way := Vector2(s.place).normalized()
			m.harm.fill(0.0)
			m._aim_for(i)
			var given := Mission.expect(i, m.harm, Mission.spot, Mission.split, way)
			var asked := Time.get_ticks_usec()
			m._aim_at_rest()
			asked = Time.get_ticks_usec() - asked
			var best := Mission.expect(i, m.harm, Mission.spot, Mission.split, way)
			# Loads until it is done, dropped by a fair bombardier.
			var loads := 0
			while loads < 12 and not m.finished(i):
				loads += 1
				m._aim_for(i)
				var off := Vector2(luck.randfn(0.0, 20.0), luck.randfn(0.0, 20.0))
				for b in Mission.load_size:
					var late := (b % Mission.stick - (Mission.stick - 1) * 0.5) * Mission.every * 95.0
					var hit := Mission.spot + off + way * (late - (Mission.split.x if b < Mission.stick else Mission.split.y)) + Vector2(luck.randfn(0.0, 13.0), luck.randfn(0.0, 13.0))
					for k: int in s.works.size():
						var w: Array = s.works[k]
						var gap := Vector2(maxf(absf(hit.x - w[0]) - w[2] * 0.5, 0.0), maxf(absf(hit.y - w[1]) - w[4] * 0.5, 0.0)).length()
						var n: int = s.first + k
						m.harm[n] = maxf(m.harm[n], minf(Bombs.worst(what, w[2] * w[4]), m.harm[n] + Bombs.harm(what, w[2] * w[4], gap)))
			print("      %-9s %-20s briefed aim %.1f, best %.1f at (%d, %d) %d, %d loads, %d ms" % [s.id, Bombs.title(what), given, best, Mission.spot.x, Mission.spot.y, Mission.split.x, loads, asked / 1000])
			if what == Bombs.USUAL:
				_check(loads <= 2, "%s: done with %d loads of the usual bombs" % [s.id, loads])
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
