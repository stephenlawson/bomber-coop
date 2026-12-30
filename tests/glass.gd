extends "res://tests/keys.gd"
## Rounds into the glass and the turrets.
##   godot --headless --fixed-fps 60 --path . -- --solo --keys=glass --fighters=0 [--plane=b17]

func _run() -> void:
	await _wait(1.0)
	var g: GlassDamage = game.hull.glass
	var b17: bool = game.hull.title == "b17"
	var frame := "ball guns" if b17 else "hull"
	var pane: Dictionary = {}
	for p: Dictionary in g._panes:
		if p.frame == frame and (p.node.name == "prop_glass" if b17 else p.look.shader.resource_path.ends_with("blister.gdshader")) and pane.is_empty():
			pane = p
	_check(not pane.is_empty(), "the glass is known")
	var at := Vector3(0.0, 0.05, -5.0) if b17 else Vector3(-6.0, 0.15, 1.75)
	var to := Vector3(0.0, 0.05, 0.0) if b17 else Vector3(0.0, 0.15, 1.75)
	var place: Transform3D = (g._frames[frame] as Node3D).global_transform

	# One round, then more of them round it.
	var hit := g.strike(place * at, place * to)
	_check(not hit.is_empty() and not hit.metal and hit.marks[0][0] == frame, "a round at the window hits its glass")
	_check(g.strike(place * (at + Vector3.UP * 9.0), place * (to + Vector3.UP * 9.0)).is_empty(), "one far above hits nothing")
	g.add([hit.marks[0]])
	_check(pane.shots.size() == 1 and pane.shots[0].w < 0.08, "a hole %d mm wide" % roundi(pane.shots[0].w * 2000.0))
	for off: float in [0.09, -0.09, 0.15]:
		var side := Vector3(off, 0, 0) if b17 else Vector3(0, 0, off)
		g.add([g.strike(place * (at + side), place * (to + side)).marks[0]])
	_check(pane.shots.size() == 4 and pane.shots[3].w > 0.07, "the fourth one near it breaks out %d mm" % roundi(pane.shots[3].w * 2000.0))
	_check(int(pane.look.get_shader_parameter("shot_count")) == 4, "and it is drawn")
	for i in 60:
		var side := Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), 0) if b17 else Vector3(0, randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
		var more := g.strike(place * (at + side), place * (to + side))
		if not more.is_empty():
			g.add(more.marks)
	_check(pane.shots.size() <= GlassDamage.IN_ONE_PANE, "never more holes than can be drawn")
	for shot: Vector4 in pane.shots:
		if shot.w > GlassDamage.LARGEST + 0.001:
			_check(false, "too large a hole")

	# Somebody who joins later sees the same.
	var other := GlassDamage.new(game.hull)
	other.add(g.marks.duplicate(true))
	var same := true
	for i in g._panes.size():
		same = same and g._panes[i].shots == other._panes[i].shots
	_check(same, "who joins later gets the same %d marks" % g.marks.size())
	g.clear()
	_check(g.marks.is_empty() and pane.shots.is_empty(), "new glass at the base")
	if game.hull.title == "b29":
		var here: Transform3D = game.hull.global_transform
		for z: float in [1.5, -8.7]:
			_check(g._nearest(here * Vector3(0.05, 1.32, z), here * Vector3(0.05, 0.9, z), true).is_empty(), "no glass under the dome at %.1f" % z)

	# The gunner behind it.
	if b17:
		game._apply_roster({1: "Me", 99: "Sam"})
		var sam: CrewMember = game.crew[99]
		game._give_seat(99, "ball")
		await _wait(0.3)
		sam.place(game.hull.stations.ball.seat)
		sam.seated = true
		var hurt := 0
		var middle: Vector3 = game.hull.turrets.ball.at
		for i in 400:
			game.wounds._spared.clear()
			var way := Vector3(randfn(0, 1), -absf(randfn(0, 0.6)), randfn(0, 1)).normalized()
			var round_ := g.strike(middle + way * 20.0, middle - way * 2.0)
			if not round_.is_empty():
				var before: int = game.wounds.of(99).times
				game.combat._hit_turret(round_, -way)
				hurt += int(game.wounds.of(99).times > before)
				game.wounds.of(99).health = 100.0
				game.wounds.of(99).bleed = 0.0
		_check(hurt > 60 and hurt < 340, "%d of 400 rounds into the ball turret hurt its gunner" % hurt)
		_check(game.combat.hits_taken >= 400, "and count as hits on the plane")
		await _wait(0.2)
	print("KEYS ", "FAIL" if _bad else "PASS")
	get_tree().quit(1 if _bad else 0)
