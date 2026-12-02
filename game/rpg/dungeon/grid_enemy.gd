class_name GridEnemy
extends Node3D

## Turn-based grid enemy entity with PixelBaker visuals, 3D HP bar,
## BFS pathfinding, and dangerous-tile attack telegraphs.

const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")
const Data := preload("res://game/rpg/data/dungeon_map_data.gd")

const HOP_DURATION := 0.12
const HOP_ARC_HEIGHT := 0.22

var enemy_type: String = "raider"
var display_name: String = "掠夺者"
var grid_pos: Vector2i = Vector2i.ZERO
var facing: Vector2i = Vector2i(-1, 0)

var max_hp: int = 24
var hp: int = 24
var atk: int = 6
var alive: bool = true

var is_telegraphing: bool = false
var telegraph_cells: Array[Vector2i] = []
var telegraph_kind: String = "melee" # melee | ranged | slam | explode
var telegraph_dir: Vector2i = Vector2i.ZERO
var recovery_turns: int = 0
var frozen_turns: int = 0
var stun_turns: int = 0
var boss_phase: int = 1
var _boss_pattern_idx: int = 0
var _boss_summoned_phase2: bool = false

var _sprite: HD2DSpriteScript
var _sprite_base_y: float = 0.0
var _pixel_size: float = 0.042
var _hp_root: Node3D
var _hp_fill: MeshInstance3D
var _hp_fill_mat: StandardMaterial3D
var _warn_badge: MeshInstance3D
var _warn_mat: StandardMaterial3D

var _hopping: bool = false
var _hop_t: float = 0.0
var _hop_from: Vector3 = Vector3.ZERO
var _hop_to: Vector3 = Vector3.ZERO
var _time_acc: float = 0.0


func setup(p_type: String, p_grid: Vector2i, world_pos: Vector3, floor_num: int = 1) -> void:
	enemy_type = p_type
	grid_pos = p_grid
	global_position = world_pos

	match enemy_type:
		"raider":
			display_name = "暗影掠夺者"
			max_hp = 24 + (floor_num - 1) * 6
			atk = 6 + (floor_num - 1)
			_pixel_size = 0.042
		"archer":
			display_name = "遗迹弓手"
			max_hp = 14 + (floor_num - 1) * 4
			atk = 5 + (floor_num - 1)
			_pixel_size = 0.042
		"brute":
			display_name = "重甲蛮兵"
			max_hp = 38 + (floor_num - 1) * 10
			atk = 10 + (floor_num - 1) * 2
			_pixel_size = 0.048
		"bomber":
			display_name = "自爆魔偶"
			max_hp = 15 + (floor_num - 1) * 4
			atk = 12 + (floor_num - 1) * 2
			_pixel_size = 0.042
		"boss":
			display_name = "暗影重锤领主"
			max_hp = 85 + (floor_num - 1) * 25
			atk = 12 + (floor_num - 1) * 2
			_pixel_size = 0.056
		_:
			display_name = "魔物"
			max_hp = 24
			atk = 6
			_pixel_size = 0.042

	hp = max_hp
	alive = true

	if _sprite == null:
		_build_visuals()
	else:
		_sprite.setup_frames(PixelBaker.get_enemy_frames(enemy_type), "idle", _pixel_size, true)
	_update_hp_bar()


