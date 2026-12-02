class_name RoomBuilder3D
extends RefCounted

## Builds HD-2D 3D diorama nodes for each RoomData on the 13x9 grid.

const Data := preload("res://game/rpg/data/dungeon_map_data.gd")
const HD2DTexturesScript := preload("res://game/hd2d/hd2d_textures.gd")
const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")

var _floor_mat_default: StandardMaterial3D
var _floor_mat_treasure: StandardMaterial3D
var _floor_mat_boss: StandardMaterial3D
var _base_slab_mat: StandardMaterial3D
var _wall_mat: StandardMaterial3D
var _cap_mat: StandardMaterial3D
var _wood_mat: StandardMaterial3D
var _water_mat: ShaderMaterial
var _gold_mat: StandardMaterial3D
var _crimson_mat: StandardMaterial3D
var _plate_mat: StandardMaterial3D
var _plate_active_mat: StandardMaterial3D
var _iron_mat: StandardMaterial3D
var _gate_rune_mat: StandardMaterial3D
var _spike_tip_mat: StandardMaterial3D


func _init() -> void:
	_floor_mat_default = _make_grid_floor_material(Color("#8c96b5"))
	_floor_mat_treasure = _make_grid_floor_material(Color("#b59c6b"))
	_floor_mat_boss = _make_grid_floor_material(Color("#7a5c6e"))
	_base_slab_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.5, 0.5, 0.5), Color(0.55, 0.58, 0.7))
	_wall_mat = HD2DTexturesScript.make_wall_material(Vector3(0.5, 0.5, 0.5))
	_cap_mat = HD2DTexturesScript.make_stone_tile_material(Vector3(0.5, 0.5, 0.5), Color(0.72, 0.76, 0.88))
	_wood_mat = HD2DTexturesScript.make_wood_material(Vector3(0.7, 0.7, 0.7))
	_water_mat = HD2DTexturesScript.make_water_material()

	_gold_mat = StandardMaterial3D.new()
	_gold_mat.albedo_color = Color("#e8b647")
	_gold_mat.emission_enabled = true
	_gold_mat.emission = Color("#ffb833")
	_gold_mat.emission_energy_multiplier = 0.65
	_gold_mat.roughness = 0.35

	_crimson_mat = StandardMaterial3D.new()
	_crimson_mat.albedo_color = Color("#b82c3a")
	_crimson_mat.emission_enabled = true
	_crimson_mat.emission = Color("#ff3045")
	_crimson_mat.emission_energy_multiplier = 0.75
	_crimson_mat.roughness = 0.45

	_plate_mat = StandardMaterial3D.new()
	_plate_mat.albedo_color = Color("#2e8ba8")
	_plate_mat.emission_enabled = true
	_plate_mat.emission = Color("#3cc9e8")
	_plate_mat.emission_energy_multiplier = 0.45

	_plate_active_mat = StandardMaterial3D.new()
	_plate_active_mat.albedo_color = Color("#ffd557")
	_plate_active_mat.emission_enabled = true
	_plate_active_mat.emission = Color("#ffe56b")
	_plate_active_mat.emission_energy_multiplier = 1.65

	_iron_mat = StandardMaterial3D.new()
	_iron_mat.albedo_color = Color("#2b3242")
	_iron_mat.metallic = 0.75
	_iron_mat.roughness = 0.42

	_gate_rune_mat = StandardMaterial3D.new()
	_gate_rune_mat.albedo_color = Color("#ff4258")
	_gate_rune_mat.emission_enabled = true
	_gate_rune_mat.emission = Color("#ff243d")
	_gate_rune_mat.emission_energy_multiplier = 1.5

	_spike_tip_mat = StandardMaterial3D.new()
	_spike_tip_mat.albedo_color = Color("#b8c2d9")
	_spike_tip_mat.metallic = 0.8
	_spike_tip_mat.roughness = 0.3
	_spike_tip_mat.emission_enabled = true
	_spike_tip_mat.emission = Color("#ff3048")
	_spike_tip_mat.emission_energy_multiplier = 0.45


