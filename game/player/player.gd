class_name Player
extends CharacterBody2D

signal health_changed(hp: int, max_hp: int)
signal combo_landed(hits: int)
signal parry_landed(attacker: Node)
signal pogo_landed(target: Node)
signal weapon_changed(weapon_id: String)
signal died()
signal request_hitstop(duration: float)
signal request_shake(amp: float, duration: float)

enum Weapon { SWORD, HAMMER }

const MOVE_SPEED := 148.0
const GROUND_ACCEL := 1450.0
const AIR_ACCEL := 980.0
const GRAVITY := 880.0
const FALL_GRAVITY_MULT := 1.28
const JUMP_VELOCITY := -295.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.12

const DASH_SPEED := 335.0
const DASH_DURATION := 0.15
const DASH_COOLDOWN := 0.55
const NOVA_COOLDOWN := 3.5
const PARRY_WINDOW := 0.18
const PARRY_COOLDOWN := 0.45
const RALLY_HOLD := 2.6
const SWITCH_COOLDOWN := 2.0

const HAMMER_SPECS := [
	{
		"anim": "hammer_swing",
		"kind": "hammer_1",
		"duration": 0.34,
		"hit_start": 0.10,
		"hit_end": 0.22,
		"lunge": 68.0,
		"damage": 32,
		"kb_x": 180.0,
		"kb_y": -95.0,
		"hitstop": 0.08,
		"shake": 3.8,
		"fx_id": "melee/sword-slash",
		"angle_deg": 10.0,
		"palette": "gold",
		"box_size": Vector2(54, 38),
		"box_offset": Vector2(28, -20),
	},
	{
		"anim": "hammer_slam",
		"kind": "hammer_2",
		"duration": 0.44,
		"hit_start": 0.13,
		"hit_end": 0.27,
		"lunge": 85.0,
		"damage": 46,
		"kb_x": 240.0,
		"kb_y": -205.0,
		"hitstop": 0.11,
		"shake": 5.8,
		"fx_id": "melee/hammer-smash",
		"angle_deg": 0.0,
		"palette": "",
		"box_size": Vector2(76, 46),
		"box_offset": Vector2(28, -22),
	},
]

const POGO_SPEC := {
	"anim": "pogo",
	"duration": 0.24,
	"hit_start": 0.03,
	"hit_end": 0.17,
	"damage": 20,
	"kb_x": 45.0,
	"kb_y": 90.0,
	"hitstop": 0.055,
	"shake": 2.4,
	"box_size": Vector2(36, 36),
	"box_offset": Vector2(0, 4),
}

const COMBO_SPECS := [
	{
		"anim": "slash_1",
		"duration": 0.23,
		"hit_start": 0.05,
		"hit_end": 0.14,
		"lunge": 85.0,
		"damage": 18,
		"kb_x": 115.0,
		"kb_y": -75.0,
		"hitstop": 0.045,
		"shake": 2.2,
		"angle_deg": 0.0,
		"palette": "",
		"box_size": Vector2(46, 30),
		"box_offset": Vector2(24, -18),
	},
	{
		"anim": "slash_2",
		"duration": 0.24,
		"hit_start": 0.05,
		"hit_end": 0.15,
		"lunge": 100.0,
		"damage": 22,
		"kb_x": 135.0,
		"kb_y": -110.0,
		"hitstop": 0.055,
		"shake": 2.8,
		"angle_deg": -26.0,
		"palette": "cyber",
		"box_size": Vector2(50, 34),
		"box_offset": Vector2(26, -21),
	},
	{
		"anim": "slash_3",
		"duration": 0.34,
		"hit_start": 0.09,
		"hit_end": 0.20,
		"lunge": 135.0,
		"damage": 36,
		"kb_x": 220.0,
		"kb_y": -190.0,
		"hitstop": 0.095,
		"shake": 4.8,
		"angle_deg": 18.0,
		"palette": "gold",
		"box_size": Vector2(58, 40),
		"box_offset": Vector2(30, -22),
	},
]

@export var max_hp: int = 100
var hp: int = 100
var facing: int = 1
var fx_layer: Node = null

var _sprite: AnimatedSprite2D
var _flash_mat: ShaderMaterial
var _hitbox: Area2D
var _hit_shape: RectangleShape2D
var _hurtbox: Area2D

