class_name DungeonController
extends Node3D

## Step 4/5 Dungeon Controller: strict turn-based combat, dangerous telegraphs,
## pushable wood/stone crates, water-bridging, pressure-plate puzzles, periodic spikes,
## chain-exploding barrels, 3 weapons, 3 skills, relics, Boss phases, and extraction portals.

signal return_to_village_requested(summary: Dictionary)

const Data := preload("res://game/rpg/data/dungeon_map_data.gd")
const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")
const SaveDataScript := preload("res://game/rpg/data/rpg_save_data.gd")
const Generator := preload("res://game/rpg/dungeon/dungeon_generator.gd")
const Builder := preload("res://game/rpg/dungeon/room_builder_3d.gd")
const PlayerScript := preload("res://game/rpg/dungeon/grid_player.gd")
const EnemyScript := preload("res://game/rpg/dungeon/grid_enemy.gd")
const InteractableScript := preload("res://game/rpg/dungeon/grid_interactables.gd")
const HudScript := preload("res://game/rpg/ui/dungeon_hud.gd")
const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")

const CAM_OFFSET := Vector3(0.0, 12.6, 18.0)
const CAM_PITCH_DEG := -35.0
const CAM_FOV := 32.0
const SPIKE_DAMAGE := 8
const BARREL_DAMAGE := 22

enum TurnState {
	PLAYER_INPUT,
	PLAYER_ACT,
	ENV_PHASE,
	ENEMY_PHASE,
	CHECK_CLEAR,
	GAME_OVER,
}

var _map_data: Data
var _current_coord: Vector2i = Vector2i(3, 3)
var _turns: int = 0
var _kills: int = 0
var _gold: int = 0
var _wood: int = 0
var _stone: int = 0
var _mithril: int = 0
var _soul_crystal: int = 0
var _potions: int = 0
var _max_potions: int = 0
var _puzzles_solved: int = 0
var _bosses_slain: int = 0
var _rescued_npcs: Array[String] = []
var _relics: Array[String] = []
var _step_counter: int = 0
var _swift_ready: bool = false
var _ember_ready: bool = false
var _spike_phase: int = 0

var _turn_state: int = TurnState.PLAYER_INPUT
var _floor_gen_id: int = 0

var _rooms_root: Node3D
var _interactables_root: Node3D
var _enemies_root: Node3D
var _telegraph_root: Node3D
var _flash_tile_root: Node3D
var _fx_root: Node3D

var _room_nodes: Dictionary = {} # Vector2i -> Node3D
var _enemies: Array[EnemyScript] = []
var _interactables: Array[InteractableScript] = []
var _active_modal_obj: InteractableScript = null

var _builder: Builder
var _player: PlayerScript
var _camera: Camera3D
var _cam_attrs: CameraAttributesPractical
var _world_env: WorldEnvironment
var _env: Environment
var _sun: DirectionalLight3D
var _hud: HudScript
var _tilt_shift_rect: ColorRect

var _telegraph_mat: StandardMaterial3D
var _telegraph_edge_mat: StandardMaterial3D

var _use_hw_dof: bool = false
var _dof_enabled: bool = true
var _glow_enabled: bool = true
var _transitioning: bool = false
var _time_acc: float = 0.0
var _cam_base_pos: Vector3 = Vector3.ZERO
var _shake_timer: float = 0.0
var _shake_amp: float = 0.0
var _save_data: SaveDataScript = null
var _initial_floor: int = 1


func setup_from_save(p_save: SaveDataScript, start_floor: int = 1) -> void:
	_save_data = p_save
	_initial_floor = maxi(1, start_floor)


func _ready() -> void:
	_builder = Builder.new()
	_init_combat_materials()
	_setup_environment()
	_setup_lighting()
	_setup_camera()

	_rooms_root = Node3D.new()
	_rooms_root.name = "Rooms"
	add_child(_rooms_root)

	_telegraph_root = Node3D.new()
	_telegraph_root.name = "Telegraphs"
	add_child(_telegraph_root)

	_flash_tile_root = Node3D.new()
	_flash_tile_root.name = "FlashTiles"
	add_child(_flash_tile_root)

	_interactables_root = Node3D.new()
	_interactables_root.name = "Interactables"
	add_child(_interactables_root)

	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	add_child(_enemies_root)

	_fx_root = Node3D.new()
	_fx_root.name = "CombatFX"
	add_child(_fx_root)

	_player = PlayerScript.new()
	_player.step_requested.connect(_on_player_step_requested)
	_player.attack_requested.connect(_on_player_attack_requested)
	_player.wait_requested.connect(_on_player_wait_requested)
	_player.weapon_switch_requested.connect(_on_player_weapon_switch_requested)
	_player.skill_requested.connect(_on_player_skill_requested)
	_player.potion_requested.connect(_on_player_potion_requested)
	_player.hop_finished.connect(_on_player_hop_finished)
	add_child(_player)

	_hud = HudScript.new()
	_hud.modal_choice_selected.connect(_on_modal_choice_selected)
	add_child(_hud)

	_generate_floor(_initial_floor, 0)


func _init_combat_materials() -> void:
	_telegraph_mat = StandardMaterial3D.new()
	_telegraph_mat.albedo_color = Color(1.0, 0.14, 0.20, 0.36)
	_telegraph_mat.emission_enabled = true
	_telegraph_mat.emission = Color("#ff2233")
	_telegraph_mat.emission_energy_multiplier = 1.15
	_telegraph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_telegraph_edge_mat = StandardMaterial3D.new()
	_telegraph_edge_mat.albedo_color = Color(1.0, 0.36, 0.42, 0.85)
	_telegraph_edge_mat.emission_enabled = true
	_telegraph_edge_mat.emission = Color("#ff4757")
	_telegraph_edge_mat.emission_energy_multiplier = 1.6
	_telegraph_edge_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_telegraph_edge_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_telegraph_edge_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED


func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#060914")
	sky_mat.sky_horizon_color = Color("#131c36")
	sky_mat.ground_bottom_color = Color("#050710")
	sky_mat.ground_horizon_color = Color("#10172b")
	var sky := Sky.new()
	sky.sky_material = sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.72
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.08

	_env.glow_enabled = true
	_env.glow_intensity = 0.80
	_env.glow_bloom = 0.24
	_env.glow_hdr_threshold = 0.88
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	_env.fog_enabled = true
	_env.fog_density = 0.009
	_env.fog_light_color = Color("#121b33")
	_env.fog_sky_affect = 0.25

	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)


func _setup_lighting() -> void:
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("#8aa4ed")
	_sun.light_energy = 0.92
	_sun.rotation_degrees = Vector3(-44.0, 24.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 55.0
	_sun.shadow_bias = 0.04
	_sun.shadow_blur = 1.3
	add_child(_sun)


func _setup_camera() -> void:
	_use_hw_dof = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_cam_attrs = CameraAttributesPractical.new()
	if _use_hw_dof:
		_cam_attrs.dof_blur_far_enabled = true
		_cam_attrs.dof_blur_far_distance = 29.0
		_cam_attrs.dof_blur_far_transition = 7.0
		_cam_attrs.dof_blur_near_enabled = true
		_cam_attrs.dof_blur_near_distance = 14.0
		_cam_attrs.dof_blur_near_transition = 4.5
		_cam_attrs.dof_blur_amount = 0.12

	_camera = Camera3D.new()
	_camera.fov = CAM_FOV
	_camera.near = 0.5
	_camera.far = 140.0
	_camera.attributes = _cam_attrs
	_camera.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)
	_camera.current = true
	add_child(_camera)

	if not _use_hw_dof:
		_build_tilt_shift_overlay()


