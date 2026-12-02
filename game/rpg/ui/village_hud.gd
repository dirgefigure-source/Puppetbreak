class_name VillageHUD
extends CanvasLayer

## Bird's-eye Village HUD: global resources, development meter, floating 3D building badges,
## quick-dock bar, and interactive building upgrade / forge / alchemy / shrine / bounty / portal panels.

signal building_selected(bid: String)
signal upgrade_building_requested(bid: String)
signal upgrade_weapon_requested(wid: String)
signal upgrade_potion_requested()
signal unlock_talent_requested(tid: String)
signal claim_bounty_requested(bid: String)
signal select_start_floor_requested(floor_num: int)
signal enter_dungeon_requested(start_floor: int)

const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")
const SaveDataScript := preload("res://game/rpg/data/rpg_save_data.gd")

var _title_label: Label
var _res_label: Label
var _hint_label: Label
var _dock_buttons: Dictionary = {}
var _enter_btn: Button

var _detail_panel: PanelContainer
var _detail_title: Label
var _detail_desc: Label
var _detail_bonus: Label
var _upgrade_btn: Button
var _sub_box: VBoxContainer
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_timer: float = 0.0

var _badge_layer: Control
var _badge_buttons: Dictionary = {}
var _selected_bid: String = ""
var _last_save: SaveDataScript = null


func _ready() -> void:
	layer = 3
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_badge_layer = Control.new()
	_badge_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_badge_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_badge_layer)

	for bid in Catalog.BUILDING_ORDER:
		var btn := Button.new()
		btn.add_theme_font_size_override("font_size", 11)
		var captured := str(bid)
		btn.pressed.connect(func() -> void:
			building_selected.emit(captured)
		)
		_badge_layer.add_child(btn)
		_badge_buttons[captured] = btn

	# Top status & global resource bar
	var top_panel := _make_panel()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.offset_left = 12
	top_panel.offset_top = 10
	top_panel.offset_right = -12
	top_panel.offset_bottom = 86
	root.add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_vbox.add_theme_constant_override("separation", 3)
	top_panel.add_child(top_vbox)

	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 14)
	_title_label.add_theme_color_override("font_color", Color("#ffe0a3"))
	top_vbox.add_child(_title_label)

	_res_label = Label.new()
	_res_label.add_theme_font_size_override("font_size", 12)
	_res_label.add_theme_color_override("font_color", Color("#9effb8"))
	top_vbox.add_child(_res_label)

	_hint_label = Label.new()
	_hint_label.text = "点击任意建筑或悬浮铭牌查看升级  |  鼠标右键/中键拖拽微调视野  |  滚轮缩放  |  WASD散步 · [E]/[Space]交互"
	_hint_label.add_theme_font_size_override("font_size", 11)
	_hint_label.add_theme_color_override("font_color", Color("#cad8f2"))
	top_vbox.add_child(_hint_label)

	# Bottom quick-dock bar
	var dock_panel := _make_panel()
	dock_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock_panel.offset_left = 12
	dock_panel.offset_right = -12
	dock_panel.offset_top = -54
	dock_panel.offset_bottom = -10
	root.add_child(dock_panel)

	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 8)
	dock_panel.add_child(dock_row)

	for bid in Catalog.BUILDING_ORDER:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var captured := str(bid)
		b.pressed.connect(func() -> void:
			building_selected.emit(captured)
		)
		dock_row.add_child(b)
		_dock_buttons[captured] = b

	_enter_btn = Button.new()
	_enter_btn.custom_minimum_size = Vector2(180, 0)
	_enter_btn.add_theme_color_override("font_color", Color("#ffe885"))
	_enter_btn.pressed.connect(func() -> void:
		var fl := _last_save.selected_start_floor if _last_save != null else 1
		enter_dungeon_requested.emit(fl)
	)
	dock_row.add_child(_enter_btn)

	# Right-side building inspection & upgrade panel
	_detail_panel = _make_panel()
	_detail_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_detail_panel.offset_left = -360
	_detail_panel.offset_right = -14
	_detail_panel.offset_top = -220
	_detail_panel.offset_bottom = 200
	_detail_panel.visible = false
	root.add_child(_detail_panel)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 7)
	_detail_panel.add_child(dv)

	var hdr := HBoxContainer.new()
	dv.add_child(hdr)

	_detail_title = Label.new()
	_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_title.add_theme_font_size_override("font_size", 15)
	_detail_title.add_theme_color_override("font_color", Color("#ffe0a3"))
	hdr.add_child(_detail_title)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	close_btn.pressed.connect(close_building_panel)
	hdr.add_child(close_btn)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 11)
	_detail_desc.add_theme_color_override("font_color", Color("#d7e2f5"))
	dv.add_child(_detail_desc)

	_detail_bonus = Label.new()
	_detail_bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_bonus.add_theme_font_size_override("font_size", 11)
	_detail_bonus.add_theme_color_override("font_color", Color("#7be8ff"))
	dv.add_child(_detail_bonus)

	_upgrade_btn = Button.new()
	_upgrade_btn.pressed.connect(func() -> void:
		if not _selected_bid.is_empty():
			upgrade_building_requested.emit(_selected_bid)
	)
	dv.add_child(_upgrade_btn)

	var sep := HSeparator.new()
	dv.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(scroll)

	_sub_box = VBoxContainer.new()
	_sub_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_sub_box)

	# Bottom toast banner
	_toast_panel = _make_panel()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_panel.offset_left = -200
	_toast_panel.offset_right = 200
	_toast_panel.offset_top = -102
	_toast_panel.offset_bottom = -64
	_toast_panel.visible = false
	root.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.add_theme_color_override("font_color", Color("#ffe8b0"))
	_toast_panel.add_child(_toast_label)