var _coyote_t := 0.0
var _jump_buf_t := 0.0
var _was_on_floor := true

var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_ghost_acc := 0.0

var _nova_cd := 0.0
var _nova_t := 0.0
var _nova_casted := false

var _attack_idx := -1
var _attack_t := 0.0
var _attack_queued := false
var _combo_reset_t := 0.0
var _next_combo := 0
var _hit_targets: Dictionary = {}

var current_weapon: Weapon = Weapon.SWORD
var _switch_cd := 0.0
var _switch_buf := false
var blessings: Array[String] = []

var _invuln_t := 0.0
var _hurt_t := 0.0
var _flash_t := 0.0
var _parry_t := 0.0
var _parry_cd := 0.0
var _pogo_t := 0.0
var _pogo_bounced := false
var _rally_hp := 100.0
var _rally_t := 0.0
var rally_ratio := 0.35
var _hit_combo := 0
var _hit_combo_t := 0.0
var _dead := false

var _attack_buf := false
var _nova_buf := false
var _dash_buf := false
var _parry_buf := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 4.0

	var body_col := CollisionShape2D.new()
	var body_shape := RectangleShape2D.new()
	body_shape.size = Vector2(14, 30)
	body_col.shape = body_shape
	body_col.position = Vector2(0, -15)
	add_child(body_col)

	_flash_mat = PixelBaker.create_flash_material()
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = PixelBaker.get_hero_frames()
	_sprite.centered = true
	_sprite.offset = Vector2(0, -28)
	_sprite.material = _flash_mat
	_sprite.play("idle")
	add_child(_sprite)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 16 | 32
	_hitbox.monitoring = false
	_hitbox.monitorable = false
	_hit_shape = RectangleShape2D.new()
	_hit_shape.size = Vector2(46, 30)
	var hit_col := CollisionShape2D.new()
	hit_col.shape = _hit_shape
	_hitbox.add_child(hit_col)
	add_child(_hitbox)

	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 8
	_hurtbox.collision_mask = 0
	_hurtbox.set_meta("owner_actor", self)
	var hurt_col := CollisionShape2D.new()
	var hurt_shape := RectangleShape2D.new()
	hurt_shape.size = Vector2(14, 28)
	hurt_col.shape = hurt_shape
	hurt_col.position = Vector2(0, -14)
	_hurtbox.add_child(hurt_col)
	add_child(_hurtbox)

	hp = max_hp
	_rally_hp = float(max_hp)
	health_changed.emit(hp, max_hp)


func get_facing() -> int:
	return facing


func get_rally_hp() -> int:
	return roundi(maxf(float(hp), _rally_hp))


func get_parry_ratio() -> float:
	return 1.0 - clampf(_parry_cd / PARRY_COOLDOWN, 0.0, 1.0)


func is_parrying() -> bool:
	return _parry_t > 0.0


func get_weapon_name() -> String:
	return "HAMMER" if current_weapon == Weapon.HAMMER else "SWORD"


func get_switch_ratio() -> float:
	return 1.0 - clampf(_switch_cd / SWITCH_COOLDOWN, 0.0, 1.0)


func _active_specs() -> Array:
	return HAMMER_SPECS if current_weapon == Weapon.HAMMER else COMBO_SPECS


func has_blessing(id: String) -> bool:
	return blessings.has(id)


func grant_blessing(id: String) -> void:
	if not blessings.has(id):
		blessings.append(id)
	if id == "blood_frenzy":
		rally_ratio = 0.80


func clear_blessings() -> void:
	blessings.clear()
	rally_ratio = 0.35


func get_dash_ratio() -> float:
	return 1.0 - clampf(_dash_cd / DASH_COOLDOWN, 0.0, 1.0)


func get_nova_ratio() -> float:
	return 1.0 - clampf(_nova_cd / NOVA_COOLDOWN, 0.0, 1.0)