func _build_visuals() -> void:
	_sprite_base_y = (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * _pixel_size
	_sprite = HD2DSpriteScript.new()
	_sprite.setup_frames(PixelBaker.get_enemy_frames(enemy_type), "idle", _pixel_size, true)
	_sprite.position = Vector3(0.0, _sprite_base_y, 0.0)
	_sprite.rotation_degrees.x = -10.0
	_sprite.flip_h = true
	_sprite.animation_finished.connect(_on_sprite_anim_finished)
	add_child(_sprite)

	# Miniature 3D HP bar above head
	var bar_y := 1.48 if enemy_type != "boss" else 1.95
	var bar_w := 0.86 if enemy_type != "boss" else 1.25
	_hp_root = Node3D.new()
	_hp_root.position = Vector3(0.0, bar_y, 0.08)
	add_child(_hp_root)

	var bg := MeshInstance3D.new()
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(bar_w + 0.06, 0.12, 0.04)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.08, 0.09, 0.14, 0.92)
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.mesh = bg_box
	bg.material_override = bg_mat
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_root.add_child(bg)

	_hp_fill = MeshInstance3D.new()
	var fg_box := BoxMesh.new()
	fg_box.size = Vector3(bar_w, 0.07, 0.05)
	_hp_fill_mat = StandardMaterial3D.new()
	_hp_fill_mat.albedo_color = Color("#ff3b52")
	_hp_fill_mat.emission_enabled = true
	_hp_fill_mat.emission = Color("#ff223a")
	_hp_fill_mat.emission_energy_multiplier = 0.8
	_hp_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hp_fill.mesh = fg_box
	_hp_fill.material_override = _hp_fill_mat
	_hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hp_fill.set_meta("full_w", bar_w)
	_hp_root.add_child(_hp_fill)

	# Glowing warning diamond above HP bar when telegraphing
	_warn_badge = MeshInstance3D.new()
	var wbox := BoxMesh.new()
	wbox.size = Vector3(0.18, 0.18, 0.18)
	_warn_mat = StandardMaterial3D.new()
	_warn_mat.albedo_color = Color("#ffbe3b")
	_warn_mat.emission_enabled = true
	_warn_mat.emission = Color("#ff4733")
	_warn_mat.emission_energy_multiplier = 2.0
	_warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_warn_badge.mesh = wbox
	_warn_badge.material_override = _warn_mat
	_warn_badge.position = Vector3(0.0, 0.24, 0.0)
	_warn_badge.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	_warn_badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_warn_badge.visible = false
	_hp_root.add_child(_warn_badge)


func _on_sprite_anim_finished(anim_name: String) -> void:
	if not alive:
		return
	if anim_name == "attack" or anim_name == "hurt":
		if is_telegraphing:
			_sprite.play("windup")
		else:
			_sprite.play("idle")


func set_facing(dir_vec: Vector2i) -> void:
	if dir_vec != Vector2i.ZERO:
		facing = dir_vec
	if dir_vec.x != 0 and _sprite != null:
		_sprite.flip_h = dir_vec.x < 0


func hop_to(new_grid: Vector2i, target_world: Vector3) -> void:
	grid_pos = new_grid
	_hop_from = global_position
	_hop_to = target_world
	_hop_t = 0.0
	_hopping = true
	if _sprite != null:
		_sprite.play("walk")


func play_attack_anim() -> void:
	if _sprite != null:
		_sprite.play("attack", true)


func start_telegraph(cells: Array[Vector2i], kind: String, dir_vec: Vector2i) -> void:
	is_telegraphing = true
	recovery_turns = 0
	telegraph_cells = cells
	telegraph_kind = kind
	telegraph_dir = dir_vec
	if dir_vec != Vector2i.ZERO:
		set_facing(dir_vec)
	_refresh_status_tint()
	if _sprite != null:
		_sprite.play("windup", true)
	if _warn_badge != null:
		_warn_badge.visible = true


func clear_telegraph() -> void:
	is_telegraphing = false
	telegraph_cells.clear()
	if _warn_badge != null:
		_warn_badge.visible = false


func set_recovery(turns: int) -> void:
	recovery_turns = maxi(0, turns)
	_refresh_status_tint()


func consume_recovery_turn() -> bool:
	if recovery_turns <= 0:
		return false
	recovery_turns -= 1
	_refresh_status_tint()
	return true


func apply_freeze(turns: int) -> void:
	frozen_turns = maxi(frozen_turns, turns)
	clear_telegraph()
	_refresh_status_tint()


