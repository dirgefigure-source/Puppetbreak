class_name GridInteractable
extends Node3D

## Interactive grid objects for Step 3: wood/stone crates, explosive barrels,
## treasure chests, event shrines, NPC cages, and shop stalls.

const Data := preload("res://game/rpg/data/dungeon_map_data.gd")
const HD2DTexturesScript := preload("res://game/hd2d/hd2d_textures.gd")
const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")

var kind: String = "wood_crate"
var grid_pos: Vector2i = Vector2i.ZERO
var spawn_ref: Dictionary = {}

var armed: bool = false
var fuse_turns: int = 0
var opened: bool = false
var used: bool = false
var locked_by_puzzle: bool = false
var npc_name: String = "工匠"

var _visual_root: Node3D
var _lid_node: Node3D
var _cage_bars: Node3D
var _crystal_node: MeshInstance3D
var _barrel_mat: StandardMaterial3D
var _lock_ring: MeshInstance3D
var _time_acc: float = 0.0

var _sliding: bool = false
var _slide_t: float = 0.0
var _slide_from: Vector3 = Vector3.ZERO
var _slide_to: Vector3 = Vector3.ZERO


func setup(sp: Dictionary, world_pos: Vector3) -> void:
	spawn_ref = sp
	kind = str(sp.get("kind", "wood_crate"))
	grid_pos = sp.get("grid", Vector2i.ZERO)
	opened = bool(sp.get("opened", false))
	used = bool(sp.get("used", false))
	locked_by_puzzle = bool(sp.get("locked_by_puzzle", false))
	npc_name = str(sp.get("npc_name", "工匠"))
	global_position = world_pos
	_build_visual()


func is_pushable() -> bool:
	return kind == "wood_crate" or kind == "stone_crate"


func is_blocking() -> bool:
	return true


func sync_grid(new_grid: Vector2i) -> void:
	grid_pos = new_grid
	spawn_ref["grid"] = new_grid


func slide_to(new_grid: Vector2i, target_world: Vector3) -> void:
	sync_grid(new_grid)
	_slide_from = global_position
	_slide_to = target_world
	_slide_t = 0.0
	_sliding = true


func ignite() -> void:
	if kind != "barrel" or armed:
		return
	armed = true
	fuse_turns = 1
	if _barrel_mat != null:
		_barrel_mat.emission_enabled = true
		_barrel_mat.emission = Color("#ff3824")
		_barrel_mat.emission_energy_multiplier = 1.8


func get_explosion_cells(room: Data.RoomData) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			var c := Vector2i(grid_pos.x + dx, grid_pos.y + dy)
			if c.x < 0 or c.y < 0 or c.x >= Data.ROOM_W or c.y >= Data.ROOM_H:
				continue
			var t := room.get_tile(c.x, c.y)
			if t != Data.TileType.WALL:
				out.append(c)
	return out


func set_puzzle_unlocked() -> void:
	locked_by_puzzle = false
	spawn_ref["locked_by_puzzle"] = false
	if _lock_ring != null:
		_lock_ring.visible = false


func mark_opened() -> void:
	opened = true
	spawn_ref["opened"] = true
	if kind == "chest" and _lid_node != null:
		var tw := create_tween()
		tw.tween_property(_lid_node, "rotation_degrees:x", -62.0, 0.20)
	elif kind == "cage" and _cage_bars != null:
		var tw := create_tween()
		tw.tween_property(_cage_bars, "position:y", 1.8, 0.22)
		tw.tween_callback(_cage_bars.hide)


func mark_used() -> void:
	used = true
	spawn_ref["used"] = true
	if _crystal_node != null:
		_crystal_node.visible = false


func _process(delta: float) -> void:
	_time_acc += delta
	if _sliding:
		_slide_t += delta / 0.11
		if _slide_t >= 1.0:
			_sliding = false
			global_position = _slide_to
		else:
			global_position = _slide_from.lerp(_slide_to, _slide_t)

	if kind == "barrel" and armed and _barrel_mat != null:
		var p := 0.5 + 0.5 * sin(_time_acc * 18.0)
		_barrel_mat.emission_energy_multiplier = 1.1 + 1.8 * p

	if _crystal_node != null and _crystal_node.visible:
		_crystal_node.rotation.y += delta * 1.8
		_crystal_node.position.y = 1.05 + sin(_time_acc * 3.0) * 0.08


