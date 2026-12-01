class_name PFFireLib
extends RefCounted

const LAYERS := [[1.0, 1.0, 6], [0.76, 0.86, 4], [0.54, 0.68, 2], [0.3, 0.42, 0]]
const BIG_LAYERS := [[1.0, 1.0, 6], [0.8, 0.9, 5], [0.62, 0.78, 4], [0.44, 0.6, 3], [0.26, 0.4, 1], [0.12, 0.22, 0]]
const BACK_LAYERS := [[1.0, 1.0, 7], [0.76, 0.86, 5], [0.54, 0.68, 3], [0.3, 0.42, 2]]


static func noise_val(t: float, duration: float, rate: float, seed_val: int = 0, off: float = 0.0) -> float:
	if duration <= 0.0:
		return PFMath.noise(t * rate + off, seed_val)
	var p := maxi(1, roundi(rate * duration))
	return PFMath.pnoise((t / duration) * float(p) + off, p, seed_val)


static func looped(t: float, duration: float, count: int, seed_val: int, make_fn: Callable, draw_fn: Callable) -> void:
	for i in count:
		var r := PFMath.rng([seed_val, i])
		var born := r.next() * duration
		var q: Dictionary = make_fn.call(r, i)
		var life := float(q["life"])
		var age := fposmod(t - born, duration)
		while age < life:
			draw_fn.call(q, age, i)
			age += duration


static func hot_first(f: PackedInt32Array) -> PackedInt32Array:
	return PFColor.reverse_ramp(f)


static func flame_tongue(p: PFPainter, x: float, y: float, h: float, w: float, sx: float, duration: float, t: float, n_seed: int, h_ramp: PackedInt32Array, layers: Array = LAYERS, jit: float = 0.5, wob: float = 1.1) -> void:
	if h < 1.0:
		return
	for layer in layers:
		var lw := float(layer[0])
		var lh := float(layer[1])
		var ri := int(layer[2])
		var length := h * lh
		var c := h_ramp[mini(h_ramp.size() - 1, ri)]
		var r_end := int(floor(length))
		for r in range(0, r_end + 1):
			var u := float(r) / maxf(1.0, length)
			var half := w * lw * pow(1.0 - u, 0.85) * minf(1.0, (float(r) + 1.5) / 3.5) + noise_val(t, duration, 9.0, n_seed, float(r) * 0.45) * jit
			if half < 0.3:
				continue
			var cx := x + sx * u * u * lh + noise_val(t, duration, 4.0, n_seed + 7, float(r) * 0.2) * u * wob
			var py := roundi(y - float(r))
			var x0 := roundi(cx - half)
			var x1 := roundi(cx + half)
			for px_i in range(x0, x1 + 1):
				p.px(px_i, py, c)


static func solid(p: PFPainter, x: float, y: float, r: float, c: int) -> void:
	if r < 0.6:
		p.px(x, y, c)
		return
	var cx := p.to_x(x, y)
	var cy := p.to_y(x, y)
	var r2 := r * r
	for sy in range(int(floor(cy - r)), int(ceil(cy + r)) + 1):
		var dy := float(sy) + 0.5 - cy
		var s2 := r2 - dy * dy
		if s2 < 0.0:
			continue
		var s := sqrt(s2)
		for sx in range(int(ceil(cx - s - 0.5)), int(floor(cx + s - 0.5)) + 1):
			p.put(sx, sy, c, 1.0)


static func soft(p: PFPainter, x: float, y: float, r: float, c: int, a: float) -> void:
	if a <= 0.004:
		return
	if r < 0.5:
		p.blend(x, y, c, a)
		return
	var cx := p.to_x(x, y)
	var cy := p.to_y(x, y)
	var r2 := r * r
	for sy in range(int(floor(cy - r)), int(ceil(cy + r)) + 1):
		var dy := float(sy) + 0.5 - cy
		var s2 := r2 - dy * dy
		if s2 < 0.0:
			continue
		var s := sqrt(s2)
		for sx in range(int(ceil(cx - s - 0.5)), int(floor(cx + s - 0.5)) + 1):
			p.blend_px(sx, sy, c, a)


