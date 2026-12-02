class_name HD2DDemo
extends Node3D

## Self-contained HD-2D sample scene ("Moonlit Ruin Bridge & Shrine").
## Demonstrates 3D pixel-textured geometry + QuadMesh 2D pixel sprites/VFX
## + telephoto tilt-shift DOF, bloom, fog, and dynamic shadows.

const HD2DTexturesScript := preload("res://game/hd2d/hd2d_textures.gd")
const HD2DPlayerScript := preload("res://game/hd2d/hd2d_player.gd")
const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")

const PIXEL_SIZE := 0.045
const CAM_OFFSET := Vector3(0.0, 11.2, 20.8)
const CAM_PITCH_DEG := -25.5
const CAM_FOV := 33.0

var _player: CharacterBody3D
var _camera: Camera3D
var _cam_attrs: CameraAttributesPractical
var _world_env: WorldEnvironment
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _particles: GPUParticles3D
var _hud_panel: PanelContainer
var _status_label: Label
var _tilt_shift_rect: ColorRect
var _use_hardware_dof := false

var _flicker_lights: Array[Dictionary] = []
var _dof_enabled := true
var _glow_enabled := true
var _atmo_enabled := true
var _sunset_mode := false
var _time_acc := 0.0

var _stone_mat: StandardMaterial3D
var _stone_dark_mat: StandardMaterial3D
var _grass_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _water_mat: ShaderMaterial


func _ready() -> void:
	_init_materials()
	_setup_environment()
	_setup_lighting()
	_build_architecture()
	_build_props_and_npcs()
	_build_player_and_camera()
	_build_atmosphere_particles()
	_build_hud()
	_apply_lighting_preset()


func _init_materials() -> void:
	_stone_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.5, 0.5, 0.5))
	_stone_dark_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.5, 0.5, 0.5), Color(0.75, 0.78, 0.88))
	_grass_mat = HD2DTexturesScript.make_grass_material(Vector3(0.45, 0.45, 0.45))
	_wall_mat = HD2DTexturesScript.make_wall_material(Vector3(0.45, 0.45, 0.45))
	_wood_mat = HD2DTexturesScript.make_wood_material(Vector3(0.65, 0.65, 0.65))
	_water_mat = HD2DTexturesScript.make_water_material()


func _setup_environment() -> void:
	_sky_mat = ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = _sky_mat

	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.70
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.08

	_env.glow_enabled = true
	_env.glow_intensity = 0.80
	_env.glow_bloom = 0.24
	_env.glow_hdr_threshold = 0.88
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	if RenderingServer.get_current_rendering_method() != "mobile":
		_env.ssao_enabled = true
		_env.ssao_radius = 0.9
		_env.ssao_intensity = 1.45

	_env.fog_enabled = true
	_env.fog_density = 0.011
	_env.fog_sky_affect = 0.30

	_world_env = WorldEnvironment.new()
	_world_env.environment = _env
	add_child(_world_env)


func _setup_lighting() -> void:
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-42.0, 24.0, 0.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 52.0
	_sun.shadow_bias = 0.04
	_sun.shadow_blur = 1.3
	add_child(_sun)