func build_room_node(room: Data.RoomData) -> Node3D:
	var root := Node3D.new()
	root.name = "Room_%d_%d" % [room.coord.x, room.coord.y]
	root.position = room.world_origin()

	var lights: Array[Dictionary] = []
	var ts := Data.TILE_SIZE
	var total_w := float(Data.ROOM_W) * ts
	var total_h := float(Data.ROOM_H) * ts

	# Thick diorama base slab
	_add_box(root, Vector3(0.0, -0.35, 0.0), Vector3(total_w + ts * 2.0, 0.7, total_h + ts * 2.0), _base_slab_mat)

	# 13x9 aligned pixel grid floor plane
	var floor_mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(total_w, total_h)
	floor_mi.mesh = plane
	match room.type:
		Data.RoomType.TREASURE:
			floor_mi.material_override = _floor_mat_treasure
		Data.RoomType.BOSS:
			floor_mi.material_override = _floor_mat_boss
		_:
			floor_mi.material_override = _floor_mat_default
	floor_mi.position = Vector3(0.0, 0.005, 0.0)
	root.add_child(floor_mi)

	var water_tiles: Dictionary = {}
	var plate_tiles: Dictionary = {}
	var spike_nodes: Dictionary = {}
	var bridges_root := Node3D.new()
	bridges_root.name = "DynamicBridges"
	root.add_child(bridges_root)

	# Interior tiles (pillars, water, bridge, plates, spikes)
	for gy in Data.ROOM_H:
		for gx in Data.ROOM_W:
			var t := room.get_tile(gx, gy)
			var p := room.tile_to_local(gx, gy)
			var g := Vector2i(gx, gy)
			match t:
				Data.TileType.PILLAR:
					_add_box(root, p + Vector3(0.0, 1.05, 0.0), Vector3(ts * 0.82, 2.1, ts * 0.82), _wall_mat)
					_add_box(root, p + Vector3(0.0, 2.2, 0.0), Vector3(ts * 0.94, 0.22, ts * 0.94), _cap_mat)
				Data.TileType.WATER:
					var wmi := MeshInstance3D.new()
					var wp := PlaneMesh.new()
					wp.size = Vector2(ts, ts)
					wmi.mesh = wp
					wmi.material_override = _water_mat
					wmi.position = p + Vector3(0.0, 0.02, 0.0)
					wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					root.add_child(wmi)
					water_tiles[g] = wmi
				Data.TileType.BRIDGE:
					_add_box(root, p + Vector3(0.0, 0.06, 0.0), Vector3(ts * 0.96, 0.12, ts * 0.96), _wood_mat)
				Data.TileType.PLATE:
					var pmi := _add_box(root, p + Vector3(0.0, 0.03, 0.0), Vector3(ts * 0.72, 0.06, ts * 0.72), _plate_mat)
					plate_tiles[g] = pmi
				Data.TileType.SPIKE:
					spike_nodes[g] = _build_spike_tile(root, p, ts)

	var gates: Dictionary = {}
	_build_perimeter_walls_and_doors(root, room, total_w, total_h, ts, lights, gates)
	_build_room_decor(root, room, lights)

	root.set_meta("lights", lights)
	root.set_meta("door_gates", gates)
	root.set_meta("water_tiles", water_tiles)
	root.set_meta("plate_tiles", plate_tiles)
	root.set_meta("spike_nodes", spike_nodes)
	root.set_meta("bridges_root", bridges_root)
	root.set_meta("wood_mat", _wood_mat)
	root.set_meta("plate_mat", _plate_mat)
	root.set_meta("plate_active_mat", _plate_active_mat)
	return root


func _build_spike_tile(root: Node3D, local_pos: Vector3, ts: float) -> Dictionary:
	# Recessed dark socket
	_add_box(root, local_pos + Vector3(0.0, 0.02, 0.0), Vector3(ts * 0.84, 0.04, ts * 0.84), _iron_mat)

	var glow := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(ts * 0.76, ts * 0.76)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.55, 0.16, 0.0)
	gmat.emission_enabled = true
	gmat.emission = Color("#ff8a24")
	gmat.emission_energy_multiplier = 0.0
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	glow.mesh = gp
	glow.material_override = gmat
	glow.position = local_pos + Vector3(0.0, 0.045, 0.0)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)

	var spikes := Node3D.new()
	spikes.position = local_pos + Vector3(0.0, -0.30, 0.0)
	root.add_child(spikes)
	for ox in [-ts * 0.20, ts * 0.20]:
		for oz in [-ts * 0.20, ts * 0.20]:
			var cone := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.01
			cyl.bottom_radius = 0.09
			cyl.height = 0.52
			cone.mesh = cyl
			cone.material_override = _spike_tip_mat
			cone.position = Vector3(ox, 0.26, oz)
			spikes.add_child(cone)

	return {"spikes": spikes, "glow": glow, "glow_mat": gmat}


