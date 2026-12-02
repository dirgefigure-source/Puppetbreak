class_name VillageBuilding
extends Node3D

## HD-2D 3D village building plot with Lv.0 (ruin) -> Lv.1 -> Lv.2 -> Lv.3 progression,
## dynamic torchlight, baked PixelBaker FX, resident NPCs, and ray-hit AABB picking.

const HD2DTexturesScript := preload("res://game/hd2d/hd2d_textures.gd")
const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")
const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")

var building_id: String = "plaza"
var level: int = 1
var display_name: String = ""

var _geo_root: Node3D
var _select_ring: MeshInstance3D
var _select_mat: StandardMaterial3D
var _lights: Array[Dictionary] = []
var _spinner: MeshInstance3D = null
var _time_acc: float = 0.0
var _selected: bool = false

var _stone_mat: StandardMaterial3D
var _dark_stone_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _roof_blue_mat: StandardMaterial3D
var _roof_red_mat: StandardMaterial3D
var _gold_mat: StandardMaterial3D


func setup(p_id: String, p_level: int, p_pos: Vector3) -> void:
	building_id = p_id
	level = clampi(p_level, 0, 3)
	display_name = str(Catalog.BUILDINGS.get(p_id, {}).get("name", p_id))
	position = p_pos
	_init_materials()
	_build_select_ring()
	rebuild(level)


func _init_materials() -> void:
	if _stone_mat != null:
		return
	_stone_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.55, 0.55, 0.55))
	_dark_stone_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.55, 0.55, 0.55), Color(0.62, 0.66, 0.78))
	_wall_mat = HD2DTexturesScript.make_wall_material(Vector3(0.55, 0.55, 0.55))
	_wood_mat = HD2DTexturesScript.make_wood_material(Vector3(0.7, 0.7, 0.7))

	_roof_blue_mat = StandardMaterial3D.new()
	_roof_blue_mat.albedo_color = Color("#34507a")
	_roof_blue_mat.roughness = 0.75

	_roof_red_mat = StandardMaterial3D.new()
	_roof_red_mat.albedo_color = Color("#7d383b")
	_roof_red_mat.roughness = 0.75

	_gold_mat = StandardMaterial3D.new()
	_gold_mat.albedo_color = Color("#e8b647")
	_gold_mat.emission_enabled = true
	_gold_mat.emission = Color("#ffb833")
	_gold_mat.emission_energy_multiplier = 0.75
	_gold_mat.roughness = 0.35


func _build_select_ring() -> void:
	_select_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.6, 4.6)
	_select_mat = StandardMaterial3D.new()
	_select_mat.albedo_color = Color(0.28, 0.90, 1.0, 0.16)
	_select_mat.emission_enabled = true
	_select_mat.emission = Color("#42f5ff")
	_select_mat.emission_energy_multiplier = 0.8
	_select_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_select_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_select_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_select_ring.mesh = pm
	_select_ring.material_override = _select_mat
	_select_ring.position = Vector3(0.0, 0.04, 0.0)
	_select_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_select_ring)


func set_selected(selected: bool) -> void:
	_selected = selected
	if _select_mat == null:
		return
	if selected:
		_select_mat.albedo_color = Color(1.0, 0.85, 0.35, 0.38)
		_select_mat.emission = Color("#ffd24c")
		_select_mat.emission_energy_multiplier = 1.6
	else:
		_select_mat.albedo_color = Color(0.28, 0.90, 1.0, 0.14)
		_select_mat.emission = Color("#42f5ff")
		_select_mat.emission_energy_multiplier = 0.7


func hit_test(ray_origin: Vector3, ray_dir: Vector3) -> Variant:
	var box := AABB(global_position + Vector3(-2.3, -0.2, -2.3), Vector3(4.6, 4.4, 4.6))
	return box.intersects_ray(ray_origin, ray_dir)


func get_label_world_pos() -> Vector3:
	var h := 1.4 + float(level) * 0.95
	return global_position + Vector3(0.0, h, 0.0)


