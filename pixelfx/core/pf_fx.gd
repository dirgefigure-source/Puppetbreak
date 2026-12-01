class_name PFFx
extends RefCounted

const FADE_TIME := 0.3


class PFFxRunner extends RefCounted:
	func update(_dt: float, _opts: Dictionary) -> void:
		pass

	func draw(_p: PFPainter, _t: float, _opts: Dictionary) -> void:
		pass

	func draw_back(_p: PFPainter, _t: float, _opts: Dictionary) -> void:
		pass


class PFFxEffect extends RefCounted:
	func get_fx_meta() -> Dictionary:
		return {
			"id": "",
			"name": "Effect",
			"category": "misc",
			"desc": "",
			"size": Vector2i(128, 128),
			"origin": Vector2i(64, 64),
			"duration": 1.0,
			"loop": false,
			"fps": 30,
			"bg": "dark",
			"options": {},
		}

	func create_runner(_opts: Dictionary) -> PFFxRunner:
		return PFFxRunner.new()


class PFFxInstance extends RefCounted:
	var effect: PFFxEffect
	var meta: Dictionary
	var options: Dictionary
	var runner: PFFxRunner
	var t: float = 0.0
	var stop_at: float = INF
	var duration: float = 1.0
	var is_loop: bool = false

	func _init(fx: PFFxEffect, opts: Dictionary = {}) -> void:
		effect = fx
		meta = fx.get_fx_meta()
		options = PFFx.resolve_options(meta, opts)
		duration = float(meta.get("duration", 1.0))
		is_loop = bool(meta.get("loop", false))
		runner = fx.create_runner(options)

	func update(dt: float) -> void:
		t += dt
		var n := maxi(1, int(ceil(dt * 120.0 - 1e-9)))
		var sub_dt := dt / float(n)
		for _i in n:
			runner.update(sub_dt, options)

	func draw(frame: PFFrame, layer: String = "") -> void:
		var p := PFPainter.new(frame)
		p.place(
			float(options.get("x", 0.0)),
			float(options.get("y", 0.0)),
			bool(options.get("flip", false)),
			float(options.get("angle", 0.0))
		)
		p.fade = 1.0 if is_inf(stop_at) else PFMath.clamp01(1.0 - (t - stop_at) / FADE_TIME)
		p.light_k = float(options.get("light", 1.0))
		var tt := fposmod(t, duration) if is_loop else minf(t, duration)
		if layer != "front":
			p.layer = "back"
			runner.draw_back(p, tt, options)
		if layer != "back":
			p.layer = "front"
			runner.draw(p, tt, options)

	func stop() -> void:
		if is_inf(stop_at):
			stop_at = t

	func reset() -> void:
		t = 0.0
		stop_at = INF
		runner = effect.create_runner(options)

	func done() -> bool:
		return (t - stop_at >= FADE_TIME) or ((not is_loop) and t >= duration)


static func resolve_options(meta: Dictionary, o: Dictionary = {}) -> Dictionary:
	var base: Dictionary = meta.get("options", {}).duplicate(true)
	for k in o.keys():
		base[k] = o[k]
	var defaults: Dictionary = meta.get("options", {})
	for k in defaults.keys():
		var def_val: Variant = defaults[k]
		if o.has(k) and def_val is Array and o[k] is Array:
			var def_arr: Array = def_val
			var ov_arr: Array = o[k]
			if not def_arr.is_empty() and not ov_arr.is_empty() and ov_arr.size() != def_arr.size():
				var fitted := PFColor.fit(ov_arr, def_arr.size())
				var hex_arr := []
				for c in fitted:
					hex_arr.append(PFColor.to_hex(c))
				base[k] = hex_arr
	return base