func _build_tilt_shift_overlay() -> void:
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 0
	add_child(fx_layer)

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_strength : hint_range(0.0, 4.0) = 1.45;
void fragment() {
	vec2 uv = SCREEN_UV;
	float top_blur = smoothstep(0.22, 0.0, uv.y);
	float bot_blur = smoothstep(0.80, 1.0, uv.y);
	float mask = max(top_blur, bot_blur);
	if (mask <= 0.001) {
		COLOR = texture(screen_tex, uv);
	} else {
		vec2 px = SCREEN_PIXEL_SIZE * blur_strength * mask * 2.0;
		vec4 col = texture(screen_tex, uv) * 0.28;
		col += texture(screen_tex, uv + vec2(px.x, 0.0)) * 0.12;
		col += texture(screen_tex, uv - vec2(px.x, 0.0)) * 0.12;
		col += texture(screen_tex, uv + vec2(0.0, px.y)) * 0.12;
		col += texture(screen_tex, uv - vec2(0.0, px.y)) * 0.12;
		col += texture(screen_tex, uv + vec2(px.x, px.y)) * 0.06;
		col += texture(screen_tex, uv + vec2(-px.x, px.y)) * 0.06;
		col += texture(screen_tex, uv + vec2(px.x, -px.y)) * 0.06;
		col += texture(screen_tex, uv + vec2(-px.x, -px.y)) * 0.06;
		COLOR = col;
	}
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_tilt_shift_rect = ColorRect.new()
	_tilt_shift_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tilt_shift_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tilt_shift_rect.material = mat
	fx_layer.add_child(_tilt_shift_rect)


func _generate_floor(floor_num: int, seed_val: int, keep_run_state: bool = false) -> void:
	_floor_gen_id += 1
	_transitioning = false
	_turn_state = TurnState.PLAYER_INPUT
	_active_modal_obj = null
	_hud.hide_modal()
	_clear_active_room_entities()

	for child in _rooms_root.get_children():
		child.queue_free()
	_room_nodes.clear()

	_map_data = Generator.generate(floor_num, seed_val)
	_current_coord = _map_data.start_coord
	_spike_phase = 0

	if not keep_run_state:
		_turns = 0
		_kills = 0
		_gold = 0
		_wood = 0
		_stone = 0
		_mithril = 0
		_soul_crystal = 0
		_potions = 0
		_max_potions = 0
		_puzzles_solved = 0
		_bosses_slain = 0
		_rescued_npcs.clear()
		_relics.clear()
		_step_counter = 0
		_swift_ready = false
		_ember_ready = false
		_player.reset_stats()
		if _save_data != null:
			var bonus_hp := _save_data.get_bonus_max_hp()
			if bonus_hp > 0:
				_player.add_max_hp(bonus_hp)
			var bonus_sp := _save_data.get_bonus_start_sp()
			if bonus_sp > 0:
				_player.gain_sp(bonus_sp)
			for wid in _save_data.weapon_levels.keys():
				_player.weapon_forge_levels[wid] = int(_save_data.weapon_levels[wid])
			_max_potions = _save_data.potion_level
			_potions = _max_potions
	else:
		_player.set_parry_stance(false)
		_player.heal(10)

	for coord in _map_data.rooms.keys():
		var room := _map_data.get_room(coord)
		var r_node: Node3D = _builder.build_room_node(room)
		_rooms_root.add_child(r_node)
		_room_nodes[coord] = r_node

	_player.input_locked = false
	var start_room := _map_data.get_room(_current_coord)
	var spawn_grid := Vector2i(Data.ROOM_W / 2, Data.ROOM_H / 2)
	_player.teleport_to(spawn_grid, start_room.tile_to_world(spawn_grid.x, spawn_grid.y))
	_cam_base_pos = start_room.world_origin() + CAM_OFFSET
	_camera.global_position = _cam_base_pos
	_update_active_room_lights(_current_coord, Vector2i(-1, -1))
	_hud.hide_game_over()
	_refresh_hud()
	if keep_run_state:
		_hud.show_room_banner("深潜至第 %d 层 — 怪物更强、掉落提升！" % floor_num)
	else:
		_hud.show_room_banner("第 %d 层 — %s" % [floor_num, Data.room_type_label(start_room.type)])


func _clear_active_room_entities() -> void:
	for e in _enemies:
		if is_instance_valid(e):
			e.queue_free()
	_enemies.clear()
	for obj in _interactables:
		if is_instance_valid(obj):
			obj.queue_free()
	_interactables.clear()
	for c in _telegraph_root.get_children():
		c.queue_free()
	for c in _flash_tile_root.get_children():
		c.queue_free()
	for c in _fx_root.get_children():
		c.queue_free()


func _setup_room_encounter(room: Data.RoomData) -> bool:
	_clear_active_room_entities()
	_spike_phase = 0
	var r_node: Node3D = _room_nodes.get(room.coord)
	Builder.set_spikes_phase(r_node, 0)

	var used_cells: Dictionary = {_player.grid_pos: true}
	for sp in room.spawns:
		var k := str(sp.get("kind", ""))
		if k == "enemy":
			continue
		var obj := InteractableScript.new()
		_interactables_root.add_child(obj)
		var g: Vector2i = sp["grid"]
		obj.setup(sp, room.tile_to_world(g.x, g.y))
		_interactables.append(obj)
		used_cells[g] = true

	if not room.cleared:
		for sp in room.spawns:
			if str(sp.get("kind", "")) != "enemy":
				continue
			var g: Vector2i = sp["grid"]
			if used_cells.has(g):
				g = _find_nearest_free_cell(room, g, used_cells)
			used_cells[g] = true
			var enemy := EnemyScript.new()
			_enemies_root.add_child(enemy)
			enemy.setup(str(sp["enemy_type"]), g, room.tile_to_world(g.x, g.y), _map_data.floor_num)
			_enemies.append(enemy)

	_evaluate_puzzle_plates(room, false)

	var should_lock := false
	if not _enemies.is_empty():
		should_lock = true
	elif room.type == Data.RoomType.PUZZLE and not room.puzzle_solved:
		should_lock = true

	room.locked = should_lock
	Builder.set_room_gates_locked(r_node, should_lock, should_lock)
	return should_lock


func _find_nearest_free_cell(room: Data.RoomData, origin: Vector2i, used: Dictionary) -> Vector2i:
	for r in range(1, 5):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := Vector2i(origin.x + dx, origin.y + dy)
				if room.is_walkable(c.x, c.y) and not used.has(c):
					return c
	return origin


func _on_player_step_requested(dir_vec: Vector2i) -> void:
	if _turn_state != TurnState.PLAYER_INPUT or _transitioning or not _player.alive or _hud.is_modal_open():
		return
	_player.set_facing(dir_vec)

	var room := _map_data.get_room(_current_coord)
	if room == null:
		return

	# Check doorway transition first
	var door_dir := room.get_door_direction_at_step(_player.grid_pos, dir_vec)
	if not door_dir.is_empty():
		if room.locked:
			_player.bump_against(dir_vec)
			_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.3, 0), _camera, "门已上锁!", Color("#ff7080"))
			return
		_transition_to_room(_current_coord + dir_vec, door_dir)
		return

	var next_grid: Vector2i = _player.grid_pos + dir_vec
	var blocking_enemy := _get_enemy_at(next_grid)
	if blocking_enemy != null:
		_execute_weapon_attack(dir_vec)
		return

	var obj := _get_interactable_at(next_grid)
	if obj != null:
		if obj.is_pushable():
			_try_push_crate(room, obj, dir_vec)
		else:
			_interact_with_object(room, obj, dir_vec)
		return

	if room.is_walkable(next_grid.x, next_grid.y):
		_turn_state = TurnState.PLAYER_ACT
		_player.input_locked = true
		_turns += 1
		_player.gain_sp(1)
		_tick_swift_step()
		_player.hop_to(next_grid, room.tile_to_world(next_grid.x, next_grid.y))
		_refresh_hud()
	else:
		_player.bump_against(dir_vec)


func _tick_swift_step() -> void:
	if not _has_relic("swift_step") or _swift_ready:
		return
	_step_counter += 1
	if _step_counter >= 4:
		_step_counter = 0
		_swift_ready = true
		_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.4, 0), _camera, "迅捷就绪!", Color("#7ff7ff"))


func _try_push_crate(room: Data.RoomData, obj: InteractableScript, dir_vec: Vector2i) -> void:
	var target: Vector2i = obj.grid_pos + dir_vec
	if target.x < 0 or target.y < 0 or target.x >= Data.ROOM_W or target.y >= Data.ROOM_H:
		_player.bump_against(dir_vec)
		return

	# Push wood crate into water -> creates wooden bridge!
	if obj.kind == "wood_crate" and room.get_tile(target.x, target.y) == Data.TileType.WATER:
		_turn_state = TurnState.PLAYER_ACT
		_player.input_locked = true
		_turns += 1
		var old_grid := obj.grid_pos
		room.set_tile(target.x, target.y, Data.TileType.BRIDGE)
		Builder.convert_water_to_bridge(_room_nodes.get(room.coord), target, room.tile_to_local(target.x, target.y))
		_remove_interactable(room, obj)
		_hud.spawn_floating_text(room.tile_to_world(target.x, target.y) + Vector3(0, 1.0, 0), _camera, "搭成木桥!", Color("#ffe066"), true)
		_player.hop_to(old_grid, room.tile_to_world(old_grid.x, old_grid.y))
		_refresh_hud()
		return

	# Crate Master relic: slam crate into adjacent enemy
	var enemy := _get_enemy_at(target)
	if enemy != null and _has_relic("crate_master"):
		var gen_id := _floor_gen_id
		_turn_state = TurnState.PLAYER_ACT
		_player.input_locked = true
		_turns += 1
		_player.bump_against(dir_vec)
		var dmg := 14
		var killed := enemy.take_damage(dmg)
		_spawn_fx("hit_default", enemy.global_position + Vector3(0, 0.65, 0), 0.034, dir_vec.x < 0)
		_hud.spawn_floating_text(enemy.global_position + Vector3(0, 1.5, 0), _camera, "撞击! -%d" % dmg, Color("#ffbe5c"), true)
		if killed:
			_award_enemy_kill(enemy, "撞杀!")
		_prune_dead_enemies()
		_rebuild_telegraph_visuals()
		_refresh_hud()
		await get_tree().create_timer(0.15).timeout
		if gen_id != _floor_gen_id:
			return
		_advance_after_player_act()
		return

	if not room.is_walkable(target.x, target.y) or enemy != null or _get_interactable_at(target) != null:
		_player.bump_against(dir_vec)
		return

	_turn_state = TurnState.PLAYER_ACT
	_player.input_locked = true
	_turns += 1
	var old_pos := obj.grid_pos
	obj.slide_to(target, room.tile_to_world(target.x, target.y))
	_player.hop_to(old_pos, room.tile_to_world(old_pos.x, old_pos.y))
	_refresh_hud()