static func fire_puff(p: PFPainter, x: float, y: float, k: float, size: float, frac: float, h_ramp: PackedInt32Array, glow_k: float = 0.18, tx: float = 0.0, ty: float = -1.0) -> void:
	var age := 1.0 - k
	var n := h_ramp.size()
	var heat := minf(0.999, pow(age, 0.62) + frac * 0.1)
	var idx := mini(n - 2, int(floor(heat * float(n - 1))))
	var r := size * (0.55 + 0.45 * minf(1.0, age * 7.0)) * (1.0 - age * 0.55)
	var c := h_ramp[idx]
	if idx >= n - 2:
		soft(p, x, y, r, c, minf(1.0, k * 3.0) * 0.85)
		return
	solid(p, x, y, r, h_ramp[mini(n - 1, idx + 2)])
	if r > 1.6 and ty > -0.99:
		solid(p, x + tx * r * 1.5, y + ty * r * 1.5, r * 0.3, h_ramp[mini(n - 1, idx + 1)])
	solid(p, x - r * 0.16, y - r * 0.22, r * 0.78, c)
	if r > 1.6:
		solid(p, x + tx * r * 0.9, y + ty * r * 0.9, r * 0.42, c)
	if idx <= 3 and r > 1.8:
		solid(p, x - r * 0.28, y - r * 0.34, r * 0.36, h_ramp[maxi(0, idx - 1)])
	if idx < 6:
		p.glow(x, y, r * 2.4 + 2.0, c, glow_k * k)


static func lick(p: PFPainter, x: float, y: float, k: float, s: float, h_ramp: PackedInt32Array) -> void:
	var r := s * (0.4 + 0.6 * k)
	solid(p, x, y, r + 0.6, h_ramp[5] if k > 0.5 else h_ramp[6])
	if k > 0.35:
		solid(p, x, y - 0.3, r * 0.6, h_ramp[2] if k > 0.7 else h_ramp[4])


static func smoke_puff(p: PFPainter, x: float, y: float, k: float, size: float, col: int = 0, big: bool = false, a_mul: float = 1.0) -> void:
	PFSim._ensure_ramps()
	var age := 1.0 - k
	var r := size * (0.65 + minf(1.0, age * 2.5) * 0.45 + age * (0.5 if big else 0.4))
	var a := minf(1.0, age * 12.0) * minf(1.0, k * 2.4) * (0.7 if big else 0.58) * a_mul
	var c := PFColor.mix_col(col, PFColor.at(PFSim._smoke_ramp, age), age) if col != 0 else PFColor.at(PFSim._smoke_ramp, age * 1.05)
	soft(p, x, y, r, c, a * 0.45)
	soft(p, x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62)
	if age < 0.5:
		soft(p, x - r * 0.22, y - r * 0.3, r * 0.5, PFColor.mix_col(c, PFColor.WHITE, 0.12), a * 0.4 * (1.0 - age * 2.0))


static func ember(p: PFPainter, x: float, y: float, k: float, size: float, cols: PackedInt32Array, ph: float) -> void:
	if k < 0.25 and sin(ph) < 0.0:
		return
	var c := cols[0] if k > 0.6 else (cols[1] if k > 0.3 else cols[2])
	if size >= 2.0:
		var rim := cols[2] if k > 0.45 else cols[3]
		p.px(x - 1.0, y, rim)
		p.px(x + 1.0, y, rim)
		p.px(x, y - 1.0, rim)
		p.px(x, y + 1.0, rim)
		p.px(x, y, c)
		p.glow(x, y, 8.0, c, 0.4 * k)
		return
	p.px(x, y, c)
	if size > 1.4:
		p.px(x, y + 1.0, cols[3])
	p.glow(x, y, 3.0 + size, c, 0.35 * k)


static func spark(p: PFPainter, x: float, y: float, vx: float, vy: float, k: float, cols: PackedInt32Array) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp <= 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var length := minf(9.0, 1.0 + sp * 0.022)
	var head := cols[0] if k > 0.6 else (cols[1] if k > 0.3 else cols[2])
	p.line(x - ux * length, y - uy * length, x - ux * length * 0.4, y - uy * length * 0.4, head if k > 0.5 else cols[cols.size() - 1])
	p.line(x - ux * length * 0.45, y - uy * length * 0.45, x, y, head)
	p.glow(x, y, 3.0, head, 0.45 * k)