func reset_at(spawn_pos: Vector2) -> void:
	global_position = spawn_pos
	velocity = Vector2.ZERO
	hp = max_hp
	_rally_hp = float(max_hp)
	_rally_t = 0.0
	_dead = false
	_hurt_t = 0.0
	_invuln_t = 0.4
	_attack_idx = -1
	_pogo_t = 0.0
	_pogo_bounced = false
	_parry_t = 0.0
	_parry_cd = 0.0
	_nova_t = 0.0
	_dash_t = 0.0
	_dash_cd = 0.0
	_nova_cd = 0.0
	_switch_cd = 0.0
	current_weapon = Weapon.SWORD
	clear_blessings()
	_next_combo = 0
	_hit_combo = 0
	_hit_combo_t = 0.0
	_hitbox.monitoring = false
	_sprite.play("idle")
	weapon_changed.emit(get_weapon_name())
	health_changed.emit(hp, max_hp)


func heal(amount: int) -> void:
	if _dead or hp >= max_hp:
		return
	var prev := hp
	hp = mini(max_hp, hp + amount)
	_rally_hp = maxf(_rally_hp, float(hp))
	if hp > prev:
		health_changed.emit(hp, max_hp)
		var parent := fx_layer if fx_layer != null else get_parent()
		DamageNumber.spawn(parent, global_position + Vector2(0, -38), "+%d" % (hp - prev), Color(0.45, 1.0, 0.55), false)


func _unhandled_input(event: InputEvent) -> void:
	if _dead:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_W or kc == KEY_UP or kc == KEY_SPACE:
			_jump_buf_t = JUMP_BUFFER_TIME
		elif kc == KEY_J or kc == KEY_Z:
			_attack_buf = true
		elif kc == KEY_K or kc == KEY_L or kc == KEY_SHIFT:
			_dash_buf = true
		elif kc == KEY_F:
			_parry_buf = true
		elif kc == KEY_C or kc == KEY_TAB:
			_switch_buf = true
			if kc == KEY_TAB:
				get_viewport().set_input_as_handled()
		elif kc == KEY_Q or kc == KEY_U:
			_nova_buf = true
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_attack_buf = true
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_nova_buf = true


func _read_move_axis() -> float:
	var dir := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir += 1.0
	return dir


func _is_jump_held() -> bool:
	return Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_SPACE)


