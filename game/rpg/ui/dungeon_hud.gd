class_name DungeonHUD
extends CanvasLayer

## Dungeon HUD: top-left status & resources, top-right minimap, bottom-left HP/SP/relics,
## event/shop choice modal, bottom banner, game-over prompt, and world-projected floating text.

signal modal_choice_selected(choice_id: String)

const Data := preload("res://game/rpg/data/dungeon_map_data.gd")
const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")

var _info_panel: PanelContainer
var _title_label: Label
var _stats_label: Label
var _resource_label: Label
var _controls_label: Label
var _combat_panel: PanelContainer
var _hp_bar_fill: ColorRect
var _hp_label: Label
var _sp_label: Label
var _weapon_label: Label
var _skills_label: Label
var _relic_label: Label
var _room_status_label: Label
var _minimap: _MinimapWidget
var _banner_panel: PanelContainer
var _banner_label: Label
var _banner_timer: float = 0.0
var _gameover_panel: PanelContainer
var _gameover_label: Label
var _modal_panel: PanelContainer
var _modal_title: Label
var _modal_desc: Label
var _modal_btn_box: VBoxContainer
var _modal_choices: Array[Dictionary] = []
var _float_layer: Control
var _float_items: Array[Dictionary] = []


class _MinimapWidget:
	extends Control

	const CELL_W := 16.0
	const CELL_H := 12.0
	const GAP := 4.0

	var map_data: Data = null
	var current_coord: Vector2i = Vector2i.ZERO

	func _init() -> void:
		custom_minimum_size = Vector2(
			float(Data.GRID_W) * (CELL_W + GAP) + 8.0,
			float(Data.GRID_H) * (CELL_H + GAP) + 8.0
		)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func refresh(p_map: Data, p_coord: Vector2i) -> void:
		map_data = p_map
		current_coord = p_coord
		queue_redraw()

	func _draw() -> void:
		if map_data == null:
			return
		var pad := Vector2(4.0, 4.0)
		var step := Vector2(CELL_W + GAP, CELL_H + GAP)

		for coord in map_data.rooms.keys():
			var room := map_data.get_room(coord)
			if not room.revealed_on_map:
				continue
			var center := pad + Vector2(float(coord.x) * step.x + CELL_W * 0.5, float(coord.y) * step.y + CELL_H * 0.5)
			for d_name in Data.DIRS.keys():
				if int(room.doors.get(d_name, Data.DoorType.NONE)) == Data.DoorType.NONE:
					continue
				var n_coord: Vector2i = coord + Data.DIRS[d_name]
				var nr := map_data.get_room(n_coord)
				if nr != null and (room.visited or nr.visited):
					var dv: Vector2i = Data.DIRS[d_name]
					var p2 := center + Vector2(float(dv.x) * (CELL_W * 0.5 + GAP * 0.6), float(dv.y) * (CELL_H * 0.5 + GAP * 0.6))
					draw_line(center, p2, Color("#7382a6"), 2.0)

		for coord in map_data.rooms.keys():
			var room := map_data.get_room(coord)
			if not room.revealed_on_map:
				continue
			var rect := Rect2(pad + Vector2(float(coord.x) * step.x, float(coord.y) * step.y), Vector2(CELL_W, CELL_H))
			var col := _room_color(room)
			draw_rect(rect, col, true)
			var border_col := Color.WHITE if coord == current_coord else Color("#95a3c4" if room.visited else "#454f6b")
			var border_w := 2.0 if coord == current_coord else 1.0
			draw_rect(rect, border_col, false, border_w)

			if room.type in [Data.RoomType.TREASURE, Data.RoomType.BOSS, Data.RoomType.PUZZLE, Data.RoomType.EVENT, Data.RoomType.SHOP]:
				var dot_col := _special_dot_color(room.type)
				draw_circle(rect.get_center(), 2.6, dot_col)

	func _room_color(room: Data.RoomData) -> Color:
		if not room.visited:
			return Color(0.14, 0.17, 0.25, 0.85)
		match room.type:
			Data.RoomType.START:
				return Color("#3a7fb8")
			Data.RoomType.TREASURE:
				return Color("#c9942a")
			Data.RoomType.BOSS:
				return Color("#b32c3d")
			Data.RoomType.PUZZLE:
				return Color("#2f8f8c")
			Data.RoomType.EVENT:
				return Color("#498f5b")
			Data.RoomType.SHOP:
				return Color("#ad6c32")
		return Color("#525e80")

	func _special_dot_color(t: int) -> Color:
		match t:
			Data.RoomType.TREASURE:
				return Color("#ffe066")
			Data.RoomType.BOSS:
				return Color("#ff4f64")
			Data.RoomType.PUZZLE:
				return Color("#62f2ff")
			Data.RoomType.EVENT:
				return Color("#8cff9b")
			Data.RoomType.SHOP:
				return Color("#ffbe5c")
		return Color.WHITE


