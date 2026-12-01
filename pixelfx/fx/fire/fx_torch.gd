class_name PFFxTorch
extends PFFx.PFFxEffect

const D := 2.0
const BASE := -16.0
const TONGUES := [
	[-1.9, -1.0, 0.74, 2.0, 1],
	[2.1, -1.0, 0.7, 2.0, 1],
	[-3.4, 0.5, 0.42, 1.6, 0],
	[3.6, 0.5, 0.46, 1.6, 0],
	[0.0, 0.0, 1.0, 2.9, 0],
]


func get_fx_meta() -> Dictionary:
	return {
		"id": "fire/torch",
		"name": "Torch",
		"category": "fire",
		"desc": "A wall torch on an iron bracket: a licking flame leaping off a pitch-soaked wrap, licks and puffs torn off its tips, smoke, embers, a flickering light on the wall.",
		"size": Vector2i(72, 120),
		"origin": Vector2i(36, 94),
		"duration": D,
		"loop": true,
		"fps": 30,
		"bg": "dark",
		"options": {
			"palette": ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
			"wood": ["#0e080a", "#24130f", "#3b2216", "#5a3520", "#8a5a34", "#b9884f"],
			"iron": ["#0d0b12", "#1e1b26", "#363242", "#5b5566", "#8a8396"],
			"seed": 4,
		},
	}


func create_runner(_opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new()


class Runner extends PFFx.PFFxRunner:
	func _plate(p: PFPainter, i_ramp: PackedInt32Array, h_ramp: PackedInt32Array, fl: float) -> void:
		p.shade(-5.5, -5.5, 5.5, 11.5, func(x: float, y: float, _out: Dictionary) -> Variant:
			if x < -5.0 or x > 5.0 or y < -5.0 or y > 11.0:
				return i_ramp[0]
			var rv := absf(x) < 0.6 and (absf(y + 3.5) < 0.6 or absf(y - 9.5) < 0.6)
			if rv:
				return PFColor.mix_col(i_ramp[4], h_ramp[3], 0.35 * fl)
			if y < -4.0 or x < -4.0:
				return PFColor.mix_col(i_ramp[3], h_ramp[4], 0.3 * fl)
			if y > 10.0 or x > 4.0:
				return i_ramp[1]
			return i_ramp[2] if y < 2.0 else i_ramp[1]
		)

	func _handle(p: PFPainter, w_ramp: PackedInt32Array) -> void:
		p.shade(-3.0, -12.0, 3.0, 15.0, func(x: float, y: float, _out: Dictionary) -> Variant:
			var half := 1.3 + PFMath.clamp01((14.0 - y) / 26.0) * 0.9
			if absf(x) > half + 0.5 or y > 14.5:
				return 0
			if absf(x) > half - 0.5 or y > 13.5:
				return w_ramp[0]
			var g := PFMath.rand3(int(floor(y / 3.0)), roundi(x), 9)
			return (w_ramp[2] if g < 0.3 else w_ramp[4]) if x < -0.3 else (w_ramp[1] if g < 0.4 else w_ramp[2])
		)

	func _ring(p: PFPainter, i_ramp: PackedInt32Array, h_ramp: PackedInt32Array, fl: float) -> void:
		p.rect(-3.0, -2.0, 7.0, 4.0, i_ramp[0])
		p.rect(-2.0, -1.0, 5.0, 1.0, PFColor.mix_col(i_ramp[4], h_ramp[3], 0.3 * fl))
		p.rect(-2.0, 0.0, 5.0, 1.0, i_ramp[2])

	func _wrap(p: PFPainter, w_ramp: PackedInt32Array, i_ramp: PackedInt32Array, h_ramp: PackedInt32Array, t: float) -> void:
		p.shade(-6.0, BASE - 2.0, 6.0, -9.0, func(x: float, y: float, out: Dictionary) -> Variant:
			var v := (y - (BASE - 1.5)) / 7.5
			var half := 4.6 - v * 1.9
			if absf(x) > half + 0.5 or y < BASE - 1.5 or y > -9.5:
				return 0
			if absf(x) > half - 0.5 or y > -10.5:
				return w_ramp[0]
			var cord := PFMath.wrap_i(int(floor(y - x * 0.6 + 40.0)), 3) == 0
			var h := PFMath.rand3(int(floor(x)), int(floor(y)), 31)
			if v < 0.45:
				if h < 0.42:
					var g := 0.5 + 0.5 * sin((t / D) * PI * 4.0 + h * 40.0)
					out["k"] = 0.3 * g
					return h_ramp[2] if g > 0.66 else (h_ramp[4] if g > 0.33 else h_ramp[5])
				return w_ramp[0] if h < 0.75 else w_ramp[1]
			if cord:
				return i_ramp[2]
			return w_ramp[3] if x < -1.0 else (w_ramp[2] if x < 1.5 else w_ramp[1])
		)

	func draw(p: PFPainter, t: float, o: Dictionary) -> void:
		var f_ramp := PFColor.fit(o["palette"], 9)
		var h_ramp := PFFireLib.hot_first(f_ramp)
		var w_ramp := PFColor.fit(o["wood"], 6)
		var i_ramp := PFColor.fit(o["iron"], 5)
		var s_seed := int(o["seed"])
		var fl0 := 0.74 + 0.16 * PFFireLib.noise_val(t, D, 7.3, s_seed + 1) + 0.1 * PFFireLib.noise_val(t, D, 19.0, s_seed + 2)
		_plate(p, i_ramp, h_ramp, fl0)
		_handle(p, w_ramp)
		_ring(p, i_ramp, h_ramp, fl0)
		PFFireLib.burn(p, t, TONGUES, {
			"H": h_ramp, "D": D, "S": s_seed, "x": 0.0, "y": BASE, "height": 20.0, "lean": 0.12, "spread": 4.0,
			"puffs": 10.0, "licks": 5.0, "smoke": 7.0, "smokeSize": 2.3, "smokeLife": [1.3, 2.1],
			"embers": 7.0, "glowR": 48.0, "glow": 1.25, "wind": 2.0,
			"mid": func(_fl: float) -> void: _wrap(p, w_ramp, i_ramp, h_ramp, t),
		})