func _build_architecture() -> void:
	var geo := Node3D.new()
	geo.name = "Architecture"
	add_child(geo)

	# Outer mossy meadow floor (lower bank)
	_add_box(geo, Vector3(0.0, -0.8, 0.0), Vector3(36.0, 1.0, 28.0), _grass_mat)

	# North Courtyard Plaza (y = 0.0)
	_add_box(geo, Vector3(0.0, -0.25, -1.5), Vector3(22.0, 0.5, 9.6), _stone_mat)

	# South Bank across the stream (z = 6.6 .. 10.6, y = 0.0)
	_add_box(geo, Vector3(0.0, -0.25, 8.6), Vector3(22.0, 0.5, 4.2), _stone_dark_mat)
	_add_box(geo, Vector3(-7.6, -0.20, 8.6), Vector3(6.6, 0.55, 4.0), _grass_mat)
	_add_box(geo, Vector3(7.6, -0.20, 8.6), Vector3(6.6, 0.55, 4.0), _grass_mat)

	# Stream water plane between z = 3.3 and z = 6.5
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 3.4)
	water.mesh = plane
	water.material_override = _water_mat
	water.position = Vector3(0.0, -0.18, 4.9)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(water)

	# Wooden bridge crossing the stream
	_add_box(geo, Vector3(0.0, 0.04, 4.9), Vector3(3.6, 0.24, 3.8), _wood_mat)
	for sx in [-1.65, 1.65]:
		for sz in [3.4, 4.9, 6.4]:
			_add_box(geo, Vector3(sx, 0.55, sz), Vector3(0.22, 0.9, 0.22), _wood_mat)
		_add_box(geo, Vector3(sx, 0.92, 4.9), Vector3(0.14, 0.14, 3.4), _wood_mat)

	# Elevated Shrine Terrace (y = 1.2)
	_add_box(geo, Vector3(0.0, 0.6, -4.5), Vector3(13.0, 1.2, 4.0), _stone_mat)
	# Stepped stairs leading up to Shrine Terrace
	_add_box(geo, Vector3(0.0, 0.2, -1.9), Vector3(4.6, 0.4, 1.2), _stone_dark_mat)
	_add_box(geo, Vector3(0.0, 0.6, -2.5), Vector3(4.2, 0.4, 0.8), _stone_mat)

	# Shrine Pillars flanking the Arcane Portal
	for px in [-2.6, 2.6]:
		_add_box(geo, Vector3(px, 2.8, -4.1), Vector3(0.9, 3.2, 0.9), _wall_mat)
		_add_box(geo, Vector3(px, 4.55, -4.1), Vector3(1.15, 0.35, 1.15), _stone_dark_mat)
	# Arch lintel
	_add_box(geo, Vector3(0.0, 4.95, -4.1), Vector3(6.6, 0.55, 1.0), _wall_mat)

	# Back Ruin Wall & Battlements
	_add_box(geo, Vector3(0.0, 2.2, -6.9), Vector3(24.0, 4.6, 1.2), _wall_mat)
	for bx in range(-10, 11, 2):
		_add_box(geo, Vector3(float(bx), 4.85, -6.9), Vector3(1.1, 0.8, 1.3), _wall_mat)

	# Flanking Plaza Pillars & Crates
	for px in [-6.4, 6.4]:
		_add_box(geo, Vector3(px, 1.7, -3.4), Vector3(0.95, 3.4, 0.95), _wall_mat)
		_add_box(geo, Vector3(px, 3.55, -3.4), Vector3(1.2, 0.3, 1.2), _stone_dark_mat)

	# Wooden crates near courtyard left edge
	_add_box(geo, Vector3(-7.0, 0.45, 0.7), Vector3(0.9, 0.9, 0.9), _wood_mat)
	_add_box(geo, Vector3(-7.8, 0.35, 1.5), Vector3(0.7, 0.7, 0.7), _wood_mat)
	_add_box(geo, Vector3(-7.1, 1.2, 0.75), Vector3(0.6, 0.6, 0.6), _wood_mat)

	# Foreground framing pillars (softly blurred by Near DOF for tilt-shift depth)
	for fx in [-6.2, 6.2]:
		_add_box(geo, Vector3(fx, 1.3, 7.8), Vector3(0.85, 2.6, 0.85), _wall_mat)
		_add_box(geo, Vector3(fx, 2.75, 7.8), Vector3(1.1, 0.3, 1.1), _stone_dark_mat)


func _build_props_and_npcs() -> void:
	var props := Node3D.new()
	props.name = "PropsAndNPCs"
	add_child(props)

	# Shrine Arcane Portal (sized to fit inside the stone archway)
	_add_fx_sprite(
		props,
		"arcane/portal",
		Vector3(0.0, 1.25, -4.35),
		0.032,
		Color("#5ad8ff"),
		3.0,
		8.0,
		Color(1.25, 1.25, 1.35, 0.95)
	)

	# Shrine Pillar Torches
	_add_fx_sprite(props, "fire/torch", Vector3(-2.6, 2.35, -3.55), 0.032, Color("#ff8c38"), 2.5, 7.5)
	_add_fx_sprite(props, "fire/torch", Vector3(2.6, 2.35, -3.55), 0.032, Color("#ff8c38"), 2.5, 7.5)

	# Side Pillar Torches
	_add_fx_sprite(props, "fire/torch", Vector3(-6.4, 2.1, -2.85), 0.032, Color("#ff8c38"), 2.2, 7.0)
	_add_fx_sprite(props, "fire/torch", Vector3(6.4, 2.1, -2.85), 0.032, Color("#ff8c38"), 2.2, 7.0)

	# Campfire in left plaza
	_add_fx_sprite(props, "fire/campfire", Vector3(-4.4, 0.0, 0.6), 0.038, Color("#ff822e"), 3.2, 8.5)

	# Foreground brazier torches on top of the foreground pillars
	_add_fx_sprite(props, "fire/torch", Vector3(-6.2, 2.90, 7.8), 0.030, Color("#ff8c38"), 2.2, 7.5)
	_add_fx_sprite(props, "fire/torch", Vector3(6.2, 2.90, 7.8), 0.030, Color("#ff8c38"), 2.2, 7.5)

	# Straw Training Dummy
	var dummy_tex := PixelBaker.get_straw_dummy_texture()
	var dummy := HD2DSpriteScript.new()
	dummy.setup_static(dummy_tex, PIXEL_SIZE, true)
	dummy.position = Vector3(4.5, 26.0 * PIXEL_SIZE, 0.5)
	dummy.rotation_degrees.x = -8.0
	props.add_child(dummy)

	# Guard NPCs (reusing PixelBaker enemy sprites)
	_add_npc_sprite(props, "archer", Vector3(-3.8, 1.2, -3.4), false)
	_add_npc_sprite(props, "brute", Vector3(3.8, 1.2, -3.4), true)
	_add_npc_sprite(props, "raider", Vector3(3.4, 0.0, 7.4), true)


