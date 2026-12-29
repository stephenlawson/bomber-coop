class_name WoundScreen
extends CanvasLayer
## What being hurt looks and sounds like: color drains away, the edges close in
## with every heartbeat, and the noise of the plane goes dull.

var _rect := ColorRect.new()
var _mat := ShaderMaterial.new()
var _heart := AudioStreamPlayer.new()
var _dull := AudioEffectLowPassFilter.new()
var _flash := 0.0
var _weak := 0.0
var _dark := 0.0
var _beat := 0.0


func _ready() -> void:
	layer = 0
	_mat.shader = preload("res://shaders/wound.gdshader")
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.visible = false
	add_child(_rect)
	_heart.stream = GunSound.heart()
	add_child(_heart)
	AudioServer.add_bus_effect(0, _dull)
	AudioServer.set_bus_effect_enabled(0, AudioServer.get_bus_effect_count(0) - 1, false)


func flash() -> void:
	_flash = 1.0


func show_state(weak: float, bleed: float, down: bool, delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 1.4)
	_weak = move_toward(_weak, 0.0 if down else weak, delta * 0.8)
	_dark = move_toward(_dark, 1.0 if down else 0.0, delta * (1.3 if down else 0.5))
	var hurt := maxf(_weak, _dark)
	_rect.visible = hurt > 0.0 or _flash > 0.0
	var dull := AudioServer.get_bus_effect_count(0) - 1
	AudioServer.set_bus_effect_enabled(0, dull, hurt > 0.35)
	_dull.cutoff_hz = lerpf(9000.0, 320.0, smoothstep(0.35, 1.0, hurt))
	if not _rect.visible:
		return
	_beat += delta * lerpf(1.1, 1.9, _weak)
	if _beat >= 1.0:
		_beat -= 1.0
		if (hurt > 0.35 or bleed > 0.0) and _heart.is_inside_tree():
			_heart.volume_db = lerpf(-16.0, -3.0, hurt)
			_heart.play()
	_mat.set_shader_parameter("weak", _weak)
	_mat.set_shader_parameter("dark", smoothstep(0.0, 1.0, _dark))
	_mat.set_shader_parameter("hit", _flash)
	_mat.set_shader_parameter("beat", exp(-_beat * 5.0))
