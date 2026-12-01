class_name GameCamera
extends Camera2D

@export var target_path: NodePath
@export var arena_bounds := Rect2(0.0, 0.0, 960.0, 270.0)
@export var look_ahead_x := 28.0
@export var follow_speed := 9.5

var _target: Node2D = null
var _shake_amp := 0.0
var _shake_time := 0.0
var _shake_dur := 0.001
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	limit_left = int(arena_bounds.position.x)
	limit_top = int(arena_bounds.position.y)
	limit_right = int(arena_bounds.end.x)
	limit_bottom = int(arena_bounds.end.y)
	limit_smoothed = false
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node2D
	if _target != null:
		global_position = _target.global_position + Vector2(0.0, -34.0)


func set_target(node: Node2D) -> void:
	_target = node
	if _target != null:
		global_position = _target.global_position + Vector2(0.0, -34.0)


func add_shake(amp: float, duration: float) -> void:
	if amp >= _shake_amp or _shake_time <= 0.0:
		_shake_amp = amp
		_shake_time = duration
		_shake_dur = maxf(0.01, duration)


func _process(delta: float) -> void:
	if _target != null:
		var facing := 1.0
		if _target.has_method("get_facing"):
			facing = float(_target.call("get_facing"))
		var desired := _target.global_position + Vector2(facing * look_ahead_x, -36.0)
		global_position = global_position.lerp(desired, minf(1.0, follow_speed * delta))

	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		var decay := _shake_time / _shake_dur
		var cur := _shake_amp * decay
		offset = Vector2(roundf(_rng.randf_range(-cur, cur)), roundf(_rng.randf_range(-cur, cur)))
	else:
		_shake_amp = 0.0
		offset = Vector2.ZERO
