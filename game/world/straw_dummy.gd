class_name StrawDummy
extends Node2D

var fx_layer: Node = null

var _sprite: Sprite2D
var _flash_mat: ShaderMaterial
var _hurtbox: Area2D
var _spring_x := 0.0
var _spring_v := 0.0
var _flash_t := 0.0
var _freeze_t := 0.0
var _straw_bits: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("damageable")

	_flash_mat = PixelBaker.create_flash_material()
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = PixelBaker.get_straw_dummy_texture()
	_sprite.centered = true
	_sprite.offset = Vector2(0, -26)
	_sprite.material = _flash_mat
	add_child(_sprite)

	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 16
	_hurtbox.collision_mask = 0
	_hurtbox.set_meta("owner_actor", self)
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(22, 42)
	col.shape = shape
	col.position = Vector2(0, -21)
	_hurtbox.add_child(col)
	add_child(_hurtbox)


func take_damage(amount: int, knockback: Vector2, _attacker: Node = null, kind: String = "") -> void:
	var push_dir := 1.0 if knockback.x >= 0.0 else -1.0
	var mag := clampf(absf(knockback.x) * 0.035, 3.0, 9.0)
	_spring_v += push_dir * mag * 26.0
	_flash_t = 0.11

	if kind == "ice":
		_freeze_t = 1.6
		_flash_mat.set_shader_parameter("flash_color", Color(0.65, 0.92, 1.0, 1.0))
	else:
		_flash_mat.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0, 1.0))

	var straw_cols := [
		Color("#f0d98a"),
		Color("#d2aa55"),
		Color("#b38b57"),
		Color("#86643a"),
	]
	for i in 14:
		var ang := _rng.randf_range(-1.9, -0.3) if push_dir > 0 else _rng.randf_range(-2.8, -1.2)
		var spd := _rng.randf_range(55.0, 145.0)
		_straw_bits.append({
			"x": _rng.randf_range(-6.0, 6.0),
			"y": _rng.randf_range(-34.0, -14.0),
			"vx": cos(ang) * spd,
			"vy": sin(ang) * spd - _rng.randf_range(15.0, 45.0),
			"life": _rng.randf_range(0.45, 0.75),
			"age": 0.0,
			"col": straw_cols[_rng.randi_range(0, straw_cols.size() - 1)],
		})

	var is_shatter := kind.begins_with("hammer") and _freeze_t > 0.0
	var final_dmg := amount * 2 if is_shatter else amount
	if is_shatter:
		_freeze_t = 0.0

	var parent := fx_layer if fx_layer != null else get_parent()
	var is_big := is_shatter or kind.begins_with("hammer") or kind == "slash_3" or kind == "ice"
	var text_col := Color(0.55, 0.96, 1.0) if (kind == "ice" or is_shatter) else (Color(1.0, 0.85, 0.3) if is_big else Color(1.0, 0.96, 0.82))
	var label_txt := "SHATTER %d!" % final_dmg if is_shatter else "%d" % final_dmg
	DamageNumber.spawn(parent, global_position + Vector2(0, -48), label_txt, text_col, is_big)


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)

	if _freeze_t > 0.0:
		_freeze_t = maxf(0.0, _freeze_t - delta)
		var shiv := sin(Time.get_ticks_msec() * 0.06) * 1.2
		_sprite.position.x = roundf(_spring_x + shiv)
		_flash_mat.set_shader_parameter("flash_color", Color(0.65, 0.92, 1.0, 1.0))
		_flash_mat.set_shader_parameter("flash_amount", 1.0 if _flash_t > 0.0 else 0.55)
	else:
		_flash_mat.set_shader_parameter("flash_color", Color(1.0, 1.0, 1.0, 1.0))
		_flash_mat.set_shader_parameter("flash_amount", 1.0 if _flash_t > 0.0 else 0.0)

	# Spring-damper sway
	var acc := -240.0 * _spring_x - 11.5 * _spring_v
	_spring_v += acc * delta
	_spring_x += _spring_v * delta
	if absf(_spring_x) < 0.05 and absf(_spring_v) < 0.1:
		_spring_x = 0.0
		_spring_v = 0.0

	if _freeze_t <= 0.0:
		_sprite.position.x = roundf(_spring_x)
	_sprite.rotation = clampf(_spring_x * 0.045, -0.5, 0.5)

	for i in range(_straw_bits.size() - 1, -1, -1):
		var b: Dictionary = _straw_bits[i]
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) >= float(b["life"]):
			_straw_bits.remove_at(i)
			continue
		b["vy"] = float(b["vy"]) + 360.0 * delta
		b["x"] = float(b["x"]) + float(b["vx"]) * delta
		b["y"] = float(b["y"]) + float(b["vy"]) * delta
		if float(b["y"]) > -1.0:
			b["y"] = -1.0
			b["vy"] = -absf(float(b["vy"])) * 0.35
			b["vx"] = float(b["vx"]) * 0.65

	queue_redraw()


func _draw() -> void:
	# Subtle shadow ellipse at base
	draw_rect(Rect2(-10, -2, 20, 3), Color(0.0, 0.0, 0.0, 0.32))
	for b in _straw_bits:
		var u := clampf(float(b["age"]) / float(b["life"]), 0.0, 1.0)
		var col: Color = b["col"]
		col.a = 1.0 - maxf(0.0, (u - 0.6) / 0.4)
		draw_rect(Rect2(roundf(float(b["x"])), roundf(float(b["y"])), 2, 1), col)