static func _along(x: float, v: float, a: float, k: float, t: float) -> Vector2:
	if k <= 0.0:
		return Vector2(x + v * t + 0.5 * a * t * t, v + a * t)
	var e := exp(-k * t)
	var vt := a / k
	return Vector2(x + vt * t + ((v - vt) * (1.0 - e)) / k, vt + (v - vt) * e)


static func drift(x: float, y: float, vx: float, vy: float, t: float, ax: float, ay: float, kx: float, ky: float) -> Array[float]:
	var rx := _along(x, vx, ax, kx, t)
	var ry := _along(y, vy, ay, ky, t)
	return [rx.x, ry.x, rx.y, ry.y]


static func spark_at(x: float, y: float, vx: float, vy: float, t: float, floor_y: float = 0.0, g: float = 427.0, k: float = 2.2) -> Array[float]:
	var s: Array[float] = [x, y, vx, vy]
	var left := t
	for _b in 3:
		var e := drift(s[0], s[1], s[2], s[3], left, 0.0, g, k, k)
		if e[1] < floor_y or s[1] >= floor_y:
			return e
		var lo := 0.0
		var hi := left
		for _i in 16:
			var m := (lo + hi) * 0.5
			if drift(s[0], s[1], s[2], s[3], m, 0.0, g, k, k)[1] < floor_y:
				lo = m
			else:
				hi = m
		var c := drift(s[0], s[1], s[2], s[3], hi, 0.0, g, k, k)
		s = [c[0], floor_y - 0.25, c[2] * 0.7, -absf(c[3]) * 0.45]
		left -= hi
	var fin := drift(s[0], s[1], s[2], s[3], left, 0.0, g, k, k)
	return fin if fin[1] < floor_y else [fin[0], floor_y - 0.25, fin[2], 0.0]


static func floor_light(p: PFPainter, x: float, y: float, rx: float, ry: float, c: int, k: float) -> void:
	if k <= 0.004 or rx < 1.0 or ry < 0.5:
		return
	p.shade(x - rx, y - ry, x + rx, y + ry, func(px_v: float, py_v: float, out: Dictionary) -> void:
		var dx := (px_v - x) / rx
		var dy := (py_v - y) / ry
		var d := dx * dx + dy * dy
		if d >= 1.0:
			return
		var f := 1.0 - sqrt(d)
		out["l"] = c
		out["k"] = f * f * k
	)


