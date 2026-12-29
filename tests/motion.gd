extends Node
## Sits in a gunner's seat, swings the sight around and takes a picture every
## moment, to see how sights, guns and turrets look while they move.
##   godot --path . -- --solo --motion=folder --seat=top --from=outside

const OUTSIDE := {
	"top": [Vector3(3.6, 3.3, 5.4), Vector3(0, 1.4, 2.6)],
	"left": [Vector3(-4.2, 1.1, -0.6), Vector3(-1.4, 0.1, 1.75)],
	"right": [Vector3(4.2, 1.1, -0.6), Vector3(1.4, 0.1, 1.75)],
	"rear": [Vector3(4.4, -1.6, 12.5), Vector3(0, -0.6, 9.2)],
	"tail": [Vector3(3.0, 1.6, 18.0), Vector3(0, 0.6, 14.8)],
	"front": [Vector3(4.0, 3.2, -13.0), Vector3(0, 1.4, -10.65)],
}

var game: Node


func _ready() -> void:
	process_priority = 100
	_run.call_deferred()


func _run() -> void:
	var seat := Args.text("seat", "top")
	var from := Args.text("from", "eye")
	await get_tree().create_timer(1.0).timeout
	var me: CrewMember = game.me()
	game.ask_for_seat.rpc_id(1, seat)
	await get_tree().create_timer(1.6).timeout
	if game._hud:
		game._hud.visible = false
	var camera: Camera3D = game._camera
	var count := int(Args.number("count", 12))
	var place: Dictionary = game.hull.stations[seat]
	var turns: float = minf(place.get("turns", PI), PI)
	for i in count:
		# Round once, dipping and rising on the way.
		var t := i / float(count)
		var goal := Vector2(place.get("face", 0.0) + sin(t * TAU) * turns, cos(t * TAU * 2.0) * 0.5)
		if turns >= PI:
			goal.x = place.get("face", 0.0) + t * TAU
			goal.y = 0.0 if Args.has("level") else 0.35 + 0.35 * sin(t * TAU * 2.0)
		var left := 0.7
		while left > 0.0:
			me.look_yaw = rotate_toward(me.look_yaw, goal.x, 1.6 * get_process_delta_time())
			me.look_pitch = move_toward(me.look_pitch, goal.y, 1.6 * get_process_delta_time())
			me.limit_look()
			if from != "eye":
				game.camera_taken = true
				camera.fov = 50.0
				camera.look_at_from_position(OUTSIDE[from][0], OUTSIDE[from][1])
			await get_tree().process_frame
			left -= get_process_delta_time()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(Args.text("motion").path_join("%s_%s_%02d.jpg" % [seat, from, i]), 0.88)
	get_tree().quit()
