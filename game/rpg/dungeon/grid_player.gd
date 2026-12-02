class_name GridPlayer
extends Node3D

## Strict step-by-step turn-based grid player for the HD-2D dungeon.
## Supports Sword / Hammer / Bow switching (Tab) and Q/E/F active skills.

signal step_requested(dir_vec: Vector2i)
signal attack_requested()
signal wait_requested()
signal weapon_switch_requested()
signal skill_requested(skill_id: String)
signal potion_requested()
signal hop_finished()

const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")
const Data := preload("res://game/rpg/data/dungeon_map_data.gd")
const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")

const PIXEL_SIZE := 0.042
const HOP_DURATION := 0.12
const HOP_ARC_HEIGHT := 0.28
const HOLD_REPEAT_DELAY := 0.22

var grid_pos: Vector2i = Vector2i(6, 4)
var facing: Vector2i = Vector2i(1, 0)
var input_locked: bool = false

var max_hp: int = 50
var hp: int = 50
var max_sp: int = 6
var sp: int = 2
var sword_atk: int = 16
var weapon_forge_levels: Dictionary = {"sword": 0, "hammer": 0, "bow": 0}
var current_weapon: String = "sword"
var parry_active: bool = false
var alive: bool = true

var _sprite: HD2DSpriteScript
var _tile_marker: MeshInstance3D
var _facing_pip: MeshInstance3D
var _parry_ring: MeshInstance3D
var _chest_light: OmniLight3D

var _hopping: bool = false
var _hop_t: float = 0.0
var _hop_arc_h: float = HOP_ARC_HEIGHT
var _hop_from: Vector3 = Vector3.ZERO
var _hop_to: Vector3 = Vector3.ZERO
var _hold_timer: float = 0.0
var _sprite_base_y: float = 0.0
var _slash_idx: int = 0


func _ready() -> void:
	_sprite_base_y = (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * PIXEL_SIZE

	_sprite = HD2DSpriteScript.new()
	_sprite.setup_frames(PixelBaker.get_hero_frames(), "idle", PIXEL_SIZE, true)
	_sprite.position = Vector3(0.0, _sprite_base_y, 0.0)
	_sprite.rotation_degrees.x = -10.0
	_sprite.animation_finished.connect(_on_sprite_anim_finished)
	add_child(_sprite)

	# Glowing cyan tile highlight under player
	_tile_marker = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(Data.TILE_SIZE * 0.86, Data.TILE_SIZE * 0.86)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.26, 0.92, 1.0, 0.28)
	pmat.emission_enabled = true
	pmat.emission = Color("#42f5ff")
	pmat.emission_energy_multiplier = 0.9
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pm.material = pmat
	_tile_marker.mesh = pm
	_tile_marker.position = Vector3(0.0, 0.025, 0.0)
	_tile_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tile_marker)

	# Facing indicator pip on edge of player's tile
	_facing_pip = MeshInstance3D.new()
	var fbox := BoxMesh.new()
	fbox.size = Vector3(0.24, 0.04, 0.24)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("#7ff7ff")
	fmat.emission_enabled = true
	fmat.emission = Color("#42f5ff")
	fmat.emission_energy_multiplier = 1.6
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_facing_pip.mesh = fbox
	_facing_pip.material_override = fmat
	_facing_pip.rotation_degrees.y = 45.0
	_facing_pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_facing_pip)
	_update_facing_pip()

	# Parry aura ring
	_parry_ring = MeshInstance3D.new()
	var rmesh := PlaneMesh.new()
	rmesh.size = Vector2(Data.TILE_SIZE * 1.02, Data.TILE_SIZE * 1.02)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.45, 0.95, 1.0, 0.50)
	rmat.emission_enabled = true
	rmat.emission = Color("#ffe066")
	rmat.emission_energy_multiplier = 1.8
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_parry_ring.mesh = rmesh
	_parry_ring.material_override = rmat
	_parry_ring.position = Vector3(0.0, 0.045, 0.0)
	_parry_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parry_ring.visible = false
	add_child(_parry_ring)

	_chest_light = OmniLight3D.new()
	_chest_light.light_color = Color("#42f5ff")
	_chest_light.light_energy = 0.85
	_chest_light.omni_range = 3.4
	_chest_light.shadow_enabled = false
	_chest_light.position = Vector3(0.0, 0.95, 0.35)
	add_child(_chest_light)


func reset_stats() -> void:
	max_hp = 50
	hp = max_hp
	max_sp = 6
	sp = 2
	sword_atk = 16
	weapon_forge_levels = {"sword": 0, "hammer": 0, "bow": 0}
	current_weapon = "sword"
	parry_active = false
	if _parry_ring != null:
		_parry_ring.visible = false
	alive = true
	scale = Vector3.ONE
	visible = true
	if _sprite != null:
		_sprite.play(_idle_anim())


