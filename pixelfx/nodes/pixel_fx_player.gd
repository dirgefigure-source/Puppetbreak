class_name PixelFxPlayer
extends Sprite2D

signal effect_finished

@export var effect_id: String = "fire/campfire":
	set(v):
		effect_id = v
		if is_inside_tree():
			rebuild()

@export var palette_preset: String = "":
	set(v):
		palette_preset = v
		if is_inside_tree():
			rebuild()

@export var act_mode: bool = true:
	set(v):
		act_mode = v
		if is_inside_tree():
			rebuild()

@export var show_actor: bool = true:
	set(v):
		show_actor = v
		if not playing:
			render_now()

@export var show_target: bool = true:
	set(v):
		show_target = v
		if not playing:
			render_now()

@export var flip_fx: bool = false:
	set(v):
		flip_fx = v
		_sync_runtime_opts()

@export var angle_deg: float = 0.0:
	set(v):
		angle_deg = v
		_sync_runtime_opts()

@export var light_strength: float = 1.0:
	set(v):
		light_strength = v
		_sync_runtime_opts()

@export var seed_override: int = -1:
	set(v):
		seed_override = v
		if is_inside_tree():
			rebuild()

@export var playing: bool = true
@export var speed_scale: float = 1.0
@export var target_fps: float = 30.0
@export var transparent_bg: bool = true
@export var bg_color: Color = Color(0.05, 0.045, 0.08, 1.0)

var _fx: PFFx.PFFxEffect
var _instance: PFFx.PFFxInstance
var _act_instance: PFAct.PFActInstance
var _frame: PFFrame
var _base_offset := Vector2.ZERO
var _image: Image
var _tex: ImageTexture
var _acc: float = 0.0
var _finished_emitted: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	centered = false
	rebuild()


func _build_opts() -> Dictionary:
	var opts := {
		"x": 0.0,
		"y": 0.0,
		"flip": flip_fx,
		"angle": deg_to_rad(angle_deg),
		"light": light_strength,
	}
	if seed_override >= 0:
		opts["seed"] = seed_override
	if not palette_preset.is_empty() and PFColor.PAL.has(palette_preset):
		opts["palette"] = PFColor.PAL[palette_preset]
	return opts


func _compute_frame_bounds(meta: Dictionary, use_act: bool) -> Dictionary:
	var sz: Vector2i = meta.get("size", Vector2i(128, 128))
	var org: Vector2i = meta.get("origin", sz / 2)
	var x0 := -org.x
	var y0 := -org.y
	var x1 := sz.x - org.x
	var y1 := sz.y - org.y
	if use_act:
		var act_d: Dictionary = meta.get("act", {})
		var tgt_defs: Array = act_d.get("targets", [act_d["target"]] if act_d.has("target") else [])
		x0 = mini(x0, -34)
		x1 = maxi(x1, 44)
		y0 = mini(y0, -64)
		y1 = maxi(y1, 14)
		for g in tgt_defs:
			var tx := roundi(float((g as Dictionary).get("x", 66.0)))
			x0 = mini(x0, tx - 30)
			x1 = maxi(x1, tx + 36)
			y0 = mini(y0, -56)
	return {"w": x1 - x0, "h": y1 - y0, "ox": x0, "oy": y0}


func rebuild() -> void:
	_fx = PFRegistry.get_effect(effect_id)
	if _fx == null:
		return
	var meta := _fx.get_fx_meta()
	var has_act := meta.has("act") and not (meta["act"] as Dictionary).is_empty()
	var use_act := act_mode and has_act
	var bounds := _compute_frame_bounds(meta, use_act)

	if _frame == null:
		_frame = PFFrame.new(int(bounds["w"]), int(bounds["h"]), int(bounds["ox"]), int(bounds["oy"]))
	else:
		_frame.resize(int(bounds["w"]), int(bounds["h"]), int(bounds["ox"]), int(bounds["oy"]))

	_base_offset = Vector2(float(bounds["ox"]), float(bounds["oy"]))
	offset = _base_offset
	var opts := _build_opts()

	if use_act:
		_act_instance = PFAct.PFActInstance.new(_fx, opts)
		_instance = _act_instance.fx
	else:
		_act_instance = null
		_instance = PFFx.PFFxInstance.new(_fx, opts)

	_acc = 0.0
	_finished_emitted = false
	render_now()


func _sync_runtime_opts() -> void:
	if _act_instance != null:
		_act_instance.flip = flip_fx
	if _instance == null:
		return
	_instance.options["flip"] = flip_fx
	_instance.options["angle"] = deg_to_rad(angle_deg)
	_instance.options["light"] = light_strength
	if not playing:
		render_now()


func play(new_id: String = "") -> void:
	if not new_id.is_empty():
		effect_id = new_id
	playing = true
	restart()