func _build_perimeter_walls_and_doors(
	root: Node3D,
	room: Data.RoomData,
	total_w: float,
	total_h: float,
	ts: float,
	lights: Array[Dictionary],
	gates: Dictionary
) -> void:
	var north_h := 2.6
	var side_h := 2.4
	var south_h := 0.85 # Low front wall so camera never occludes south tiles
	var half_w := total_w * 0.5
	var half_h := total_h * 0.5
	var door_gap := ts * 1.3

	# North & South walls
	var gn := _build_wall_span_x(root, -half_h - ts * 0.5, total_w + ts * 2.0, north_h, ts, int(room.doors["N"]), door_gap, true, lights)
	if gn != null:
		gates["N"] = gn
	var gs := _build_wall_span_x(root, half_h + ts * 0.5, total_w + ts * 2.0, south_h, ts, int(room.doors["S"]), door_gap, false, lights)
	if gs != null:
		gates["S"] = gs

	# West & East walls
	var gw := _build_wall_span_z(root, -half_w - ts * 0.5, total_h, side_h, ts, int(room.doors["W"]), door_gap, lights)
	if gw != null:
		gates["W"] = gw
	var ge := _build_wall_span_z(root, half_w + ts * 0.5, total_h, side_h, ts, int(room.doors["E"]), door_gap, lights)
	if ge != null:
		gates["E"] = ge


func _build_wall_span_x(
	root: Node3D,
	z_pos: float,
	span_w: float,
	wall_h: float,
	thick: float,
	door_type: int,
	door_gap: float,
	is_north: bool,
	lights: Array[Dictionary]
) -> Node3D:
	if door_type == Data.DoorType.NONE:
		_add_box(root, Vector3(0.0, wall_h * 0.5, z_pos), Vector3(span_w, wall_h, thick), _wall_mat)
		return null

	var seg_w := (span_w - door_gap) * 0.5
	var off_x := (door_gap + seg_w) * 0.5
	_add_box(root, Vector3(-off_x, wall_h * 0.5, z_pos), Vector3(seg_w, wall_h, thick), _wall_mat)
	_add_box(root, Vector3(off_x, wall_h * 0.5, z_pos), Vector3(seg_w, wall_h, thick), _wall_mat)

	var frame_mat := _door_frame_mat(door_type)
	var arch_h := wall_h if not is_north else 2.15
	for sx in [-door_gap * 0.5 - 0.14, door_gap * 0.5 + 0.14]:
		_add_box(root, Vector3(sx, arch_h * 0.5, z_pos), Vector3(0.28, arch_h, thick * 1.12), frame_mat)
	if is_north:
		_add_box(root, Vector3(0.0, arch_h + 0.22, z_pos), Vector3(door_gap + 0.6, 0.45, thick * 1.15), frame_mat)

	# Subtle threshold pad on floor
	var pad_z := z_pos + (thick * 0.45 if is_north else -thick * 0.45)
	_add_box(root, Vector3(0.0, 0.02, pad_z), Vector3(door_gap * 0.9, 0.04, 0.45), frame_mat)
	if door_type != Data.DoorType.NORMAL:
		var col := Color("#ffb833") if door_type == Data.DoorType.TREASURE else Color("#ff3648")
		_add_light(root, Vector3(0.0, 1.5, pad_z), col, 1.8, 5.0, lights)

	return _build_iron_gate(root, Vector3(0.0, 2.2, z_pos), door_gap, arch_h, true)


