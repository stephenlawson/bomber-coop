extends "res://tests/keys.gd"
## How often fighters hit each place on the plane, and wound whoever is there. Nobody
## shoots back or dies, so every seat stays taken. Nobody is spared after a hit either,
## so that there is more to count than in a real fight.
##   godot --headless --fixed-fps 60 --path . -- --solo --ai --mend --keys=gunners --minutes=6 [--plane=b17]

func _run() -> void:
	await _wait(2.0)
	var wounded := {}
	var c: Combat = game.combat
	var w: Wounds = game.wounds
	var before := {}
	var until: float = Args.number("minutes", 6.0) * 60.0
	var past := 0.0
	c._wait = 0.0
	while past < until:
		await _wait(0.1)
		past += 0.1
		w._spared.clear()
		for id: int in game.crew:
			var times: int = w.of(id).times
			if times != before.get(id, 0):
				before[id] = times
				var seat: String = game.crew[id].station
				wounded[seat] = wounded.get(seat, 0) + 1
			w.of(id).health = 100.0
			w.of(id).bleed = 0.0
			w.of(id).down = false
		c.engines.fill(1.0)
		c.damage.reset()
		for f: Fighter in c.fighters.values():
			f.health = 100.0
			if f.passes >= 4:
				f.leave()
	var all := 0
	for n: int in wounded.values():
		all += n
	print("%s, %.0f minutes, %d fighters, %d hits, %d wounds" % [game.hull.title, until / 60.0, c.spawned, c.hits_taken, all])
	for seat: String in game.hull.stations:
		print("  %-12s %3d  %4.1f a minute" % [seat, wounded.get(seat, 0), wounded.get(seat, 0) / until * 60.0])
	var marks := {}
	for mark: Array in game.hull.glass.marks:
		var what: String = mark[0].trim_suffix(" guns") + (" glass" if mark[3] == GlassDamage.GLASS else " metal")
		marks[what] = marks.get(what, 0) + 1
	print("  marks ", marks)
	_check(all > 0, "somebody was hit")