func _physics_process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		_flash_mat.set_shader_parameter("flash_color", Color.WHITE)
		_flash_mat.set_shader_parameter("flash_amount", 1.0 if _flash_t > 0.0 else 0.0)
	elif _parry_t > 0.0:
		_flash_mat.set_shader_parameter("flash_color", Color("#ffe866"))
		_flash_mat.set_shader_parameter("flash_amount", 0.45)
	else:
		_flash_mat.set_shader_parameter("flash_amount", 0.0)
	if _invuln_t > 0.0:
		_invuln_t = maxf(0.0, _invuln_t - delta)
		_sprite.modulate.a = 0.55 if (int(_invuln_t * 22.0) % 2) == 0 else 1.0
	else:
		_sprite.modulate.a = 1.0

	if _dash_cd > 0.0:
		_dash_cd = maxf(0.0, _dash_cd - delta)
	if _parry_cd > 0.0:
		_parry_cd = maxf(0.0, _parry_cd - delta)
	if _switch_cd > 0.0:
		_switch_cd = maxf(0.0, _switch_cd - delta)
	if _nova_cd > 0.0:
		_nova_cd = maxf(0.0, _nova_cd - delta)
	if _rally_t > 0.0:
		_rally_t = maxf(0.0, _rally_t - delta)
		if _rally_t < 1.5 and _rally_hp > float(hp):
			_rally_hp = move_toward(_rally_hp, float(hp), 30.0 * delta)
	else:
		_rally_hp = float(hp)
	if _jump_buf_t > 0.0:
		_jump_buf_t = maxf(0.0, _jump_buf_t - delta)
	if _combo_reset_t > 0.0:
		_combo_reset_t = maxf(0.0, _combo_reset_t - delta)
		if _combo_reset_t <= 0.0 and _attack_idx < 0:
			_next_combo = 0
	if _hit_combo_t > 0.0:
		_hit_combo_t = maxf(0.0, _hit_combo_t - delta)
		if _hit_combo_t <= 0.0:
			_hit_combo = 0
			combo_landed.emit(0)

	if _dead:
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		return

	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and velocity.y >= 0.0:
		_spawn_dust(5, 0.0)
	_was_on_floor = on_floor
	if on_floor:
		_coyote_t = COYOTE_TIME
	else:
		_coyote_t = maxf(0.0, _coyote_t - delta)

	var move_dir := _read_move_axis()

	if _hurt_t > 0.0:
		_hurt_t -= delta
		_hitbox.monitoring = false
		velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_attack_buf = false
		_dash_buf = false
		_nova_buf = false
		_parry_buf = false
		_switch_buf = false
		return

	# Consume buffered actions
	if _switch_buf and _switch_cd <= 0.0 and _dash_t <= 0.0 and _nova_t <= 0.0:
		_trigger_weapon_switch(move_dir)
	_switch_buf = false

	if _parry_buf and _parry_cd <= 0.0 and _parry_t <= 0.0 and _dash_t <= 0.0 and _nova_t <= 0.0:
		_start_parry(move_dir)
	_parry_buf = false

	if _dash_buf and _dash_cd <= 0.0 and _dash_t <= 0.0 and _nova_t <= 0.0:
		_start_dash(move_dir)
	_dash_buf = false

	if _nova_buf and _nova_cd <= 0.0 and _nova_t <= 0.0 and _dash_t <= 0.0:
		_start_nova()
	_nova_buf = false

	if _attack_buf:
		var down_held := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
		if not on_floor and down_held and _pogo_t <= 0.0 and _dash_t <= 0.0 and _nova_t <= 0.0 and _parry_t <= 0.0:
			_start_pogo(move_dir)
		elif _attack_idx >= 0:
			_attack_queued = true
		elif _dash_t <= 0.0 and _nova_t <= 0.0 and _parry_t <= 0.0 and _pogo_t <= 0.0:
			_start_attack(_next_combo, move_dir)
	_attack_buf = false

	# Active state handling
	if _parry_t > 0.0:
		_parry_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, GROUND_ACCEL * delta)
		velocity.y += GRAVITY * delta
		_hitbox.monitoring = false
	elif _dash_t > 0.0:
		_dash_t -= delta
		velocity.y = 0.0
		_hitbox.monitoring = false
		_dash_ghost_acc += delta
		if _dash_ghost_acc >= 0.032:
			_dash_ghost_acc = 0.0
			_spawn_ghost(Color(0.35, 0.78, 1.0, 0.65))
		if _dash_t <= 0.0:
			velocity.x *= 0.45
	elif _nova_t > 0.0:
		_nova_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, GROUND_ACCEL * delta)
		velocity.y += GRAVITY * delta
		if not _nova_casted and _nova_t <= 0.16:
			_nova_casted = true
			_trigger_frost_nova()
	elif _pogo_t > 0.0:
		_process_pogo(delta, move_dir)
		var g_mult := FALL_GRAVITY_MULT if velocity.y > 0.0 else 1.0
		velocity.y += GRAVITY * g_mult * delta
	elif _attack_idx >= 0:
		_process_attack(delta, move_dir)
		var g_mult := FALL_GRAVITY_MULT if velocity.y > 0.0 else 1.0
		velocity.y += GRAVITY * g_mult * delta
	else:
		if not is_zero_approx(move_dir):
			facing = -1 if move_dir < 0.0 else 1
		var accel := GROUND_ACCEL if on_floor else AIR_ACCEL
		velocity.x = move_toward(velocity.x, move_dir * MOVE_SPEED, accel * delta)

		if _jump_buf_t > 0.0 and _coyote_t > 0.0:
			velocity.y = JUMP_VELOCITY
			_jump_buf_t = 0.0
			_coyote_t = 0.0
			_spawn_dust(4, -float(facing) * 20.0)
		if velocity.y < -80.0 and not _is_jump_held():
			velocity.y *= 0.65

		var g_mult := FALL_GRAVITY_MULT if velocity.y > 0.0 else 1.0
		velocity.y += GRAVITY * g_mult * delta

	move_and_slide()
	_update_anim()


func _start_dash(move_dir: float) -> void:
	if not is_zero_approx(move_dir):
		facing = -1 if move_dir < 0.0 else 1
	_attack_idx = -1
	_attack_queued = false
	_parry_t = 0.0
	_pogo_t = 0.0
	_hitbox.monitoring = false
	_dash_t = DASH_DURATION
	_dash_cd = DASH_COOLDOWN
	_dash_ghost_acc = 0.0
	_invuln_t = maxf(_invuln_t, DASH_DURATION + 0.05)
	velocity.x = float(facing) * DASH_SPEED
	velocity.y = 0.0
	_spawn_ghost(Color(0.55, 0.9, 1.0, 0.78))
	_spawn_dust(6, -float(facing) * 55.0)
	if has_blessing("thunder_dash"):
		_spawn_lightning_strike(global_position, 32)