func consume_freeze() -> void:
	frozen_turns = 0
	_refresh_status_tint()


func is_frozen() -> bool:
	return frozen_turns > 0


func apply_stun(turns: int) -> void:
	stun_turns = maxi(stun_turns, turns)
	clear_telegraph()
	_refresh_status_tint()


func consume_skip_turn() -> String:
	if frozen_turns > 0:
		frozen_turns -= 1
		_refresh_status_tint()
		return "frozen"
	if stun_turns > 0:
		stun_turns -= 1
		_refresh_status_tint()
		return "stunned"
	if recovery_turns > 0:
		recovery_turns -= 1
		_refresh_status_tint()
		return "recovery"
	return ""


func check_boss_phase_transition() -> bool:
	if enemy_type != "boss" or boss_phase >= 2 or not alive:
		return false
	if hp <= max_hp / 2:
		boss_phase = 2
		atk += 3
		_refresh_status_tint()
		return true
	return false


func _refresh_status_tint() -> void:
	if _sprite == null:
		return
	if frozen_turns > 0:
		_sprite.set_tint(Color(0.45, 0.88, 1.35, 1.0))
	elif stun_turns > 0:
		_sprite.set_tint(Color(1.0, 0.86, 0.45, 1.0))
	elif recovery_turns > 0:
		_sprite.set_tint(Color(0.68, 0.86, 1.0, 1.0))
	elif enemy_type == "boss" and boss_phase >= 2:
		_sprite.set_tint(Color(1.25, 0.58, 0.78, 1.0))
	else:
		_sprite.set_tint(Color.WHITE)


func is_vulnerable() -> bool:
	return recovery_turns > 0 or stun_turns > 0


func take_damage(amount: int) -> bool:
	if not alive:
		return false
	hp = maxi(0, hp - amount)
	_update_hp_bar()
	if _sprite != null:
		_sprite.flash_hit(Color(1.0, 0.95, 0.9, 1.0), 0.12)

	if hp <= 0:
		alive = false
		clear_telegraph()
		if _hp_root != null:
			_hp_root.visible = false
		if _sprite != null:
			_sprite.play("dead", true)
		var tw := create_tween()
		tw.tween_interval(0.20)
		tw.tween_property(self, "scale", Vector3(0.05, 0.05, 0.05), 0.14)
		tw.finished.connect(queue_free)
		return true

	if _sprite != null:
		_sprite.play("hurt", true)
	return false


func _update_hp_bar() -> void:
	if _hp_fill == null:
		return
	var ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	var full_w := float(_hp_fill.get_meta("full_w", 0.86))
	_hp_fill.scale.x = maxf(0.001, ratio)
	_hp_fill.position.x = -(full_w * (1.0 - ratio)) * 0.5


func _process(delta: float) -> void:
	_time_acc += delta
	if _warn_badge != null and _warn_badge.visible:
		var pulse := 1.0 + sin(_time_acc * 9.0) * 0.22
		_warn_badge.scale = Vector3(pulse, pulse, pulse)
		_warn_badge.rotation.y += delta * 2.8

	if _hopping:
		_hop_t += delta / HOP_DURATION
		if _hop_t >= 1.0:
			_hopping = false
			global_position = _hop_to
			if _sprite != null:
				_sprite.position.y = _sprite_base_y
				if alive:
					_sprite.play("windup" if is_telegraphing else "idle")
		else:
			var xz := _hop_from.lerp(_hop_to, _hop_t)
			var arc := sin(_hop_t * PI) * HOP_ARC_HEIGHT
			global_position = Vector3(xz.x, xz.y, xz.z)
			if _sprite != null:
				_sprite.position.y = _sprite_base_y + arc