func _build_player_and_camera() -> void:
	_player = HD2DPlayerScript.new()
	_player.position = Vector3(0.0, 0.1, 1.4)
	add_child(_player)

	_use_hardware_dof = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	_cam_attrs = CameraAttributesPractical.new()
	if _use_hardware_dof:
		_cam_attrs.dof_blur_far_enabled = true
		_cam_attrs.dof_blur_far_distance = 30.0
		_cam_attrs.dof_blur_far_transition = 8.0
		_cam_attrs.dof_blur_near_enabled = true
		_cam_attrs.dof_blur_near_distance = 14.0
		_cam_attrs.dof_blur_near_transition = 4.5
		_cam_attrs.dof_blur_amount = 0.12

	_camera = Camera3D.new()
	_camera.fov = CAM_FOV
	_camera.near = 0.5
	_camera.far = 120.0
	_camera.attributes = _cam_attrs
	_camera.position = _player.position + CAM_OFFSET
	_camera.rotation_degrees = Vector3(CAM_PITCH_DEG, 0.0, 0.0)
	_camera.current = true
	add_child(_camera)

	if not _use_hardware_dof:
		_build_tilt_shift_overlay()


func _build_atmosphere_particles() -> void:
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(11.0, 2.5, 7.0)
	mat.direction = Vector3(0.2, 1.0, 0.0)
	mat.spread = 35.0
	mat.initial_velocity_min = 0.15
	mat.initial_velocity_max = 0.45
	mat.gravity = Vector3(0.0, 0.05, 0.0)
	mat.scale_min = 0.7
	mat.scale_max = 1.4

	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	p_mat.albedo_color = Color("#ffdfa8")
	p_mat.emission_enabled = true
	p_mat.emission = Color("#ffcf78")
	p_mat.emission_energy_multiplier = 2.6
	quad.material = p_mat

	_particles = GPUParticles3D.new()
	_particles.amount = 72
	_particles.lifetime = 5.0
	_particles.preprocess = 2.0
	_particles.process_material = mat
	_particles.draw_pass_1 = quad
	_particles.position = Vector3(0.0, 1.8, 0.0)
	add_child(_particles)


func _build_tilt_shift_overlay() -> void:
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 0
	add_child(fx_layer)

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_strength : hint_range(0.0, 4.0) = 1.6;
void fragment() {
	vec2 uv = SCREEN_UV;
	float top_blur = smoothstep(0.24, 0.0, uv.y);
	float bot_blur = smoothstep(0.78, 1.0, uv.y);
	float mask = max(top_blur, bot_blur);
	if (mask <= 0.001) {
		COLOR = texture(screen_tex, uv);
	} else {
		vec2 px = SCREEN_PIXEL_SIZE * blur_strength * mask * 2.2;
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


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)

	_hud_panel = PanelContainer.new()
	_hud_panel.position = Vector2(12, 12)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.12, 0.72)
	style.border_color = Color(0.38, 0.56, 0.78, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	_hud_panel.add_theme_stylebox_override("panel", style)
	layer.add_child(_hud_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_hud_panel.add_child(vbox)

	var title := Label.new()
	title.text = "HD-2D 示例场景 — 暮色遗迹桥畔"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color("#ffe0a3"))
	vbox.add_child(title)

	var controls := Label.new()
	controls.text = "WASD:移动 | Space:跳 | J/左键:攻击 | C/Tab:换武器\n[1]景深 [2]泛光 [3]雾/粒子 [4]昼夜 [H]隐藏"
	controls.add_theme_font_size_override("font_size", 11)
	controls.add_theme_color_override("font_color", Color("#d7e2f5"))
	vbox.add_child(controls)

	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color("#7be8ff"))
	vbox.add_child(_status_label)
	_refresh_status_label()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_1:
			_dof_enabled = not _dof_enabled
			if _use_hardware_dof:
				_cam_attrs.dof_blur_far_enabled = _dof_enabled
				_cam_attrs.dof_blur_near_enabled = _dof_enabled
			elif _tilt_shift_rect != null:
				_tilt_shift_rect.visible = _dof_enabled
		KEY_2:
			_glow_enabled = not _glow_enabled
			_env.glow_enabled = _glow_enabled
		KEY_3:
			_atmo_enabled = not _atmo_enabled
			_env.fog_enabled = _atmo_enabled
			_particles.emitting = _atmo_enabled
			_particles.visible = _atmo_enabled
		KEY_4:
			_sunset_mode = not _sunset_mode
			_apply_lighting_preset()
		KEY_H:
			_hud_panel.visible = not _hud_panel.visible
	_refresh_status_label()


