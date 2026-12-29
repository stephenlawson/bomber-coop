class_name AidHands
extends Node3D
## What you see while you treat somebody: the open first aid kit in front of
## you, and a roll of gauze going round.

var _roll: Node3D
var _time := 0.0


func _init(hull: Hull) -> void:
	var parts := hull.first_aid_kit()
	for part in parts:
		part.reparent(self, false)
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts[1].rotation.x = -2.2
	_roll = parts[2]
	position = Vector3(0.13, -0.30, -0.52)
	rotation = Vector3(-0.75, -0.12, 0.05)


func _process(delta: float) -> void:
	_time += delta
	# It comes up from below, then the roll goes round and round.
	position.y = lerpf(-0.55, -0.30, smoothstep(0.0, 0.5, _time))
	var round_ := _time * 5.0
	_roll.position = Vector3(-0.20 + 0.035 * cos(round_), 0.10 + 0.045 * sin(round_), 0.16)
	_roll.rotation = Vector3(-round_, 0.25, 0.0)
