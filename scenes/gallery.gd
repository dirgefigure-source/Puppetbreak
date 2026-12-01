extends Control

const PALETTES := [
	"", "fire", "ember", "lava", "ice", "water", "electric", "volt",
	"arcane", "holy", "heal", "shadow", "poison", "blood",
	"neon", "cyber", "matrix", "gold", "candy",
]

@onready var _fx_list: ItemList = %FxList
@onready var _title_lbl: Label = %TitleLabel
@onready var _meta_lbl: Label = %MetaLabel
@onready var _desc_lbl: Label = %DescLabel
@onready var _time_lbl: Label = %TimeLabel
@onready var _progress_bar: ProgressBar = %TimeBar
@onready var _play_btn: Button = %PlayButton
@onready var _palette_opt: OptionButton = %PaletteOption
@onready var _zoom_opt: OptionButton = %ZoomOption
@onready var _bg_opt: OptionButton = %BgOption
@onready var _flip_chk: CheckBox = %FlipCheck
@onready var _act_chk: CheckBox = %ActCheck
@onready var _origin_chk: CheckBox = %OriginCheck
@onready var _light_slider: HSlider = %LightSlider
@onready var _speed_slider: HSlider = %SpeedSlider
@onready var _status_lbl: Label = %StatusLabel
@onready var _stage_panel: Panel = %StagePanel
@onready var _stage_bg: ColorRect = %StageBg
@onready var _ground_line: ColorRect = %GroundLine
@onready var _origin_cross_h: ColorRect = %CrossH
@onready var _origin_cross_v: ColorRect = %CrossV
@onready var _player: PixelFxPlayer = %PixelFxPlayer

var _effect_ids: Array[String] = []
var _zoom: float = 3.0


func _ready() -> void:
	_effect_ids = PFRegistry.list_ids()
	for id in _effect_ids:
		var fx := PFRegistry.get_effect(id)
		var m := fx.get_fx_meta()
		var badge := "∞" if bool(m.get("loop", false)) else "1x"
		var act_tag := " [ACT]" if m.has("act") else ""
		_fx_list.add_item("[%s] %s%s" % [badge, str(m.get("name", id)), act_tag])

	for pal in PALETTES:
		_palette_opt.add_item("Default" if pal.is_empty() else pal.capitalize())

	for z in [1, 2, 3, 4]:
		_zoom_opt.add_item("%dx" % z)
	_zoom_opt.select(2)

	for bg_name in ["Auto", "Dark", "Ground", "Sky", "Transparent"]:
		_bg_opt.add_item(bg_name)
	_bg_opt.select(0)

	_fx_list.item_selected.connect(_on_effect_selected)
	_palette_opt.item_selected.connect(_on_palette_selected)
	_zoom_opt.item_selected.connect(_on_zoom_selected)
	_bg_opt.item_selected.connect(_on_bg_selected)
	_flip_chk.toggled.connect(func(v: bool) -> void: _player.flip_fx = v)
	_act_chk.toggled.connect(func(v: bool) -> void: _player.act_mode = v; _layout_stage())
	_origin_chk.toggled.connect(_on_origin_toggled)
	_light_slider.value_changed.connect(func(v: float) -> void: _player.light_strength = v)
	_speed_slider.value_changed.connect(func(v: float) -> void: _player.speed_scale = v)

	%PlayButton.pressed.connect(_on_play_pressed)
	%RestartButton.pressed.connect(_on_restart_pressed)
	%StepButton.pressed.connect(_on_step_pressed)
	%ExportButton.pressed.connect(_on_export_pressed)
	_stage_panel.resized.connect(_layout_stage)

	if not _effect_ids.is_empty():
		_fx_list.select(0)
		_select_effect(0)


func _process(_delta: float) -> void:
	var act_inst := _player.get_act_instance()
	if act_inst != null:
		var t0 := act_inst.span_from
		var t1 := act_inst.duration if act_inst.is_loop else act_inst.span_to
		var span := maxf(0.001, t1 - t0)
		var cur := fposmod(act_inst.t, act_inst.duration) if act_inst.is_loop else clampf(act_inst.t, t0, t1)
		_progress_bar.min_value = t0
		_progress_bar.max_value = t1
		_progress_bar.value = cur
		_time_lbl.text = "%.2fs / %.2fs" % [cur - t0, span]
		_play_btn.text = "Pause" if _player.playing else "Play"
		return
	var inst := _player.get_instance()
	if inst == null:
		return
	var dur := maxf(0.001, inst.duration)
	var cur := fposmod(inst.t, dur) if inst.is_loop else minf(inst.t, dur)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = dur
	_progress_bar.value = cur
	_time_lbl.text = "%.2fs / %.2fs" % [cur, dur]
	_play_btn.text = "Pause" if _player.playing else "Play"