static func burn(p: PFPainter, t: float, tongues: Array, o: Dictionary) -> void:
	var h_ramp: PackedInt32Array = o["H"]
	var d: float = float(o["D"])
	var s_seed: int = int(o["S"])
	var hc: float = float(o["height"])
	var ox: float = float(o.get("x", 0.0))
	var oy: float = float(o.get("y", 0.0))
	var w_spread: float = float(o.get("spread", 6.0))
	var g_pow: float = float(o.get("glow", 1.0))
	var lean_amt: float = float(o.get("lean", 0.1))
	var wind_val: float = float(o.get("wind", 3.0))

	var fla := func(tt: float) -> float:
		return 0.74 + 0.16 * noise_val(tt, d, 7.3, s_seed + 1) + 0.1 * noise_val(tt, d, 19.0, s_seed + 2)
	var fl: float = float(fla.call(t))
	var smoke_col := PFColor.mix_col(PFColor.hex("#5b5566"), h_ramp[6], 0.25)
	var emb_cols := PackedInt32Array([h_ramp[1], h_ramp[2], h_ramp[4], h_ramp[6]])
	var glow_col := PFColor.mix_col(PFColor.mix_col(h_ramp[3], h_ramp[4], 0.5), PFColor.WHITE, 0.25)

	var r_rng := PFMath.rng([s_seed, 77])
	var tt_arr: Array[Dictionary] = []
	for i in tongues.size():
		var td: Array = tongues[i]
		tt_arr.append({
			"dx": float(td[0]) + r_rng.range_f(-0.3, 0.3),
			"y": float(td[1]),
			"h": 2.0 + hc * float(td[2]) * r_rng.range_f(0.92, 1.08),
			"w": float(td[3]) * r_rng.range_f(0.92, 1.08),
			"back": int(td[4]) != 0,
			"env": float(td[2]),
			"n": (s_seed * 7 + i) * 13,
		})

	var lean_fn := func(tt_time: float) -> float:
		return noise_val(tt_time, d, 0.67, s_seed + 90) * lean_amt

	var height_fn := func(idx: int, tt_time: float) -> float:
		var q := tt_arr[idx]
		var leap := maxf(0.0, noise_val(tt_time, d, 2.6, int(q["n"]) + 70) - 0.55) * 1.4
		return (float(q["h"]) + 0.25 * float(q["h"]) * noise_val(tt_time, d, 3.3, int(q["n"])) + float(q["h"]) * leap) * (0.9 + 0.1 * float(fla.call(tt_time)))

	var sweep_fn := func(idx: int, tt_time: float, h_val: float) -> float:
		var q := tt_arr[idx]
		return noise_val(tt_time, d, 2.2, int(q["n"]) + 40) * (1.0 + h_val * 0.08) + float(lean_fn.call(tt_time)) * h_val * 0.9 - clampf(float(q["dx"]) * 0.3, -2.5, 2.5)

	var tip_fn := func(idx: int, tt_time: float) -> Vector2:
		var h_val: float = float(height_fn.call(idx, tt_time))
		var sw: float = float(sweep_fn.call(idx, tt_time, h_val))
		var q := tt_arr[idx]
		return Vector2(ox + float(q["dx"]) + sw * 0.85, oy + float(q["y"]) - h_val * 0.88 + 3.0)

	var smoke_rate := float(o.get("smoke", 12.0))
	var smoke_size := float(o.get("smokeSize", 3.0))
	var smoke_life: Array = o.get("smokeLife", [1.6, 2.6])
	looped(t, d, roundi(smoke_rate * d), s_seed + 300, func(r: PFMath.PFRng, _j: int) -> Dictionary:
		return {
			"x": r.range_f(-w_spread, w_spread) * 0.7,
			"y": -hc * 0.8 - r.range_f(0.0, 6.0),
			"vx": r.range_f(-2.0, 2.0),
			"vy": -r.range_f(10.0, 17.0),
			"life": r.range_f(float(smoke_life[0]), float(smoke_life[1])),
			"s": r.range_f(0.7, 1.1) * smoke_size,
		}
	, func(q: Dictionary, age: float, _i: int) -> void:
		var pos := drift(float(q["x"]), float(q["y"]), float(q["vx"]), float(q["vy"]), age, wind_val, -20.0, 1.6, 1.0)
		smoke_puff(p, ox + pos[0] + noise_val(t - age, d, 0.8, s_seed + 60) * (1.5 + 2.5 * age), oy + pos[1], 1.0 - age / float(q["life"]), float(q["s"]), smoke_col)
	)

	var puffs := []
	var puffs_rate := float(o.get("puffs", 8.0))
	looped(t, d, tt_arr.size() * roundi(puffs_rate * d), s_seed + 200, func(r: PFMath.PFRng, j: int) -> Dictionary:
		var idx := j % tt_arr.size()
		var fire_l := r.range_f(0.14, 0.3)
		var smokes := r.chance(0.45)
		return {
			"i": idx, "fire": fire_l, "smokes": smokes, "sl": r.range_f(0.8, 1.4),
			"ox": r.range_f(-1.0, 1.0), "oy": r.range_f(0.0, 4.0),
			"vx": r.range_f(-4.0, 4.0), "vy": -r.range_f(15.0, 30.0),
			"s": r.range_f(0.8, 1.6) * (0.8 + 0.6 * float(tt_arr[idx]["env"])),
			"f": r.next(), "life": fire_l + (1.4 if smokes else 0.0),
		}
	, func(q: Dictionary, age: float, _i: int) -> void:
		var tp: Vector2 = tip_fn.call(int(q["i"]), t - age)
		var fire_l := float(q["fire"])
		var pos := drift(tp.x + float(q["ox"]), tp.y + float(q["oy"]), float(q["vx"]), float(q["vy"]), minf(age, fire_l), 0.0, -95.0, 5.0, 3.2)
		if age < fire_l:
			puffs.append([pos[0], pos[1], 1.0 - age / fire_l, float(q["s"]), float(q["f"])])
			return
		var sl := float(q["sl"])
		if age - fire_l > sl:
			return
		var spos := drift(pos[0], pos[1], pos[2] * 0.6, pos[3] * 0.6 - 6.0, age - fire_l, wind_val, -16.0, 1.6, 1.2)
		smoke_puff(p, spos[0], spos[1], 1.0 - (age - fire_l) / sl, float(q["s"]) * 0.7, 0)
	)

	for i in tt_arr.size():
		if bool(tt_arr[i]["back"]):
			var q := tt_arr[i]
			var h_val: float = float(height_fn.call(i, t))
			var sw: float = float(sweep_fn.call(i, t, h_val))
			flame_tongue(p, ox + float(q["dx"]), oy + float(q["y"]), h_val, float(q["w"]), sw, d, t, int(q["n"]), h_ramp, BACK_LAYERS, 0.5, 1.1 + h_val * 0.04)

	for i in tt_arr.size():
		if not bool(tt_arr[i]["back"]):
			var q := tt_arr[i]
			var h_val: float = float(height_fn.call(i, t))
			var sw: float = float(sweep_fn.call(i, t, h_val))
			var lay := BIG_LAYERS if float(q["w"]) > 2.2 else LAYERS
			flame_tongue(p, ox + float(q["dx"]), oy + float(q["y"]), h_val, float(q["w"]), sw, d, t, int(q["n"]), h_ramp, lay, 0.5, 1.1 + h_val * 0.04)

	if o.has("mid") and o["mid"] is Callable:
		(o["mid"] as Callable).call(fl)

	var licks_rate := float(o.get("licks", 4.0))
	looped(t, d, tt_arr.size() * roundi(licks_rate * d), s_seed + 220, func(r: PFMath.PFRng, j: int) -> Dictionary:
		var idx := j % tt_arr.size()
		return {
			"i": idx, "vx": r.range_f(-3.0, 3.0), "vy": -r.range_f(12.0, 22.0),
			"s": r.range_f(0.9, 1.6) * (0.8 + 0.5 * float(tt_arr[idx]["env"])), "life": 0.26,
		}
	, func(q: Dictionary, age: float, _i: int) -> void:
		var tp: Vector2 = tip_fn.call(int(q["i"]), t - age)
		lick(p, tp.x + float(q["vx"]) * age, tp.y - 2.0 + float(q["vy"]) * age, 1.0 - age / float(q["life"]), float(q["s"]), h_ramp)
	)

	for pf in puffs:
		fire_puff(p, float(pf[0]), float(pf[1]), float(pf[2]), float(pf[3]), float(pf[4]), h_ramp)

	var embers_rate := float(o.get("embers", 8.0))
	looped(t, d, roundi(embers_rate * d), s_seed + 500, func(r: PFMath.PFRng, _j: int) -> Dictionary:
		return {
			"x": r.range_f(-w_spread, w_spread), "y": -r.range_f(hc * 0.3, hc * 0.8),
			"vx": r.range_f(-15.0, 15.0), "vy": -r.range_f(25.0, 60.0),
			"life": r.range_f(1.1, 2.4), "s": 2.0 if r.chance(0.15) else r.range_f(1.0, 1.6),
			"a": r.range_f(0.0, 6.3), "b": r.range_f(0.0, 6.3),
		}
	, func(q: Dictionary, age: float, _i: int) -> void:
		var pos := drift(float(q["x"]), float(q["y"]), float(q["vx"]), float(q["vy"]), age, 0.0, -30.0, 1.6, 1.6)
		var ex := ox + pos[0] + 7.0 * (sin(age * 2.3 + float(q["a"])) - sin(float(q["a"])))
		var ey := oy + pos[1] + 2.0 * (sin(age * 3.0 + float(q["b"])) - sin(float(q["b"])))
		ember(p, ex, ey, 1.0 - age / float(q["life"]), float(q["s"]), emb_cols, age * 40.0 + float(q["a"]))
	)

	if g_pow > 0.0:
		var r1 := float(o.get("glowR", 46.0))
		var lx := ox + float(lean_fn.call(t)) * 12.0
		p.glow(lx, oy - hc * 0.35, r1 * 1.5, glow_col, 0.22 * fl * g_pow)
		p.glow(lx, oy - hc * 0.75, r1, glow_col, 0.34 * fl * g_pow)
		p.glow(ox, oy - hc * 0.2, r1 * 0.32, h_ramp[2], 0.2 * fl * g_pow)
		p.glow(ox, oy - 2.0, 8.0, h_ramp[0], 0.14 * fl * g_pow)
