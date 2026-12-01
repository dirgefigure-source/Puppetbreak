class_name FxBurst
extends RefCounted

static var _rng := RandomNumberGenerator.new()


static func spawn(parent: Node, effect_id: String, world_pos: Vector2, opts: Dictionary = {}) -> Node2D:
	if parent == null:
		return null

	var key := PixelBaker.resolve_fx_key(effect_id, opts)
	if not key.is_empty():
		var entry := PixelBaker.get_fx_entry(key)
		if not entry.is_empty():
			var anim := AnimatedSprite2D.new()
			var flip := bool(opts.get("flip", false))
			var w := int(entry["w"])
			var ox := int(entry["ox"])
			var oy := int(entry["oy"])
			anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			anim.centered = false
			anim.flip_h = flip
			anim.offset = Vector2(float(ox - w) if flip else float(-ox), float(-oy))
			anim.sprite_frames = entry["frames"] as SpriteFrames
			anim.speed_scale = float(opts.get("speed", 1.15))
			anim.position = Vector2(roundf(world_pos.x), roundf(world_pos.y))
			anim.rotation_degrees = float(opts.get("rot_deg", 0.0))
			anim.scale = Vector2(float(opts.get("scale", 1.0)), float(opts.get("scale", 1.0)))
			anim.z_index = int(opts.get("z_index", 15))
			if not bool(entry.get("loop", false)):
				anim.animation_finished.connect(anim.queue_free, CONNECT_ONE_SHOT)
			parent.add_child(anim)
			anim.play("play")
			var max_life := float(opts.get("max_life", 2.0))
			var life_timer := Timer.new()
			life_timer.one_shot = true
			life_timer.wait_time = max_life
			life_timer.autostart = true
			life_timer.timeout.connect(anim.queue_free)
			anim.add_child(life_timer)
			return anim

	# Fallback to live PixelFxPlayer only for unbaked custom effect IDs
	var fx := PixelFxPlayer.new()
	fx.act_mode = false
	fx.show_actor = false
	fx.show_target = false
	fx.transparent_bg = true
	fx.effect_id = effect_id
	fx.flip_fx = bool(opts.get("flip", false))
	fx.angle_deg = float(opts.get("angle_deg", 0.0))
	fx.palette_preset = str(opts.get("palette", ""))
	fx.speed_scale = float(opts.get("speed", 1.15))
	fx.target_fps = float(opts.get("fps", 30.0))
	fx.light_strength = float(opts.get("light", 1.25))
	var seed_val := int(opts.get("seed", -1))
	if seed_val < 0:
		_rng.randomize()
		seed_val = _rng.randi_range(1, 9999)
	fx.seed_override = seed_val
	fx.position = Vector2(roundf(world_pos.x), roundf(world_pos.y))
	fx.scale = Vector2(float(opts.get("scale", 1.0)), float(opts.get("scale", 1.0)))
	fx.z_index = int(opts.get("z_index", 15))
	fx.playing = true
	fx.effect_finished.connect(func() -> void:
		if is_instance_valid(fx):
			fx.queue_free()
	, CONNECT_ONE_SHOT)
	parent.add_child(fx)
	var life_timer_fx := Timer.new()
	life_timer_fx.one_shot = true
	life_timer_fx.wait_time = float(opts.get("max_life", 1.5))
	life_timer_fx.autostart = true
	life_timer_fx.timeout.connect(fx.queue_free)
	fx.add_child(life_timer_fx)
	return fx