func _build_wall_span_z(
	root: Node3D,
	x_pos: float,
	span_h: float,
	wall_h: float,
	thick: float,
	door_type: int,
	door_gap: float,
	lights: Array[Dictionary]
) -> Node3D:
	if door_type == Data.DoorType.NONE:
		_add_box(root, Vector3(x_pos, wall_h * 0.5, 0.0), Vector3(thick, wall_h, span_h), _wall_mat)
		return null

	var seg_h := (span_h - door_gap) * 0.5
	var off_z := (door_gap + seg_h) * 0.5
	_add_box(root, Vector3(x_pos, wall_h * 0.5, -off_z), Vector3(thick, wall_h, seg_h), _wall_mat)
	_add_box(root, Vector3(x_pos, wall_h * 0.5, off_z), Vector3(thick, wall_h, seg_h), _wall_mat)

	var frame_mat := _door_frame_mat(door_type)
	var arch_h := 2.05
	for sz in [-door_gap * 0.5 - 0.14, door_gap * 0.5 + 0.14]:
		_add_box(root, Vector3(x_pos, arch_h * 0.5, sz), Vector3(thick * 1.12, arch_h, 0.28), frame_mat)
	_add_box(root, Vector3(x_pos, arch_h + 0.18, 0.0), Vector3(thick * 1.15, 0.36, door_gap + 0.55), frame_mat)

	var inward_x := -signf(x_pos) * thick * 0.45
	_add_box(root, Vector3(x_pos + inward_x, 0.02, 0.0), Vector3(0.45, 0.04, door_gap * 0.9), frame_mat)
	if door_type != Data.DoorType.NORMAL:
		var col := Color("#ffb833") if door_type == Data.DoorType.TREASURE else Color("#ff3648")
		_add_light(root, Vector3(x_pos + inward_x, 1.4, 0.0), col, 1.8, 5.0, lights)

	return _build_iron_gate(root, Vector3(x_pos, 2.2, 0.0), door_gap, arch_h, false)


func _build_iron_gate(root: Node3D, base_pos: Vector3, door_gap: float, gate_h: float, along_x: bool) -> Node3D:
	var gate := Node3D.new()
	gate.position = base_pos
	gate.visible = false
	root.add_child(gate)

	var bar_count := 4
	var span := door_gap * 0.84
	for i in bar_count:
		var t := (float(i) / float(bar_count - 1) - 0.5) * span
		var pos := Vector3(t, gate_h * 0.5, 0.0) if along_x else Vector3(0.0, gate_h * 0.5, t)
		var size := Vector3(0.09, gate_h, 0.09)
		_add_box(gate, pos, size, _iron_mat)

	for hy in [gate_h * 0.3, gate_h * 0.72]:
		var bsize := Vector3(door_gap * 0.96, 0.10, 0.12) if along_x else Vector3(0.12, 0.10, door_gap * 0.96)
		_add_box(gate, Vector3(0.0, hy, 0.0), bsize, _iron_mat)

	var rune_size := Vector3(0.24, 0.24, 0.16) if along_x else Vector3(0.16, 0.24, 0.24)
	_add_box(gate, Vector3(0.0, gate_h * 0.5, 0.0), rune_size, _gate_rune_mat)
	return gate


static func set_room_gates_locked(room_node: Node3D, locked: bool, animate: bool = true) -> void:
	if room_node == null:
		return
	var gates: Dictionary = room_node.get_meta("door_gates", {})
	for dir_name in gates.keys():
		var gate := gates[dir_name] as Node3D
		if gate == null:
			continue
		if locked:
			gate.visible = true
			if animate:
				gate.position.y = 2.2
				var tw := gate.create_tween()
				tw.set_trans(Tween.TRANS_BOUNCE)
				tw.set_ease(Tween.EASE_OUT)
				tw.tween_property(gate, "position:y", 0.0, 0.22)
			else:
				gate.position.y = 0.0
		else:
			if not gate.visible:
				continue
			if animate:
				var tw := gate.create_tween()
				tw.set_trans(Tween.TRANS_QUAD)
				tw.set_ease(Tween.EASE_IN)
				tw.tween_property(gate, "position:y", 2.2, 0.18)
				tw.tween_callback(gate.hide)
			else:
				gate.position.y = 2.2
				gate.visible = false


