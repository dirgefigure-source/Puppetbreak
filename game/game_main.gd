class_name GameMain
extends Control

var _viewport: SubViewport
var _level: ArenaLevel

var _hp_fill: ColorRect
var _rally_fill: ColorRect
var _hp_label: Label
var _dash_fill: ColorRect
var _parry_fill: ColorRect
var _nova_fill: ColorRect
var _weapon_label: Label
var _blessings_label: Label
var _wave_label: Label
var _combo_label: Label
var _banner_label: Label
var _boss_box: VBoxContainer
var _boss_label: Label
var _boss_fill: ColorRect
var _blessing_panel: PanelContainer
var _blessing_cards_box: HBoxContainer
var _pending_choices: Array = []
var _dead_panel: PanelContainer


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color("#07060d")
	add_child(bg)

	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = 2
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(svc)

	_viewport = SubViewport.new()
	_viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_viewport.snap_2d_transforms_to_pixel = true
	_viewport.snap_2d_vertices_to_pixel = true
	svc.add_child(_viewport)

	_level = ArenaLevel.new()
	_viewport.add_child(_level)

	var hud_layer := CanvasLayer.new()
	_viewport.add_child(hud_layer)
	_build_hud(hud_layer)

	_level.hud_updated.connect(_on_hud_updated)
	_level.blessing_choices_ready.connect(_on_blessing_choices_ready)