## Decide whether to initiate a telegraph or take 1 step toward the player.
## Returns {"action": "telegraph"|"move"|"idle", "next_grid": Vector2i}.
func decide_turn_action(room: Data.RoomData, player_grid: Vector2i, occupied_cells: Dictionary) -> Dictionary:
	var diff := player_grid - grid_pos
	var manhattan := absi(diff.x) + absi(diff.y)
	var chebyshev := maxi(absi(diff.x), absi(diff.y))
	var cardinal := _dominant_cardinal(diff)

	match enemy_type:
		"raider":
			if manhattan == 1:
				start_telegraph([player_grid], "melee", diff)
				return {"action": "telegraph", "next_grid": grid_pos}
			var step := _bfs_next_step(room, grid_pos, player_grid, occupied_cells, true)
			if step != grid_pos:
				return {"action": "move", "next_grid": step}

		"archer":
			var los_cells := _check_archer_los(room, grid_pos, player_grid, 6)
			if not los_cells.is_empty():
				start_telegraph(los_cells, "ranged", _dominant_cardinal(diff))
				return {"action": "telegraph", "next_grid": grid_pos}
			var align_step := _bfs_next_step_to_archer_vantage(room, grid_pos, player_grid, occupied_cells)
			if align_step != grid_pos:
				return {"action": "move", "next_grid": align_step}

		"brute":
			if chebyshev <= 2:
				var center := grid_pos + cardinal
				var cells := _collect_3x3_cells(room, center)
				if not cells.has(player_grid):
					cells = _collect_3x3_cells(room, player_grid)
				start_telegraph(cells, "slam", cardinal)
				return {"action": "telegraph", "next_grid": grid_pos}
			var b_step := _bfs_next_step(room, grid_pos, player_grid, occupied_cells, true)
			if b_step != grid_pos:
				return {"action": "move", "next_grid": b_step}

		"boss":
			var use_wave := (_boss_pattern_idx % 2 == 1)
			_boss_pattern_idx += 1
			if use_wave:
				var wave_cells := _collect_boss_wave_cells(room, grid_pos, boss_phase >= 2)
				start_telegraph(wave_cells, "slam", cardinal)
				return {"action": "telegraph", "next_grid": grid_pos}
			if chebyshev <= 3 or boss_phase >= 2:
				var center := player_grid if boss_phase >= 2 else (grid_pos + cardinal)
				var cells := _collect_3x3_cells(room, center)
				if not cells.has(player_grid):
					cells = _collect_3x3_cells(room, player_grid)
				start_telegraph(cells, "slam", cardinal)
				return {"action": "telegraph", "next_grid": grid_pos}
			var boss_step := _bfs_next_step(room, grid_pos, player_grid, occupied_cells, true)
			if boss_step != grid_pos:
				return {"action": "move", "next_grid": boss_step}

		"bomber":
			if chebyshev <= 1:
				var cells := _collect_3x3_cells(room, grid_pos)
				start_telegraph(cells, "explode", cardinal)
				return {"action": "telegraph", "next_grid": grid_pos}
			var m_step := _bfs_next_step(room, grid_pos, player_grid, occupied_cells, true)
			if m_step != grid_pos:
				return {"action": "move", "next_grid": m_step}

	set_facing(cardinal)
	return {"action": "idle", "next_grid": grid_pos}