func _interact_with_object(room: Data.RoomData, obj: InteractableScript, dir_vec: Vector2i) -> void:
	match obj.kind:
		"barrel":
			var gen_id := _floor_gen_id
			_turn_state = TurnState.PLAYER_ACT
			_player.input_locked = true
			_turns += 1
			_player.bump_against(dir_vec)
			_ignite_and_slide_barrel(room, obj, dir_vec)
			_rebuild_telegraph_visuals()
			_refresh_hud()
			await get_tree().create_timer(0.14).timeout
			if gen_id != _floor_gen_id:
				return
			_advance_after_player_act()
		"chest":
			if obj.locked_by_puzzle:
				_player.bump_against(dir_vec)
				_hud.spawn_floating_text(obj.global_position + Vector3(0, 1.2, 0), _camera, "符文封印中!", Color("#ff7080"))
				return
			if obj.opened:
				_player.bump_against(dir_vec)
				return
			_open_chest(obj)
		"cage":
			if obj.opened:
				_player.bump_against(dir_vec)
				return
			_open_cage(obj, dir_vec)
		"shrine":
			if obj.used:
				_player.bump_against(dir_vec)
				_hud.spawn_floating_text(obj.global_position + Vector3(0, 1.2, 0), _camera, "祭坛已沉寂", Color("#95a3c4"))
				return
			_open_shrine_modal(obj)
		"shop":
			_open_shop_modal(obj)
		"cracked_rock":
			if _player.current_weapon == "hammer":
				_execute_weapon_attack(dir_vec)
			else:
				_player.bump_against(dir_vec)
				_hud.spawn_floating_text(obj.global_position + Vector3(0, 1.25, 0), _camera, "需要重锤敲碎!", Color("#ffbe3b"))
		"extract_portal":
			_open_extract_modal()
		"next_floor_portal":
			_generate_floor(_map_data.floor_num + 1, 0, true)


func _ignite_and_slide_barrel(room: Data.RoomData, barrel: InteractableScript, push_dir: Vector2i) -> void:
	var was_armed := barrel.armed
	barrel.ignite()
	if not was_armed:
		_hud.spawn_floating_text(barrel.global_position + Vector3(0, 1.25, 0), _camera, "引燃! 1回合后爆炸", Color("#ff8a33"), true)
	if push_dir != Vector2i.ZERO:
		var slide_target: Vector2i = barrel.grid_pos + push_dir
		if room.is_walkable(slide_target.x, slide_target.y) and _get_enemy_at(slide_target) == null and _get_interactable_at(slide_target) == null:
			barrel.slide_to(slide_target, room.tile_to_world(slide_target.x, slide_target.y))


func _open_chest(chest: InteractableScript) -> void:
	chest.mark_opened()
	_spawn_fx("hit_arcane", chest.global_position + Vector3(0, 0.7, 0), 0.034)
	var mult := 1.0 + float(_map_data.floor_num - 1) * 0.35
	var gold_gain := roundi(20.0 * mult)
	var wood_gain := roundi(3.0 * mult)
	var stone_gain := roundi(3.0 * mult)
	var mithril_gain := 1 + (_map_data.floor_num - 1) / 2
	var crystal_gain := 0
	if _save_data != null and bool(_save_data.shrine_talents.get("lucky_chest", false)):
		gold_gain += 10
		crystal_gain += 1
	_gold += gold_gain
	_wood += wood_gain
	_stone += stone_gain
	_mithril += mithril_gain
	_soul_crystal += crystal_gain
	var healed := _player.heal(10)

	var relic_id := _grant_random_relic()
	var msg := "开启宝箱! +%dG +%d木 +%d石 +%d秘银" % [gold_gain, wood_gain, stone_gain, mithril_gain]
	if crystal_gain > 0:
		msg += " +%d魂晶" % crystal_gain
	if not relic_id.is_empty():
		var rname := str(Catalog.RELICS[relic_id]["name"])
		msg = "获得遗物【%s】！+%dG +%d木 +%d石 +%d秘银" % [rname, gold_gain, wood_gain, stone_gain, mithril_gain]
		_hud.spawn_floating_text(chest.global_position + Vector3(0, 1.5, 0), _camera, "遗物: %s" % rname, Color("#e49cff"), true)
	elif healed > 0:
		_hud.spawn_floating_text(chest.global_position + Vector3(0, 1.5, 0), _camera, "+%d HP +%dG" % [healed, gold_gain], Color("#ffe066"), true)
	_hud.show_room_banner(msg)
	_refresh_hud()


func _open_cage(cage: InteractableScript, dir_vec: Vector2i) -> void:
	_player.play_sword_slash(dir_vec)
	cage.mark_opened()
	_spawn_fx("hit_default", cage.global_position + Vector3(0, 0.7, 0), 0.034)
	_rescued_npcs.append(cage.npc_name)
	_gold += 20
	var healed := _player.heal(15)
	_hud.spawn_floating_text(cage.global_position + Vector3(0, 1.6, 0), _camera, "解救: %s!" % cage.npc_name, Color("#8cff9b"), true)
	_hud.show_room_banner("营救工匠【%s】成功！+20金币 +%dHP" % [cage.npc_name, healed])
	_refresh_hud()


func _open_shrine_modal(shrine: InteractableScript) -> void:
	_active_modal_obj = shrine
	_player.input_locked = true
	_hud.show_modal(
		"古老遗迹祭坛",
		"祭坛散发着微弱的灵魂共鸣，请选择献祭或祈福：",
		[
			{"id": "shrine_blood", "label": "献祭 10 HP → 获得随机遗物 + 20 金币", "disabled": _player.hp <= 10},
			{"id": "shrine_bless", "label": "奉献 15 金币 → 恢复 25 HP 且最大HP +10", "disabled": _gold < 15},
			{"id": "cancel", "label": "暂不交互 (Esc)"},
		]
	)


func _open_shop_modal(shop: InteractableScript) -> void:
	_active_modal_obj = shop
	_player.input_locked = true
	_hud.show_modal(
		"秘境旅商摊位",
		"旅商朝你挥了挥手：“带好补给再深入吧！”",
		[
			{"id": "shop_potion", "label": "购买生命药水 (12 金币 → 回复 25 HP)", "disabled": _gold < 12 or _player.hp >= _player.max_hp},
			{"id": "shop_hone", "label": "锻造磨刀石 (18 金币 → 剑攻击力 +3)", "disabled": _gold < 18},
			{"id": "cancel", "label": "离开摊位 (Esc)"},
		]
	)


func _open_extract_modal() -> void:
	_active_modal_obj = null
	_player.input_locked = true
	var relic_list := _get_relic_names()
	var relic_str := "、".join(relic_list) if not relic_list.is_empty() else "无"
	var npc_str := "、".join(_rescued_npcs) if not _rescued_npcs.is_empty() else "无"
	_hud.show_modal(
		"撤离阵结算 (100% 带回资源)",
		"到达层数: 第 %d 层  |  总回合: %d  |  击杀: %d\n金币: %d  |  原木: %d  |  石砖: %d  |  秘银: %d\n营救工匠: %s\n遗物: %s" % [
			_map_data.floor_num, _turns, _kills, _gold, _wood, _stone, _mithril, npc_str, relic_str
		],
		[
			{"id": "extract_confirm", "label": "确认安全撤离 (开启新探索)"},
			{"id": "cancel", "label": "暂不撤离，继续探索 (Esc)"},
		]
	)


func _on_modal_choice_selected(choice_id: String) -> void:
	var obj := _active_modal_obj
	_active_modal_obj = null
	_player.input_locked = false

	match choice_id:
		"shrine_blood":
			if obj != null and not obj.used:
				obj.mark_used()
				_player.take_damage(10)
				_gold += 20
				var rid := _grant_random_relic()
				var rname := str(Catalog.RELICS.get(rid, {}).get("name", "魂晶强化"))
				if rid.is_empty():
					_player.sword_atk += 2
				_hud.show_room_banner("祭坛回应了你！获得【%s】与 20 金币" % rname)
		"shrine_bless":
			if obj != null and not obj.used and _gold >= 15:
				obj.mark_used()
				_gold -= 15
				_player.add_max_hp(10)
				_player.heal(25)
				_hud.show_room_banner("获得圣泉祝福！最大HP +10，恢复 25 HP")
		"shop_potion":
			if _gold >= 12:
				_gold -= 12
				var h := _player.heal(25)
				_hud.show_room_banner("饮用生命药水，恢复 %d HP" % h)
		"shop_hone":
			if _gold >= 18:
				_gold -= 18
				_player.sword_atk += 3
				_hud.show_room_banner("全武器经过锻造研磨，基础伤害 +3！")
		"extract_confirm":
			if _save_data != null:
				return_to_village_requested.emit({
					"extracted": true,
					"gold": _gold,
					"wood": _wood,
					"stone": _stone,
					"mithril": _mithril,
					"soul_crystal": _soul_crystal,
					"rescued_npcs": _rescued_npcs.duplicate(),
					"kills": _kills,
					"puzzles_solved": _puzzles_solved,
					"bosses_slain": _bosses_slain,
					"floor": _map_data.floor_num,
				})
				return
			_generate_floor(1, 0, false)
			return
	_refresh_hud()