func _start_nova() -> void:
	_attack_idx = -1
	_attack_queued = false
	_parry_t = 0.0
	_pogo_t = 0.0
	_hitbox.monitoring = false
	_nova_cd = NOVA_COOLDOWN
	_nova_t = 0.28
	_nova_casted = false
	_sprite.play("cast")


func _trigger_frost_nova() -> void:
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "ice/frost-nova", global_position, {
		"flip": facing < 0,
		"speed": 1.35,
		"scale": 0.9,
		"max_life": 1.5,
		"z_index": 20,
	})
	request_hitstop.emit(0.06)
	request_shake.emit(3.8, 0.22)
	for node in get_tree().get_nodes_in_group("damageable"):
		if not is_instance_valid(node) or node == self:
			continue
		var d: float = (node as Node2D).global_position.distance_to(global_position)
		if d <= 112.0 and node.has_method("take_damage"):
			var dir_x := -1.0 if (node as Node2D).global_position.x < global_position.x else 1.0
			node.call("take_damage", 28, Vector2(dir_x * 130.0, -140.0), self, "ice")
			_register_combo_hit()


func _trigger_weapon_switch(move_dir: float) -> void:
	if not is_zero_approx(move_dir):
		facing = -1 if move_dir < 0.0 else 1
	_switch_cd = SWITCH_COOLDOWN
	_parry_t = 0.0
	_pogo_t = 0.0
	_attack_idx = -1
	_attack_queued = false
	_hitbox.monitoring = false
	if current_weapon == Weapon.SWORD:
		current_weapon = Weapon.HAMMER
		weapon_changed.emit(get_weapon_name())
		if is_on_floor():
			velocity.y = -110.0
		_start_attack(1, move_dir)
	else:
		current_weapon = Weapon.SWORD
		weapon_changed.emit(get_weapon_name())
		_start_attack(1, move_dir)
		velocity.x = float(facing) * 245.0
	_spawn_ghost(Color(1.0, 0.85, 0.4, 0.7))


func _start_attack(idx: int, move_dir: float) -> void:
	if not is_zero_approx(move_dir):
		facing = -1 if move_dir < 0.0 else 1
	var specs := _active_specs()
	_attack_idx = clampi(idx, 0, specs.size() - 1)
	var spec: Dictionary = specs[_attack_idx]
	_attack_t = 0.0
	_attack_queued = false
	_hit_targets.clear()
	_next_combo = (_attack_idx + 1) % specs.size()
	_combo_reset_t = 0.65

	velocity.x = float(facing) * float(spec["lunge"])
	if current_weapon == Weapon.SWORD and _attack_idx == 2 and is_on_floor():
		velocity.y = -90.0
	_sprite.flip_h = facing < 0
	_sprite.play(str(spec["anim"]))

	var parent := fx_layer if fx_layer != null else get_parent()
	var fx_id := str(spec.get("fx_id", "melee/sword-slash"))
	var fx_pos := global_position + Vector2(float(facing) * (20.0 if fx_id == "melee/hammer-smash" else 6.0), 0.0)
	FxBurst.spawn(parent, fx_id, fx_pos, {
		"flip": facing < 0,
		"angle_deg": float(spec["angle_deg"]),
		"palette": str(spec["palette"]),
		"speed": 1.3 if fx_id == "melee/hammer-smash" else (1.45 if _attack_idx < 2 else 1.25),
		"scale": 0.9 if fx_id == "melee/hammer-smash" else (1.15 if _attack_idx == 2 else 0.96),
		"max_life": 1.2,
		"z_index": 18,
	})
	if _attack_idx == specs.size() - 1:
		_spawn_ghost(Color(1.0, 0.85, 0.4, 0.65))