func rebuild(new_level: int, play_pop: bool = false) -> void:
	level = clampi(new_level, 0, 3)
	if _geo_root != null:
		_geo_root.queue_free()
	_lights.clear()
	_spinner = null

	_geo_root = Node3D.new()
	add_child(_geo_root)

	# Stone foundation slab
	_add_box(_geo_root, Vector3(0.0, 0.08, 0.0), Vector3(4.0, 0.16, 4.0), _dark_stone_mat)

	match building_id:
		"plaza":
			_build_plaza()
		"smith":
			_build_smith()
		"alchemy":
			_build_alchemy()
		"shrine":
			_build_shrine()
		"portal":
			_build_portal()

	if play_pop:
		_geo_root.scale = Vector3(0.82, 0.55, 0.82)
		var tw := _geo_root.create_tween()
		tw.set_trans(Tween.TRANS_BACK)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(_geo_root, "scale", Vector3.ONE, 0.28)


func _build_plaza() -> void:
	if level == 0:
		_add_box(_geo_root, Vector3(0.0, 0.24, 0.0), Vector3(1.4, 0.16, 1.4), _stone_mat)
		return
	_add_fx("fire/campfire", Vector3(0.0, 0.15, 0.2), 0.036, Color("#ff8a33"), 2.0 + float(level) * 0.5, 8.5)
	_add_box(_geo_root, Vector3(-1.3, 0.72, -1.1), Vector3(1.1, 1.1, 0.22), _wood_mat) # Bounty board
	if level >= 2:
		for sx in [-1.5, 1.5]:
			_add_box(_geo_root, Vector3(sx, 0.75, -1.3), Vector3(0.32, 1.2, 0.32), _wall_mat)
		_add_npc(Vector3(1.25, 0.16, 0.35), Color(0.95, 0.88, 0.75, 1.0), true)
	if level >= 3:
		for sx in [-1.5, 1.5]:
			_add_box(_geo_root, Vector3(sx, 1.4, 1.3), Vector3(0.34, 2.5, 0.34), _wall_mat)
			_add_box(_geo_root, Vector3(sx, 1.4, -1.3), Vector3(0.34, 2.5, 0.34), _wall_mat)
		_add_box(_geo_root, Vector3(0.0, 2.75, -1.3), Vector3(3.6, 0.28, 0.45), _gold_mat)


func _build_smith() -> void:
	if level == 0:
		_add_box(_geo_root, Vector3(-0.7, 0.35, -0.5), Vector3(1.1, 0.4, 0.8), _wall_mat)
		_add_box(_geo_root, Vector3(0.6, 0.32, 0.5), Vector3(0.55, 0.32, 0.45), _dark_stone_mat)
		return
	# Main forge house
	var h := 1.45 + float(level - 1) * 0.55
	_add_box(_geo_root, Vector3(0.0, 0.16 + h * 0.5, -0.35), Vector3(2.8, h, 2.2), _wall_mat if level >= 2 else _wood_mat)
	_add_box(_geo_root, Vector3(0.0, 0.16 + h + 0.25, -0.35), Vector3(3.2, 0.48, 2.6), _roof_red_mat)
	# Glowing forge furnace
	var forge_mat := _emissive_mat(Color("#ff6a2b"), Color("#ff4818"), 1.7)
	_add_box(_geo_root, Vector3(-0.9, 0.52, 0.9), Vector3(0.85, 0.7, 0.65), _dark_stone_mat)
	_add_box(_geo_root, Vector3(-0.9, 0.52, 1.24), Vector3(0.42, 0.35, 0.08), forge_mat)
	_add_light(Vector3(-0.9, 1.1, 1.35), Color("#ff7e38"), 2.1, 7.0)
	_add_npc(Vector3(0.85, 0.16, 1.05), Color(1.0, 0.78, 0.58, 1.0), true)
	if level >= 2:
		_add_box(_geo_root, Vector3(-1.05, 0.16 + h + 0.85, -0.9), Vector3(0.55, 1.3, 0.55), _wall_mat)
		_add_fx("fire/torch", Vector3(1.1, 1.2, 0.9), 0.024, Color("#ff9838"), 1.6, 5.5)
	if level >= 3:
		_add_box(_geo_root, Vector3(0.0, 0.16 + h + 0.65, -0.35), Vector3(2.2, 0.35, 1.6), _gold_mat)