func _grant_random_relic() -> String:
	var pool: Array[String] = []
	for k in Catalog.RELICS.keys():
		if not _relics.has(str(k)):
			pool.append(str(k))
	if pool.is_empty():
		return ""
	var chosen := pool[randi() % pool.size()]
	_relics.append(chosen)
	return chosen


func _has_relic(relic_id: String) -> bool:
	return _relics.has(relic_id)


func _on_player_hop_finished() -> void:
	if _turn_state == TurnState.PLAYER_ACT:
		_advance_after_player_act()


func _on_player_attack_requested() -> void:
	if _turn_state != TurnState.PLAYER_INPUT or _transitioning or not _player.alive or _hud.is_modal_open():
		return
	_execute_weapon_attack(_player.facing)


func _on_player_weapon_switch_requested() -> void:
	if _turn_state != TurnState.PLAYER_INPUT or _transitioning or not _player.alive or _hud.is_modal_open():
		return
	var wid := _player.cycle_weapon()
	var wname := str(Catalog.WEAPONS[wid]["name"])
	if _has_relic("ember_edge"):
		_ember_ready = true
	_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.45, 0), _camera, "切换: %s" % wname, Color(str(Catalog.WEAPONS[wid]["color"])))
	_refresh_hud()


func _on_player_skill_requested(skill_id: String) -> void:
	if _turn_state != TurnState.PLAYER_INPUT or _transitioning or not _player.alive or _hud.is_modal_open():
		return
	var room := _map_data.get_room(_current_coord)
	if room == null:
		return

	match skill_id:
		"lunge":
			var cost := int(Catalog.SKILLS["lunge"]["cost"])
			if _player.sp < cost:
				_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.35, 0), _camera, "SP 不足 (%d)" % cost, Color("#ff7080"))
				return
			var d := _player.facing
			var land := _player.grid_pos + d * 2
			if not room.is_walkable(land.x, land.y) or _get_enemy_at(land) != null or _get_interactable_at(land) != null:
				land = _player.grid_pos + d
			if not room.is_walkable(land.x, land.y) or _get_enemy_at(land) != null or _get_interactable_at(land) != null:
				_player.bump_against(d)
				_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.35, 0), _camera, "落点受阻!", Color("#ff7080"))
				return
			var gen_id := _floor_gen_id
			_player.spend_sp(cost)
			_turn_state = TurnState.PLAYER_ACT
			_player.input_locked = true
			_turns += 1
			_player.hop_to(land, room.tile_to_world(land.x, land.y), 0.54, true)
			await get_tree().create_timer(0.13).timeout
			if gen_id != _floor_gen_id:
				return
			var strike_cells := _player.get_sword_cleave_cells(room, land)
			_flash_action_tiles(room, strike_cells, Color("#42f5ff"), 0.20)
			var fx_g := land + d
			_spawn_fx("slash_cyber", room.tile_to_world(fx_g.x, fx_g.y) + Vector3(0, 0.72, 0), 0.036, d.x < 0)
			var dmg := int(Catalog.SKILLS["lunge"]["damage"]) + maxi(0, _player.sword_atk - 16)
			for e in _enemies:
				if is_instance_valid(e) and e.alive and strike_cells.has(e.grid_pos):
					_apply_player_hit_to_enemy(room, e, dmg, d, false, false)
			_trigger_shake(0.18, 0.12)
			_prune_dead_enemies()
			_rebuild_telegraph_visuals()
			_refresh_hud()
			await get_tree().create_timer(0.14).timeout
			if gen_id != _floor_gen_id:
				return
			_advance_after_player_act()

		"frost_nova":
			var f_cost := int(Catalog.SKILLS["frost_nova"]["cost"])
			if _has_relic("frost_heart"):
				f_cost = maxi(1, f_cost - 1)
			if _player.sp < f_cost:
				_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.35, 0), _camera, "SP 不足 (%d)" % f_cost, Color("#ff7080"))
				return
			var gen_id := _floor_gen_id
			_player.spend_sp(f_cost)
			_turn_state = TurnState.PLAYER_ACT
			_player.input_locked = true
			_turns += 1
			_player.play_cast_anim()
			var cells := _player.get_surround_3x3_cells(room)
			_flash_action_tiles(room, cells, Color("#5eeeff"), 0.28)
			_spawn_fx("frost_nova", _player.global_position + Vector3(0, 0.55, 0), 0.045)
			var freeze_turns := int(Catalog.SKILLS["frost_nova"]["freeze_turns"])
			var frost_dmg := 6 if _has_relic("frost_heart") else 0
			for e in _enemies:
				if is_instance_valid(e) and e.alive and cells.has(e.grid_pos):
					e.apply_freeze(freeze_turns)
					_hud.spawn_floating_text(e.global_position + Vector3(0, 1.55, 0), _camera, "冰冻!", Color("#69e6ff"), true)
					if frost_dmg > 0:
						var killed := e.take_damage(frost_dmg)
						_hud.spawn_floating_text(e.global_position + Vector3(0, 1.25, 0), _camera, "-%d" % frost_dmg, Color("#69e6ff"))
						if killed:
							_award_enemy_kill(e, "寒霜击杀!")
			_prune_dead_enemies()
			_rebuild_telegraph_visuals()
			_refresh_hud()
			await get_tree().create_timer(0.20).timeout
			if gen_id != _floor_gen_id:
				return
			_advance_after_player_act()

		"parry":
			var p_cost := int(Catalog.SKILLS["parry"]["cost"])
			if _player.sp < p_cost:
				_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.35, 0), _camera, "SP 不足 (%d)" % p_cost, Color("#ff7080"))
				return
			var gen_id := _floor_gen_id
			_player.spend_sp(p_cost)
			_turn_state = TurnState.PLAYER_ACT
			_player.input_locked = true
			_turns += 1
			_player.set_parry_stance(true)
			_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.45, 0), _camera, "盾反架势!", Color("#ffe066"), true)
			_refresh_hud()
			await get_tree().create_timer(0.12).timeout
			if gen_id != _floor_gen_id:
				return
			_advance_after_player_act()


func _on_player_potion_requested() -> void:
	if _turn_state != TurnState.PLAYER_INPUT or _transitioning or not _player.alive or _hud.is_modal_open():
		return
	if _potions <= 0:
		_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.35, 0), _camera, "无剩余血瓶!", Color("#ff7080"))
		return
	if _player.hp >= _player.max_hp:
		_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.35, 0), _camera, "生命已满", Color("#7be8ff"))
		return
	_potions -= 1
	var heal_amt := 20 + _max_potions * 4
	var healed := _player.heal(heal_amt)
	_spawn_fx("hit_arcane", _player.global_position + Vector3(0, 0.75, 0), 0.036)
	_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.55, 0), _camera, "血瓶 +%d HP" % healed, Color("#7cff96"), true)
	_refresh_hud()


func _on_player_wait_requested() -> void:
	if _turn_state != TurnState.PLAYER_INPUT or _transitioning or not _player.alive or _hud.is_modal_open():
		return
	var gen_id := _floor_gen_id
	_turn_state = TurnState.PLAYER_ACT
	_player.input_locked = true
	_turns += 1
	_player.gain_sp(1)
	_player.play_wait_pulse()
	_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.35, 0), _camera, "待机 +1SP", Color("#7be8ff"))
	_refresh_hud()

	await get_tree().create_timer(0.10).timeout
	if gen_id != _floor_gen_id:
		return
	_advance_after_player_act()


func _execute_sword_attack(dir_vec: Vector2i) -> void:
	_execute_weapon_attack(dir_vec)