func _check_archer_los(room: Data.RoomData, from: Vector2i, target: Vector2i, max_range: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if from.x != target.x and from.y != target.y:
		return out
	var dir := Vector2i(signi(target.x - from.x), signi(target.y - from.y))
	if dir == Vector2i.ZERO:
		return out
	var dist := absi(target.x - from.x) + absi(target.y - from.y)
	if dist > max_range:
		return out

	# Verify unobstructed path up to target, then extend ray up to max_range or wall/pillar
	for step in range(1, max_range + 1):
		var c := from + dir * step
		if c.x < 0 or c.y < 0 or c.x >= Data.ROOM_W or c.y >= Data.ROOM_H:
			break
		var t := room.get_tile(c.x, c.y)
		if t == Data.TileType.WALL or t == Data.TileType.PILLAR:
			if step <= dist:
				return []
			break
		out.append(c)
	return out


func _collect_3x3_cells(room: Data.RoomData, center: Vector2i) -> Array[Vector2i]:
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


func _collect_boss_wave_cells(room: Data.RoomData, origin: Vector2i, include_diag: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	if include_diag:
		dirs.append_array([Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)])
	var max_r := 5 if include_diag else 4
	for d in dirs:
		for step in range(1, max_r + 1):
			var c := origin + d * step
			if c.x < 0 or c.y < 0 or c.x >= Data.ROOM_W or c.y >= Data.ROOM_H:
				break
			var t := room.get_tile(c.x, c.y)
			if t == Data.TileType.WALL or t == Data.TileType.PILLAR:
				break
			out.append(c)
	return out


func _bfs_next_step(room: Data.RoomData, start: Vector2i, goal: Vector2i, occupied: Dictionary, stop_adjacent: bool) -> Vector2i:
	var queue: Array[Vector2i] = [start]
	var parent: Dictionary = {start: start}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var found := Vector2i(-1, -1)

	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front()
		if curr == goal or (stop_adjacent and absi(curr.x - goal.x) + absi(curr.y - goal.y) == 1 and curr != start):
			found = curr
			break
		for d in dirs:
			var nxt: Vector2i = curr + d
			if parent.has(nxt):
				continue
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= Data.ROOM_W or nxt.y >= Data.ROOM_H:
				continue
			if not room.is_walkable(nxt.x, nxt.y):
				continue
			if nxt != goal and occupied.has(nxt):
				continue
			parent[nxt] = curr
			queue.append(nxt)

	if found.x < 0:
		# Fallback greedy step if blocked
		var best := start
		var best_dist := absi(start.x - goal.x) + absi(start.y - goal.y)
		for d in dirs:
			var nxt: Vector2i = start + d
			if room.is_walkable(nxt.x, nxt.y) and not occupied.has(nxt) and nxt != goal:
				var nd := absi(nxt.x - goal.x) + absi(nxt.y - goal.y)
				if nd < best_dist:
					best_dist = nd
					best = nxt
		return best

	var step := found
	while parent.get(step, start) != start:
		step = parent[step]
	if step == goal or occupied.has(step):
		return start
	return step


func _bfs_next_step_to_archer_vantage(room: Data.RoomData, start: Vector2i, player_grid: Vector2i, occupied: Dictionary) -> Vector2i:
	var queue: Array[Vector2i] = [start]
	var parent: Dictionary = {start: start}
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var found := Vector2i(-1, -1)

	while not queue.is_empty():
		var curr: Vector2i = queue.pop_front()
		if curr != start:
			var d := absi(curr.x - player_grid.x) + absi(curr.y - player_grid.y)
			if d >= 1 and d <= 6 and not _check_archer_los(room, curr, player_grid, 6).is_empty():
				found = curr
				break
		for dv in dirs:
			var nxt: Vector2i = curr + dv
			if parent.has(nxt):
				continue
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= Data.ROOM_W or nxt.y >= Data.ROOM_H:
				continue
			if not room.is_walkable(nxt.x, nxt.y):
				continue
			if occupied.has(nxt) or nxt == player_grid:
				continue
			parent[nxt] = curr
			queue.append(nxt)

	if found.x < 0:
		return _bfs_next_step(room, start, player_grid, occupied, true)

	var step := found
	while parent.get(step, start) != start:
		step = parent[step]
	return step


func _dominant_cardinal(diff: Vector2i) -> Vector2i:
	if absi(diff.x) >= absi(diff.y):
		return Vector2i(signi(diff.x), 0) if diff.x != 0 else Vector2i(1, 0)
	return Vector2i(0, signi(diff.y))