func refresh(save_data: SaveDataScript) -> void:
	_last_save = save_data
	var dev := save_data.get_total_development()
	_title_label.text = "偶魂村 · 鸟瞰建设中枢   |   村庄发展度: %d / 15   |   探险次数: %d   |   通关: %d" % [
		dev,
		int(save_data.stats.get("runs", 0)),
		int(save_data.stats.get("clears", 0)),
	]
	var res := save_data.resources
	_res_label.text = "金币: %d   |   原木: %d   |   石砖: %d   |   秘银: %d   |   魂晶: %d   |   驻村工匠: %d 名" % [
		int(res.get("gold", 0)),
		int(res.get("wood", 0)),
		int(res.get("stone", 0)),
		int(res.get("mithril", 0)),
		int(res.get("soul_crystal", 0)),
		save_data.rescued_npcs.size(),
	]

	for bid in Catalog.BUILDING_ORDER:
		var lv := save_data.get_building_level(bid)
		var bname := str(Catalog.BUILDINGS[bid]["name"])
		var can_up := _can_upgrade_or_claim(bid, lv, save_data)
		var dock_btn := _dock_buttons.get(bid) as Button
		if dock_btn != null:
			dock_btn.text = "%s Lv.%d%s" % [bname, lv, " ★" if can_up else ""]
		var badge_btn := _badge_buttons.get(bid) as Button
		if badge_btn != null:
			badge_btn.text = "%s (Lv.%d)" % [bname, lv] if lv > 0 else "%s (废墟)" % bname
			badge_btn.modulate = Color("#ffe082") if bid == _selected_bid else (Color.WHITE if lv > 0 else Color(0.75, 0.80, 0.90))

	_enter_btn.text = "进入地下城 (第 %d 层)" % save_data.selected_start_floor

	if _detail_panel.visible and not _selected_bid.is_empty():
		_populate_building_panel(_selected_bid, save_data)


func _can_upgrade_or_claim(bid: String, lv: int, save_data: SaveDataScript) -> bool:
	var meta: Dictionary = Catalog.BUILDINGS.get(bid, {})
	var max_lv := int(meta.get("max_level", 3))
	if lv < max_lv:
		var cost: Dictionary = (meta.get("costs", {}) as Dictionary).get(lv + 1, {})
		if save_data.can_afford(cost):
			return true
	if bid == "plaza":
		var slots := lv
		for i in Catalog.BOUNTIES.size():
			if i >= slots:
				break
			var b: Dictionary = Catalog.BOUNTIES[i]
			var b_id := str(b["id"])
			if not bool(save_data.bounty_claimed.get(b_id, false)) and int(save_data.bounty_progress.get(b_id, 0)) >= int(b["target"]):
				return true
	return false


func open_building_panel(bid: String, save_data: SaveDataScript) -> void:
	_selected_bid = bid
	_last_save = save_data
	_detail_panel.visible = true
	_populate_building_panel(bid, save_data)
	refresh(save_data)


func close_building_panel() -> void:
	_selected_bid = ""
	_detail_panel.visible = false


func is_panel_open() -> bool:
	return _detail_panel.visible