func _ready() -> void:
	layer = 2
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_float_layer = Control.new()
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_float_layer)

	# Top-left status & controls
	_info_panel = _make_panel()
	_info_panel.position = Vector2(12, 12)
	root.add_child(_info_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_info_panel.add_child(vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 13)
	_title_label.add_theme_color_override("font_color", Color("#ffe0a3"))
	vbox.add_child(_title_label)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 11)
	_stats_label.add_theme_color_override("font_color", Color("#7be8ff"))
	vbox.add_child(_stats_label)

	_resource_label = Label.new()
	_resource_label.add_theme_font_size_override("font_size", 11)
	_resource_label.add_theme_color_override("font_color", Color("#b8f5c8"))
	vbox.add_child(_resource_label)

	_controls_label = Label.new()
	_controls_label.text = "WASD: 走格/推箱  |  J/左键: 攻击  |  Tab: 切武器  |  Q/E/F: 技能  |  C: 血瓶\nSpace/X: 待机  |  T: 重置谜题  |  R: 重开  |  [1]景深 [2]泛光 [H]隐藏"
	_controls_label.add_theme_font_size_override("font_size", 11)
	_controls_label.add_theme_color_override("font_color", Color("#d7e2f5"))
	vbox.add_child(_controls_label)

	# Bottom-left player combat HUD
	_combat_panel = _make_panel()
	_combat_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_combat_panel.offset_left = 12
	_combat_panel.offset_top = -146
	_combat_panel.offset_right = 336
	_combat_panel.offset_bottom = -12
	root.add_child(_combat_panel)

	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 4)
	_combat_panel.add_child(cbox)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	cbox.add_child(hp_row)

	_hp_label = Label.new()
	_hp_label.text = "HP 50/50"
	_hp_label.custom_minimum_size = Vector2(78, 0)
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.add_theme_color_override("font_color", Color("#ff9aa8"))
	hp_row.add_child(_hp_label)

	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0.14, 0.08, 0.11, 0.95)
	hp_bg.custom_minimum_size = Vector2(180, 12)
	hp_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_row.add_child(hp_bg)

	_hp_bar_fill = ColorRect.new()
	_hp_bar_fill.color = Color("#eb3b54")
	_hp_bar_fill.position = Vector2(1, 1)
	_hp_bar_fill.size = Vector2(178, 10)
	hp_bg.add_child(_hp_bar_fill)

	_sp_label = Label.new()
	_sp_label.add_theme_font_size_override("font_size", 11)
	_sp_label.add_theme_color_override("font_color", Color("#5eeeff"))
	cbox.add_child(_sp_label)

	_weapon_label = Label.new()
	_weapon_label.add_theme_font_size_override("font_size", 11)
	_weapon_label.add_theme_color_override("font_color", Color("#ffe0a3"))
	cbox.add_child(_weapon_label)

	_skills_label = Label.new()
	_skills_label.add_theme_font_size_override("font_size", 11)
	_skills_label.add_theme_color_override("font_color", Color("#a2e6ff"))
	cbox.add_child(_skills_label)

	_relic_label = Label.new()
	_relic_label.add_theme_font_size_override("font_size", 11)
	_relic_label.add_theme_color_override("font_color", Color("#d7a8ff"))
	cbox.add_child(_relic_label)

	_room_status_label = Label.new()
	_room_status_label.add_theme_font_size_override("font_size", 11)
	_room_status_label.add_theme_color_override("font_color", Color("#a9f2b7"))
	cbox.add_child(_room_status_label)

	# Top-right minimap panel
	var map_panel := _make_panel()
	map_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_panel.offset_left = -164
	map_panel.offset_top = 12
	map_panel.offset_right = -12
	map_panel.offset_bottom = 132
	root.add_child(map_panel)

	var map_box := VBoxContainer.new()
	map_box.add_theme_constant_override("separation", 2)
	map_panel.add_child(map_box)

	var map_hdr := Label.new()
	map_hdr.text = "地牢小地图"
	map_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_hdr.add_theme_font_size_override("font_size", 11)
	map_hdr.add_theme_color_override("font_color", Color("#c7d6f2"))
	map_box.add_child(map_hdr)

	_minimap = _MinimapWidget.new()
	map_box.add_child(_minimap)

	# Bottom room banner
	_banner_panel = _make_panel()
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_banner_panel.offset_left = -210
	_banner_panel.offset_right = 210
	_banner_panel.offset_top = -58
	_banner_panel.offset_bottom = -20
	_banner_panel.visible = false
	root.add_child(_banner_panel)

	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 14)
	_banner_label.add_theme_color_override("font_color", Color("#ffe8b0"))
	_banner_panel.add_child(_banner_label)

	# Center Game Over panel
	_gameover_panel = _make_panel()
	_gameover_panel.set_anchors_preset(Control.PRESET_CENTER)
	_gameover_panel.offset_left = -210
	_gameover_panel.offset_right = 210
	_gameover_panel.offset_top = -74
	_gameover_panel.offset_bottom = 74
	_gameover_panel.visible = false
	root.add_child(_gameover_panel)

	_gameover_label = Label.new()
	_gameover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gameover_label.add_theme_font_size_override("font_size", 15)
	_gameover_label.add_theme_color_override("font_color", Color("#ff7684"))
	_gameover_panel.add_child(_gameover_label)

	# Center Event / Shop Modal
	_modal_panel = _make_panel()
	_modal_panel.set_anchors_preset(Control.PRESET_CENTER)
	_modal_panel.offset_left = -195
	_modal_panel.offset_right = 195
	_modal_panel.offset_top = -105
	_modal_panel.offset_bottom = 105
	_modal_panel.visible = false
	root.add_child(_modal_panel)

	var mbox := VBoxContainer.new()
	mbox.add_theme_constant_override("separation", 6)
	_modal_panel.add_child(mbox)

	_modal_title = Label.new()
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_title.add_theme_font_size_override("font_size", 15)
	_modal_title.add_theme_color_override("font_color", Color("#ffe0a3"))
	mbox.add_child(_modal_title)

	_modal_desc = Label.new()
	_modal_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modal_desc.add_theme_font_size_override("font_size", 12)
	_modal_desc.add_theme_color_override("font_color", Color("#d7e2f5"))
	mbox.add_child(_modal_desc)

	_modal_btn_box = VBoxContainer.new()
	_modal_btn_box.add_theme_constant_override("separation", 5)
	mbox.add_child(_modal_btn_box)