func _build_room_decor(root: Node3D, room: Data.RoomData, lights: Array[Dictionary]) -> void:
	var north_z := -float(Data.ROOM_H) * Data.TILE_SIZE * 0.5 + 0.2
	for tx in [-4.5, 4.5]:
		_add_fx(root, "fire/torch", Vector3(tx, 1.4, north_z), 0.028, Color("#ff8c38"), 2.2, 7.5, lights)

	match room.type:
		Data.RoomType.START:
			_add_box(root, Vector3(0.0, 0.03, 0.0), Vector3(1.6, 0.06, 1.6), _plate_mat)
			_add_light(root, Vector3(0.0, 1.2, 0.0), Color("#46d8ff"), 1.6, 6.0, lights)
		Data.RoomType.TREASURE:
			_add_box(root, Vector3(0.0, 0.06, 0.0), Vector3(1.25, 0.12, 1.25), _cap_mat)
			_add_light(root, Vector3(0.0, 1.6, 0.2), Color("#ffd257"), 2.4, 7.5, lights)
		Data.RoomType.EVENT:
			_add_fx(root, "fire/campfire", Vector3(-2.5, 0.0, -1.7), 0.035, Color("#ff822e"), 2.8, 8.0, lights)
		Data.RoomType.SHOP:
			_add_box(root, Vector3(0.0, 0.28, -1.25), Vector3(2.8, 0.56, 0.9), _wood_mat)
			var dummy := HD2DSpriteScript.new()
			dummy.setup_static(PixelBaker.get_straw_dummy_texture(), 0.04, true)
			dummy.position = Vector3(-2.2, 26.0 * 0.04, -1.25)
			root.add_child(dummy)
			_add_light(root, Vector3(0.0, 1.5, -0.8), Color("#ffbf5e"), 2.2, 7.0, lights)
		Data.RoomType.BOSS:
			_add_box(root, Vector3(0.0, 0.4, -2.5), Vector3(3.0, 0.8, 1.5), _cap_mat)
			_add_fx(root, "arcane/portal", Vector3(0.0, 0.85, -2.7), 0.026, Color("#ff4268"), 2.8, 8.5, lights)


static func convert_water_to_bridge(room_node: Node3D, grid: Vector2i, local_pos: Vector3) -> void:
	if room_node == null:
		return
	var water_tiles: Dictionary = room_node.get_meta("water_tiles", {})
	if water_tiles.has(grid):
		var wmi := water_tiles[grid] as MeshInstance3D
		if is_instance_valid(wmi):
			wmi.visible = false
	var bridges_root := room_node.get_meta("bridges_root", null) as Node3D
	var wood_mat := room_node.get_meta("wood_mat", null) as Material
	if bridges_root != null and wood_mat != null:
		var ts := Data.TILE_SIZE
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(ts * 0.96, 0.14, ts * 0.96)
		mi.mesh = box
		mi.material_override = wood_mat
		mi.position = local_pos + Vector3(0.0, 0.07, 0.0)
		bridges_root.add_child(mi)


static func restore_water_bridges(room_node: Node3D, room: Data.RoomData) -> void:
	if room_node == null:
		return
	var bridges_root := room_node.get_meta("bridges_root", null) as Node3D
	if bridges_root != null:
		for c in bridges_root.get_children():
			c.queue_free()
	var water_tiles: Dictionary = room_node.get_meta("water_tiles", {})
	for g in water_tiles.keys():
		var wmi := water_tiles[g] as MeshInstance3D
		if is_instance_valid(wmi):
			var gv: Vector2i = g
			wmi.visible = (room.get_tile(gv.x, gv.y) == Data.TileType.WATER)


static func set_plate_active(room_node: Node3D, grid: Vector2i, active: bool) -> void:
	if room_node == null:
		return
	var plate_tiles: Dictionary = room_node.get_meta("plate_tiles", {})
	if not plate_tiles.has(grid):
		return
	var pmi := plate_tiles[grid] as MeshInstance3D
	if not is_instance_valid(pmi):
		return
	var mat := room_node.get_meta("plate_active_mat" if active else "plate_mat", null) as Material
	if mat != null:
		pmi.material_override = mat
	pmi.position.y = 0.018 if active else 0.03