func _build_hud(parent: Node) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(root)

	# Top-left status box
	var left_box := VBoxContainer.new()
	left_box.position = Vector2(8, 8)
	left_box.add_theme_constant_override("separation", 3)
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(left_box)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 4)
	left_box.add_child(hp_row)

	var hp_tag := _make_label("HP", 9, Color("#ff8a96"))
	hp_tag.custom_minimum_size = Vector2(18, 0)
	hp_row.add_child(hp_tag)

	var hp_bg := ColorRect.new()
	hp_bg.custom_minimum_size = Vector2(96, 8)
	hp_bg.color = Color("#181326")
	hp_row.add_child(hp_bg)

	_rally_fill = ColorRect.new()
	_rally_fill.position = Vector2(1, 1)
	_rally_fill.size = Vector2(94, 6)
	_rally_fill.color = Color("#ff9838")
	hp_bg.add_child(_rally_fill)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(1, 1)
	_hp_fill.size = Vector2(94, 6)
	_hp_fill.color = Color("#e03848")
	hp_bg.add_child(_hp_fill)

	_hp_label = _make_label("100/100", 8, Color("#fff2f4"))
	hp_row.add_child(_hp_label)

	var skill_row := HBoxContainer.new()
	skill_row.add_theme_constant_override("separation", 6)
	left_box.add_child(skill_row)

	var dash_tag := _make_label("DASH", 8, Color("#7cc8ff"))
	skill_row.add_child(dash_tag)
	var dash_bg := ColorRect.new()
	dash_bg.custom_minimum_size = Vector2(30, 5)
	dash_bg.color = Color("#181326")
	skill_row.add_child(dash_bg)
	_dash_fill = ColorRect.new()
	_dash_fill.position = Vector2(1, 1)
	_dash_fill.size = Vector2(28, 3)
	_dash_fill.color = Color("#3ca8ff")
	dash_bg.add_child(_dash_fill)

	var parry_tag := _make_label("PARRY[F]", 8, Color("#ffe866"))
	skill_row.add_child(parry_tag)
	var parry_bg := ColorRect.new()
	parry_bg.custom_minimum_size = Vector2(28, 5)
	parry_bg.color = Color("#181326")
	skill_row.add_child(parry_bg)
	_parry_fill = ColorRect.new()
	_parry_fill.position = Vector2(1, 1)
	_parry_fill.size = Vector2(26, 3)
	_parry_fill.color = Color("#ffd84a")
	parry_bg.add_child(_parry_fill)

	var nova_tag := _make_label("NOVA[Q]", 8, Color("#a8f0ff"))
	skill_row.add_child(nova_tag)
	var nova_bg := ColorRect.new()
	nova_bg.custom_minimum_size = Vector2(30, 5)
	nova_bg.color = Color("#181326")
	skill_row.add_child(nova_bg)
	_nova_fill = ColorRect.new()
	_nova_fill.position = Vector2(1, 1)
	_nova_fill.size = Vector2(28, 3)
	_nova_fill.color = Color("#62e2ff")
	nova_bg.add_child(_nova_fill)

	_weapon_label = _make_label("[C] 太刀", 8, Color("#96e8ff"))
	left_box.add_child(_weapon_label)

	_blessings_label = _make_label("", 7, Color("#c684ff"))
	left_box.add_child(_blessings_label)

	# Top-center wave & combo
	var center_box := VBoxContainer.new()
	center_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	center_box.offset_top = 6
	center_box.offset_bottom = 64
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center_box)

	_wave_label = _make_label("WAVE 1   KILLS 0", 10, Color("#f2ecff"))
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_box.add_child(_wave_label)

	_combo_label = _make_label("", 11, Color("#ffd84a"))
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_box.add_child(_combo_label)

	_banner_label = _make_label("", 9, Color("#7effb2"))
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_box.add_child(_banner_label)

	_boss_box = VBoxContainer.new()
	_boss_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_boss_box.add_theme_constant_override("separation", 2)
	_boss_box.visible = false
	center_box.add_child(_boss_box)

	_boss_label = _make_label("BOSS", 8, Color("#ffd866"))
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_box.add_child(_boss_label)

	var boss_wrap := CenterContainer.new()
	_boss_box.add_child(boss_wrap)
	var boss_bg := ColorRect.new()
	boss_bg.custom_minimum_size = Vector2(180, 7)
	boss_bg.color = Color("#181024")
	boss_wrap.add_child(boss_bg)
	_boss_fill = ColorRect.new()
	_boss_fill.position = Vector2(1, 1)
	_boss_fill.size = Vector2(178, 5)
	_boss_fill.color = Color("#b842ff")
	boss_bg.add_child(_boss_fill)

	# Top-right action buttons
	var right_box := HBoxContainer.new()
	right_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_box.offset_left = -126
	right_box.offset_top = 6
	right_box.offset_right = -6
	right_box.offset_bottom = 26
	right_box.add_theme_constant_override("separation", 4)
	root.add_child(right_box)

	var reset_btn := _make_button("重置[R]")
	reset_btn.pressed.connect(func() -> void:
		_level.reset_run()
	)
	right_box.add_child(reset_btn)

	var gallery_btn := _make_button("特效画廊")
	gallery_btn.pressed.connect(func() -> void:
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/gallery.tscn")
	)
	right_box.add_child(gallery_btn)

	# Bottom controls legend
	var help_label := _make_label("A/D 移动 | Space 跳 | J 攻击 | S+J 下劈 | C 切重锤 | F 弹反 | Shift 冲刺 | Q 冰爆", 8, Color(0.84, 0.84, 0.94, 0.78))
	help_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	help_label.offset_left = 8
	help_label.offset_top = -18
	help_label.offset_bottom = -4
	root.add_child(help_label)

	# Death overlay
	_dead_panel = PanelContainer.new()
	_dead_panel.set_anchors_preset(Control.PRESET_CENTER)
	_dead_panel.offset_left = -110
	_dead_panel.offset_top = -32
	_dead_panel.offset_right = 110
	_dead_panel.offset_bottom = 32
	_dead_panel.visible = false
	root.add_child(_dead_panel)

	var dead_vbox := VBoxContainer.new()
	dead_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_dead_panel.add_child(dead_vbox)

	var dead_title := _make_label("你已倒下", 13, Color("#ff5e6c"))
	dead_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dead_vbox.add_child(dead_title)

	var dead_hint := _make_label("按 R 重新挑战", 9, Color("#eae6f5"))
	dead_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dead_vbox.add_child(dead_hint)

	# 3-Choice Blessing Selection Overlay
	_blessing_panel = PanelContainer.new()
	_blessing_panel.set_anchors_preset(Control.PRESET_CENTER)
	_blessing_panel.offset_left = -220
	_blessing_panel.offset_top = -54
	_blessing_panel.offset_right = 220
	_blessing_panel.offset_bottom = 54
	_blessing_panel.visible = false
	root.add_child(_blessing_panel)

	var b_vbox := VBoxContainer.new()
	b_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	b_vbox.add_theme_constant_override("separation", 6)
	_blessing_panel.add_child(b_vbox)

	var b_title := _make_label("波次完成！选择一个机制祝福 (按 1 / 2 / 3 或点击)", 9, Color("#ffd84a"))
	b_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_vbox.add_child(b_title)

	_blessing_cards_box = HBoxContainer.new()
	_blessing_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_blessing_cards_box.add_theme_constant_override("separation", 6)
	b_vbox.add_child(_blessing_cards_box)