func update_badge_positions(camera: Camera3D, building_nodes: Dictionary) -> void:
	if camera == null:
		return
	for bid in building_nodes.keys():
		var b_node: Node3D = building_nodes[bid]
		var btn := _badge_buttons.get(bid) as Button
		if b_node == null or btn == null:
			continue
		var world_p: Vector3 = b_node.call("get_label_world_pos")
		if camera.is_position_behind(world_p):
			btn.visible = false
			continue
		btn.visible = true
		var sp := camera.unproject_position(world_p)
		btn.position = sp - Vector2(btn.size.x * 0.5, btn.size.y)


func show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_timer = 2.0


func _populate_building_panel(bid: String, save_data: SaveDataScript) -> void:
	var meta: Dictionary = Catalog.BUILDINGS.get(bid, {})
	if meta.is_empty():
		return
	var lv := save_data.get_building_level(bid)
	var max_lv := int(meta["max_level"])
	_detail_title.text = "%s  (Lv.%d / %d)" % [str(meta["name"]), lv, max_lv]
	_detail_desc.text = str(meta["desc"])

	var bonuses: Array = meta["level_bonuses"]
	var cur_b := str(bonuses[mini(lv, bonuses.size() - 1)])
	if lv < max_lv:
		var nxt_b := str(bonuses[mini(lv + 1, bonuses.size() - 1)])
		_detail_bonus.text = "当前: %s\n下级: %s" % [cur_b, nxt_b]
		var cost: Dictionary = (meta["costs"] as Dictionary).get(lv + 1, {})
		var verb := "建造" if lv == 0 else "升级"
		_upgrade_btn.text = "%s至 Lv.%d (%s)" % [verb, lv + 1, Catalog.format_cost(cost)]
		_upgrade_btn.disabled = not save_data.can_afford(cost)
	else:
		_detail_bonus.text = "当前: %s\n已达最高等级！" % cur_b
		_upgrade_btn.text = "已满级"
		_upgrade_btn.disabled = true

	for c in _sub_box.get_children():
		c.queue_free()

	match bid:
		"plaza":
			_build_plaza_sub(save_data)
		"smith":
			_build_smith_sub(save_data)
		"alchemy":
			_build_alchemy_sub(save_data, lv)
		"shrine":
			_build_shrine_sub(save_data, lv)
		"portal":
			_build_portal_sub(save_data, lv)


func _build_plaza_sub(save_data: SaveDataScript) -> void:
	_add_sub_header("悬赏任务板（地牢计数 · 回村领奖）")
	var slots := save_data.get_building_level("plaza")
	for i in Catalog.BOUNTIES.size():
		var b: Dictionary = Catalog.BOUNTIES[i]
		var bid := str(b["id"])
		var target := int(b["target"])
		var prog := int(save_data.bounty_progress.get(bid, 0))
		var claimed := bool(save_data.bounty_claimed.get(bid, false))
		var locked := (i >= slots)
		var lbl := Label.new()
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.text = "%s (%d/%d) — 奖励: %s" % [str(b["title"]), mini(prog, target), target, Catalog.format_cost(b["reward"])]
		_sub_box.add_child(lbl)

		var btn := Button.new()
		if locked:
			btn.text = "需要广场 Lv.%d 解锁" % (i + 1)
			btn.disabled = true
		elif claimed:
			btn.text = "已领取"
			btn.disabled = true
		elif prog >= target:
			btn.text = "领取悬赏奖励"
			btn.pressed.connect(func() -> void: claim_bounty_requested.emit(bid))
		else:
			btn.text = "进行中 (%s)" % str(b["desc"])
			btn.disabled = true
		_sub_box.add_child(btn)


func _build_smith_sub(save_data: SaveDataScript) -> void:
	_add_sub_header("武器锻造强化（每级 +3 攻击力）")
	var smith_lv := save_data.get_building_level("smith")
	for wid in Catalog.WEAPON_ORDER:
		var wmeta: Dictionary = Catalog.WEAPONS[wid]
		var cur_lv := int(save_data.weapon_levels.get(wid, 0))
		var atk := int(wmeta["base_atk"]) + cur_lv * 3
		var btn := Button.new()
		if cur_lv >= 3:
			btn.text = "%s +%d (当前 %d伤 · 已满级)" % [str(wmeta["name"]), cur_lv, atk]
			btn.disabled = true
		elif cur_lv >= smith_lv:
			btn.text = "%s +%d (%d伤 · 需铁匠铺 Lv.%d)" % [str(wmeta["name"]), cur_lv, atk, cur_lv + 1]
			btn.disabled = true
		else:
			var cost := {"gold": 20 + cur_lv * 15, "mithril": 1 + cur_lv}
			btn.text = "锻造 %s +%d→+%d (%s)" % [str(wmeta["name"]), cur_lv, cur_lv + 1, Catalog.format_cost(cost)]
			btn.disabled = not save_data.can_afford(cost)
			var c_wid := str(wid)
			btn.pressed.connect(func() -> void: upgrade_weapon_requested.emit(c_wid))
		_sub_box.add_child(btn)