func _build_alchemy() -> void:
	if level == 0:
		for px in [-0.9, 0.8]:
			_add_box(_geo_root, Vector3(px, 0.32, 0.0), Vector3(0.65, 0.32, 0.65), _stone_mat)
		return
	var h := 1.4 + float(level - 1) * 0.58
	_add_box(_geo_root, Vector3(0.0, 0.16 + h * 0.5, -0.3), Vector3(2.6, h, 2.2), _wood_mat if level == 1 else _wall_mat)
	_add_box(_geo_root, Vector3(0.0, 0.16 + h + 0.25, -0.3), Vector3(3.0, 0.45, 2.5), _roof_blue_mat)
	# Bubbling emerald cauldron
	var brew_mat := _emissive_mat(Color("#38ffa8"), Color("#24f58f"), 1.6)
	_add_box(_geo_root, Vector3(0.85, 0.46, 0.95), Vector3(0.7, 0.58, 0.7), _dark_stone_mat)
	_add_box(_geo_root, Vector3(0.85, 0.78, 0.95), Vector3(0.5, 0.08, 0.5), brew_mat)
	_add_light(Vector3(0.85, 1.2, 1.0), Color("#46ffb2"), 2.0, 6.8)
	_add_npc(Vector3(-0.8, 0.16, 1.0), Color(0.68, 1.0, 0.85, 1.0), false)
	if level >= 2:
		_add_box(_geo_root, Vector3(0.95, 0.16 + h + 0.85, -0.5), Vector3(1.1, 1.1, 1.1), _wall_mat)
		_add_box(_geo_root, Vector3(0.95, 0.16 + h + 1.55, -0.5), Vector3(1.3, 0.35, 1.3), _roof_blue_mat)
	if level >= 3:
		_spinner = _add_box(_geo_root, Vector3(0.95, 0.16 + h + 2.25, -0.5), Vector3(0.38, 0.52, 0.38), brew_mat)
		_spinner.rotation_degrees = Vector3(0.0, 0.0, 45.0)


func _build_shrine() -> void:
	if level == 0:
		_add_box(_geo_root, Vector3(0.0, 0.30, 0.0), Vector3(1.8, 0.28, 1.6), _stone_mat)
		_add_box(_geo_root, Vector3(-1.1, 0.38, -0.6), Vector3(0.45, 0.45, 0.45), _wall_mat)
		return
	# Stepped sanctuary terrace
	_add_box(_geo_root, Vector3(0.0, 0.30, -0.2), Vector3(3.0, 0.28, 2.8), _stone_mat)
	var cry_mat := _emissive_mat(Color("#5ce1ff"), Color("#42c8ff"), 1.7)
	_add_box(_geo_root, Vector3(0.0, 0.74, -0.2), Vector3(1.0, 0.6, 1.0), _dark_stone_mat)
	_spinner = _add_box(_geo_root, Vector3(0.0, 1.45, -0.2), Vector3(0.38, 0.55, 0.38), cry_mat)
	_spinner.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	_add_light(Vector3(0.0, 1.8, 0.2), Color("#5ce1ff"), 2.2, 7.5)
	_add_npc(Vector3(-1.1, 0.44, 0.8), Color(0.82, 0.92, 1.0, 1.0), false)
	if level >= 2:
		for px in [-1.2, 1.2]:
			for pz in [-1.2, 0.8]:
				_add_box(_geo_root, Vector3(px, 1.35, pz), Vector3(0.36, 1.9, 0.36), _wall_mat)
	if level >= 3:
		_add_box(_geo_root, Vector3(0.0, 2.45, -0.2), Vector3(2.9, 0.36, 2.4), _gold_mat)