func _make_label(txt: String, font_size: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color("#090812"))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _make_button(txt: String) -> Button:
	var btn := Button.new()
	btn.text = txt
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 8)
	return btn


func _on_blessing_choices_ready(choices: Array) -> void:
	_pending_choices = choices.duplicate()
	for ch in _blessing_cards_box.get_children():
		ch.queue_free()
	if _pending_choices.is_empty():
		_blessing_panel.visible = false
		return
	for i in _pending_choices.size():
		var item: Dictionary = _pending_choices[i]
		var bid := str(item["id"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(136, 62)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 8)
		btn.text = "[%d] %s\n%s" % [i + 1, str(item["name"]), str(item["desc"])]
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(func() -> void:
			_choose_blessing(bid)
		)
		_blessing_cards_box.add_child(btn)
	_blessing_panel.visible = true


func _choose_blessing(blessing_id: String) -> void:
	if not _blessing_panel.visible:
		return
	_blessing_panel.visible = false
	_pending_choices.clear()
	_level.select_blessing(blessing_id)


func _input(event: InputEvent) -> void:
	if _blessing_panel != null and _blessing_panel.visible and event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		var idx := -1
		if kc == KEY_1 or kc == KEY_KP_1:
			idx = 0
		elif kc == KEY_2 or kc == KEY_KP_2:
			idx = 1
		elif kc == KEY_3 or kc == KEY_KP_3:
			idx = 2
		if idx >= 0 and idx < _pending_choices.size():
			get_viewport().set_input_as_handled()
			_choose_blessing(str(_pending_choices[idx]["id"]))


func _on_hud_updated(d: Dictionary) -> void:
	var hp := int(d["hp"])
	var rally_hp := int(d.get("rally_hp", hp))
	var max_hp := maxi(1, int(d["max_hp"]))
	_rally_fill.size.x = 94.0 * clampf(float(rally_hp) / float(max_hp), 0.0, 1.0)
	_hp_fill.size.x = 94.0 * clampf(float(hp) / float(max_hp), 0.0, 1.0)
	_hp_label.text = "%d/%d" % [hp, max_hp]
	_dash_fill.size.x = 28.0 * float(d["dash"])
	_parry_fill.size.x = 26.0 * float(d.get("parry", 1.0))
	_nova_fill.size.x = 28.0 * float(d["nova"])
	var w_name := str(d.get("weapon", "SWORD"))
	var sw_ready := float(d.get("switch_ratio", 1.0)) >= 0.99
	if w_name == "HAMMER":
		_weapon_label.text = "[C] 重锤 (碎冰2x)" if sw_ready else "[C] 重锤 (冷却)"
		_weapon_label.add_theme_color_override("font_color", Color("#ffd866") if sw_ready else Color("#9a8b68"))
	else:
		_weapon_label.text = "[C] 太刀 (切锤砸)" if sw_ready else "[C] 太刀 (冷却)"
		_weapon_label.add_theme_color_override("font_color", Color("#96e8ff") if sw_ready else Color("#6a7f99"))
	var blist: Array = d.get("blessings", [])
	_blessings_label.text = "祝福: " + " / ".join(blist) if not blist.is_empty() else ""
	_wave_label.text = "WAVE %d   KILLS %d   LEFT %d" % [int(d["wave"]), int(d["kills"]), int(d["alive"])]
	var combo := int(d["combo"])
	_combo_label.text = "%d HIT COMBO!" % combo if combo >= 2 else ""
	_banner_label.text = "WAVE CLEAR! 下一波即将刷新..." if bool(d["wave_clearing"]) else ""
	var bmax := int(d.get("boss_max_hp", 0))
	var bhp := int(d.get("boss_hp", 0))
	_boss_box.visible = bmax > 0 and bhp > 0
	if _boss_box.visible:
		_boss_label.text = "%s (%d/%d)" % [str(d.get("boss_name", "BOSS")), bhp, bmax]
		_boss_fill.size.x = 178.0 * clampf(float(bhp) / float(bmax), 0.0, 1.0)
	_dead_panel.visible = bool(d["dead"])