func update_state(
	map_data: Data,
	current_coord: Vector2i,
	turns: int,
	dof_on: bool,
	glow_on: bool,
	hp: int = 50,
	max_hp: int = 50,
	sp: int = 2,
	max_sp: int = 6,
	weapon_id: String = "sword",
	weapon_atk: int = 16,
	frost_cost: int = 3,
	kills: int = 0,
	gold: int = 0,
	wood: int = 0,
	stone: int = 0,
	mithril: int = 0,
	soul_crystal: int = 0,
	potions: int = 0,
	max_potions: int = 0,
	npc_count: int = 0,
	relic_names: Array[String] = [],
	enemy_count: int = 0,
	room_locked: bool = false
) -> void:
	var room := map_data.get_room(current_coord)
	var r_name := Data.room_type_label(room.type) if room != null else ""
	var visited_count := 0
	for k in map_data.rooms.keys():
		if map_data.get_room(k).visited:
			visited_count += 1
	_title_label.text = "第 %d 层  |  %s  (%d,%d)" % [map_data.floor_num, r_name, current_coord.x, current_coord.y]
	_stats_label.text = "回合: %d  |  房间: %d/%d  |  击杀: %d  |  DOF:%s Glow:%s" % [
		turns,
		visited_count,
		map_data.rooms.size(),
		kills,
		"开" if dof_on else "关",
		"开" if glow_on else "关",
	]
	_resource_label.text = "金币:%d  原木:%d  石砖:%d  秘银:%d  魂晶:%d  工匠:%d" % [
		gold, wood, stone, mithril, soul_crystal, npc_count
	]

	_hp_label.text = "HP %d/%d" % [hp, max_hp]
	var hp_ratio := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
	_hp_bar_fill.size.x = 178.0 * hp_ratio

	var pips := ""
	for i in max_sp:
		pips += "◆" if i < sp else "◇"
	_sp_label.text = "精力 SP: %s (%d/%d)" % [pips, sp, max_sp]

	var wmeta: Dictionary = Catalog.WEAPONS.get(weapon_id, Catalog.WEAPONS["sword"])
	_weapon_label.text = "武器[Tab]: %s (%d伤 · %s)" % [str(wmeta["name"]), weapon_atk, str(wmeta["desc"])]
	_weapon_label.add_theme_color_override("font_color", Color(str(wmeta.get("color", "#ffe0a3"))))
	_skills_label.text = "[Q]突刺(2SP)  [E]冰环(%dSP)  [F]盾反(1SP)  [C]血瓶(%d/%d)" % [frost_cost, potions, max_potions]
	_relic_label.text = "遗物: %s" % ("、".join(relic_names) if not relic_names.is_empty() else "无")

	if room_locked and enemy_count > 0:
		_room_status_label.text = "门锁状态: 铁栅栏锁定 · 剩余 %d 敌" % enemy_count
		_room_status_label.add_theme_color_override("font_color", Color("#ff8590"))
	elif room_locked and room != null and room.type == Data.RoomType.PUZZLE:
		_room_status_label.text = "门锁状态: 谜题封印 (推重石箱压住全部压板解锁)"
		_room_status_label.add_theme_color_override("font_color", Color("#62f2ff"))
	else:
		_room_status_label.text = "门锁状态: 通行畅通"
		_room_status_label.add_theme_color_override("font_color", Color("#a9f2b7"))

	_minimap.refresh(map_data, current_coord)