static func set_spikes_phase(room_node: Node3D, phase: int) -> void:
	if room_node == null:
		return
	var spike_nodes: Dictionary = room_node.get_meta("spike_nodes", {})
	for g in spike_nodes.keys():
		var entry: Dictionary = spike_nodes[g]
		var spikes := entry.get("spikes") as Node3D
		var gmat := entry.get("glow_mat") as StandardMaterial3D
		if spikes == null or gmat == null:
			continue
		var target_y := -0.34
		if phase == 1:
			# 1-turn subtle amber warning
			target_y = -0.20
			gmat.albedo_color = Color(1.0, 0.62, 0.16, 0.42)
			gmat.emission = Color("#ff8a24")
			gmat.emission_energy_multiplier = 1.4
		elif phase == 2:
			# Extended crimson spike hazard
			target_y = 0.04
			gmat.albedo_color = Color(1.0, 0.18, 0.25, 0.55)
			gmat.emission = Color("#ff243d")
			gmat.emission_energy_multiplier = 1.9
		else:
			target_y = -0.36
			gmat.albedo_color = Color(1.0, 0.55, 0.16, 0.0)
			gmat.emission_energy_multiplier = 0.0
		var tw := spikes.create_tween()
		tw.tween_property(spikes, "position:y", target_y, 0.11)


func _door_frame_mat(door_type: int) -> Material:
	if door_type == Data.DoorType.TREASURE:
		return _gold_mat
	if door_type == Data.DoorType.BOSS:
		return _crimson_mat
	return _cap_mat


func _add_fx(
	parent: Node3D,
	fx_key: String,
	pos: Vector3,
	px_size: float,
	col: Color,
	energy: float,
	l_range: float,
	lights: Array[Dictionary]
) -> void:
	var entry := PixelBaker.get_fx_entry(fx_key)
	if not entry.is_empty():
		var sp := HD2DSpriteScript.new()
		sp.setup_frames(entry["frames"] as SpriteFrames, "play", px_size, false, Color(1.3, 1.3, 1.3, 1.0))
		var oy := float(entry["oy"])
		var h := float(entry["h"])
		sp.position = pos + Vector3(0.0, (oy - h * 0.5) * px_size, 0.0)
		sp.rotation_degrees.x = -8.0
		parent.add_child(sp)
	_add_light(parent, pos + Vector3(0.0, 0.5, 0.2), col, energy, l_range, lights)


func _add_light(parent: Node3D, pos: Vector3, col: Color, energy: float, l_range: float, lights: Array[Dictionary]) -> void:
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = energy
	light.omni_range = l_range
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	light.position = pos
	parent.add_child(light)
	lights.append({"node": light, "base": energy, "phase": pos.x * 1.1 + pos.z * 0.9})


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _make_grid_floor_material(tint: Color) -> StandardMaterial3D:
	var sz := 16
	var albedo := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var height := Image.create(sz, sz, false, Image.FORMAT_RF)
	var rough := Image.create(sz, sz, false, Image.FORMAT_L8)

	var rng := RandomNumberGenerator.new()
	rng.seed = 7711

	for y in sz:
		for x in sz:
			var border := (x == 0 or y == 0 or x == sz - 1 or y == sz - 1)
			var inner_bevel := (x == 1 or y == 1) and not border
			var c: Color
			var h: float
			var r: float
			if border:
				c = Color("#202434")
				h = 0.25
				r = 0.92
			elif inner_bevel:
				c = Color("#5d6480")
				h = 0.85
				r = 0.65
			else:
				var j := rng.randf_range(-0.04, 0.04)
				c = Color(0.28 + j, 0.31 + j, 0.41 + j)
				h = 0.68 + j
				r = 0.78
			albedo.set_pixel(x, y, c * tint)
			height.set_pixel(x, y, Color(h, h, h, 1.0))
			rough.set_pixel(x, y, Color(r, r, r, 1.0))

	var normal := height.duplicate()
	normal.bump_map_to_normal_map(2.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.normal_enabled = true
	mat.normal_scale = 0.6
	mat.normal_texture = ImageTexture.create_from_image(normal)
	mat.roughness_texture = ImageTexture.create_from_image(rough)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(float(Data.ROOM_W), float(Data.ROOM_H), 1.0)
	return mat
