class_name PFFxRain
extends PFFx.PFFxEffect

const D := 8.0
const SLANT := -0.2
const UX := SLANT / sqrt(SLANT * SLANT + 1.0)
const UY := 1.0 / sqrt(SLANT * SLANT + 1.0)
const LAYERS := [
	{"n": 200, "m": [10, 13], "len": 2.0, "col": [2, 2, 3], "stop": [-80.0, -6.0]},
	{"n": 150, "m": [14, 17], "len": 4.0, "col": [2, 3, 4], "stop": [-45.0, -2.0]},
	{"n": 96, "m": [19, 23], "len": 7.0, "col": [3, 4, 5], "z": [0.0, 1.4], "size": [0.15, 0.4]},
	{"n": 42, "m": [25, 29], "len": 13.0, "col": [3, 5, 7], "z": [2.0, 6.5], "size": [0.6, 1.0], "near": true},
]


func get_fx_meta() -> Dictionary:
	return {
		"id": "weather/rain",
		"name": "Rain",
		"category": "weather",
		"desc": "Slanted rain at four depths: far drops fade into the dark, near ones glint and splash, drops ring the puddles and a low mist drifts over the wet floor.",
		"size": Vector2i(320, 180),
		"origin": Vector2i(160, 170),
		"duration": D,
		"loop": true,
		"fps": 30,
		"bg": "sky",
		"options": {
			"palette": ["#0e1322", "#1a2440", "#283a5e", "#3a5482", "#5674a8", "#84a6d6", "#c0dcf8", "#f2f8ff"],
			"density": 1.0,
			"seed": 4,
		},
	}