func _build_visual() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	match kind:
		"wood_crate":
			var wood_mat := HD2DTexturesScript.make_wood_material(Vector3(0.75, 0.75, 0.75))
			_add_box(_visual_root, Vector3(0.0, 0.40, 0.0), Vector3(0.86, 0.80, 0.86), wood_mat)
			var band_mat := _flat_mat(Color("#473123"))
			_add_box(_visual_root, Vector3(0.0, 0.40, 0.0), Vector3(0.90, 0.14, 0.90), band_mat)
		"stone_crate":
			var stone_mat := HD2DTexturesScript.make_stone_tile_material(Vector3(0.6, 0.6, 0.6), Color(0.78, 0.84, 0.95))
			_add_box(_visual_root, Vector3(0.0, 0.44, 0.0), Vector3(0.90, 0.88, 0.90), stone_mat)
			var rune_mat := _emissive_mat(Color("#3ee8ff"), Color("#42f5ff"), 1.3)
			_add_box(_visual_root, Vector3(0.0, 0.90, 0.0), Vector3(0.46, 0.05, 0.46), rune_mat)
		"barrel":
			_barrel_mat = StandardMaterial3D.new()
			_barrel_mat.albedo_color = Color("#b8332a")
			_barrel_mat.roughness = 0.55
			var body := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.34
			cyl.bottom_radius = 0.36
			cyl.height = 0.82
			body.mesh = cyl
			body.material_override = _barrel_mat
			body.position = Vector3(0.0, 0.41, 0.0)
			_visual_root.add_child(body)
			var hoop_mat := _flat_mat(Color("#2a2f3d"))
			for hy in [0.16, 0.66]:
				var hoop := MeshInstance3D.new()
				var hcyl := CylinderMesh.new()
				hcyl.top_radius = 0.365
				hcyl.bottom_radius = 0.365
				hcyl.height = 0.08
				hoop.mesh = hcyl
				hoop.material_override = hoop_mat
				hoop.position = Vector3(0.0, hy, 0.0)
				_visual_root.add_child(hoop)
			var fuse_mat := _emissive_mat(Color("#ffb833"), Color("#ff7722"), 1.6)
			_add_box(_visual_root, Vector3(0.0, 0.88, 0.0), Vector3(0.12, 0.14, 0.12), fuse_mat)
		"chest":
			var body_mat := _flat_mat(Color("#7a4b2a"))
			var gold_mat := _emissive_mat(Color("#e8b647"), Color("#ffb833"), 0.7)
			_add_box(_visual_root, Vector3(0.0, 0.30, 0.0), Vector3(0.86, 0.36, 0.58), body_mat)
			_lid_node = Node3D.new()
			_lid_node.position = Vector3(0.0, 0.48, -0.28)
			_visual_root.add_child(_lid_node)
			_add_box(_lid_node, Vector3(0.0, 0.10, 0.28), Vector3(0.88, 0.20, 0.60), gold_mat)
			if opened:
				_lid_node.rotation_degrees.x = -62.0
			if locked_by_puzzle:
				_lock_ring = MeshInstance3D.new()
				var pm := PlaneMesh.new()
				pm.size = Vector2(1.06, 1.06)
				_lock_ring.mesh = pm
				_lock_ring.material_override = _emissive_mat(Color(1.0, 0.28, 0.36, 0.45), Color("#ff3048"), 1.3, true)
				_lock_ring.position = Vector3(0.0, 0.04, 0.0)
				_visual_root.add_child(_lock_ring)
		"shrine":
			var stone_mat := HD2DTexturesScript.make_stone_tile_material(Vector3(0.5, 0.5, 0.5), Color(0.85, 0.88, 1.0))
			_add_box(_visual_root, Vector3(0.0, 0.32, 0.0), Vector3(0.86, 0.64, 0.86), stone_mat)
			_crystal_node = MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.32, 0.46, 0.32)
			_crystal_node.mesh = cbox
			_crystal_node.material_override = _emissive_mat(Color("#69d2ff"), Color("#8e6bff"), 1.7)
			_crystal_node.position = Vector3(0.0, 1.05, 0.0)
			_crystal_node.rotation_degrees = Vector3(0.0, 0.0, 45.0)
			_crystal_node.visible = not used
			_visual_root.add_child(_crystal_node)
		"cage":
			var sp := HD2DSpriteScript.new()
			sp.setup_frames(PixelBaker.get_hero_frames(), "idle", 0.038, true, Color(1.0, 0.88, 0.62, 1.0))
			sp.position = Vector3(0.0, (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * 0.038, 0.0)
			sp.rotation_degrees.x = -10.0
			_visual_root.add_child(sp)
			_cage_bars = Node3D.new()
			_cage_bars.visible = not opened
			_visual_root.add_child(_cage_bars)
			var bar_mat := _flat_mat(Color("#384257"))
			for ox in [-0.42, 0.0, 0.42]:
				for oz in [-0.42, 0.42]:
					_add_box(_cage_bars, Vector3(ox, 0.65, oz), Vector3(0.07, 1.30, 0.07), bar_mat)
			_add_box(_cage_bars, Vector3(0.0, 1.32, 0.0), Vector3(0.94, 0.08, 0.94), bar_mat)
		"shop":
			var sp := HD2DSpriteScript.new()
			sp.setup_frames(PixelBaker.get_hero_frames(), "idle", 0.040, true, Color(1.0, 0.85, 0.55, 1.0))
			sp.position = Vector3(0.0, (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * 0.040, -0.35)
			sp.rotation_degrees.x = -10.0
			_visual_root.add_child(sp)
		"cracked_rock":
			var rmat := HD2DTexturesScript.make_wall_material(Vector3(0.65, 0.65, 0.65))
			_add_box(_visual_root, Vector3(0.0, 0.48, 0.0), Vector3(0.92, 0.96, 0.92), rmat)
			var crack_mat := _emissive_mat(Color("#ff9b42"), Color("#ff7722"), 1.1)
			_add_box(_visual_root, Vector3(0.0, 0.50, 0.0), Vector3(0.95, 0.08, 0.22), crack_mat)
			_add_box(_visual_root, Vector3(0.0, 0.50, 0.0), Vector3(0.22, 0.98, 0.95), crack_mat)
		"extract_portal":
			var pmat := _emissive_mat(Color(0.22, 0.95, 0.72, 0.55), Color("#38ffad"), 1.6, true)
			var pm := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(1.12, 1.12)
			pm.mesh = plane
			pm.material_override = pmat
			pm.position = Vector3(0.0, 0.05, 0.0)
			_visual_root.add_child(pm)
			_crystal_node = MeshInstance3D.new()
			var cbox := BoxMesh.new()
			cbox.size = Vector3(0.32, 0.44, 0.32)
			_crystal_node.mesh = cbox
			_crystal_node.material_override = _emissive_mat(Color("#5effbd"), Color("#38ffad"), 1.8)
			_crystal_node.position = Vector3(0.0, 1.05, 0.0)
			_crystal_node.rotation_degrees = Vector3(0.0, 0.0, 45.0)
			_visual_root.add_child(_crystal_node)
		"next_floor_portal":
			var pmat2 := _emissive_mat(Color(0.75, 0.32, 1.0, 0.55), Color("#b84dff"), 1.7, true)
			var pm2 := MeshInstance3D.new()
			var plane2 := PlaneMesh.new()
			plane2.size = Vector2(1.12, 1.12)
			pm2.mesh = plane2
			pm2.material_override = pmat2
			pm2.position = Vector3(0.0, 0.05, 0.0)
			_visual_root.add_child(pm2)
			var entry := PixelBaker.get_fx_entry("arcane/portal")
			if not entry.is_empty():
				var psp := HD2DSpriteScript.new()
				psp.setup_frames(entry["frames"] as SpriteFrames, "play", 0.024, false, Color(1.3, 1.3, 1.3, 1.0))
				psp.position = Vector3(0.0, 0.85, 0.0)
				psp.rotation_degrees.x = -10.0
				_visual_root.add_child(psp)


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _flat_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.65
	return m


func _emissive_mat(col: Color, em_col: Color, energy: float, alpha: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = em_col
	m.emission_energy_multiplier = energy
	if alpha:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m
