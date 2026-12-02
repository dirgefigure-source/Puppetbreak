class_name VillageController
extends Node3D

## Bird's-eye HD-2D Village Hub (32m x 24m pixel island with river, bridge, plaza,
## 5 upgradable buildings, camera pan/zoom, walkable hero, and RPGSaveData integration).

signal enter_dungeon_requested(start_floor: int)

const HD2DTexturesScript := preload("res://game/hd2d/hd2d_textures.gd")
const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")
const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")
const SaveDataScript := preload("res://game/rpg/data/rpg_save_data.gd")
const BuildingScript := preload("res://game/rpg/village/village_building.gd")
const HudScript := preload("res://game/rpg/ui/village_hud.gd")

const CAM_PITCH_DEG := -48.0
const CAM_FOV := 34.0
const BASE_CAM_OFFSET := Vector3(0.0, 17.5, 16.0)
const HERO_PIXEL_SIZE := 0.042
const HERO_SPEED := 5.2

const BUILDING_POSITIONS := {
	"plaza": Vector3(0.0, 0.0, 0.4),
	"smith": Vector3(-7.4, 0.0, -1.2),
	"alchemy": Vector3(7.4, 0.0, -1.2),
	"shrine": Vector3(-6.8, 0.0, 4.2),
	"portal": Vector3(0.0, 0.45, -7.2),
}

var save_data: SaveDataScript = null

var _camera: Camera3D
var _cam_attrs: CameraAttributesPractical
var _world_env: WorldEnvironment
var _env: Environment
var _sun: DirectionalLight3D
var _tilt_shift_rect: ColorRect
var _use_hw_dof: bool = false

var _buildings_root: Node3D
var _building_nodes: Dictionary = {} # String -> VillageBuilding
var _hud: HudScript

var _hero_root: Node3D
var _hero_sprite: HD2DSpriteScript
var _hero_base_y: float = 0.0
var _hero_moving: bool = false
var _portal_triggered: bool = false

var _cam_pan: Vector3 = Vector3.ZERO
var _cam_zoom: float = 1.0
var _dragging_cam: bool = false
var _selected_bid: String = ""

var _stone_mat: StandardMaterial3D
var _dark_stone_mat: StandardMaterial3D
var _grass_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _water_mat: ShaderMaterial


func setup_with_save(p_save: SaveDataScript) -> void:
	save_data = p_save


func _ready() -> void:
	if save_data == null:
		save_data = SaveDataScript.load_from_disk()
	_init_materials()
	_setup_environment()
	_setup_lighting()
	_setup_camera()
	_build_island_terrain()
	_build_buildings()
	_build_hero()
	_setup_hud()
	_refresh_all()


func _init_materials() -> void:
	_stone_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.45, 0.45, 0.45))
	_dark_stone_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.45, 0.45, 0.45), Color(0.70, 0.74, 0.84))
	_grass_mat = HD2DTexturesScript.make_grass_material(Vector3(0.45, 0.45, 0.45))
	_wall_mat = HD2DTexturesScript.make_wall_material(Vector3(0.45, 0.45, 0.45))
	_wood_mat = HD2DTexturesScript.make_wood_material(Vector3(0.65, 0.65, 0.65))
	_water_mat = HD2DTexturesScript.make_water_material()


func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#122142")
	sky_mat.sky_horizon_color = Color("#2f4a75")
	sky_mat.ground_bottom_color = Color("#080d1a")
	sky_mat.ground_horizon_color = Color("#1a2742")
	var sky := Sky.new()
	sky.sky_material = sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.78
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.06

	_env.glow_enabled = true
	_env.glow_intensity = 0.75
	_env.glow_bloom = 0.22
	_env.glow_hdr_threshold = 0.90
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	_env.fog_enabled = true
	_env.fog_density = 0.006
	_env.fog_light_color = Color("#213459")
	_env.fog_sky_affect = 0.22

	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)


func _setup_lighting() -> void:
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color("#ffdfb5")
	_sun.light_energy = 1.15
	_sun.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 64.0
	_sun.shadow_bias = 0.04
	_sun.shadow_blur = 1.3
	add_child(_sun)