func set_weapon(weapon_id: String) -> void:
	if Catalog.WEAPONS.has(weapon_id):
		current_weapon = weapon_id
		if _sprite != null and not _hopping:
			_sprite.play(_idle_anim())


func cycle_weapon() -> String:
	var idx := Catalog.WEAPON_ORDER.find(current_weapon)
	var nxt: String = Catalog.WEAPON_ORDER[(idx + 1) % Catalog.WEAPON_ORDER.size()]
	set_weapon(nxt)
	return nxt


func get_weapon_atk(weapon_id: String = "") -> int:
	var wid := current_weapon if weapon_id.is_empty() else weapon_id
	var base := int(Catalog.WEAPONS.get(wid, {}).get("base_atk", 16))
	var forge_bonus := int(weapon_forge_levels.get(wid, 0)) * 3
	var run_bonus := maxi(0, sword_atk - 16)
	return base + forge_bonus + run_bonus


func _idle_anim() -> String:
	return "hammer_idle" if current_weapon == "hammer" else "idle"


func _run_anim() -> String:
	return "hammer_run" if current_weapon == "hammer" else "run"


func _on_sprite_anim_finished(anim_name: String) -> void:
	if not alive:
		return
	if anim_name.begins_with("slash_") or anim_name.begins_with("hammer_") or anim_name == "hurt" or anim_name == "cast":
		if not parry_active:
			_sprite.play(_idle_anim())


func teleport_to(new_grid: Vector2i, world_pos: Vector3) -> void:
	grid_pos = new_grid
	_hopping = false
	global_position = world_pos
	_sprite.position.y = _sprite_base_y
	_sprite.play(_idle_anim())


func hop_to(new_grid: Vector2i, target_world: Vector3, arc_height: float = HOP_ARC_HEIGHT, use_jump_anim: bool = false) -> void:
	grid_pos = new_grid
	_hop_from = global_position
	_hop_to = target_world
	_hop_t = 0.0
	_hop_arc_h = arc_height
	_hopping = true
	if use_jump_anim:
		_sprite.play("hammer_jump" if current_weapon == "hammer" else "jump", true)
	else:
		_sprite.play(_run_anim())


func bump_against(dir_vec: Vector2i) -> void:
	_hop_from = global_position
	_hop_to = global_position + Vector3(float(dir_vec.x) * 0.14, 0.0, float(dir_vec.y) * 0.14)
	var tw := create_tween()
	tw.tween_property(self, "global_position", _hop_to, 0.05)
	tw.tween_property(self, "global_position", _hop_from, 0.06)


func play_weapon_attack(dir_vec: Vector2i) -> void:
	set_facing(dir_vec)
	match current_weapon:
		"hammer":
			_sprite.play("hammer_slam", true)
		"bow":
			_sprite.play("cast", true)
		_:
			var anims := ["slash_1", "slash_2", "slash_3"]
			_sprite.play(anims[_slash_idx % anims.size()], true)
			_slash_idx += 1
	var origin := global_position
	var lunge := origin + Vector3(float(dir_vec.x) * 0.22, 0.0, float(dir_vec.y) * 0.22)
	var tw := create_tween()
	tw.tween_property(self, "global_position", lunge, 0.05)
	tw.tween_property(self, "global_position", origin, 0.08)


func play_sword_slash(dir_vec: Vector2i) -> void:
	play_weapon_attack(dir_vec)


func play_cast_anim() -> void:
	_sprite.play("cast", true)


func set_parry_stance(active: bool) -> void:
	parry_active = active
	if _parry_ring != null:
		_parry_ring.visible = active
	if active:
		_sprite.play("parry", true)
	elif alive and not _hopping:
		_sprite.play(_idle_anim())


func play_wait_pulse() -> void:
	_sprite.play("parry", true)
	var tw := create_tween()
	tw.tween_property(_sprite, "position:y", _sprite_base_y + 0.08, 0.05)
	tw.tween_property(_sprite, "position:y", _sprite_base_y, 0.06)
	tw.finished.connect(func() -> void:
		if alive and not _hopping and not parry_active:
			_sprite.play(_idle_anim())
	)


func take_damage(amount: int) -> bool:
	if not alive:
		return false
	hp = maxi(0, hp - amount)
	_sprite.flash_hit(Color(1.0, 0.25, 0.3, 1.0), 0.16)
	if hp <= 0:
		alive = false
		set_parry_stance(false)
		_sprite.play("hurt", true)
		return true
	_sprite.play("hurt", true)
	return false


func gain_sp(amount: int) -> void:
	sp = mini(max_sp, sp + amount)


func spend_sp(amount: int) -> bool:
	if sp < amount:
		return false
	sp -= amount
	return true


func heal(amount: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + amount)
	return hp - before


func add_max_hp(amount: int) -> void:
	max_hp += amount
	hp = mini(max_hp, hp + amount)