func _execute_weapon_attack(dir_vec: Vector2i) -> void:
	var gen_id := _floor_gen_id
	_turn_state = TurnState.PLAYER_ACT
	_player.input_locked = true
	_turns += 1

	var room := _map_data.get_room(_current_coord)
	if room == null:
		_turn_state = TurnState.PLAYER_INPUT
		_player.input_locked = false
		return

	_player.play_weapon_attack(dir_vec)
	var wid := _player.current_weapon
	var base_atk := _player.get_weapon_atk(wid)
	var target_cells: Array[Vector2i] = []
	var flash_col := Color("#42f5ff")

	match wid:
		"hammer":
			target_cells = _player.get_hammer_cells(room)
			flash_col = Color("#ffbe3b")
			var smash_g := _player.grid_pos + dir_vec * 2
			_spawn_fx("hammer_smash", room.tile_to_world(smash_g.x, smash_g.y) + Vector3(0, 0.55, 0), 0.038, dir_vec.x < 0)
		"bow":
			target_cells = _player.get_bow_cells(room)
			flash_col = Color("#7cff96")
			if not target_cells.is_empty():
				var from_p := _player.global_position + Vector3(0, 0.78, 0)
				var last_g: Vector2i = target_cells[target_cells.size() - 1]
				_spawn_arrow_streak(from_p, room.tile_to_world(last_g.x, last_g.y) + Vector3(0, 0.78, 0))
		_:
			target_cells = _player.get_sword_cleave_cells(room)
			var fx_grid := _player.grid_pos + dir_vec
			_spawn_fx("slash_cyber", room.tile_to_world(fx_grid.x, fx_grid.y) + Vector3(0, 0.72, 0), 0.032, dir_vec.x < 0)

	_flash_action_tiles(room, target_cells, flash_col, 0.18)

	var hit_count := 0
	var used_swift := _swift_ready
	var used_ember := _ember_ready

	if wid == "bow":
		var blocked_ray := false
		for cell in target_cells:
			if blocked_ray:
				break
			var obj := _get_interactable_at(cell)
			if obj != null:
				if obj.kind == "barrel":
					_ignite_and_slide_barrel(room, obj, Vector2i.ZERO)
				elif obj.kind == "cracked_rock" or obj.kind == "stone_crate":
					blocked_ray = true
					break
			var enemy := _get_enemy_at(cell)
			if enemy != null:
				hit_count += 1
				var dist := absi(cell.x - _player.grid_pos.x) + absi(cell.y - _player.grid_pos.y)
				var bow_dmg := maxi(1, base_atk / 2) if dist <= 1 else base_atk
				if used_ember:
					bow_dmg += 5
				_apply_player_hit_to_enemy(room, enemy, bow_dmg, dir_vec, false, used_swift)
	else:
		for e in _enemies.duplicate():
			if not is_instance_valid(e) or not e.alive:
				continue
			if target_cells.has(e.grid_pos):
				hit_count += 1
				var atk_dmg := base_atk + (5 if used_ember else 0)
				_apply_player_hit_to_enemy(room, e, atk_dmg, dir_vec, wid == "hammer", used_swift)

		for obj in _interactables.duplicate():
			if not is_instance_valid(obj) or not target_cells.has(obj.grid_pos):
				continue
			if obj.kind == "barrel":
				_ignite_and_slide_barrel(room, obj, dir_vec)
			elif obj.kind == "cage" and not obj.opened:
				_open_cage(obj, dir_vec)
			elif obj.kind == "chest" and not obj.opened and not obj.locked_by_puzzle:
				_open_chest(obj)
			elif obj.kind == "cracked_rock" and wid == "hammer":
				_smash_cracked_rock(room, obj)
			elif obj.is_pushable() and wid == "hammer":
				_hammer_launch_crate(room, obj, dir_vec)

	if hit_count > 0:
		if used_swift:
			_swift_ready = false
		if used_ember:
			_ember_ready = false
		_player.gain_sp(1)
		_trigger_shake(0.22 if wid == "hammer" else 0.14, 0.14 if wid == "hammer" else 0.10)

	_prune_dead_enemies()
	_rebuild_telegraph_visuals()
	_refresh_hud()

	await get_tree().create_timer(0.18).timeout
	if gen_id != _floor_gen_id:
		return
	_advance_after_player_act()


func _apply_player_hit_to_enemy(
	room: Data.RoomData,
	e: EnemyScript,
	base_dmg: int,
	dir_vec: Vector2i,
	is_hammer: bool,
	use_swift: bool
) -> void:
	var vulnerable := e.is_vulnerable()
	var shatter := is_hammer and e.is_frozen()
	var mult := 1.0
	if shatter:
		mult *= 2.0
		e.consume_freeze()
	elif vulnerable:
		mult *= 1.5
	if use_swift:
		mult *= 1.8

	var dmg := roundi(float(base_dmg) * mult)
	var master_lv3 := int(_player.weapon_forge_levels.get(_player.current_weapon, 0)) >= 3
	if master_lv3:
		dmg += 4
	var killed := e.take_damage(dmg)
	_spawn_fx("lightning_strike" if master_lv3 else ("hit_arcane" if shatter else "hit_default"), e.global_position + Vector3(0.0, 0.65, 0.1), 0.034, dir_vec.x < 0)

	var dmg_text := "-%d" % dmg
	var dmg_col := Color("#ffe866")
	if shatter:
		dmg_text = "碎冰 SHATTER! -%d" % dmg
		dmg_col = Color("#69f0ff")
	elif use_swift:
		dmg_text = "迅捷! -%d" % dmg
		dmg_col = Color("#7ff7ff")
	elif vulnerable:
		dmg_text = "破绽! -%d" % dmg
		dmg_col = Color("#ffaa33")
	_hud.spawn_floating_text(e.global_position + Vector3(0.0, 1.45, 0.0), _camera, dmg_text, dmg_col, killed or shatter or vulnerable or use_swift)

	if killed:
		_award_enemy_kill(e, "击杀!")
		return

	if e.check_boss_phase_transition():
		_on_boss_phase_two(room, e)

	if is_hammer:
		_apply_hammer_knockback(room, e, dir_vec)


func _apply_hammer_knockback(room: Data.RoomData, e: EnemyScript, dir_vec: Vector2i) -> void:
	if not is_instance_valid(e) or not e.alive:
		return
	var kb_grid := e.grid_pos + dir_vec
	var tile := room.get_tile(kb_grid.x, kb_grid.y)
	if tile == Data.TileType.WATER:
		var drown_killed := e.take_damage(12)
		_hud.spawn_floating_text(e.global_position + Vector3(0, 1.5, 0), _camera, "击退落水! -12", Color("#5eeeff"), true)
		if drown_killed:
			_award_enemy_kill(e, "溺杀!")
		return
	if room.is_walkable(kb_grid.x, kb_grid.y) and _get_enemy_at(kb_grid) == null and _get_interactable_at(kb_grid) == null and kb_grid != _player.grid_pos:
		e.hop_to(kb_grid, room.tile_to_world(kb_grid.x, kb_grid.y))
		e.clear_telegraph()
		if _spike_phase == 2 and tile == Data.TileType.SPIKE:
			_damage_enemy_hazard(e, SPIKE_DAMAGE, "地刺")
	else:
		# Wall slam bonus damage + 1-turn stun
		var wall_killed := e.take_damage(8)
		e.apply_stun(1)
		_hud.spawn_floating_text(e.global_position + Vector3(0, 1.6, 0), _camera, "撞墙眩晕! -8", Color("#ffbe3b"), true)
		if wall_killed:
			_award_enemy_kill(e, "撞杀!")


func _smash_cracked_rock(room: Data.RoomData, rock: InteractableScript) -> void:
	_spawn_fx("hit_default", rock.global_position + Vector3(0, 0.5, 0), 0.036)
	_remove_interactable(room, rock)
	_stone += 2
	_hud.spawn_floating_text(rock.global_position + Vector3(0, 1.3, 0), _camera, "碎石 +2石砖", Color("#ffe066"), true)


func _hammer_launch_crate(room: Data.RoomData, crate: InteractableScript, dir_vec: Vector2i) -> void:
	for _step in 2:
		var nxt := crate.grid_pos + dir_vec
		if crate.kind == "wood_crate" and room.get_tile(nxt.x, nxt.y) == Data.TileType.WATER:
			room.set_tile(nxt.x, nxt.y, Data.TileType.BRIDGE)
			Builder.convert_water_to_bridge(_room_nodes.get(room.coord), nxt, room.tile_to_local(nxt.x, nxt.y))
			_remove_interactable(room, crate)
			_hud.spawn_floating_text(room.tile_to_world(nxt.x, nxt.y) + Vector3(0, 1.0, 0), _camera, "砸桥成功!", Color("#ffe066"), true)
			return
		var hit_enemy := _get_enemy_at(nxt)
		if hit_enemy != null:
			var killed := hit_enemy.take_damage(14)
			_hud.spawn_floating_text(hit_enemy.global_position + Vector3(0, 1.4, 0), _camera, "箱砸! -14", Color("#ffbe3b"), true)
			if killed:
				_award_enemy_kill(hit_enemy, "砸杀!")
			return
		if not room.is_walkable(nxt.x, nxt.y) or _get_interactable_at(nxt) != null:
			return
		crate.slide_to(nxt, room.tile_to_world(nxt.x, nxt.y))


func _on_boss_phase_two(room: Data.RoomData, boss: EnemyScript) -> void:
	_spawn_fx("lightning_strike", boss.global_position + Vector3(0, 0.9, 0), 0.044)
	_spawn_fx("cartoon_pow", boss.global_position + Vector3(0, 0.9, 0), 0.044)
	_trigger_shake(0.32, 0.22)
	_hud.show_room_banner("暗影重锤领主狂暴了！进入二阶段（全向冲击波）！")
	if _enemies.size() <= 1:
		var used := {_player.grid_pos: true, boss.grid_pos: true}
		var spawn_g := _find_nearest_free_cell(room, boss.grid_pos + Vector2i(2, 0), used)
		if room.is_walkable(spawn_g.x, spawn_g.y) and not used.has(spawn_g):
			var helper := EnemyScript.new()
			_enemies_root.add_child(helper)
			helper.setup("raider", spawn_g, room.tile_to_world(spawn_g.x, spawn_g.y), _map_data.floor_num)
			_enemies.append(helper)


func _advance_after_player_act() -> void:
	var gen_id := _floor_gen_id
	_turn_state = TurnState.ENV_PHASE
	var room := _map_data.get_room(_current_coord)
	if room != null:
		_evaluate_puzzle_plates(room, true)
		var env_delay := _run_env_hazards(room)
		if env_delay > 0.0:
			await get_tree().create_timer(env_delay).timeout
			if gen_id != _floor_gen_id:
				return

	if not _player.alive:
		_enter_game_over()
		return

	_prune_dead_enemies()
	if _enemies.is_empty():
		_run_check_clear()
		return
	_run_enemy_phase()