func _setup_camera() -> void:
	_use_hw_dof = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_cam_attrs = CameraAttributesPractical.new()
	if _use_hw_dof:
		_cam_attrs.dof_blur_far_enabled = true
		_cam_attrs.dof_blur_far_distance = 32.0
		_cam_attrs.dof_blur_far_transition = 8.0
		_cam_attrs.dof_blur_near_enabled = true
		_cam_attrs.dof_blur_near_distance = 13.0
		_cam_attrs.dof_blur_near_transition = 4.5
		_cam_attrs.dof_blur_amount = 0.10

	_camera = Camera3D.new()
	_camera.fov = CAM_FOV
	_camera.near = 0.5
	_camera.far = 160.0
	_camera.attributes = _cam_attrs
	_camera.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)
	_camera.current = true
	add_child(_camera)
	_apply_camera_transform()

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
uniform float blur_strength : hint_range(0.0, 4.0) = 1.25;
void fragment() {
	vec2 uv = SCREEN_UV;
	float top_blur = smoothstep(0.18, 0.0, uv.y);
	float bot_blur = smoothstep(0.84, 1.0, uv.y);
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


func _build_island_terrain() -> void:
	var geo := Node3D.new()
	geo.name = "VillageTerrain"
	add_child(geo)

	# 32m x 24m pixel island cliff & meadow
	_add_box(geo, Vector3(0.0, -1.2, 0.0), Vector3(32.0, 1.8, 24.0), _wall_mat)
	_add_box(geo, Vector3(0.0, -0.15, -2.0), Vector3(31.5, 0.30, 17.5), _grass_mat)
	_add_box(geo, Vector3(0.0, -0.15, 10.2), Vector3(31.5, 0.30, 3.6), _grass_mat)

	# Flowing river cutting across south side (z = 7.4)
	var river := MeshInstance3D.new()
	var rplane := PlaneMesh.new()
	rplane.size = Vector2(32.5, 3.0)
	river.mesh = rplane
	river.material_override = _water_mat
	river.position = Vector3(0.0, -0.12, 7.5)
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(river)

	# Wooden bridge crossing the river
	_add_box(geo, Vector3(0.0, 0.08, 7.5), Vector3(3.4, 0.22, 3.5), _wood_mat)
	for sx in [-1.55, 1.55]:
		for sz in [6.1, 7.5, 8.9]:
			_add_box(geo, Vector3(sx, 0.52, sz), Vector3(0.20, 0.85, 0.20), _wood_mat)
		_add_box(geo, Vector3(sx, 0.88, 7.5), Vector3(0.12, 0.12, 3.1), _wood_mat)

	# Central paved plaza & radiating paths
	_add_box(geo, Vector3(0.0, 0.02, 0.4), Vector3(7.5, 0.05, 6.2), _stone_mat)
	_add_box(geo, Vector3(0.0, 0.02, 4.4), Vector3(2.8, 0.05, 3.4), _dark_stone_mat)
	_add_box(geo, Vector3(-4.0, 0.02, -0.6), Vector3(5.6, 0.05, 2.0), _dark_stone_mat)
	_add_box(geo, Vector3(4.0, 0.02, -0.6), Vector3(5.6, 0.05, 2.0), _dark_stone_mat)
	_add_box(geo, Vector3(-4.2, 0.02, 3.2), Vector3(4.4, 0.05, 1.8), _dark_stone_mat)
	_add_box(geo, Vector3(0.0, 0.02, -3.4), Vector3(3.0, 0.05, 4.2), _dark_stone_mat)

	# North raised terrace & stairs for Dungeon Portal
	_add_box(geo, Vector3(0.0, 0.22, -7.2), Vector3(8.0, 0.45, 5.4), _stone_mat)
	_add_box(geo, Vector3(0.0, 0.12, -4.2), Vector3(3.4, 0.24, 0.9), _dark_stone_mat)

	# Decorative pixel trees / hedges & lantern posts along island rim
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color("#2d6e4c")
	leaf_mat.roughness = 0.9
	var trunk_mat := _wood_mat
	for tp in [
		Vector3(-13.2, 0.0, -7.5), Vector3(-12.8, 0.0, 3.2), Vector3(-11.5, 0.0, 10.2),
		Vector3(13.2, 0.0, -7.5), Vector3(12.8, 0.0, 3.2), Vector3(11.5, 0.0, 10.2),
		Vector3(7.4, 0.0, 4.5), Vector3(-11.2, 0.0, -3.5), Vector3(11.2, 0.0, -3.5),
	]:
		_add_box(geo, tp + Vector3(0.0, 0.65, 0.0), Vector3(0.45, 1.3, 0.45), trunk_mat)
		_add_box(geo, tp + Vector3(0.0, 1.65, 0.0), Vector3(1.6, 1.4, 1.6), leaf_mat)
		_add_box(geo, tp + Vector3(0.0, 2.45, 0.0), Vector3(1.0, 0.7, 1.0), leaf_mat)


func _build_buildings() -> void:
	_buildings_root = Node3D.new()
	_buildings_root.name = "Buildings"
	add_child(_buildings_root)

	for bid in Catalog.BUILDING_ORDER:
		var id := str(bid)
		var b := BuildingScript.new()
		_buildings_root.add_child(b)
		b.setup(id, save_data.get_building_level(id), BUILDING_POSITIONS[id])
		_building_nodes[id] = b


func _build_hero() -> void:
	_hero_root = Node3D.new()
	_hero_root.position = Vector3(0.0, 0.05, 3.2)
	add_child(_hero_root)

	_hero_base_y = (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * HERO_PIXEL_SIZE
	_hero_sprite = HD2DSpriteScript.new()
	_hero_sprite.setup_frames(PixelBaker.get_hero_frames(), "idle", HERO_PIXEL_SIZE, true)
	_hero_sprite.position = Vector3(0.0, _hero_base_y, 0.0)
	_hero_sprite.rotation_degrees.x = -12.0
	_hero_root.add_child(_hero_sprite)


func _setup_hud() -> void:
	_hud = HudScript.new()
	_hud.building_selected.connect(_on_building_selected)
	_hud.upgrade_building_requested.connect(_on_upgrade_building)
	_hud.upgrade_weapon_requested.connect(_on_upgrade_weapon)
	_hud.upgrade_potion_requested.connect(_on_upgrade_potion)
	_hud.unlock_talent_requested.connect(_on_unlock_talent)
	_hud.claim_bounty_requested.connect(_on_claim_bounty)
	_hud.select_start_floor_requested.connect(_on_select_start_floor)
	_hud.enter_dungeon_requested.connect(func(fl: int) -> void:
		enter_dungeon_requested.emit(fl)
	)
	add_child(_hud)


func _refresh_all() -> void:
	if _hud != null:
		_hud.refresh(save_data)
	for bid in _building_nodes.keys():
		var b: BuildingScript = _building_nodes[bid]
		b.set_selected(bid == _selected_bid)


func _on_building_selected(bid: String) -> void:
	_selected_bid = bid
	_hud.open_building_panel(bid, save_data)
	_refresh_all()


func _on_upgrade_building(bid: String) -> void:
	if save_data.upgrade_building(bid):
		var new_lv := save_data.get_building_level(bid)
		var b: BuildingScript = _building_nodes.get(bid)
		if b != null:
			b.rebuild(new_lv, true)
		_hud.show_toast("%s 升级至 Lv.%d！(已自动存档)" % [str(Catalog.BUILDINGS[bid]["name"]), new_lv])
		_refresh_all()
	else:
		_hud.show_toast("资源不足或已满级！")


func _on_upgrade_weapon(wid: String) -> void:
	if save_data.upgrade_weapon(wid):
		var lv := int(save_data.weapon_levels[wid])
		_hud.show_toast("%s 锻造强化至 +%d！" % [str(Catalog.WEAPONS[wid]["name"]), lv])
		_refresh_all()


func _on_upgrade_potion() -> void:
	if save_data.upgrade_alchemy_potion():
		_hud.show_toast("携带血瓶上限提升至 %d 瓶！" % save_data.potion_level)
		_refresh_all()


func _on_unlock_talent(tid: String) -> void:
	if save_data.unlock_shrine_talent(tid):
		_hud.show_toast("先祖神殿赐福已点亮！")
		_refresh_all()


func _on_claim_bounty(bid: String) -> void:
	if save_data.claim_bounty(bid):
		_hud.show_toast("悬赏奖励已领取！(已自动存档)")
		_refresh_all()


func _on_select_start_floor(fl: int) -> void:
	save_data.selected_start_floor = clampi(fl, 1, maxi(1, save_data.get_building_level("portal")))
	save_data.save_to_disk()
	_refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging_cam = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_zoom = clampf(_cam_zoom - 0.08, 0.65, 1.35)
			_apply_camera_transform()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_zoom = clampf(_cam_zoom + 0.08, 0.65, 1.35)
			_apply_camera_transform()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_pick_building_at_screen(mb.position)
	elif event is InputEventMouseMotion and _dragging_cam:
		var mm := event as InputEventMouseMotion
		_cam_pan.x = clampf(_cam_pan.x - mm.relative.x * 0.025 * _cam_zoom, -7.5, 7.5)
		_cam_pan.z = clampf(_cam_pan.z - mm.relative.y * 0.025 * _cam_zoom, -5.0, 5.0)
		_apply_camera_transform()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _hud.is_panel_open():
			_selected_bid = ""
			_hud.close_building_panel()
			_refresh_all()
		elif event.keycode == KEY_E or event.keycode == KEY_SPACE:
			_interact_nearest_building()


func _pick_building_at_screen(screen_pos: Vector2) -> void:
	if _camera == null:
		return
	var orig := _camera.project_ray_origin(screen_pos)
	var dir := _camera.project_ray_normal(screen_pos)
	var best_bid := ""
	var best_dist := INF
	for bid in _building_nodes.keys():
		var b: BuildingScript = _building_nodes[bid]
		var hit: Variant = b.hit_test(orig, dir)
		if hit != null:
			var hp: Vector3 = hit
			var d := orig.distance_squared_to(hp)
			if d < best_dist:
				best_dist = d
				best_bid = str(bid)
	if not best_bid.is_empty():
		_on_building_selected(best_bid)


func _interact_nearest_building() -> void:
	var best_bid := ""
	var best_d := 3.6
	for bid in _building_nodes.keys():
		var b: BuildingScript = _building_nodes[bid]
		var d := Vector2(_hero_root.position.x - b.position.x, _hero_root.position.z - b.position.z).length()
		if d < best_d:
			best_d = d
			best_bid = str(bid)
	if not best_bid.is_empty():
		_on_building_selected(best_bid)


func _apply_camera_transform() -> void:
	if _camera == null:
		return
	_camera.global_position = _cam_pan + BASE_CAM_OFFSET * _cam_zoom


func _process(delta: float) -> void:
	_hud.update_badge_positions(_camera, _building_nodes)

	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y += 1.0

	if mv.length_squared() > 0.0 and not _portal_triggered:
		mv = mv.normalized()
		var nx := clampf(_hero_root.position.x + mv.x * HERO_SPEED * delta, -12.5, 12.5)
		var min_z := -7.1 if absf(nx) < 2.2 else -5.4
		var nz := clampf(_hero_root.position.z + mv.y * HERO_SPEED * delta, min_z, 5.5)
		var ny := 0.48 if nz < -5.2 else 0.05
		_hero_root.position = Vector3(nx, ny, nz)
		if absf(mv.x) > 0.05:
			_hero_sprite.flip_h = mv.x < 0.0
		if not _hero_moving:
			_hero_moving = true
			_hero_sprite.play("run")
		# Stepping directly into the North Dungeon Portal triggers dungeon entry
		if absf(nx) < 1.35 and nz <= -6.25:
			_portal_triggered = true
			_hud.show_toast("踏入传送门，前往第 %d 层地下城..." % save_data.selected_start_floor)
			enter_dungeon_requested.emit(save_data.selected_start_floor)
	elif _hero_moving:
		_hero_moving = false
		_hero_sprite.play("idle")


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