func show_modal(title: String, desc: String, choices: Array[Dictionary]) -> void:
	_modal_title.text = title
	_modal_desc.text = desc
	_modal_choices = choices
	for c in _modal_btn_box.get_children():
		c.queue_free()
	for i in choices.size():
		var ch := choices[i]
		var btn := Button.new()
		btn.text = "[%d] %s" % [i + 1, str(ch.get("label", ""))]
		btn.disabled = bool(ch.get("disabled", false))
		var cid := str(ch.get("id", "cancel"))
		btn.pressed.connect(func() -> void:
			hide_modal()
			modal_choice_selected.emit(cid)
		)
		_modal_btn_box.add_child(btn)
	_modal_panel.visible = true


func hide_modal() -> void:
	_modal_panel.visible = false
	_modal_choices.clear()


func is_modal_open() -> bool:
	return _modal_panel.visible


func trigger_modal_hotkey(idx: int) -> bool:
	if not _modal_panel.visible:
		return false
	if idx >= 0 and idx < _modal_choices.size():
		var ch := _modal_choices[idx]
		if not bool(ch.get("disabled", false)):
			var cid := str(ch.get("id", "cancel"))
			hide_modal()
			modal_choice_selected.emit(cid)
		return true
	return false


func spawn_floating_text(world_pos: Vector3, camera: Camera3D, text_str: String, col: Color, big: bool = false) -> void:
	if camera == null or _float_layer == null:
		return
	var screen_pos := camera.unproject_position(world_pos)
	var lbl := Label.new()
	lbl.text = text_str
	lbl.add_theme_font_size_override("font_size", 18 if big else 14)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.position = screen_pos + Vector2(-48.0 + randf_range(-8.0, 8.0), -18.0)
	lbl.custom_minimum_size = Vector2(96.0, 24.0)
	_float_layer.add_child(lbl)
	_float_items.append({
		"node": lbl,
		"age": 0.0,
		"life": 0.78 if big else 0.60,
		"vel": Vector2(randf_range(-12.0, 12.0), -52.0 if big else -42.0),
	})


func show_room_banner(text: String) -> void:
	_banner_label.text = text
	_banner_panel.visible = true
	_banner_panel.modulate.a = 1.0
	_banner_timer = 1.9


func show_game_over(turns: int, kills: int, kept_gold: int = 0, kept_wood: int = 0, kept_stone: int = 0, kept_mithril: int = 0, keep_pct: int = 40, has_village: bool = false) -> void:
	var action_hint := "按 [Enter]/[Space] 返回村庄  |  按 [R] 重新挑战" if has_village else "按 [R] 重新挑战"
	_gameover_label.text = "你倒在了地牢中...\n回合: %d  |  击杀: %d\n阵亡保留 %d%% 资源: 金币 %d  原木 %d  石砖 %d  秘银 %d\n%s" % [
		turns, kills, keep_pct, kept_gold, kept_wood, kept_stone, kept_mithril, action_hint
	]
	_gameover_panel.visible = true


func hide_game_over() -> void:
	_gameover_panel.visible = false


func toggle_hud() -> void:
	var vis := not _info_panel.visible
	_info_panel.visible = vis
	_combat_panel.visible = vis


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - delta)
		if _banner_timer < 0.4:
			_banner_panel.modulate.a = _banner_timer / 0.4
		if _banner_timer == 0.0:
			_banner_panel.visible = false

	for i in range(_float_items.size() - 1, -1, -1):
		var item := _float_items[i]
		var lbl := item["node"] as Label
		if not is_instance_valid(lbl):
			_float_items.remove_at(i)
			continue
		var age := float(item["age"]) + delta
		var life := float(item["life"])
		if age >= life:
			lbl.queue_free()
			_float_items.remove_at(i)
			continue
		item["age"] = age
		var vel: Vector2 = item["vel"]
		vel.y += 65.0 * delta
		item["vel"] = vel
		lbl.position += vel * delta
		var u := age / life
		lbl.modulate.a = 1.0 - maxf(0.0, (u - 0.5) / 0.5)


func _make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.12, 0.80)
	style.border_color = Color(0.38, 0.56, 0.78, 0.58)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(7)
	panel.add_theme_stylebox_override("panel", style)
	return panel