func _run_env_hazards(room: Data.RoomData) -> float:
	var did_explode := false
	# Tick armed barrels: fuse_turns == 0 explodes now, > 0 decrements for next turn
	var to_detonate: Array[InteractableScript] = []
	for obj in _interactables:
		if is_instance_valid(obj) and obj.kind == "barrel" and obj.armed:
			if obj.fuse_turns <= 0:
				to_detonate.append(obj)
			else:
				obj.fuse_turns -= 1

	for b in to_detonate:
		if is_instance_valid(b):
			_detonate_barrel(room, b)
			did_explode = true

	# Advance periodic spikes if room has spikes
	var r_node: Node3D = _room_nodes.get(room.coord)
	var spike_nodes: Dictionary = r_node.get_meta("spike_nodes", {}) if r_node != null else {}
	if not spike_nodes.is_empty():
		if _spike_phase == 2:
			# Player stepped onto already-extended spikes -> hurt then retract
			if room.get_tile(_player.grid_pos.x, _player.grid_pos.y) == Data.TileType.SPIKE:
				_damage_player(SPIKE_DAMAGE, "地刺!")
			_spike_phase = 0
		elif _spike_phase == 0:
			_spike_phase = 1
		elif _spike_phase == 1:
			_spike_phase = 2
			if room.get_tile(_player.grid_pos.x, _player.grid_pos.y) == Data.TileType.SPIKE:
				_damage_player(SPIKE_DAMAGE, "地刺!")
			for e in _enemies:
				if is_instance_valid(e) and e.alive and room.get_tile(e.grid_pos.x, e.grid_pos.y) == Data.TileType.SPIKE:
					_damage_enemy_hazard(e, SPIKE_DAMAGE, "地刺")
			for obj in _interactables.duplicate():
				if is_instance_valid(obj) and obj.kind == "barrel" and room.get_tile(obj.grid_pos.x, obj.grid_pos.y) == Data.TileType.SPIKE:
					_detonate_barrel(room, obj)
					did_explode = true
		Builder.set_spikes_phase(r_node, _spike_phase)

	_prune_dead_enemies()
	_rebuild_telegraph_visuals()
	_refresh_hud()
	return 0.16 if did_explode else 0.0


func _detonate_barrel(room: Data.RoomData, barrel: InteractableScript) -> void:
	if not is_instance_valid(barrel):
		return
	var cells := barrel.get_explosion_cells(room)
	var center_pos := barrel.global_position
	_remove_interactable(room, barrel)

	_spawn_fx("small_explosion", center_pos + Vector3(0, 0.65, 0), 0.048)
	_flash_action_tiles(room, cells, Color("#ff6828"), 0.22)
	_trigger_shake(0.32, 0.22)

	var dmg := 30 if _has_relic("blast_master") else BARREL_DAMAGE
	if cells.has(_player.grid_pos) and not _has_relic("blast_master"):
		_damage_player(dmg, "爆炸!")

	for e in _enemies:
		if is_instance_valid(e) and e.alive and cells.has(e.grid_pos):
			_damage_enemy_hazard(e, dmg, "爆破")

	# Chain reaction with nearby barrels
	for other in _interactables.duplicate():
		if is_instance_valid(other) and other.kind == "barrel" and cells.has(other.grid_pos):
			_detonate_barrel(room, other)


func _evaluate_puzzle_plates(room: Data.RoomData, show_banner: bool) -> void:
	var r_node: Node3D = _room_nodes.get(room.coord)
	var plate_tiles: Dictionary = r_node.get_meta("plate_tiles", {}) if r_node != null else {}
	if plate_tiles.is_empty():
		return

	var all_pressed := true
	for g_key in plate_tiles.keys():
		var g: Vector2i = g_key
		var obj := _get_interactable_at(g)
		var pressed := (obj != null and obj.is_pushable()) or room.puzzle_solved
		Builder.set_plate_active(r_node, g, pressed)
		if not pressed:
			all_pressed = false

	if all_pressed and not room.puzzle_solved:
		room.puzzle_solved = true
		room.cleared = true
		room.locked = false
		_puzzles_solved += 1
		Builder.set_room_gates_locked(r_node, false, show_banner)
		for obj in _interactables:
			if is_instance_valid(obj) and obj.locked_by_puzzle:
				obj.set_puzzle_unlocked()
		if show_banner:
			_hud.show_room_banner("符文压板全部激活！门锁与宝箱封印已解除！")
			_hud.spawn_floating_text(_player.global_position + Vector3(0, 1.6, 0), _camera, "解谜成功!", Color("#62f2ff"), true)


func _run_enemy_phase() -> void:
	var gen_id := _floor_gen_id
	_turn_state = TurnState.ENEMY_PHASE
	var room := _map_data.get_room(_current_coord)
	if room == null:
		_run_check_clear()
		return

	var did_attack := false
	var did_move := false

	# Sub-step A: Execute existing telegraphed attacks
	var attacking: Array[EnemyScript] = []
	for e in _enemies:
		if is_instance_valid(e) and e.alive and e.is_telegraphing:
			attacking.append(e)

	for e in attacking:
		if not is_instance_valid(e) or not e.alive:
			continue
		did_attack = true
		e.play_attack_anim()
		_spawn_enemy_attack_fx(room, e)
		_resolve_enemy_attack(room, e)

	_prune_dead_enemies()
	_rebuild_telegraph_visuals()
	_refresh_hud()

	if not _player.alive:
		_enter_game_over()
		return

	# Sub-step B: Remaining living enemies recover, move, or begin telegraphing
	var movers: Array[EnemyScript] = []
	var occupied: Dictionary = {}
	for e in _enemies:
		if not is_instance_valid(e) or not e.alive:
			continue
		occupied[e.grid_pos] = true
		if not attacking.has(e):
			movers.append(e)
	for obj in _interactables:
		if is_instance_valid(obj):
			occupied[obj.grid_pos] = true

	movers.sort_custom(func(a: EnemyScript, b: EnemyScript) -> bool:
		var da := absi(a.grid_pos.x - _player.grid_pos.x) + absi(a.grid_pos.y - _player.grid_pos.y)
		var db := absi(b.grid_pos.x - _player.grid_pos.x) + absi(b.grid_pos.y - _player.grid_pos.y)
		return da < db
	)

	for e in movers:
		var skip_reason := e.consume_skip_turn()
		if not skip_reason.is_empty():
			continue
		var decision := e.decide_turn_action(room, _player.grid_pos, occupied)
		var act := str(decision.get("action", "idle"))
		if act == "move":
			var nxt: Vector2i = decision["next_grid"]
			occupied.erase(e.grid_pos)
			occupied[nxt] = true
			e.set_facing(nxt - e.grid_pos)
			e.hop_to(nxt, room.tile_to_world(nxt.x, nxt.y))
			did_move = true
			# Active spikes hurt enemies stepping onto them
			if _spike_phase == 2 and room.get_tile(nxt.x, nxt.y) == Data.TileType.SPIKE:
				_damage_enemy_hazard(e, SPIKE_DAMAGE, "地刺")
		elif act == "telegraph":
			did_move = true

	_prune_dead_enemies()
	_rebuild_telegraph_visuals()

	var wait_time := 0.19 if did_attack else (0.14 if did_move else 0.02)
	await get_tree().create_timer(wait_time).timeout
	if gen_id != _floor_gen_id:
		return
	_run_check_clear()


func _resolve_enemy_attack(room: Data.RoomData, e: EnemyScript) -> void:
	if e.telegraph_kind == "ranged":
		for cell in e.telegraph_cells:
			if cell == _player.grid_pos:
				_damage_player(e.atk, "", e)
				_spawn_fx("hit_blood", _player.global_position + Vector3(0.0, 0.65, 0.0), 0.032, false)
				break
			var blocker := _get_enemy_at(cell)
			if blocker != null and blocker != e:
				_damage_enemy_hazard(blocker, e.atk, "挡箭")
				_spawn_fx("hit_blood", blocker.global_position + Vector3(0.0, 0.65, 0.0), 0.032, false)
				break
			var obj := _get_interactable_at(cell)
			if obj != null:
				if obj.kind == "barrel":
					_detonate_barrel(room, obj)
				break
	else:
		if e.telegraph_cells.has(_player.grid_pos):
			_damage_player(e.atk, "", e)
		for other in _enemies:
			if other != e and is_instance_valid(other) and other.alive and e.telegraph_cells.has(other.grid_pos):
				_damage_enemy_hazard(other, e.atk, "误伤")
		for obj in _interactables.duplicate():
			if is_instance_valid(obj) and obj.kind == "barrel" and e.telegraph_cells.has(obj.grid_pos):
				_detonate_barrel(room, obj)

	if e.telegraph_kind == "explode":
		e.take_damage(9999)
	elif is_instance_valid(e) and e.alive:
		e.clear_telegraph()
		if e.stun_turns <= 0:
			e.set_recovery(1)
			_hud.spawn_floating_text(e.global_position + Vector3(0.0, 1.55, 0.0), _camera, "破绽", Color("#7bdcff"))