func _process(delta: float) -> void:
	_time_acc += delta

	if _player != null and _camera != null:
		var target_pos: Vector3 = _player.global_position + CAM_OFFSET
		_camera.global_position = _camera.global_position.lerp(target_pos, 1.0 - exp(-7.5 * delta))
		if _use_hardware_dof:
			var focus_dist := _camera.global_position.distance_to(_player.global_position + Vector3(0.0, 0.9, 0.0))
			_cam_attrs.dof_blur_far_distance = focus_dist + 7.5
			_cam_attrs.dof_blur_near_distance = maxf(2.0, focus_dist - 6.5)

	for i in _flicker_lights.size():
		var item: Dictionary = _flicker_lights[i]
		var light: OmniLight3D = item["node"]
		var base_e := float(item["base"])
		var phase := float(item["phase"])
		var pulse := sin(_time_acc * 9.5 + phase) * 0.12 + sin(_time_acc * 17.3 + phase * 1.7) * 0.08
		light.light_energy = base_e * (1.0 + pulse)


func _apply_lighting_preset() -> void:
	if _sunset_mode:
		_sun.light_color = Color("#ffae6b")
		_sun.light_energy = 1.40
		_sun.rotation_degrees = Vector3(-28.0, 32.0, 0.0)
		_sky_mat.sky_top_color = Color("#2d2248")
		_sky_mat.sky_horizon_color = Color("#c46a54")
		_sky_mat.ground_bottom_color = Color("#1b1322")
		_sky_mat.ground_horizon_color = Color("#6e3e44")
		_env.ambient_light_energy = 0.85
		_env.fog_light_color = Color("#5a3b4f")
	else:
		_sun.light_color = Color("#8aa6f5")
		_sun.light_energy = 0.95
		_sun.rotation_degrees = Vector3(-42.0, 24.0, 0.0)
		_sky_mat.sky_top_color = Color("#080d1f")
		_sky_mat.sky_horizon_color = Color("#1e2d54")
		_sky_mat.ground_bottom_color = Color("#070914")
		_sky_mat.ground_horizon_color = Color("#17223d")
		_env.ambient_light_energy = 0.68
		_env.fog_light_color = Color("#182547")


func _refresh_status_label() -> void:
	if _status_label == null:
		return
	var mode_name := "夕阳金辉" if _sunset_mode else "暮色月夜"
	_status_label.text = "DOF:%s | Glow:%s | 雾/光尘:%s | %s" % [
		"开" if _dof_enabled else "关",
		"开" if _glow_enabled else "关",
		"开" if _atmo_enabled else "关",
		mode_name,
	]


func _add_box(parent: Node, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)

	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	body.add_child(mi)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	return body


func _add_npc_sprite(parent: Node, kind: String, pos: Vector3, flip_h: bool) -> void:
	var sp := HD2DSpriteScript.new()
	sp.setup_frames(PixelBaker.get_enemy_frames(kind), "idle", PIXEL_SIZE, true)
	sp.flip_h = flip_h
	sp.position = pos + Vector3(0.0, (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * PIXEL_SIZE, 0.0)
	sp.rotation_degrees.x = -8.0
	parent.add_child(sp)


func _add_fx_sprite(
	parent: Node,
	fx_key: String,
	pos: Vector3,
	px_size: float,
	light_color: Color,
	light_energy: float,
	light_range: float,
	tint: Color = Color(1.35, 1.35, 1.35, 1.0)
) -> void:
	var entry := PixelBaker.get_fx_entry(fx_key)
	if not entry.is_empty():
		var sp := HD2DSpriteScript.new()
		sp.setup_frames(entry["frames"] as SpriteFrames, "play", px_size, false, tint)
		var oy := float(entry["oy"])
		var h := float(entry["h"])
		sp.position = pos + Vector3(0.0, (oy - h * 0.5) * px_size, 0.0)
		sp.rotation_degrees.x = -8.0
		parent.add_child(sp)

	var light := OmniLight3D.new()
	light.light_color = light_color
	light.light_energy = light_energy
	light.omni_range = light_range
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	light.position = pos + Vector3(0.0, 0.65, 0.25)
	parent.add_child(light)

	_flicker_lights.append({
		"node": light,
		"base": light_energy,
		"phase": pos.x * 1.3 + pos.z * 0.7,
	})