func _select_effect(index: int) -> void:
	if index < 0 or index >= _effect_ids.size():
		return
	var id := _effect_ids[index]
	_player.effect_id = id
	_player.playing = true
	var m := _player.get_fx_meta()
	var sz: Vector2i = m.get("size", Vector2i(128, 128))
	_title_lbl.text = "%s  (%s)" % [str(m.get("name", id)), id]
	_meta_lbl.text = "%dx%d px  |  %.2fs  |  %s  |  %d fps" % [
		sz.x, sz.y,
		float(m.get("duration", 1.0)),
		"Loop" if bool(m.get("loop", false)) else "One-shot",
		int(m.get("fps", 30)),
	]
	_desc_lbl.text = str(m.get("desc", ""))
	_apply_bg_style()
	_layout_stage()
	_status_lbl.text = "Playing %s" % id


func _layout_stage() -> void:
	var center := _stage_panel.size * 0.5
	var b := _player.get_frame_bounds()
	var sz := Vector2(float(b["w"]), float(b["h"]))
	var org := Vector2(-float(b["ox"]), -float(b["oy"]))
	var origin_offset := (org - sz * 0.5) * _zoom
	var origin_pos := center + origin_offset
	_player.position = origin_pos
	_player.scale = Vector2(_zoom, _zoom)

	_ground_line.position = Vector2(0.0, origin_pos.y)
	_ground_line.size = Vector2(_stage_panel.size.x, 1.0)
	_origin_cross_h.position = Vector2(origin_pos.x - 8.0, origin_pos.y)
	_origin_cross_v.position = Vector2(origin_pos.x, origin_pos.y - 8.0)


func _apply_bg_style() -> void:
	var sel := _bg_opt.selected
	var mode := "dark"
	if sel == 0:
		mode = str(_player.get_fx_meta().get("bg", "dark"))
	elif sel == 2:
		mode = "ground"
	elif sel == 3:
		mode = "sky"
	elif sel == 4:
		mode = "transparent"

	match mode:
		"ground":
			_stage_bg.color = Color("#12101a")
			_ground_line.visible = true
		"sky":
			_stage_bg.color = Color("#0b1020")
			_ground_line.visible = true
		"transparent":
			_stage_bg.color = Color("#1b1d24")
			_ground_line.visible = false
		_:
			_stage_bg.color = Color("#0c0b12")
			_ground_line.visible = false


func _on_effect_selected(idx: int) -> void:
	_select_effect(idx)


func _on_palette_selected(idx: int) -> void:
	_player.palette_preset = PALETTES[idx]


func _on_zoom_selected(idx: int) -> void:
	_zoom = float(idx + 1)
	_layout_stage()


func _on_bg_selected(_idx: int) -> void:
	_apply_bg_style()


func _on_origin_toggled(show_origin: bool) -> void:
	_origin_cross_h.visible = show_origin
	_origin_cross_v.visible = show_origin


func _on_play_pressed() -> void:
	var act_inst := _player.get_act_instance()
	var is_done := act_inst.done() if act_inst != null else (_player.get_instance() != null and _player.get_instance().done())
	if not _player.playing and is_done:
		_player.restart()
	_player.playing = not _player.playing


func _on_restart_pressed() -> void:
	_player.playing = true
	_player.restart()


func _on_step_pressed() -> void:
	_player.playing = false
	var fps := float(_player.get_fx_meta().get("fps", 30))
	_player.step_dt(1.0 / fps)


func _on_export_pressed() -> void:
	var safe_name := _player.effect_id.replace("/", "_")
	var out_path := "res://exports/%s_sheet.png" % safe_name
	var res := _player.export_spritesheet(out_path, 8)
	if bool(res.get("ok", false)):
		_status_lbl.text = "Exported %d frames -> %s (%dx%d)" % [int(res["frames"]), out_path, int(res["width"]), int(res["height"])]
	else:
		_status_lbl.text = "Export failed: %s" % str(res.get("error", "unknown"))