func restart() -> void:
	if _act_instance != null:
		_act_instance.reset()
	elif _instance != null:
		_instance.reset()
	else:
		rebuild()
		return
	_acc = 0.0
	_finished_emitted = false
	render_now()


func step_dt(dt: float) -> void:
	if _act_instance != null:
		_act_instance.update(dt)
	elif _instance != null:
		_instance.update(dt)
	else:
		return
	render_now()


func is_act_active() -> bool:
	return _act_instance != null


func get_instance() -> PFFx.PFFxInstance:
	return _instance


func get_act_instance() -> PFAct.PFActInstance:
	return _act_instance


func get_fx_meta() -> Dictionary:
	return _fx.get_fx_meta() if _fx != null else {}


func get_frame_bounds() -> Dictionary:
	if _frame == null:
		return {"w": 128, "h": 128, "ox": -64, "oy": -64}
	return {"w": _frame.w, "h": _frame.h, "ox": _frame.ox, "oy": _frame.oy}


func _process(delta: float) -> void:
	if not playing or _instance == null:
		return
	var scaled_dt := delta * speed_scale
	if scaled_dt <= 0.0:
		return
	if _act_instance != null:
		_act_instance.update(scaled_dt)
		if not _act_instance.is_loop and _act_instance.done() and not _finished_emitted:
			_finished_emitted = true
			effect_finished.emit()
	else:
		_instance.update(scaled_dt)
		if not _instance.is_loop and _instance.done() and not _finished_emitted:
			_finished_emitted = true
			effect_finished.emit()

	var step := 1.0 / maxf(1.0, target_fps)
	_acc += delta
	if _acc >= step:
		_acc = fmod(_acc, step)
		render_now()


func render_now() -> void:
	if _instance == null or _frame == null:
		return
	_frame.clear()
	if _act_instance != null:
		_act_instance.draw(_frame, show_actor, show_target)
		var shk := _act_instance.get_shake()
		offset = _base_offset + Vector2(shk)
	else:
		_instance.draw(_frame)
		offset = _base_offset

	var bg_int := -1 if transparent_bg else PFColor.hex(bg_color)
	_image = _frame.update_image(_image, bg_int, light_strength)
	if _tex == null or _tex.get_width() != _image.get_width() or _tex.get_height() != _image.get_height():
		_tex = ImageTexture.create_from_image(_image)
		texture = _tex
	else:
		_tex.update(_image)


func export_spritesheet(save_path: String, cols: int = 8) -> Dictionary:
	if _fx == null:
		return {"ok": false, "error": "No effect loaded"}
	var meta := _fx.get_fx_meta()
	var use_act := act_mode and meta.has("act") and not (meta["act"] as Dictionary).is_empty()
	var bounds := _compute_frame_bounds(meta, use_act)
	var bw := int(bounds["w"])
	var bh := int(bounds["h"])
	var fps := float(meta.get("fps", 30))
	var dt := 1.0 / fps
	var opts := _build_opts()

	var temp_frame := PFFrame.new(bw, bh, int(bounds["ox"]), int(bounds["oy"]))
	var frame_count := 1
	var act_inst: PFAct.PFActInstance = null
	var fx_inst: PFFx.PFFxInstance = null
	if use_act:
		act_inst = PFAct.PFActInstance.new(_fx, opts)
		var total_dur := float(meta.get("duration", 1.0)) if act_inst.is_loop else (act_inst.span_to - act_inst.span_from)
		frame_count = maxi(1, roundi(total_dur * fps))
	else:
		fx_inst = PFFx.PFFxInstance.new(_fx, opts)
		frame_count = maxi(1, roundi(float(meta.get("duration", 1.0)) * fps))

	var grid_cols := mini(cols, frame_count)
	var grid_rows := ceili(float(frame_count) / float(grid_cols))
	var sheet := Image.create(grid_cols * bw, grid_rows * bh, false, Image.FORMAT_RGBA8)
	var cell_img: Image = null
	var bg_int := -1 if transparent_bg else PFColor.hex(bg_color)

	for i in frame_count:
		temp_frame.clear()
		if act_inst != null:
			act_inst.draw(temp_frame, show_actor, show_target)
		else:
			fx_inst.draw(temp_frame)
		cell_img = temp_frame.update_image(cell_img, bg_int, light_strength)
		var cx := (i % grid_cols) * bw
		var cy := int(i / grid_cols) * bh
		sheet.blit_rect(cell_img, Rect2i(0, 0, bw, bh), Vector2i(cx, cy))
		if act_inst != null:
			act_inst.update(dt)
		else:
			fx_inst.update(dt)

	var abs_path := ProjectSettings.globalize_path(save_path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var err := sheet.save_png(abs_path)
	return {
		"ok": err == OK,
		"path": abs_path,
		"frames": frame_count,
		"width": sheet.get_width(),
		"height": sheet.get_height(),
		"error": err,
	}