func _build_alchemy_sub(save_data: SaveDataScript, alch_lv: int) -> void:
	_add_sub_header("随身治疗药水配置")
	if alch_lv == 0:
		_add_sub_note("请先花费资源建造炼金工坊，或在地下城解救炼金师。")
		return
	var cap := save_data.potion_level
	var btn := Button.new()
	if cap >= 3:
		btn.text = "携带血瓶上限: 3 瓶 (已满级)"
		btn.disabled = true
	elif cap >= alch_lv:
		btn.text = "当前携带 %d 瓶 (需工坊 Lv.%d 解锁下一阶)" % [cap, cap + 1]
		btn.disabled = true
	else:
		var cost := {"gold": 15 + cap * 15, "wood": 3}
		btn.text = "扩充血瓶上限 %d→%d 瓶 (%s)" % [cap, cap + 1, Catalog.format_cost(cost)]
		btn.disabled = not save_data.can_afford(cost)
		btn.pressed.connect(func() -> void: upgrade_potion_requested.emit())
	_sub_box.add_child(btn)


func _build_shrine_sub(save_data: SaveDataScript, shrine_lv: int) -> void:
	_add_sub_header("先祖永久天赋")
	if shrine_lv == 0:
		_add_sub_note("先祖神殿尚未修复，请先使用石砖与魂晶修复神殿。")
		return
	for t in Catalog.SHRINE_TALENTS:
		var tid := str(t["id"])
		var active := bool(save_data.shrine_talents.get(tid, false))
		var req := int(t["req_lv"])
		var btn := Button.new()
		if active:
			btn.text = "✓ %s — %s" % [str(t["name"]), str(t["desc"])]
			btn.disabled = true
		elif shrine_lv < req:
			btn.text = "%s (需神殿 Lv.%d)" % [str(t["name"]), req]
			btn.disabled = true
		else:
			btn.text = "激活 %s (%s)\n%s" % [str(t["name"]), Catalog.format_cost(t["cost"]), str(t["desc"])]
			btn.disabled = not save_data.can_afford(t["cost"])
			btn.pressed.connect(func() -> void: unlock_talent_requested.emit(tid))
		_sub_box.add_child(btn)


func _build_portal_sub(save_data: SaveDataScript, portal_lv: int) -> void:
	_add_sub_header("选择地下城入口深度")
	for fl: int in [1, 2, 3]:
		var btn := Button.new()
		var unlocked: bool = fl <= maxi(1, portal_lv)
		var sel: bool = (save_data.selected_start_floor == fl)
		if not unlocked:
			btn.text = "第 %d 层深渊 (需传送门 Lv.%d)" % [fl, fl]
			btn.disabled = true
		else:
			btn.text = ("%s第 %d 层地下城" % ["[已选] " if sel else "", fl])
			var c_fl: int = fl
			btn.pressed.connect(func() -> void: select_start_floor_requested.emit(c_fl))
		_sub_box.add_child(btn)

	var go := Button.new()
	go.text = "踏入传送门 → 前往第 %d 层" % save_data.selected_start_floor
	go.add_theme_color_override("font_color", Color("#ffe885"))
	go.pressed.connect(func() -> void: enter_dungeon_requested.emit(save_data.selected_start_floor))
	_sub_box.add_child(go)


func _add_sub_header(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color("#ffe0a3"))
	_sub_box.add_child(lbl)


func _add_sub_note(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("#9eb2d4"))
	_sub_box.add_child(lbl)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer < 0.4:
			_toast_panel.modulate.a = _toast_timer / 0.4
		if _toast_timer == 0.0:
			_toast_panel.visible = false


func _make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.12, 0.84)
	style.border_color = Color(0.42, 0.62, 0.86, 0.62)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	return panel