func _damage_player(amount: int, prefix: String = "", attacker: EnemyScript = null) -> void:
	if _player.parry_active and attacker != null and is_instance_valid(attacker) and attacker.alive:
		_player.set_parry_stance(false)
		_spawn_fx("hit_arcane", _player.global_position + Vector3(0.0, 0.75, 0.0), 0.038)
		_hud.spawn_floating_text(_player.global_position + Vector3(0.0, 1.6, 0.0), _camera, "完美盾反!", Color("#ffe066"), true)
		_trigger_shake(0.22, 0.14)
		var reflect_dmg := int(Catalog.SKILLS["parry"]["reflect_dmg"])
		var killed := attacker.take_damage(reflect_dmg)
		_hud.spawn_floating_text(attacker.global_position + Vector3(0.0, 1.45, 0.0), _camera, "反伤! -%d" % reflect_dmg, Color("#69f0ff"), true)
		if killed:
			_award_enemy_kill(attacker, "盾反击杀!")
		else:
			attacker.apply_stun(1)
			_hud.spawn_floating_text(attacker.global_position + Vector3(0.0, 1.75, 0.0), _camera, "眩晕!", Color("#ffbe3b"))
			var room := _map_data.get_room(_current_coord)
			if room != null and attacker.check_boss_phase_transition():
				_on_boss_phase_two(room, attacker)
		return

	_player.take_damage(amount)
	var txt := ("%s -%d" % [prefix, amount]) if not prefix.is_empty() else ("-%d" % amount)
	_hud.spawn_floating_text(_player.global_position + Vector3(0.0, 1.5, 0.0), _camera, txt, Color("#ff4258"), true)
	_trigger_shake(0.24, 0.16)


func _damage_enemy_hazard(target: EnemyScript, amount: int, tag: String) -> void:
	var killed := target.take_damage(amount)
	_hud.spawn_floating_text(target.global_position + Vector3(0.0, 1.45, 0.0), _camera, "%s -%d" % [tag, amount], Color("#ff9442"), killed)
	if killed:
		_award_enemy_kill(target, "%s击杀!" % tag)
	else:
		var room := _map_data.get_room(_current_coord)
		if room != null and target.check_boss_phase_transition():
			_on_boss_phase_two(room, target)


func _award_enemy_kill(e: EnemyScript, tag: String) -> void:
	_kills += 1
	var mult := 1.0 + float(_map_data.floor_num - 1) * 0.35
	var reward := roundi((25.0 if e.enemy_type == "boss" else 5.0) * mult)
	_gold += reward
	if e.enemy_type == "boss":
		_bosses_slain += 1
		_soul_crystal += _map_data.floor_num
	if _has_relic("blood_crest"):
		var h := _player.heal(3)
		if h > 0:
			_hud.spawn_floating_text(_player.global_position + Vector3(0.0, 1.55, 0.0), _camera, "+%d HP" % h, Color("#7cff96"))
	_hud.spawn_floating_text(e.global_position + Vector3(0.0, 1.85, 0.0), _camera, "%s +%dG" % [tag, reward], Color("#ffb833"), true)


func _spawn_enemy_attack_fx(room: Data.RoomData, e: EnemyScript) -> void:
	match e.telegraph_kind:
		"melee":
			if not e.telegraph_cells.is_empty():
				var tg: Vector2i = e.telegraph_cells[0]
				_spawn_fx("slash_blood", room.tile_to_world(tg.x, tg.y) + Vector3(0.0, 0.72, 0.0), 0.032, e.facing.x < 0)
		"ranged":
			if not e.telegraph_cells.is_empty():
				var first_p := room.tile_to_world(e.grid_pos.x, e.grid_pos.y) + Vector3(0.0, 0.75, 0.0)
				var last_g: Vector2i = e.telegraph_cells[e.telegraph_cells.size() - 1]
				var last_p := room.tile_to_world(last_g.x, last_g.y) + Vector3(0.0, 0.75, 0.0)
				_spawn_arrow_streak(first_p, last_p)
		"slam":
			var center := Vector3.ZERO
			if not e.telegraph_cells.is_empty():
				for c in e.telegraph_cells:
					center += room.tile_to_world(c.x, c.y)
				center /= float(e.telegraph_cells.size())
			else:
				center = e.global_position
			_spawn_fx("hammer_smash", center + Vector3(0.0, 0.55, 0.0), 0.040, e.facing.x < 0)
			_trigger_shake(0.22, 0.16)
		"explode":
			_spawn_fx("small_explosion", e.global_position + Vector3(0.0, 0.65, 0.0), 0.044, false)
			_trigger_shake(0.32, 0.22)


func _spawn_arrow_streak(from_pos: Vector3, to_pos: Vector3) -> void:
	var bolt := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.10, 0.55)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ffd84a")
	mat.emission_enabled = true
	mat.emission = Color("#ff5c33")
	mat.emission_energy_multiplier = 2.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt.mesh = box
	bolt.material_override = mat
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_root.add_child(bolt)
	bolt.global_position = from_pos
	bolt.look_at(to_pos, Vector3.UP)
	var tw := bolt.create_tween()
	tw.tween_property(bolt, "global_position", to_pos, 0.11)
	tw.finished.connect(bolt.queue_free)


func _run_check_clear() -> void:
	_turn_state = TurnState.CHECK_CLEAR
	_player.set_parry_stance(false)
	_prune_dead_enemies()
	var room := _map_data.get_room(_current_coord)
	if room != null and _enemies.is_empty() and not room.cleared:
		if room.type != Data.RoomType.PUZZLE or room.puzzle_solved:
			room.cleared = true
			room.locked = false
			_rebuild_telegraph_visuals()
			Builder.set_room_gates_locked(_room_nodes.get(_current_coord), false, true)
			var mult := 1.0 + float(_map_data.floor_num - 1) * 0.35
			var clear_bonus := roundi((50.0 if room.type == Data.RoomType.BOSS else 10.0) * mult)
			_gold += clear_bonus
			if room.type == Data.RoomType.BOSS:
				_mithril += 2
				_spawn_boss_victory_portals(room)
				_hud.show_room_banner("击败深渊领主！绿阵撤离回村 / 紫阵前往第 %d 层！" % (_map_data.floor_num + 1))
			else:
				_hud.show_room_banner("房间肃清！铁栅栏已开启 (+%d 金币)" % clear_bonus)
			_hud.spawn_floating_text(_player.global_position + Vector3(0.0, 1.6, 0.0), _camera, "门锁解除!", Color("#ffe066"), true)

	_refresh_hud()
	if _player.alive:
		_turn_state = TurnState.PLAYER_INPUT
		_player.input_locked = false


func _spawn_boss_victory_portals(room: Data.RoomData) -> void:
	var slots := [
		{"kind": "extract_portal", "pos": Vector2i(4, 4)},
		{"kind": "next_floor_portal", "pos": Vector2i(8, 4)},
	]
	for item in slots:
		var g: Vector2i = item["pos"]
		if g == _player.grid_pos or _get_interactable_at(g) != null:
			g = _find_nearest_free_cell(room, g, {_player.grid_pos: true})
		var sp := {"kind": str(item["kind"]), "grid": g}
		room.spawns.append(sp)
		var portal := InteractableScript.new()
		_interactables_root.add_child(portal)
		portal.setup(sp, room.tile_to_world(g.x, g.y))
		_interactables.append(portal)


func _enter_game_over() -> void:
	_turn_state = TurnState.GAME_OVER
	_player.input_locked = true
	var keep_ratio := _save_data.get_death_keep_ratio() if _save_data != null else 0.40
	_hud.show_game_over(
		_turns,
		_kills,
		int(float(_gold) * keep_ratio),
		int(float(_wood) * keep_ratio),
		int(float(_stone) * keep_ratio),
		int(float(_mithril) * keep_ratio),
		roundi(keep_ratio * 100.0),
		_save_data != null
	)


func _prune_dead_enemies() -> void:
	for i in range(_enemies.size() - 1, -1, -1):
		var e := _enemies[i]
		if not is_instance_valid(e) or not e.alive:
			_enemies.remove_at(i)


func _remove_interactable(room: Data.RoomData, obj: InteractableScript) -> void:
	_interactables.erase(obj)
	room.spawns.erase(obj.spawn_ref)
	obj.queue_free()


func _get_enemy_at(grid: Vector2i) -> EnemyScript:
	for e in _enemies:
		if is_instance_valid(e) and e.alive and e.grid_pos == grid:
			return e
	return null


func _get_interactable_at(grid: Vector2i) -> InteractableScript:
	for obj in _interactables:
		if is_instance_valid(obj) and obj.grid_pos == grid:
			return obj
	return null


func _rebuild_telegraph_visuals() -> void:
	for c in _telegraph_root.get_children():
		c.queue_free()
	var room := _map_data.get_room(_current_coord)
	if room == null:
		return

	var seen: Dictionary = {}
	for e in _enemies:
		if not is_instance_valid(e) or not e.alive or not e.is_telegraphing:
			continue
		for cell in e.telegraph_cells:
			seen[cell] = true

	for obj in _interactables:
		if is_instance_valid(obj) and obj.kind == "barrel" and obj.armed:
			for cell in obj.get_explosion_cells(room):
				seen[cell] = true

	for cell_key in seen.keys():
		var cell: Vector2i = cell_key
		var wpos := room.tile_to_world(cell.x, cell.y)
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(Data.TILE_SIZE * 0.88, Data.TILE_SIZE * 0.88)
		plane.mesh = pm
		plane.material_override = _telegraph_mat
		plane.position = wpos + Vector3(0.0, 0.032, 0.0)
		plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_telegraph_root.add_child(plane)

		var ring := MeshInstance3D.new()
		var rm := PlaneMesh.new()
		rm.size = Vector2(Data.TILE_SIZE * 0.42, Data.TILE_SIZE * 0.42)
		ring.mesh = rm
		ring.material_override = _telegraph_edge_mat
		ring.position = wpos + Vector3(0.0, 0.035, 0.0)
		ring.rotation_degrees.y = 45.0
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_telegraph_root.add_child(ring)


