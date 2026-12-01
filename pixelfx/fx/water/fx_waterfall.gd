class_name PFFxWaterfall
extends PFFx.PFFxEffect

const D := 2.0
const SY := 0.2
const G := 760.0
const POOL_RX := 56
const POOL_RY := 11


func get_fx_meta() -> Dictionary:
	return {
		"id": "water/waterfall",
		"name": "Waterfall",
		"category": "water",
		"desc": "A river pours from a notch in a rock outcrop: a white curl, a deep sheet that splits into strands, churning foam, spray, drifting mist and rings on a dark pool.",
		"size": Vector2i(144, 136),
		"origin": Vector2i(72, 118),
		"duration": D,
		"loop": true,
		"fps": 30,
		"bg": "ground",
		"options": {
			"palette": PFWaterLib.WATER.duplicate(),
			"height": 92.0,
			"width": 13.0,
			"ledge": true,
			"seed": 5,
		},
	}


func create_runner(_opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new()


class Runner extends PFFx.PFFxRunner:
	var _rocks_cache: Dictionary = {}

	func _half_w(w: float, d: float, h: float) -> float:
		return w + 3.2 * pow(PFMath.clamp01(d / h), 1.6)

	func _rock_map(lumps: Array, x0: int, y0: int, w: int, hgt: int, lx: float, ly: float, lz: float, s_seed: int) -> Dictionary:
		var id := PackedInt32Array()
		var lit := PackedFloat32Array()
		id.resize(w * hgt)
		lit.resize(w * hgt)
		for j in hgt:
			for i in w:
				var x := float(x0 + i) + 0.5
				var y := float(y0 + j) + 0.5
				var best := -1
				var z := -1e9
				var l := 0.0
				for k in lumps.size():
					var lp: Array = lumps[k]
					var nx := (x - float(lp[0])) / float(lp[2])
					var ny := (y - float(lp[1])) / float(lp[3])
					var r2 := nx * nx + ny * ny
					if r2 >= 1.0:
						continue
					var nz := sqrt(1.0 - r2)
					var depth := nz * float(lp[3]) + (-6.0 if k == 5 else (-3.0 if k == 2 else (-1.0 if k > 2 else 0.0)))
					if depth > z:
						z = depth
						best = k
						l = nx * lx + ny * ly + nz * lz
				id[j * w + i] = best
				lit[j * w + i] = l + 0.2 * PFMath.tile_noise(x * 0.32, y * 0.32, 0, 0, s_seed + 70)
		return {"id": id, "lit": lit}

	func _outcrop(p: PFPainter, c: PackedInt32Array, ph: float, h: float, w: float, s_seed: int) -> void:
		var st := PFWaterLib.rock_ramp()
		var lumps := [
			[-w - 11.0, -h - 4.0, 13.0, 10.0],
			[w + 8.0, -h - 2.0, 9.0, 7.5],
			[0.0, -h + 3.5, w + 3.0, 4.2],
			[-w - 21.0, -h + 4.0, 7.0, 5.5],
			[w + 15.0, -h + 4.5, 5.0, 4.0],
			[-2.0, -h - 5.0, w + 7.0, 6.5],
		]
		var x0 := int(round(-w - 29.0))
		var x1 := int(round(w + 21.0))
		var y0 := int(round(-h - 15.0))
		var y1 := int(round(-h + 10.0))
		var rw := x1 - x0 + 1
		var rh := y1 - y0 + 1
		var key := "%d|%d|%d" % [int(w), int(h), s_seed]
		if not _rocks_cache.has(key):
			_rocks_cache[key] = _rock_map(lumps, x0, y0, rw, rh, -0.55, -0.72, 0.42, s_seed)
		var rmap: Dictionary = _rocks_cache[key]
		var id: PackedInt32Array = rmap["id"]
		var lit: PackedFloat32Array = rmap["lit"]

		p.each(-w - 26.0, -h, w + 18.0, -h + 20.0, func(x: float, y: float, sx: int, sy: int) -> void:
			var k := 1.0 - sqrt(((x + 4.0) / (w + 22.0)) * ((x + 4.0) / (w + 22.0)) + ((y + h) / 20.0) * ((y + h) / 20.0))
			if k > 0.0:
				p.blend_px(sx, sy, st[0], 0.4 * minf(1.0, k * 3.0))
		)

		var at_fn := func(ii: int, jj: int) -> int:
			if ii < 0 or jj < 0 or ii >= rw or jj >= rh:
				return -1
			return id[jj * rw + ii]

		for j in rh:
			for i in rw:
				var k := id[j * rw + i]
				var x := x0 + i
				var y := y0 + j
				if (k == 2 or k == 5 or k < 0) and float(y) >= -h - 5.0 and float(y) < -h + 1.0 and absf(float(x) + 0.5) < w + 1.5:
					continue
				if k < 0:
					if int(at_fn.call(i - 1, j)) >= 0 or int(at_fn.call(i + 1, j)) >= 0 or int(at_fn.call(i, j - 1)) >= 0 or int(at_fn.call(i, j + 1)) >= 0:
						p.px(x, y, st[0])
					continue
				var r_n := int(at_fn.call(i + 1, j))
				var b_n := int(at_fn.call(i, j + 1))
				if (r_n >= 0 and r_n != k and r_n < k) or (b_n >= 0 and b_n != k):
					p.px(x, y, st[1])
					continue
				var l := lit[j * rw + i]
				var wet := absf(float(x) + 0.5) < w + 6.0 and float(y) > -h - 9.0
				var col := st[5 if l > 0.9 else (4 if l > 0.64 else (3 if l > 0.3 else (2 if l > -0.05 else 1)))]
				if k == 5:
					col = st[3 if l > 0.7 else (2 if l > 0.2 else 1)]
				if int(at_fn.call(i, j - 1)) < 0 and l > 0.25:
					col = st[5]
				if wet:
					col = st[4 if l > 0.9 else (3 if l > 0.64 else (2 if l > 0.3 else 1))]
					if l > 0.3 and PFMath.tile_noise(float(x) * 0.9, float(y) * 0.6 - ph * 8.0, 0, 8, s_seed + 71) > 0.42:
						col = c[6] if l > 0.6 else c[4]
				p.px(x, y, col)

		for q in 3:
			var lp: Array = lumps[q % 2]
			var cx := int(floor(float(lp[0]) + (-0.5 if q == 2 else 0.15) * float(lp[2])))
			var cy := int(floor(float(lp[1]) + float(lp[3]) * (0.1 if q == 2 else -0.25)))
			var length := 3 + int(floor(PFMath.rand3(q, s_seed + 74, 0) * 4.0))
			var dx := 1 if PFMath.rand3(q, s_seed + 75, 0) < 0.5 else -1
			for n in range(0, length + 1):
				var x := cx + roundi(float(n) * 0.6) * dx
				var y := cy + n
				var ii := x - x0
				var jj := y - y0
				if int(at_fn.call(ii, jj)) < 0 or int(at_fn.call(ii, jj)) > 1 or int(at_fn.call(ii, jj + 1)) < 0:
					break
				p.px(x, y, st[1] if n == length else st[0])
				if n == 0:
					p.px(x - dx, y - 1, st[4])

		for sx_f in [-w - 3.0, w + 3.0]:
			for y in range(int(round(-h - 2.0)), int(round(-h + 7.0))):
				var g := fposmod(float(y) * 0.35 - ph * 6.0, 1.0)
				if int(at_fn.call(int(floor(sx_f)) - x0, y - y0)) >= 0:
					p.px(sx_f, y, c[6] if g < 0.3 else c[3])

	func _river(p: PFPainter, c: PackedInt32Array, ph: float, h: float, w: float, s_seed: int) -> void:
		var top := -h - 6.0
		p.shade(-w - 3.0, top, w + 3.0, -h, func(x: float, y: float, out: Dictionary) -> void:
			var back := top + 1.5 + PFMath.tile_noise(x * 0.3, 4.0, 0, 0, s_seed + 62) * 1.5
			var v := (y - back) / (-h - back)
			var hw := w + 2.0 - (1.0 - v) * 3.0
			if y < back or absf(x) > hw:
				return
			var n := PFMath.tile_noise(x * 0.32, (y - top) * 0.7 - ph * 8.0, 0, 8, s_seed + 3)
			out["c"] = c[6] if n > 0.66 else (c[5] if n > 0.4 else (c[3] if v < 0.5 else c[4]))
		)

	func _curl(p: PFPainter, c: PackedInt32Array, ph: float, h: float, w: float, s_seed: int) -> void:
		for x in range(int(round(-w)), int(round(w)) + 1):
			var g := PFMath.tile_noise(float(x) * 0.45, ph * 4.0, 0, 4, s_seed + 4)
			p.px(x, -h - 1.0, c[4])
			p.px(x, -h, PFColor.WHITE)
			p.px(x, -h + 1.0, c[6] if g > 0.2 else c[5])
		p.glow_line(-w, -h, w, -h, 6.0, c[6], 0.18)
		p.glow(0.0, -h, 34.0, c[5], 0.2)
		PFSim.cycle(ph * D, D, 4, s_seed + 5, 0.36, func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var k := sin((PI * age) / life)
			var x := r.range_f(-w, w)
			if k > 0.5:
				for off in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					p.px(x + float(off[0]), -h + float(off[1]), c[6])
			p.glow(x, -h, 6.0, c[5], 0.4 * k)
		)

	func _sheet(p: PFPainter, c: PackedInt32Array, ph: float, h: float, w: float, s_seed: int) -> void:
		var y_start := int(round(-h + 2.0))
		for y in range(y_start, 0):
			var d := float(y) + 0.5 + h
			var v := d / h
			var s := sqrt(d + 3.0)
			var hw0 := _half_w(w, d, h)
			var split := PFMath.smooth(0.56, 0.95, v)
			var glass := 1.0 - PFMath.smooth(4.0, 24.0, d)
			var wl := PFMath.tile_noise(2.0, s * 1.4 - ph * 12.0, 0, 12, s_seed + 2) * (0.4 + 1.8 * v)
			var wr := PFMath.tile_noise(11.0, s * 1.4 - ph * 12.0, 0, 12, s_seed + 2) * (0.4 + 1.8 * v)
			var fan := PFMath.tile_noise(3.0, s * 0.8 - ph * 4.0, 0, 4, s_seed + 61) * 1.6 if split > 0.0 else 0.0
			var sd := s * 1.5 - ph * 20.0
			var sb := s * 0.45 - ph * 6.0
			for xi in range(int(round(-w - 8.0)), int(round(w + 8.0)) + 1):
				var x := float(xi) + 0.5
				var hw := hw0 + (wl if x < 0.0 else wr)
				var ax := absf(x)
				if ax > hw:
					continue
				var e := ax / hw
				var edge := false
				if split > 0.0:
					var f := fposmod((x / (1.0 + 0.22 * split) + fan + 64.0) / 5.4, 1.0)
					if f > 1.0 - 0.46 * split:
						continue
					edge = f < 0.2
				var dash := PFMath.tile_noise(float(xi) * 1.618 + 0.31, sd, 0, 20, s_seed)
				if PFMath.rand2(xi, s_seed + 60) < 0.48 and e < 0.86 and not edge:
					p.blend(x, float(y) + 0.5, c[4] if dash > 0.45 else (c[3] if glass > 0.5 else c[2]), 0.7 if dash > 0.45 else 0.42 + 0.15 * v)
					continue
				var broad := PFMath.tile_noise(floor((x + 40.0) / 3.0) * 2.7, sb, 0, 6, s_seed + 1)
				var b := -0.34 + 0.46 * v + 0.3 * broad - glass * 0.5 + 0.35 * PFMath.smooth(0.7, 1.0, e) * (1.0 if x < 0.0 else 0.3) - (0.12 * e if x > 0.0 else 0.0) + (0.3 if edge else 0.0)
				if dash > 0.2 - 0.22 * v:
					b += 0.36 + 0.7 * (dash - 0.2)
				if b > -0.2:
					p.px(xi, y, PFColor.WHITE if b > 0.62 else (c[6] if b > 0.34 else (c[5] if b > 0.08 else c[4])))
				else:
					p.blend(x, float(y) + 0.5, c[3], 0.8)

		PFSim.cycle(ph * D, D, 16, s_seed + 30, 0.4, func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var side := float(r.sign_val())
			var d0 := r.range_f(14.0, h * 0.7)
			var d := d0 + 50.0 * age + 260.0 * age * age
			var k := age / life
			if d > h - 6.0:
				return
			var x := side * (_half_w(w, d, h) + 1.5 + age * r.range_f(6.0, 16.0))
			var y := -h + d
			var length := 2.0 + 6.0 * k
			p.line(x, y - length, x, y, func(u: float) -> int: return c[6] if u > 0.7 else c[4], 1.0 - k * 0.5)
		)

	func _pool(p: PFPainter, c: PackedInt32Array, ph: float, w: float, s_seed: int) -> void:
		var cy := 2.0
		var t_ang := ph * TAU
		var cols: Array[Vector2] = []
		for xi in range(-POOL_RX, POOL_RX):
			var x := float(xi) + 0.5
			cols.append(Vector2(sin(x * 0.11 - t_ang * 2.0), sin(t_ang + x * 0.05) * 1.4 + x * 0.13))
		for yi in range(int(floor(cy - float(POOL_RY))), int(cy) + POOL_RY):
			var y := float(yi) + 0.5
			var dy := (y - cy) / float(POOL_RY)
			var sy_v := sin(y * 0.5 + t_ang)
			for xi in range(-POOL_RX, POOL_RX):
				var x := float(xi) + 0.5
				var dx := x / float(POOL_RX)
				var d := dx * dx + dy * dy
				if d > 1.0:
					continue
				p.blend(x, y, c[2] if d < 0.12 else c[1], 0.62 * minf(1.0, (1.0 - d) * 4.0))
				var cv := cols[xi + POOL_RX]
				var u := x * 0.2 + 1.8 * sy_v
				var wv := y * 0.55 + 1.8 * cv.x
				var f := (maxf(0.0, 1.0 - absf(sin(u) + sin(wv)) * 2.6) + 0.6 * maxf(0.0, 1.0 - absf(sin(cv.y + y * 0.3)) * 3.0)) * (1.0 - d)
				if f > 0.5:
					p.light_px(x, y, c[5], 0.18 * f)

		for i in 7:
			var a := PI * (1.12 + 0.76 * ((float(i) + 0.5) / 7.0))
			var x := cos(a) * float(POOL_RX) * 0.96
			var y := cy + sin(a) * float(POOL_RY) * 0.96
			var g := sin(ph * TAU * 2.0 + float(i) * 2.4)
			if g > 0.2:
				p.px(x, y, c[6] if g > 0.8 else c[4])

		p.shade(-w - 3.0, 3.0, w + 3.0, 10.0, func(x: float, y: float, out: Dictionary) -> void:
			var n := PFMath.tile_noise(x * 0.9, (y - 3.0) * 0.35 + ph * 6.0, 0, 6, s_seed + 6)
			var k := 1.0 - (y - 3.0) / 7.0
			if absf(x) > w + 2.0 - (y - 3.0) * 0.4 or n < 0.25 + (1.0 - k) * 0.4:
				return
			out["c"] = c[6] if (n > 0.6 and k > 0.6) else c[5]
		)

	func _foam(p: PFPainter, c: PackedInt32Array, t: float, ph: float, w: float, s_seed: int) -> void:
		var r_max := w + 10.0
		p.shade(-r_max, -13.0, r_max, 3.0, func(x: float, y: float, out: Dictionary) -> void:
			var ax := absf(x)
			var lump := PFMath.tile_noise(x * 0.22, ph * 6.0, 0, 6, s_seed + 7) * 3.0 + PFMath.tile_noise(x * 0.55 + 9.0, ph * 12.0, 0, 12, s_seed + 8) * 1.5
			var top := -8.0 + lump + pow(ax / r_max, 2.0) * 7.0
			if ax > r_max - maxf(0.0, -y - 1.0) * 0.6 or y < top:
				return
			var n := PFMath.tile_noise(x * 0.5, (y - top) * 0.5 - ph * 10.0, 0, 10, s_seed + 9)
			var boil := PFMath.tile_noise(x * 0.42 + 3.0, y * 0.42 - ph * 8.0, 0, 8, s_seed + 12)
			var u := y - top
			if y > 1.0:
				out["c"] = c[5] if n > 0.0 else c[4]
			elif u < 1.2:
				out["c"] = PFColor.WHITE
			elif boil < -0.3:
				out["c"] = c[4] if u > 4.0 else c[5]
			elif boil < -0.05:
				out["c"] = c[6]
			else:
				out["c"] = PFColor.WHITE if n > -0.2 else c[6]
		)

		PFSim.cycle(t, D, 30, s_seed + 10, 0.7, func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var k := age / life
			var side := float(r.sign_val())
			var x0 := r.range_f(-w, w) * 0.9
			var sp := r.range_f(2.0, 8.0)
			var up := r.range_f(2.0, 8.0)
			var x := x0 + side * PFMath.ease_out_cubic(k) * sp
			var y := -r.range_f(2.0, 5.0) - PFMath.ease_out_cubic(k) * up
			var rad := r.range_f(1.4, 3.0) * pow(sin(PI * k), 0.7)
			if rad > 0.6:
				PFWaterLib.billow(p, x, y, rad, c)
		)

		PFSim.cycle(t, D, 18, s_seed + 11, 1.0, func(age: float, _life: float, r: PFMath.PFRng, _i: int) -> void:
			var side := float(r.sign_val())
			var x0 := side * r.range_f(2.0, w + 4.0)
			var vx := side * r.range_f(12.0, 60.0)
			var vy := -r.range_f(70.0, 150.0)
			var z := r.range_f(-3.0, 9.0)
			var s := 2 if r.next() < 0.3 else 1
			var land := z * SY
			var tl := (-vy + sqrt(vy * vy + 2.0 * G * (land + 5.0))) / G
			if age < tl:
				PFWaterLib.bead(p, x0 + vx * age, -5.0 + vy * age + 0.5 * G * age * age, vx, vy + G * age, s, c)
			elif age < tl + 0.35:
				PFWaterLib.ring(p, x0 + vx * tl, land, 1.0 + (age - tl) * 12.0, SY, 1.0 - (age - tl) / 0.35, c, {"n": 1})
		)

	func _mist(p: PFPainter, c: PackedInt32Array, t: float, s_seed: int, n_cnt: int, salt: int) -> void:
		PFSim.cycle(t, D, n_cnt, s_seed + salt, func(g: PFMath.PFRng) -> float: return g.range_f(1.8, 2.8), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var k := age / life
			var side := float(r.sign_val())
			var dr := PFMath.ease_out_cubic(k)
			var x := side * (r.range_f(3.0, 12.0) + dr * r.range_f(24.0, 48.0))
			var y := -r.range_f(2.0, 7.0) - k * r.range_f(3.0, 12.0)
			var rad := r.range_f(4.0, 6.0) + k * r.range_f(5.0, 9.0)
			var a := r.range_f(0.2, 0.3) * minf(1.0, k / 0.12) * pow(1.0 - k, 1.7)
			p.disc(x, y, rad, c[6], func(d: float, _ang: float) -> float: return a * (1.0 - d * d))
			if a > 0.05:
				p.glow(x, y, rad * 1.2, c[4], 0.35 * a)
		)

	func draw_back(p: PFPainter, t: float, o: Dictionary) -> void:
		var c := PFColor.fit(o["palette"], 8)
		var ph := t / D
		var w := float(o["width"])
		var s_seed := int(o["seed"])
		_pool(p, c, ph, w, s_seed)
		for i in 3:
			var f := fposmod(ph + float(i) / 3.0, 1.0)
			PFWaterLib.ring(p, 0.0, 1.0, w + 6.0 + f * 38.0, SY, 0.95 * pow(1.0 - f, 1.5), c, {"n": 1, "half": -1, "seed": i + 1})
		_mist(p, c, t, s_seed, 7, 20)

	func draw(p: PFPainter, t: float, o: Dictionary) -> void:
		var c := PFColor.fit(o["palette"], 8)
		var ph := t / D
		var h := float(o["height"])
		var w := float(o["width"])
		var s_seed := int(o["seed"])
		var t_ang := ph * TAU
		for i in 3:
			var f := fposmod(ph + float(i) / 3.0, 1.0)
			PFWaterLib.ring(p, 0.0, 1.0, w + 6.0 + f * 38.0, SY, 0.95 * pow(1.0 - f, 1.5), c, {"n": 1, "half": 1, "seed": i + 1, "glint": 1.0 - f * 2.5 if f < 0.4 else 0.0})
		_river(p, c, ph, h, w, s_seed)
		if bool(o["ledge"]):
			_outcrop(p, c, ph, h, w, s_seed)
		_sheet(p, c, ph, h, w, s_seed)
		_curl(p, c, ph, h, w, s_seed)
		_foam(p, c, t, ph, w, s_seed)
		_mist(p, c, t, s_seed, 5, 21)

		PFSim.cycle(t, D, 12, s_seed + 50, func(g: PFMath.PFRng) -> float: return g.range_f(0.2, 0.4), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var k := sin((PI * age) / life)
			var low := r.next() < 0.45
			var d := h - r.range_f(4.0, 16.0) if low else r.range_f(12.0, h - 16.0)
			var x := r.range_f(-w - 10.0, w + 10.0) if low else r.range_f(-0.8, 0.8) * _half_w(w, d, h)
			var y := -h + d - (age / life) * (6.0 if low else -10.0)
			p.px(x, y, PFColor.WHITE)
			if k > 0.55:
				for off in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					p.px(x + float(off[0]), y + float(off[1]), c[6])
			if k > 0.85 and r.next() < 0.5:
				for off in [[2, 0], [-2, 0], [0, 2], [0, -2]]:
					p.px(x + float(off[0]), y + float(off[1]), c[5])
			p.glow(x, y, 5.0, c[5], 0.35 * k)
		)

		PFSim.cycle(t, D, 34, s_seed + 51, func(g: PFMath.PFRng) -> float: return g.range_f(0.9, 1.6), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var k := age / life
			var side := float(r.sign_val())
			var x := side * (r.range_f(0.0, w + 6.0) + k * r.range_f(6.0, 22.0)) + sin(age * 5.0 + r.range_f(0.0, TAU)) * 1.2
			var y := -r.range_f(3.0, 10.0) - k * r.range_f(10.0, 34.0)
			if k > 0.7 and r.next() < (k - 0.7) * 3.3:
				return
			p.px(x, y, PFColor.WHITE if (k < 0.4 and r.next() < 0.5) else c[6])
		)

		p.glow_line(0.0, -h + 6.0, 0.0, -8.0, 26.0, c[4], 0.12)
		p.glow(0.0, -5.0, 40.0, c[5], 0.32 + 0.05 * sin(t_ang * 2.0))
		p.glow(0.0, 4.0, 50.0, c[3], 0.14)