func _process_attack(delta: float, move_dir: float) -> void:
	var specs := _active_specs()
	var spec: Dictionary = specs[clampi(_attack_idx, 0, specs.size() - 1)]
	_attack_t += delta
	velocity.x = move_toward(velocity.x, move_dir * MOVE_SPEED * 0.25, 900.0 * delta)

	var active := _attack_t >= float(spec["hit_start"]) and _attack_t <= float(spec["hit_end"])
	_hitbox.monitoring = active
	if active:
		var box_off: Vector2 = spec["box_offset"]
		_hit_shape.size = spec["box_size"]
		_hitbox.position = Vector2(box_off.x * float(facing), box_off.y)
		for area in _hitbox.get_overlapping_areas():
			var owner_node: Node = area.get_meta("owner_actor", null) as Node
			if owner_node == null or not is_instance_valid(owner_node) or owner_node == self:
				continue
			var oid := owner_node.get_instance_id()
			if _hit_targets.has(oid):
				continue
			_hit_targets[oid] = true
			if owner_node.has_method("deflect"):
				owner_node.call("deflect", self, false)
				_spawn_hit_spark((owner_node as Node2D).global_position)
				continue
			if owner_node.has_method("take_damage"):
				var dmg := int(spec["damage"])
				var kb := Vector2(float(facing) * float(spec["kb_x"]), float(spec["kb_y"]))
				var hit_kind := str(spec.get("kind", "slash_%d" % (_attack_idx + 1)))
				owner_node.call("take_damage", dmg, kb, self, hit_kind)
				_apply_rally_heal(dmg)
				if has_blessing("frost_finisher") and _attack_idx == specs.size() - 1:
					_trigger_mini_frost((owner_node as Node2D).global_position)
				if has_blessing("blood_frenzy") and (_attack_idx == specs.size() - 1 or current_weapon == Weapon.HAMMER):
					heal(5)
				_spawn_hit_spark((owner_node as Node2D).global_position + Vector2(0, -18))
				request_hitstop.emit(float(spec["hitstop"]))
				request_shake.emit(float(spec["shake"]), 0.14)
				_register_combo_hit()

	if _attack_t >= float(spec["duration"]):
		_hitbox.monitoring = false
		var cur := _attack_idx
		_attack_idx = -1
		if _attack_queued:
			_start_attack((cur + 1) % specs.size(), move_dir)


func _start_parry(move_dir: float) -> void:
	if not is_zero_approx(move_dir):
		facing = -1 if move_dir < 0.0 else 1
	_attack_idx = -1
	_attack_queued = false
	_pogo_t = 0.0
	_hitbox.monitoring = false
	_parry_t = PARRY_WINDOW
	_parry_cd = PARRY_COOLDOWN
	_sprite.flip_h = facing < 0
	_sprite.play("parry")


func _start_pogo(move_dir: float) -> void:
	if not is_zero_approx(move_dir):
		facing = -1 if move_dir < 0.0 else 1
	_attack_idx = -1
	_attack_queued = false
	_pogo_t = float(POGO_SPEC["duration"])
	_pogo_bounced = false
	_hit_targets.clear()
	_sprite.flip_h = facing < 0
	_sprite.play("pogo")
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "melee/sword-slash", global_position + Vector2(0, -12), {
		"flip": facing < 0,
		"palette": "cyber",
		"rot_deg": 90.0 if facing > 0 else -90.0,
		"speed": 1.5,
		"scale": 0.9,
		"max_life": 0.7,
		"z_index": 18,
	})


func _process_pogo(delta: float, move_dir: float) -> void:
	var elapsed := float(POGO_SPEC["duration"]) - _pogo_t
	_pogo_t -= delta
	velocity.x = move_toward(velocity.x, move_dir * MOVE_SPEED, AIR_ACCEL * delta)
	var active := elapsed >= float(POGO_SPEC["hit_start"]) and elapsed <= float(POGO_SPEC["hit_end"])
	_hitbox.monitoring = active
	if active:
		_hit_shape.size = POGO_SPEC["box_size"]
		_hitbox.position = POGO_SPEC["box_offset"]
		for area in _hitbox.get_overlapping_areas():
			var owner_node: Node = area.get_meta("owner_actor", null) as Node
			if owner_node == null or not is_instance_valid(owner_node) or owner_node == self:
				continue
			var oid := owner_node.get_instance_id()
			if _hit_targets.has(oid):
				continue
			_hit_targets[oid] = true
			if owner_node.has_method("deflect"):
				owner_node.call("deflect", self, false)
				_bounce_pogo(owner_node)
				continue
			if owner_node.has_method("take_damage"):
				var dmg := int(POGO_SPEC["damage"])
				if has_blessing("pogo_master"):
					dmg = roundi(float(dmg) * 1.75)
				owner_node.call("take_damage", dmg, Vector2(float(facing) * float(POGO_SPEC["kb_x"]), float(POGO_SPEC["kb_y"])), self, "pogo")
				_apply_rally_heal(dmg)
				if has_blessing("pogo_master"):
					heal(6)
				_spawn_hit_spark((owner_node as Node2D).global_position + Vector2(0, -18))
				request_hitstop.emit(float(POGO_SPEC["hitstop"]))
				request_shake.emit(float(POGO_SPEC["shake"]), 0.14)
				_register_combo_hit()
				_bounce_pogo(owner_node)
	if _pogo_t <= 0.0 or is_on_floor():
		_pogo_t = 0.0
		_hitbox.monitoring = false