func create_runner(_opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new()


class Runner extends PFFx.PFFxRunner:
	func _pools(s_seed: int) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for i in 5:
			var x := -150.0 + float(i) * 66.0 + PFMath.rand3(s_seed, i, 61) * 30.0
			var w := 16.0 + PFMath.rand3(s_seed, i, 63) * 26.0
			out.append({"x0": x, "x1": x + w, "y": 3 + int(floor(PFMath.rand3(s_seed, i, 62) * 3.0))})
		return out

	func _pool_at(pools: Array[Dictionary], x: float, y: float) -> Dictionary:
		for pl in pools:
			if x >= float(pl["x0"]) + 2.0 and x <= float(pl["x1"]) - 2.0 and absf(y - float(pl["y"])) < 1.5:
				return pl
		return {}

	func _rings(p: PFPainter, x: float, pool: Dictionary, age: float, c: PackedInt32Array) -> void:
		var xi := roundi(x)
		var y := int(pool["y"])
		if age < 0.05:
			p.px(xi, y, c[7])
		for r in 2:
			var a := age - float(r) * 0.16
			var u := a / 0.5
			if u <= 0.0 or u >= 1.0:
				continue
			var w := roundi(1.0 + 7.0 * sqrt(u))
			var col := c[6] if (u < 0.4 and r == 0) else c[5]
			var d_max := 2 if u < 0.6 else 1
			for s: int in [-1, 1]:
				for d in d_max:
					var px_i: int = xi + s * (w - d)
					if float(px_i) > float(pool["x0"]) and float(px_i) < float(pool["x1"]):
						p.px(px_i, y, col)

	func _layer(p: PFPainter, t: float, s_seed: int, c: PackedInt32Array, pools: Array[Dictionary], l_idx: int, density: float) -> void:
		var ly: Dictionary = LAYERS[l_idx]
		var sd := s_seed * 11 + l_idx
		var col_idx: Array = ly["col"]
		var c0 := c[int(col_idx[0])]
		var c1 := c[int(col_idx[1])]
		var c2 := c[int(col_idx[2])]
		var length := float(ly["len"])
		var n := roundi(float(ly["n"]) * density)
		var g_field := PFWeatherLib.field(s_seed + 21, 256, 128, [4, 8, 16])
		var sweep := (256.0 * t) / D
		var has_z := ly.has("z")
		var is_near := bool(ly.get("near", false))
		var m_arr: Array = ly["m"]

		PFWeatherLib.trips(t, D, n, sd, int(m_arr[0]), int(m_arr[1]), func(u: float, k: int, m: int, i: int) -> void:
			var j := PFMath.wrap_i(k, m)
			if l_idx < 2 and PFMath.rand4(sd, i, j, 7) > 0.35 + 1.3 * (PFWeatherLib.sample(g_field, (-166.0 + PFMath.rand4(sd, i, j, 2) * 332.0) * 0.8 + sweep, 9.0 + float(l_idx * 40)) - 0.32):
				return
			var end_range: Array = ly["z"] if has_z else ly["stop"]
			var end_y := float(end_range[0]) + PFMath.rand4(sd, i, j, 1) * (float(end_range[1]) - float(end_range[0]))
			var y0 := -172.0 - length
			var y := y0 + (end_y - y0) * u
			var x := -166.0 + PFMath.rand4(sd, i, j, 2) * 332.0 - (end_y - y) * SLANT
			var a := 1.0 if has_z else minf(1.0, (1.0 - u) * 5.0)
			if length <= 2.0:
				p.dot(x, y, c2, a)
				p.dot(x - UX, y - UY, c1, a * 0.8)
			else:
				p.line(x - UX * length, y - UY * length, x - UX * length * 0.45, y - UY * length * 0.45, c0, func(v: float) -> float: return a * (0.35 + 0.65 * v))
				p.line(x - UX * length * 0.45, y - UY * length * 0.45, x - UX, y - UY, c1, a)
				p.dot(x, y, c2, a)
			if is_near:
				p.glow(x, y - 2.0, 4.0, c[5], 0.12)
			if not has_z:
				return
			var dur := D / float(m)
			var z_arr: Array = ly["z"]
			var sz_arr: Array = ly["size"]
			for back in range(1, 4):
				var age := u * dur + float(back - 1) * dur
				if age > 0.7:
					break
				var jp := PFMath.wrap_i(k - back, m)
				var z := float(z_arr[0]) + PFMath.rand4(sd, i, jp, 1) * (float(z_arr[1]) - float(z_arr[0]))
				var xp := -166.0 + PFMath.rand4(sd, i, jp, 2) * 332.0
				if PFMath.rand4(sd, i, jp, 5) > (1.0 if is_near else 0.7):
					continue
				var sz := float(sz_arr[0]) + ((z - float(z_arr[0])) / (float(z_arr[1]) - float(z_arr[0]))) * (float(sz_arr[1]) - float(sz_arr[0]))
				var pool := _pool_at(pools, xp, z) if is_near else {}
				if not pool.is_empty():
					_rings(p, xp, pool, age, c)
				elif PFWeatherLib.crown(p, xp, z, age, sz, c[6], c[4], PFColor.WHITE, PFMath.rand4(sd, i, jp, 4)) and is_near and age < 0.1:
					p.glow(xp, z - 1.0, 5.0, c[5], 0.3 * (1.0 - age / 0.1))
		)

	func _floor(p: PFPainter, t: float, c: PackedInt32Array, pools: Array[Dictionary]) -> void:
		for yi in range(0, 10):
			var y := float(yi) + 0.5
			for xi in range(-160, 160):
				var x := float(xi) + 0.5
				if y < 1.0:
					p.blend(x, y, c[4], 1.0)
					p.light_px(x, y, c[5], 0.08)
					continue
				if y < 2.0:
					p.blend(x, y, c[1], 1.0)
					continue
				var in_pool := false
				for pl in pools:
					if x >= float(pl["x0"]) and x < float(pl["x1"]) and yi == int(pl["y"]):
						var edge := x < float(pl["x0"]) + 2.0 or x >= float(pl["x1"]) - 2.0
						p.px(xi, yi, c[3] if edge else c[4])
						p.light_px(x, y, c[5], 0.06)
						in_pool = true
						break
				if not in_pool:
					p.blend(x, y, c[0], 0.55)
		for i in pools.size():
			var pl := pools[i]
			var gx := roundf(float(pl["x0"]) + 3.0 + (float(pl["x1"]) - float(pl["x0"]) - 6.0) * (0.5 + 0.5 * sin((TAU * t) / D + float(i) * 1.9)))
			p.px(gx, float(pl["y"]), c[6])
			p.glow(gx, float(pl["y"]), 4.0, c[5], 0.2)

	func _mist(p: PFPainter, t: float, s_seed: int, c: PackedInt32Array) -> void:
		var m_field := PFWeatherLib.field(s_seed + 9, 256, 128, [4, 8, 16, 32])
		var dr := (256.0 * t) / D
		var crest := PFColor.mix_col(c[4], c[5], 0.5)
		for yi in range(-20, 10):
			var y := float(yi) + 0.5
			var prof := PFMath.smooth(-22.0, -4.0, y) * (1.0 - PFMath.smooth(7.0, 10.0, y))
			if prof < 0.1:
				continue
			for xi in range(-160, 160):
				var x := float(xi) + 0.5
				var d := prof * (0.62 + (PFWeatherLib.sample(m_field, x * 0.45 + dr, y * 4.0 + 30.0) - 0.5) * 2.0)
				if d < 0.28:
					continue
				var th := PFPainter.bayer_at(xi, yi) * 0.06
				var d_up := PFMath.smooth(-22.0, -4.0, y - 1.0) * (1.0 - PFMath.smooth(7.0, 10.0, y - 1.0)) * (0.62 + (PFWeatherLib.sample(m_field, x * 0.45 + dr, (y - 1.0) * 4.0 + 30.0) - 0.5) * 2.0)
				if d > 0.46 + th and d_up < 0.43:
					p.blend(x, y, crest, 0.5)
				else:
					p.blend(x, y, c[4] if d > 0.58 + th else c[3], PFMath.clamp01((d - 0.28) * 1.6) * 0.5)
				p.light_px(x, y, c[4], (d - 0.3) * 0.1)

	func draw_back(p: PFPainter, t: float, o: Dictionary) -> void:
		var tt := roundf(t * 30000.0) / 30000.0
		var s_seed := int(o["seed"])
		var c := PFColor.fit(o["palette"], 8)
		var pools := _pools(s_seed)
		var haze := PFColor.mix_col(c[0], c[1], 0.6)
		for yi in range(-170, 0):
			var y := float(yi) + 0.5
			var a := 0.3 + 0.26 * PFMath.smooth(-170.0, 0.0, y)
			for xi in range(-160, 160):
				p.blend(float(xi) + 0.5, y, haze, a)
		_floor(p, tt, c, pools)
		for l_idx in 3:
			_layer(p, tt, s_seed, c, pools, l_idx, float(o["density"]))
		_mist(p, tt, s_seed, c)

	func draw(p: PFPainter, t: float, o: Dictionary) -> void:
		var tt := roundf(t * 30000.0) / 30000.0
		var s_seed := int(o["seed"])
		var c := PFColor.fit(o["palette"], 8)
		var pools := _pools(s_seed)
		_layer(p, tt, s_seed, c, pools, 3, float(o["density"]))