func _build_portal() -> void:
	if level == 0:
		_add_box(_geo_root, Vector3(0.0, 0.24, 0.0), Vector3(2.4, 0.16, 1.8), _dark_stone_mat)
		return
	var arch_h := 2.2 + float(level - 1) * 0.45
	for px in [-1.25, 1.25]:
		_add_box(_geo_root, Vector3(px, 0.16 + arch_h * 0.5, -0.4), Vector3(0.52, arch_h, 0.62), _wall_mat)
	_add_box(_geo_root, Vector3(0.0, 0.16 + arch_h + 0.28, -0.4), Vector3(3.3, 0.55, 0.72), _gold_mat if level >= 3 else _stone_mat)
	_add_fx("arcane/portal", Vector3(0.0, 0.22, -0.4), 0.026 + float(level) * 0.003, Color("#9266ff"), 2.4 + float(level) * 0.5, 9.0)
	if level >= 2:
		for px in [-1.75, 1.75]:
			_add_fx("fire/torch", Vector3(px, 1.35, 0.2), 0.024, Color("#b866ff"), 1.8, 6.0)
	if level >= 3:
		var crown_mat := _emissive_mat(Color("#d48cff"), Color("#a64dff"), 1.8)
		_spinner = _add_box(_geo_root, Vector3(0.0, 0.16 + arch_h + 0.95, -0.4), Vector3(0.45, 0.45, 0.45), crown_mat)
		_spinner.rotation_degrees = Vector3(0.0, 0.0, 45.0)


func _add_npc(pos: Vector3, tint_col: Color, flip_h: bool) -> void:
	var sp := HD2DSpriteScript.new()
	sp.setup_frames(PixelBaker.get_hero_frames(), "idle", 0.036, true, tint_col)
	sp.position = pos + Vector3(0.0, (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * 0.036, 0.0)
	sp.rotation_degrees.x = -12.0
	sp.flip_h = flip_h
	_geo_root.add_child(sp)


func _add_fx(fx_key: String, pos: Vector3, px_size: float, col: Color, energy: float, l_range: float) -> void:
	var entry := PixelBaker.get_fx_entry(fx_key)
	if not entry.is_empty():
		var sp := HD2DSpriteScript.new()
		sp.setup_frames(entry["frames"] as SpriteFrames, "play", px_size, false, Color(1.3, 1.3, 1.3, 1.0))
		var oy := float(entry["oy"])
		var h := float(entry["h"])
		sp.position = pos + Vector3(0.0, (oy - h * 0.5) * px_size, 0.0)
		sp.rotation_degrees.x = -12.0
		_geo_root.add_child(sp)
	_add_light(pos + Vector3(0.0, 0.65, 0.2), col, energy, l_range)


func _add_light(pos: Vector3, col: Color, energy: float, l_range: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = l_range
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.position = pos
	_geo_root.add_child(l)
	_lights.append({"node": l, "base": energy, "phase": pos.x * 1.1 + pos.z * 0.7})


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _emissive_mat(col: Color, em: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = em
	m.emission_energy_multiplier = energy
	return m


func _process(delta: float) -> void:
	_time_acc += delta
	for item in _lights:
		var l := item["node"] as OmniLight3D
		if is_instance_valid(l):
			var base_e := float(item["base"])
			var phase := float(item["phase"])
			l.light_energy = base_e * (1.0 + sin(_time_acc * 8.5 + phase) * 0.10)

	if is_instance_valid(_spinner):
		_spinner.rotation.y += delta * 1.8
		_spinner.position.y += sin(_time_acc * 3.0) * 0.002

	if _selected and _select_mat != null:
		var p := 0.5 + 0.5 * sin(_time_acc * 6.0)
		_select_mat.emission_energy_multiplier = 1.2 + 0.9 * p