func _bounce_pogo(hit_node: Node) -> void:
	if _pogo_bounced:
		return
	_pogo_bounced = true
	velocity.y = -265.0
	_dash_cd = 0.0
	_coyote_t = 0.0
	_spawn_dust(5, 0.0)
	pogo_landed.emit(hit_node)


func _apply_rally_heal(damage_dealt: int) -> void:
	if _rally_hp <= float(hp) or _dead:
		return
	var max_rec := maxi(0, roundi(_rally_hp) - hp)
	var rec := mini(max_rec, maxi(1, roundi(float(damage_dealt) * rally_ratio)))
	if rec > 0:
		hp = mini(max_hp, hp + rec)
		health_changed.emit(hp, max_hp)
		var parent := fx_layer if fx_layer != null else get_parent()
		DamageNumber.spawn(parent, global_position + Vector2(0, -42), "+%d" % rec, Color(0.55, 1.0, 0.65), false)


func _register_combo_hit() -> void:
	_hit_combo += 1
	_hit_combo_t = 2.4
	combo_landed.emit(_hit_combo)


func _spawn_lightning_strike(pos: Vector2, dmg: int) -> void:
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "lightning/lightning-strike", pos, {
		"speed": 1.45,
		"scale": 0.65,
		"max_life": 1.1,
		"z_index": 24,
	})
	for node in get_tree().get_nodes_in_group("damageable"):
		if not is_instance_valid(node) or node == self:
			continue
		if absf((node as Node2D).global_position.x - pos.x) <= 44.0 and (node as Node2D).global_position.distance_to(pos) <= 92.0:
			if node.has_method("take_damage"):
				node.call("take_damage", dmg, Vector2(0.0, -120.0), self, "lightning")


func _trigger_mini_frost(center: Vector2) -> void:
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "ice/frost-nova", center, {
		"speed": 1.6,
		"scale": 0.55,
		"max_life": 1.0,
		"z_index": 19,
	})
	for node in get_tree().get_nodes_in_group("damageable"):
		if not is_instance_valid(node) or node == self:
			continue
		if (node as Node2D).global_position.distance_to(center) <= 72.0 and node.has_method("take_damage"):
			node.call("take_damage", 12, Vector2(0.0, -40.0), self, "ice")


func _spawn_hit_spark(pos: Vector2) -> void:
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "impacts/hit-spark", pos + Vector2(0, 18), {
		"flip": facing < 0,
		"speed": 1.35,
		"scale": 0.88,
		"max_life": 0.7,
		"z_index": 25,
	})


func _spawn_ghost(tint: Color) -> void:
	var parent := fx_layer if fx_layer != null else get_parent()
	if parent == null or _sprite.sprite_frames == null:
		return
	var tex := _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if tex == null:
		return
	var g := Sprite2D.new()
	g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	g.texture = tex
	g.centered = true
	g.offset = _sprite.offset
	g.flip_h = _sprite.flip_h
	g.global_position = global_position
	g.modulate = tint
	g.z_index = 4
	parent.add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "modulate:a", 0.0, 0.18)
	tw.tween_callback(g.queue_free)