func get_sword_cleave_cells(room: Data.RoomData, from_pos: Vector2i = Vector2i(-999, -999)) -> Array[Vector2i]:
	var origin := grid_pos if from_pos.x < -100 else from_pos
	var front := origin + facing
	var perp := Vector2i(-facing.y, facing.x)
	var candidates := [front, front + perp, front - perp]
	var out: Array[Vector2i] = []
	for c in candidates:
		if c.x < 0 or c.y < 0 or c.x >= Data.ROOM_W or c.y >= Data.ROOM_H:
			continue
		var t := room.get_tile(c.x, c.y)
		if t != Data.TileType.WALL and t != Data.TileType.PILLAR:
			out.append(c)
	return out


func get_hammer_cells(room: Data.RoomData) -> Array[Vector2i]:
	var center := grid_pos + facing * 2
	var out: Array[Vector2i] = []
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := Vector2i(center.x + dx, center.y + dy)
			if c.x < 0 or c.y < 0 or c.x >= Data.ROOM_W or c.y >= Data.ROOM_H:
				continue
			var t := room.get_tile(c.x, c.y)
			if t != Data.TileType.WALL and t != Data.TileType.PILLAR:
				out.append(c)
	return out


func get_bow_cells(room: Data.RoomData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for step in range(1, 5):
		var c := grid_pos + facing * step
		if c.x < 0 or c.y < 0 or c.x >= Data.ROOM_W or c.y >= Data.ROOM_H:
			break
		var t := room.get_tile(c.x, c.y)
		if t == Data.TileType.WALL or t == Data.TileType.PILLAR:
			break
		out.append(c)
	return out


func get_surround_3x3_cells(room: Data.RoomData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var c := Vector2i(grid_pos.x + dx, grid_pos.y + dy)
			if c.x < 0 or c.y < 0 or c.x >= Data.ROOM_W or c.y >= Data.ROOM_H:
				continue
			var t := room.get_tile(c.x, c.y)
			if t != Data.TileType.WALL and t != Data.TileType.PILLAR:
				out.append(c)
	return out


func set_facing(dir_vec: Vector2i) -> void:
	if dir_vec == Vector2i.ZERO:
		return
	facing = dir_vec
	if dir_vec.x != 0:
		_sprite.flip_h = dir_vec.x < 0
	_update_facing_pip()


func _update_facing_pip() -> void:
	if _facing_pip == null:
		return
	var offset := Data.TILE_SIZE * 0.44
	_facing_pip.position = Vector3(float(facing.x) * offset, 0.04, float(facing.y) * offset)


func _unhandled_input(event: InputEvent) -> void:
	if input_locked or _hopping or not alive:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var dir := _dir_from_keycode(event.keycode)
		if dir != Vector2i.ZERO:
			_hold_timer = HOLD_REPEAT_DELAY
			step_requested.emit(dir)
			return
		match event.keycode:
			KEY_J, KEY_Z:
				attack_requested.emit()
			KEY_SPACE, KEY_X, KEY_PERIOD:
				wait_requested.emit()
			KEY_TAB:
				weapon_switch_requested.emit()
			KEY_Q:
				skill_requested.emit("lunge")
			KEY_E:
				skill_requested.emit("frost_nova")
			KEY_F:
				skill_requested.emit("parry")
			KEY_C:
				potion_requested.emit()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		attack_requested.emit()


func _process(delta: float) -> void:
	if _hopping:
		_hop_t += delta / HOP_DURATION
		if _hop_t >= 1.0:
			_hopping = false
			global_position = _hop_to
			_sprite.position.y = _sprite_base_y
			_sprite.play(_idle_anim())
			hop_finished.emit()
		else:
			var t := _hop_t
			var xz := _hop_from.lerp(_hop_to, t)
			var arc := sin(t * PI) * _hop_arc_h
			global_position = Vector3(xz.x, xz.y, xz.z)
			_sprite.position.y = _sprite_base_y + arc
		return

	if input_locked or not alive:
		return

	var held_dir := _get_held_dir()
	if held_dir != Vector2i.ZERO:
		_hold_timer -= delta
		if _hold_timer <= 0.0:
			_hold_timer = HOLD_REPEAT_DELAY * 0.72
			step_requested.emit(held_dir)
	else:
		_hold_timer = 0.0


func _dir_from_keycode(code: int) -> Vector2i:
	match code:
		KEY_W, KEY_UP:
			return Vector2i(0, -1)
		KEY_S, KEY_DOWN:
			return Vector2i(0, 1)
		KEY_A, KEY_LEFT:
			return Vector2i(-1, 0)
		KEY_D, KEY_RIGHT:
			return Vector2i(1, 0)
	return Vector2i.ZERO


func _get_held_dir() -> Vector2i:
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		return Vector2i(0, -1)
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		return Vector2i(0, 1)
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		return Vector2i(-1, 0)
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		return Vector2i(1, 0)
	return Vector2i.ZERO