func _flash_action_tiles(room: Data.RoomData, cells: Array[Vector2i], col: Color, dur: float) -> void:
	for c in cells:
		var wpos := room.tile_to_world(c.x, c.y)
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(Data.TILE_SIZE * 0.84, Data.TILE_SIZE * 0.84)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(col.r, col.g, col.b, 0.45)
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.6
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mi.mesh = pm
		mi.material_override = mat
		mi.position = wpos + Vector3(0.0, 0.038, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flash_tile_root.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, dur)
		tw.finished.connect(mi.queue_free)


func _spawn_fx(fx_key: String, world_pos: Vector3, px_size: float = 0.034, flip_h: bool = false) -> void:
	var entry := PixelBaker.get_fx_entry(fx_key)
	if entry.is_empty():
		return
	var sp := HD2DSpriteScript.new()
	sp.setup_frames(entry["frames"] as SpriteFrames, "play", px_size, false, Color(1.35, 1.35, 1.35, 1.0))
	sp.flip_h = flip_h
	sp.position = world_pos
	sp.rotation_degrees.x = -12.0
	_fx_root.add_child(sp)
	sp.animation_finished.connect(sp.queue_free.unbind(1))
	var tw := sp.create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(sp.queue_free)


func _trigger_shake(amp: float, duration: float) -> void:
	_shake_amp = maxf(_shake_amp, amp)
	_shake_timer = maxf(_shake_timer, duration)


func _reset_current_puzzle() -> void:
	var room := _map_data.get_room(_current_coord)
	if room == null or room.type != Data.RoomType.PUZZLE or room.puzzle_solved:
		return
	room.restore_initial_state()
	Builder.restore_water_bridges(_room_nodes.get(_current_coord), room)
	_setup_room_encounter(room)
	if not room.is_walkable(_player.grid_pos.x, _player.grid_pos.y) or _get_interactable_at(_player.grid_pos) != null:
		for d_name in Data.DIRS.keys():
			if int(room.doors.get(d_name, Data.DoorType.NONE)) != Data.DoorType.NONE:
				var dp: Vector2i = Data.DOOR_GRID_POS[d_name]
				_player.teleport_to(dp, room.tile_to_world(dp.x, dp.y))
				break
	_hud.show_room_banner("已重置谜题箱子与水桥！")
	_refresh_hud()


func _transition_to_room(next_coord: Vector2i, entered_from_dir: String) -> void:
	var next_room := _map_data.get_room(next_coord)
	if next_room == null:
		return

	var gen_id := _floor_gen_id
	_transitioning = true
	_player.input_locked = true
	_turns += 1

	var prev_coord := _current_coord
	_current_coord = next_coord
	var first_visit := not next_room.visited
	next_room.visited = true
	next_room.revealed_on_map = true
	for d_name in Data.DIRS.keys():
		var nr := _map_data.get_room(next_coord + Data.DIRS[d_name])
		if nr != null:
			nr.revealed_on_map = true

	var opp_dir: String = Data.OPPOSITE_DIR[entered_from_dir]
	var entry_grid: Vector2i = Data.DOOR_GRID_POS[opp_dir]
	_player.teleport_to(entry_grid, next_room.tile_to_world(entry_grid.x, entry_grid.y))

	_update_active_room_lights(_current_coord, prev_coord)
	var locked_encounter := _setup_room_encounter(next_room)
	_refresh_hud()

	if locked_encounter:
		if next_room.type == Data.RoomType.PUZZLE:
			_hud.show_room_banner("【%s】 — 推石箱压住全部压板解锁！(按T可重置)" % Data.room_type_label(next_room.type))
		else:
			_hud.show_room_banner("【%s】 — 铁栅栏落下！" % Data.room_type_label(next_room.type))
	elif first_visit or next_room.type != Data.RoomType.COMBAT:
		_hud.show_room_banner("【%s】" % Data.room_type_label(next_room.type))

	var target_cam := next_room.world_origin() + CAM_OFFSET
	_cam_base_pos = target_cam
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_camera, "global_position", target_cam, 0.26)
	tw.finished.connect(func() -> void:
		if gen_id != _floor_gen_id:
			return
		_update_active_room_lights(_current_coord, Vector2i(-1, -1))
		_transitioning = false
		_turn_state = TurnState.PLAYER_INPUT
		_player.input_locked = false
	)


func _update_active_room_lights(active_coord: Vector2i, secondary_coord: Vector2i) -> void:
	for coord in _room_nodes.keys():
		var r_node: Node3D = _room_nodes[coord]
		var c: Vector2i = coord
		var on: bool = (c == active_coord or c == secondary_coord)
		r_node.visible = on
		var lights: Array = r_node.get_meta("lights", [])
		for item in lights:
			var l: OmniLight3D = item["node"]
			l.visible = on


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if _hud.is_modal_open():
		match event.keycode:
			KEY_1:
				_hud.trigger_modal_hotkey(0)
			KEY_2:
				_hud.trigger_modal_hotkey(1)
			KEY_3, KEY_ESCAPE:
				_hud.hide_modal()
				_active_modal_obj = null
				_player.input_locked = false
		return

	if _turn_state == TurnState.GAME_OVER and _save_data != null:
		if event.keycode == KEY_ENTER or event.keycode == KEY_SPACE:
			var ratio := _save_data.get_death_keep_ratio()
			return_to_village_requested.emit({
				"extracted": false,
				"gold": int(float(_gold) * ratio),
				"wood": int(float(_wood) * ratio),
				"stone": int(float(_stone) * ratio),
				"mithril": int(float(_mithril) * ratio),
				"soul_crystal": 0,
				"rescued_npcs": [],
				"kills": _kills,
				"puzzles_solved": _puzzles_solved,
				"bosses_slain": _bosses_slain,
				"floor": _map_data.floor_num,
			})
			return

	match event.keycode:
		KEY_R:
			if not _transitioning:
				_generate_floor(_initial_floor, 0)
		KEY_T:
			if not _transitioning and _turn_state == TurnState.PLAYER_INPUT:
				_reset_current_puzzle()
		KEY_1:
			_dof_enabled = not _dof_enabled
			if _use_hw_dof:
				_cam_attrs.dof_blur_far_enabled = _dof_enabled
				_cam_attrs.dof_blur_near_enabled = _dof_enabled
			elif _tilt_shift_rect != null:
				_tilt_shift_rect.visible = _dof_enabled
			_refresh_hud()
		KEY_2:
			_glow_enabled = not _glow_enabled
			_env.glow_enabled = _glow_enabled
			_refresh_hud()
		KEY_H:
			_hud.toggle_hud()


func _process(delta: float) -> void:
	_time_acc += delta
	if _room_nodes.has(_current_coord):
		var r_node: Node3D = _room_nodes[_current_coord]
		var lights: Array = r_node.get_meta("lights", [])
		for item in lights:
			var l: OmniLight3D = item["node"]
			var base_e := float(item["base"])
			var phase := float(item["phase"])
			l.light_energy = base_e * (1.0 + sin(_time_acc * 9.5 + phase) * 0.11 + sin(_time_acc * 17.0 + phase * 1.5) * 0.07)

	# Pulse dangerous telegraph ground overlays
	var pulse := 0.5 + 0.5 * sin(_time_acc * 7.5)
	_telegraph_mat.albedo_color.a = 0.26 + 0.22 * pulse
	_telegraph_mat.emission_energy_multiplier = 0.85 + 0.85 * pulse
	_telegraph_edge_mat.emission_energy_multiplier = 1.1 + 1.2 * pulse

	if _shake_timer > 0.0 and not _transitioning:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var decay := _shake_amp * clampf(_shake_timer / 0.15, 0.0, 1.0)
		_camera.global_position = _cam_base_pos + Vector3(randf_range(-decay, decay), randf_range(-decay * 0.6, decay * 0.6), 0.0)
		if _shake_timer == 0.0:
			_shake_amp = 0.0
			_camera.global_position = _cam_base_pos


func _get_relic_names() -> Array[String]:
	var out: Array[String] = []
	for rid in _relics:
		out.append(str(Catalog.RELICS.get(rid, {}).get("name", rid)))
	return out


func _refresh_hud() -> void:
	if _hud != null and _map_data != null:
		var room := _map_data.get_room(_current_coord)
		var locked := room.locked if room != null else false
		var frost_cost := int(Catalog.SKILLS["frost_nova"]["cost"])
		if _has_relic("frost_heart"):
			frost_cost = maxi(1, frost_cost - 1)
		_hud.update_state(
			_map_data,
			_current_coord,
			_turns,
			_dof_enabled,
			_glow_enabled,
			_player.hp,
			_player.max_hp,
			_player.sp,
			_player.max_sp,
			_player.current_weapon,
			_player.get_weapon_atk(),
			frost_cost,
			_kills,
			_gold,
			_wood,
			_stone,
			_mithril,
			_soul_crystal,
			_potions,
			_max_potions,
			_rescued_npcs.size(),
			_get_relic_names(),
			_enemies.size(),
			locked
		)