func _spawn_dust(count: int, push_vx: float) -> void:
	var parent := fx_layer if fx_layer != null else get_parent()
	if parent == null:
		return
	for i in count:
		var dot := ColorRect.new()
		dot.size = Vector2(2, 2)
		dot.color = Color(0.86, 0.82, 0.78, 0.8)
		dot.position = global_position + Vector2(randf_range(-6.0, 6.0), -2.0)
		dot.z_index = 6
		parent.add_child(dot)
		var end_pos := dot.position + Vector2(push_vx * randf_range(0.2, 0.55) + randf_range(-10.0, 10.0), randf_range(-10.0, -3.0))
		var tw := dot.create_tween()
		tw.set_parallel(true)
		tw.tween_property(dot, "position", end_pos, 0.22)
		tw.tween_property(dot, "modulate:a", 0.0, 0.22)
		tw.chain().tween_callback(dot.queue_free)


func take_damage(amount: int, knockback: Vector2, attacker: Node = null, kind: String = "") -> void:
	if _dead:
		return
	if _parry_t > 0.0:
		_parry_t = 0.0
		_parry_cd = 0.0
		_invuln_t = maxf(_invuln_t, 0.36)
		_nova_cd = maxf(0.0, _nova_cd - 1.2)
		_flash_t = 0.12
		velocity.x = -float(facing) * 45.0
		var parent_p := fx_layer if fx_layer != null else get_parent()
		DamageNumber.spawn(parent_p, global_position + Vector2(0, -44), "PARRY!", Color("#ffe866"), true)
		FxBurst.spawn(parent_p, "impacts/hit-spark", global_position + Vector2(float(facing) * 12.0, -4.0), {
			"flip": facing < 0,
			"speed": 1.4,
			"scale": 1.05,
			"max_life": 0.7,
			"z_index": 26,
		})
		request_hitstop.emit(0.11)
		request_shake.emit(4.2, 0.18)
		if attacker != null and is_instance_valid(attacker):
			if attacker.has_method("deflect"):
				attacker.call("deflect", self, true)
			elif attacker.has_method("on_parried"):
				attacker.call("on_parried", self)
			if has_blessing("parry_thunder") and attacker is Node2D:
				_spawn_lightning_strike((attacker as Node2D).global_position, 55)
		parry_landed.emit(attacker)
		return
	if _invuln_t > 0.0:
		return
	var prev_hp := hp
	hp = maxi(0, hp - amount)
	if hp > 0 and kind != "self":
		_rally_hp = maxf(_rally_hp, float(prev_hp))
		_rally_t = RALLY_HOLD
	else:
		_rally_hp = float(hp)
	health_changed.emit(hp, max_hp)
	_flash_t = 0.12
	_invuln_t = 0.85
	_hurt_t = 0.24
	_attack_idx = -1
	_attack_queued = false
	_hitbox.monitoring = false
	velocity = knockback
	_sprite.play("hurt")
	request_hitstop.emit(0.06)
	request_shake.emit(3.5, 0.18)

	var parent := fx_layer if fx_layer != null else get_parent()
	DamageNumber.spawn(parent, global_position + Vector2(0, -38), "-%d" % amount, Color(1.0, 0.35, 0.38), true)
	FxBurst.spawn(parent, "impacts/hit-spark", global_position + Vector2(0, -2), {
		"palette": "blood",
		"speed": 1.3,
		"scale": 0.75,
		"max_life": 0.7,
		"z_index": 24,
	})

	if hp <= 0:
		_dead = true
		died.emit()


func _update_anim() -> void:
	_sprite.flip_h = facing < 0
	if _dash_t > 0.0:
		if _sprite.animation != "dash":
			_sprite.play("dash")
	elif _parry_t > 0.0 or _pogo_t > 0.0 or _nova_t > 0.0 or _attack_idx >= 0 or _hurt_t > 0.0:
		return
	elif not is_on_floor():
		var air_prefix := "hammer_" if current_weapon == Weapon.HAMMER else ""
		var air_anim := air_prefix + ("jump" if velocity.y < 0.0 else "fall")
		if _sprite.animation != air_anim:
			_sprite.play(air_anim)
	elif absf(velocity.x) > 12.0:
		var run_anim := "hammer_run" if current_weapon == Weapon.HAMMER else "run"
		if _sprite.animation != run_anim:
			_sprite.play(run_anim)
	else:
		var idle_anim := "hammer_idle" if current_weapon == Weapon.HAMMER else "idle"
		if _sprite.animation != idle_anim:
			_sprite.play(idle_anim)
