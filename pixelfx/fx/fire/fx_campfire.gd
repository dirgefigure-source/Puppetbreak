class_name PFFxCampfire
extends PFFx.PFFxEffect

const D := 3.0
const LOGS := [
	[-19.0, 2.0, 15.0, -12.0, 3.4],
	[19.0, 2.0, -15.0, -12.0, 3.4],
]
const CROSS := 0.56
const TONGUES := [
	[-7.5, -7.0, 0.42, 1.8, 1],
	[7.5, -7.0, 0.46, 1.8, 1],
	[-3.0, -9.0, 0.78, 2.0, 1],
	[3.2, -9.0, 0.82, 2.0, 1],
	[-12.0, -3.0, 0.14, 1.3, 0],
	[12.5, -3.0, 0.16, 1.3, 0],
	[-9.5, -4.5, 0.3, 1.9, 0],
	[9.5, -4.5, 0.34, 1.9, 0],
	[-5.0, -6.0, 0.6, 2.6, 0],
	[5.2, -6.0, 0.66, 2.6, 0],
	[0.0, -7.0, 1.0, 3.4, 0],
]


func get_fx_meta() -> Dictionary:
	return {
		"id": "fire/campfire",
		"name": "Campfire",
		"category": "fire",
		"desc": "Crossed logs on a bed of coals and a lively fire: tongues that lick and leap, popping sparks, embers drifting up, smoke curling off, a warm pool of light.",
		"size": Vector2i(128, 128),
		"origin": Vector2i(64, 112),
		"duration": D,
		"loop": true,
		"fps": 30,
		"bg": "ground",
		"options": {
			"palette": ["#4a1712", "#8a1f17", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
			"wood": ["#0e080a", "#24130f", "#3b2216", "#5a3520", "#8a5a34", "#b9884f"],
			"height": 22.0,
			"seed": 3,
		},
	}


func create_runner(_opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new()


class Runner extends PFFx.PFFxRunner:
	var _smoke1 := PFColor.hex("#5b5566")
	var _ash := PackedInt32Array([PFColor.hex("#2a2530"), PFColor.hex("#4a4350"), PFColor.hex("#6b6270")])

	func _draw_log(p: PFPainter, l_arr: Array, w_ramp: PackedInt32Array, h_ramp: PackedInt32Array, u0: float, u1: float, t: float, s_seed: int) -> void:
		var x0 := float(l_arr[0])
		var y0 := float(l_arr[1])
		var x1 := float(l_arr[2])
		var y1 := float(l_arr[3])
		var r := float(l_arr[4])
		var dx := x1 - x0
		var dy := y1 - y0
		var length := sqrt(dx * dx + dy * dy)
		var ax := dx / length
		var ay := dy / length
		var nx := -ay
		var ny := ax
		if ny < 0.0:
			nx = -nx
			ny = -ny
		var rim := 1.0 - 1.05 / r
		p.shade(minf(x0, x1) - r - 1.0, minf(y0, y1) - r - 1.0, maxf(x0, x1) + r + 1.0, maxf(y0, y1) + r + 1.0, func(x: float, y: float, out: Dictionary) -> Variant:
			var along := (x - x0) * ax + (y - y0) * ay
			var u := along / length
			var s := ((x - x0) * nx + (y - y0) * ny) / r
			if u < u0 or u > u1 or absf(s) > 1.0:
				return 0
			var burn := PFMath.clamp01(1.2 - absf(x) / 8.0)
			var lane := roundi(s * r * 0.85)
			var run := PFMath.rand3(int(floor(along / 3.0)), lane, s_seed)
			if absf(s) > rim or along > length - 1.0:
				return h_ramp[7] if (s < 0.0 and burn > 0.4) else w_ramp[0]
			if burn > 0.35 and lane < 2:
				if run < 0.55 and lane > -2:
					var g := 0.5 + 0.5 * sin((t / D) * PI * 6.0 + PFMath.rand3(int(floor(along / 2.0)), lane, s_seed + 1) * 6.3)
					out["k"] = 0.3 * burn * g
					return h_ramp[3] if g > 0.72 else (h_ramp[4] if g > 0.4 else h_ramp[5])
				return w_ramp[1] if lane < -1 else w_ramp[0]
			if lane <= -2:
				return w_ramp[2] if run < 0.25 else PFColor.mix_col(w_ramp[3], h_ramp[4], 0.45 * burn)
			if lane == -1:
				return w_ramp[1] if run < 0.45 else w_ramp[2]
			if lane == 0:
				return w_ramp[1] if run < 0.2 else w_ramp[2]
			return w_ramp[0] if run < 0.4 else w_ramp[1]
		)
		if u0 <= 0.0:
			p.ellipse(x0, y0, r * 0.62, r + 0.2, func(d_val: float, _ang: float) -> int:
				return w_ramp[0] if d_val > 0.78 else (w_ramp[5] if d_val > 0.56 else (w_ramp[4] if d_val > 0.32 else w_ramp[3]))
			)

	func _draw_coals(p: PFPainter, w_ramp: PackedInt32Array, h_ramp: PackedInt32Array, t: float, s_seed: int) -> void:
		p.shade(-15.0, -3.0, 15.0, 2.0, func(x: float, y: float, out: Dictionary) -> Variant:
			var dx := x / 14.0
			var dy := (y + 0.3) / 2.2
			var d := dx * dx + dy * dy
			if d > 1.0:
				return 0
			var h := PFMath.rand3(int(floor(x / 2.0)), int(floor(y)), s_seed + 20)
			if d > 0.55 and h < 0.55:
				return _ash[2 if h < 0.15 else (1 if h < 0.32 else 0)]
			if h > 0.5:
				var g := (0.5 + 0.5 * sin((t / D) * PI * 4.0 + h * 40.0)) * (1.1 - d)
				out["k"] = 0.35 * g
				return h_ramp[2] if g > 0.7 else (h_ramp[3] if g > 0.5 else (h_ramp[4] if g > 0.3 else h_ramp[5]))
			return w_ramp[1] if h > 0.3 else w_ramp[0]
		)

	func draw(p: PFPainter, t: float, o: Dictionary) -> void:
		var f_ramp := PFColor.fit(o["palette"], 9)
		var h_ramp := PFFireLib.hot_first(f_ramp)
		var w_ramp := PFColor.fit(o["wood"], 6)
		var s_seed := int(o["seed"])
		var r_rng := PFMath.PFRng.new(s_seed)
		var hc := float(o["height"])

		var fla := func(tt: float) -> float:
			return 0.74 + 0.16 * PFFireLib.noise_val(tt, D, 7.3, s_seed + 1) + 0.1 * PFFireLib.noise_val(tt, D, 19.0, s_seed + 2)
		var fl := float(fla.call(t))
		var glow_col := PFColor.mix_col(PFColor.mix_col(h_ramp[3], h_ramp[4], 0.5), PFColor.WHITE, 0.25)
		var smoke_col := PFColor.mix_col(_smoke1, h_ramp[6], 0.25)
		var sparks := PackedInt32Array([h_ramp[1], h_ramp[2], h_ramp[4], h_ramp[5]])
		var emb := PackedInt32Array([h_ramp[1], h_ramp[2], h_ramp[4], h_ramp[6]])

		var t_arr: Array[Dictionary] = []
		for i in TONGUES.size():
			var td: Array = TONGUES[i]
			t_arr.append({
				"dx": float(td[0]) + r_rng.range_f(-0.4, 0.4),
				"y": float(td[1]),
				"h": 3.0 + hc * float(td[2]) * r_rng.range_f(0.92, 1.08),
				"w": float(td[3]) * r_rng.range_f(0.9, 1.1),
				"back": int(td[4]) != 0,
				"env": float(td[2]),
				"n": (s_seed * 7 + i) * 13,
			})

		var lean_fn := func(tt: float) -> float:
			return PFFireLib.noise_val(tt, D, 0.67, s_seed + 90) * 0.12

		var height_fn := func(idx: int, tt: float) -> float:
			var q := t_arr[idx]
			var leap := maxf(0.0, PFFireLib.noise_val(tt, D, 2.6, int(q["n"]) + 70) - 0.55) * 1.4
			return (float(q["h"]) + 0.25 * float(q["h"]) * PFFireLib.noise_val(tt, D, 3.3, int(q["n"])) + float(q["h"]) * leap) * (0.9 + 0.1 * float(fla.call(tt)))

		var sweep_fn := func(idx: int, tt: float, h_val: float) -> float:
			var q := t_arr[idx]
			return PFFireLib.noise_val(tt, D, 2.2, int(q["n"]) + 40) * (1.0 + h_val * 0.08) + float(lean_fn.call(tt)) * h_val * 0.9 - clampf(float(q["dx"]) * 0.3, -2.5, 2.5)

		var tip_fn := func(idx: int, tt: float) -> Vector2:
			var h_val := float(height_fn.call(idx, tt))
			var sw := float(sweep_fn.call(idx, tt, h_val))
			var q := t_arr[idx]
			return Vector2(float(q["dx"]) + sw * 0.85, float(q["y"]) - h_val * 0.88 + 3.0)

		PFFireLib.looped(t, D, 48, s_seed + 300, func(r: PFMath.PFRng, _j: int) -> Dictionary:
			return {
				"x": r.range_f(-5.0, 5.0), "y": -hc * 0.8 - r.range_f(0.0, 8.0),
				"vx": r.range_f(-2.0, 2.0), "vy": -r.range_f(10.0, 17.0),
				"life": r.range_f(2.0, 2.9), "s": r.range_f(2.4, 3.8),
			}
		, func(q: Dictionary, age: float, _i: int) -> void:
			var pos := PFFireLib.drift(float(q["x"]), float(q["y"]), float(q["vx"]), float(q["vy"]), age, 4.0, -20.0, 1.6, 1.0)
			PFFireLib.smoke_puff(p, pos[0] + PFFireLib.noise_val(t - age, D, 0.8, s_seed + 60) * (2.0 + 3.0 * age), pos[1], 1.0 - age / float(q["life"]), float(q["s"]), smoke_col)
		)

		var puffs := []
		PFFireLib.looped(t, D, t_arr.size() * 24, s_seed + 200, func(r: PFMath.PFRng, j: int) -> Dictionary:
			var idx := j % t_arr.size()
			var fire_l := r.range_f(0.14, 0.3)
			var smokes := r.chance(0.45)
			return {
				"i": idx, "fire": fire_l, "smokes": smokes, "sl": r.range_f(0.8, 1.4),
				"ox": r.range_f(-1.0, 1.0), "oy": r.range_f(0.0, 4.0),
				"vx": r.range_f(-4.0, 4.0), "vy": -r.range_f(15.0, 30.0),
				"s": r.range_f(0.8, 1.6) * (0.8 + 0.6 * float(t_arr[idx]["env"])),
				"f": r.next(), "life": fire_l + (1.4 if smokes else 0.0),
			}
		, func(q: Dictionary, age: float, _i: int) -> void:
			var tp: Vector2 = tip_fn.call(int(q["i"]), t - age)
			var fire_l := float(q["fire"])
			var pos := PFFireLib.drift(tp.x + float(q["ox"]), tp.y + float(q["oy"]), float(q["vx"]), float(q["vy"]), minf(age, fire_l), 0.0, -95.0, 5.0, 3.2)
			if age < fire_l:
				puffs.append([pos[0], pos[1], 1.0 - age / fire_l, float(q["s"]), float(q["f"])])
				return
			var sl := float(q["sl"])
			if age - fire_l > sl:
				return
			var spos := PFFireLib.drift(pos[0], pos[1], pos[2] * 0.6, pos[3] * 0.6 - 6.0, age - fire_l, 2.0, -16.0, 1.6, 1.2)
			PFFireLib.smoke_puff(p, spos[0], spos[1], 1.0 - (age - fire_l) / sl, float(q["s"]) * 0.7, 0)
		)

		_draw_coals(p, w_ramp, h_ramp, t, s_seed)
		for l_arr in LOGS:
			_draw_log(p, l_arr, w_ramp, h_ramp, CROSS, 1.0, t, s_seed + 11)

		for i in t_arr.size():
			if bool(t_arr[i]["back"]):
				var q := t_arr[i]
				var h_val := float(height_fn.call(i, t))
				var sw := float(sweep_fn.call(i, t, h_val))
				PFFireLib.flame_tongue(p, float(q["dx"]), float(q["y"]), h_val, float(q["w"]), sw, D, t, int(q["n"]), h_ramp, PFFireLib.BACK_LAYERS, 0.5, 1.1 + h_val * 0.04)

		PFFireLib.looped(t, D, 90, s_seed + 210, func(r: PFMath.PFRng, _j: int) -> Dictionary:
			return {
				"x": r.range_f(-10.0, 10.0), "y": -r.range_f(3.0, 8.0),
				"vx": r.range_f(-5.0, 5.0), "vy": -r.range_f(20.0, 40.0),
				"life": r.range_f(0.16, 0.3), "s": r.range_f(1.0, 1.8), "f": r.next(),
			}
		, func(q: Dictionary, age: float, _i: int) -> void:
			var pos := PFFireLib.drift(float(q["x"]), float(q["y"]), float(q["vx"]), float(q["vy"]), age, 0.0, -95.0, 5.0, 3.2)
			PFFireLib.fire_puff(p, pos[0], pos[1], 1.0 - age / float(q["life"]), float(q["s"]), float(q["f"]), h_ramp)
		)

		for i in t_arr.size():
			if not bool(t_arr[i]["back"]):
				var q := t_arr[i]
				var h_val := float(height_fn.call(i, t))
				var sw := float(sweep_fn.call(i, t, h_val))
				var lay := PFFireLib.BIG_LAYERS if float(q["w"]) > 2.2 else PFFireLib.LAYERS
				PFFireLib.flame_tongue(p, float(q["dx"]), float(q["y"]), h_val, float(q["w"]), sw, D, t, int(q["n"]), h_ramp, lay, 0.5, 1.1 + h_val * 0.04)

		PFFireLib.looped(t, D, t_arr.size() * 12, s_seed + 220, func(r: PFMath.PFRng, j: int) -> Dictionary:
			var idx := j % t_arr.size()
			return {
				"i": idx, "vx": r.range_f(-3.0, 3.0), "vy": -r.range_f(12.0, 22.0),
				"s": r.range_f(0.9, 1.6) * (0.8 + 0.5 * float(t_arr[idx]["env"])), "life": 0.26,
			}
		, func(q: Dictionary, age: float, _i: int) -> void:
			var tp: Vector2 = tip_fn.call(int(q["i"]), t - age)
			PFFireLib.lick(p, tp.x + float(q["vx"]) * age, tp.y - 2.0 + float(q["vy"]) * age, 1.0 - age / float(q["life"]), float(q["s"]), h_ramp)
		)

		for pf in puffs:
			PFFireLib.fire_puff(p, float(pf[0]), float(pf[1]), float(pf[2]), float(pf[3]), float(pf[4]), h_ramp)

		for l_arr in LOGS:
			_draw_log(p, l_arr, w_ramp, h_ramp, 0.0, CROSS, t, s_seed + 11)

		PFFireLib.looped(t, D, 4, s_seed + 400, func(r: PFMath.PFRng, _j: int) -> Dictionary:
			return {
				"x": r.range_f(-9.0, 9.0), "y": -r.range_f(4.0, 9.0),
				"n": r.int_range(3, 5), "seed": r.int_range(0, 1000000), "life": 0.7,
			}
		, func(q: Dictionary, age: float, _i: int) -> void:
			if age < 0.08:
				p.px(float(q["x"]), float(q["y"]), PFColor.WHITE)
				p.glow(float(q["x"]), float(q["y"]), 12.0, h_ramp[1], 0.7 * (1.0 - age / 0.08))
			var sr := PFMath.PFRng.new(int(q["seed"]))
			for _j in int(q["n"]):
				var a := -PI * 0.5 + sr.range_f(-0.8, 0.8)
				var sp := sr.range_f(110.0, 220.0)
				var sl := sr.range_f(0.25, 0.6)
				if age >= sl:
					continue
				var sp_pos := PFFireLib.spark_at(float(q["x"]), float(q["y"]), cos(a) * sp, sin(a) * sp, age, 0.0)
				PFFireLib.spark(p, sp_pos[0], sp_pos[1], sp_pos[2], sp_pos[3], 1.0 - age / sl, sparks)
		)

		PFFireLib.looped(t, D, 36, s_seed + 500, func(r: PFMath.PFRng, _j: int) -> Dictionary:
			return {
				"x": r.range_f(-7.0, 7.0), "y": -r.range_f(8.0, 18.0),
				"vx": r.range_f(-15.0, 15.0), "vy": -r.range_f(25.0, 60.0),
				"life": r.range_f(1.1, 2.5), "s": 2.0 if r.chance(0.15) else r.range_f(1.0, 1.6),
				"a": r.range_f(0.0, 6.3), "b": r.range_f(0.0, 6.3),
			}
		, func(q: Dictionary, age: float, _i: int) -> void:
			var pos := PFFireLib.drift(float(q["x"]), float(q["y"]), float(q["vx"]), float(q["vy"]), age, 0.0, -30.0, 1.6, 1.6)
			var ex := pos[0] + 7.0 * (sin(age * 2.3 + float(q["a"])) - sin(float(q["a"])))
			var ey := pos[1] + 2.0 * (sin(age * 3.0 + float(q["b"])) - sin(float(q["b"])))
			PFFireLib.ember(p, ex, ey, 1.0 - age / float(q["life"]), float(q["s"]), emb, age * 40.0 + float(q["a"]))
		)

		var br := 0.92 + 0.08 * PFFireLib.noise_val(t, D, 0.67, s_seed + 3)
		var lx := float(lean_fn.call(t)) * 12.0
		p.glow(lx, -8.0, 74.0 * br * (0.9 + 0.1 * fl), glow_col, 0.3 * fl)
		for g_pt in [[-6.0, -17.0, 0.85], [0.0, -21.0, 1.0], [6.0, -17.0, 0.85]]:
			var gx := float(g_pt[0])
			var gy := float(g_pt[1])
			var gk := float(g_pt[2])
			p.glow(gx + lx, gy, 46.0 * br, glow_col, 0.3 * gk * fl)
			p.glow(gx * 0.6, gy + 13.0, 15.0, h_ramp[2], 0.16 * gk * fl)
		p.glow(0.0, -3.0, 9.0, h_ramp[0], 0.16 * fl)
		PFFireLib.floor_light(p, 0.0, 0.5, 48.0, 8.0, glow_col, 0.3 * fl)
