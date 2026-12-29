class_name BombSight
extends Node
## What the bombardier sees through the bombsight. Like the real one it holds
## on to a spot on the ground, however the plane leans, and shows where bombs
## would land if they fell now.

const EYE := Vector3(0.0, -1.30, -14.9)      # under the nose, clear of the plane

var game: Node
var open := false
var steer := 0.0                    # what the bombardier asks of the plane
var view := SightView.new()

var _x := 0.0                       # the spot it looks at
var _z := 0.0
var _layer := CanvasLayer.new()
var _send := 0.0


func _ready() -> void:
	add_child(_layer)
	_layer.add_child(view)
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.layer = 0
	_layer.visible = false


func set_open(yes: bool) -> void:
	if yes == open:
		return
	open = yes
	_layer.visible = yes
	steer = 0.0
	var s: FlightState = game.flight.shown
	var way := absf(angle_difference(s.heading, Land.heading_to(s, Land.TARGET)))
	if Land.target_distance(s) < 16000.0 and way < deg_to_rad(60.0):
		_x = Land.TARGET.x
		_z = Land.TARGET.y
	else:
		_x = s.x + sin(s.heading) * s.altitude * 1.6
		_z = s.z - cos(s.heading) * s.altitude * 1.6


## The mouse moves the sight over the ground.
func move(by: Vector2) -> void:
	var s: FlightState = game.flight.shown
	var ahead := Vector2(sin(s.heading), -cos(s.heading))
	var right := Vector2(-ahead.y, ahead.x)
	var far := Vector3(_x - s.x, s.altitude, _z - s.z).length()
	var size := far * tan(deg_to_rad(_fov(far)) * 0.5) * 0.0028
	# Low over the ground, a small tilt covers a lot of it.
	var go := right * by.x * size - ahead * by.y * size * clampf(far / maxf(s.altitude, 50.0), 1.0, 5.0)
	_x += go.x
	_z += go.y


static func _fov(far: float) -> float:
	return clampf(rad_to_deg(2.0 * atan(620.0 / far)), 11.0, 62.0)


## Places the camera and works out what the overlay shows.
func look_through(camera: Camera3D, delta: float) -> void:
	var s: FlightState = game.flight.shown
	var ahead := Vector2(sin(s.heading), -cos(s.heading))
	var to := Vector2(_x - s.x, _z - s.z)
	# It cannot look far back, to the side, or above the horizon.
	var along := clampf(to.dot(ahead), -s.altitude * 0.35, maxf(s.altitude * 9.0, 2000.0))
	var side := clampf(to.dot(Vector2(-ahead.y, ahead.x)), -maxf(along, s.altitude) * 0.8, maxf(along, s.altitude) * 0.8)
	var spot := ahead * along + Vector2(-ahead.y, ahead.x) * side
	_x = s.x + spot.x
	_z = s.z + spot.y
	var turn: Basis = game.outside.basis
	var way := Vector3(spot.x, -s.altitude, spot.y)
	camera.transform = Transform3D(turn * Basis.looking_at(way, Vector3(ahead.x, 0.0, ahead.y) if along < s.altitude * 0.05 else Vector3.UP), EYE)
	camera.fov = _fov(way.length())
	var hit := Mission.impact(s)
	var from := Vector2(hit[0] - s.x, hit[1] - s.z)
	var points := PackedVector2Array()
	for i in 40:
		var p := from + ahead * (i * i * 5.0)
		var place := turn * Vector3(p.x, -s.altitude, p.y)
		if not camera.is_position_behind(place):
			points.append(camera.unproject_position(place))
	view.track = points
	var here := turn * Vector3(from.x, -s.altitude, from.y)
	view.impact_on = not camera.is_position_behind(here)
	view.impact = camera.unproject_position(here) if view.impact_on else Vector2.ZERO
	view.seconds = time_to_drop(s)
	var mission: Mission = game.mission
	view.doors = mission.doors
	view.bombs = mission.bombs
	view.steer = steer
	view.heading = s.heading
	view.feet = s.altitude * 3.2808
	view.mph = s.speed * 2.237
	view.queue_redraw()
	_send -= delta
	if _send <= 0.0:
		_send = 0.1
		if steer != 0.0:
			mission.nudge.rpc_id(game.flying_id(), steer)


## Seconds until the middle of the target reaches the falling point, or -1.
static func time_to_drop(s: FlightState) -> float:
	var hit := Mission.impact(s)
	var to := Vector2(Land.TARGET.x - hit[0], Land.TARGET.y - hit[1])
	var ahead := Vector2(sin(s.heading), -cos(s.heading))
	if to.dot(ahead) < 0.0 or absf(to.cross(ahead)) > 350.0:
		return -1.0
	return to.dot(ahead) / maxf(s.speed * FlightModel.distance_scale, 1.0)
