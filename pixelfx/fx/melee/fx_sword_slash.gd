class_name PFFxSwordSlash
extends PFFx.PFFxEffect


func _merge(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in extra.keys():
		out[k] = extra[k]
	return out


func get_fx_meta() -> Dictionary:
	var guard := _merge(PFActor.READY, {"weapon": "sword", "fx": 12.0, "fy": -21.0, "sa": -0.85})
	var wind := _merge(guard, {"x": -8.0, "crouch": 4.0, "lean": -4.0, "fx": -7.0, "fy": -35.0, "sa": -2.65, "bx": 9.0, "by": -25.0, "armsFront": true, "ffx": 9.0, "fbx": -8.0})
	var cut := _merge(guard, {"x": 0.0, "crouch": 2.0, "lean": 3.0, "fx": 16.0, "fy": -37.0, "sa": -1.45, "bx": -7.0, "by": -24.0, "ffx": 11.0, "fbx": -10.0, "ghost": 1})
	var down := _merge(guard, {"x": 2.0, "crouch": 5.0, "lean": 5.0, "fx": 20.0, "fy": -21.0, "sa": 0.62, "bx": -9.0, "by": -24.0, "ffx": 13.0, "fbx": -10.0, "toeB": true})
	return {
		"id": "melee/sword-slash",
		"name": "Sword slash",
		"category": "melee",
		"desc": "A tilted crescent whips round in two frames, cools from white to deep blue as it trails off, glints at the tip and throws sparks.",
		"size": Vector2i(136, 104),
		"origin": Vector2i(44, 92),
		"duration": 0.75,
		"loop": false,
		"fps": 30,
		"bg": "ground",
		"actor": 2,
		"act": {
			"target": {"x": 58.0},
			"poses": [
				[-0.55, _merge(guard, {"x": -8.0})],
				[-0.3, wind],
				[-0.08, _merge(wind, {"crouch": 5.0, "lean": -5.0})],
				[0.0, cut, "snap"],
				[0.06, down, "snap"],
				[0.3, _merge(down, {"x": 3.0, "crouch": 6.0})],
				[0.58, _merge(guard, {"x": 1.0, "crouch": 3.0, "fx": 15.0, "fy": -21.0, "sa": 0.1, "bx": -5.0, "by": -21.0, "ffx": 9.0, "fbx": -7.0})],
				[0.86, _merge(guard, {"x": -8.0})],
			],
			"hits": [{"t": 0.06, "stop": 0.14, "shake": 0.18, "amp": 2.0, "push": 2.8, "straw": 18}],
			"dust": [{"t": 0.06, "x": 16.0, "n": 7, "dir": 1}, {"t": 0.06, "x": -11.0, "n": 4, "dir": -1}],
		},
		"options": {
			"palette": ["#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#b8c9e8", "#e8f1ff", "#ffffff"],
			"sparks": ["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"],
			"radius": 42.0,
			"seed": 2,
		},
	}


func create_runner(opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new(opts)


class Runner extends PFFx.PFFxRunner:
	var _c: PackedInt32Array
	var _r: PFMath.PFRng
	var _ps: PFSim.PFParticlePool
	var _a: Dictionary
	var _e: Dictionary
	var _tip: Dictionary
	var _t: float = 0.0
	var _landed: bool = false

	func _init(o: Dictionary) -> void:
		_c = PFColor.fit(o["palette"], 7)
		_r = PFMath.PFRng.new(int(o["seed"]))
		_ps = PFSim.PFParticlePool.new({"rng": _r, "ground": func(_x: float) -> float: return 0.0, "sparks": o["sparks"]})
		var r0 := float(o["radius"])
		var a0 := -2.55
		var a1 := 0.95
		_a = {
			"cx": 6.0, "cy": -26.0, "R": r0, "sy": 0.6, "rot": -0.38,
			"a0": a0, "a1": a1, "W": 12.0, "t0": 0.0, "sweep": 0.06, "hold": 0.06, "trail": 0.24, "ramp": _c,
		}
		_e = {
			"cx": 6.0, "cy": -26.0, "R": r0 * (33.0 / 42.0), "sy": 0.6, "rot": -0.38,
			"a0": a0 + (a1 - a0) * 0.1, "a1": a1 - (a1 - a0) * (0.15 / 3.5),
			"W": r0 * (4.5 / 42.0), "t0": 0.017, "sweep": 0.06, "hold": 0.03, "trail": 0.2,
			"ramp": _c.slice(0, 6),
		}
		_tip = _tip_of(_a)

	func _on_arc(s: Dictionary, r: float, a: float) -> Vector2:
		var lx := cos(a) * r
		var ly := sin(a) * r * float(s["sy"])
		var c := cos(float(s["rot"]))
		var n := sin(float(s["rot"]))
		return Vector2(float(s["cx"]) + lx * c - ly * n, float(s["cy"]) + lx * n + ly * c)

	func _tip_of(s: Dictionary) -> Dictionary:
		var a1 := float(s["a1"])
		var a0 := float(s["a0"])
		var sgn := 1.0 if a1 >= a0 else -1.0
		var p1 := _on_arc(s, float(s["R"]) - float(s["W"]) * 0.3, a1)
		var p2 := _on_arc(s, float(s["R"]) - float(s["W"]) * 0.3, a1 + sgn * 0.05)
		var l := sqrt((p2.x - p1.x) * (p2.x - p1.x) + (p2.y - p1.y) * (p2.y - p1.y))
		if l <= 0.0:
			l = 1.0
		return {"x": p1.x, "y": p1.y, "dx": (p2.x - p1.x) / l, "dy": (p2.y - p1.y) / l}

	func _crescent(p: PFPainter, s: Dictionary, ta: float, l_span: float, w_val: float, age: float) -> void:
		if absf(l_span) < 0.02 or w_val < 0.3:
			return
		var ramp: PackedInt32Array = s["ramp"]
		var n := ramp.size()
		var dir := 1.0 if l_span >= 0.0 else -1.0
		var span := absf(l_span)
		var c := cos(float(s["rot"]))
		var sn := sin(float(s["rot"]))
		var r_max := float(s["R"])
		var b := r_max + 2.0
		var cx := float(s["cx"])
		var cy := float(s["cy"])
		var sy := float(s["sy"])

		p.shade(cx - b, cy - b, cx + b, cy + b, func(x: float, y: float, out: Dictionary) -> void:
			var dx := x - cx
			var dy := y - cy
			var lx := dx * c + dy * sn
			var ly := (-dx * sn + dy * c) / sy
			var r := sqrt(lx * lx + ly * ly)
			if r > r_max + 0.5 or r < r_max - w_val - 1.0:
				return
			var u := fposmod(dir * (atan2(ly, lx) - ta), TAU)
			if u > span:
				return
			var v := u / span
			var w := w_val * pow(sin(PI * pow(v, 2.2)), 0.6)
			if w < 0.35:
				return
			var q := (r_max - r) / w
			if q < 0.0 or q > 1.0:
				return
			var ci := 0 if (q < 0.22 and age < 0.5) else roundi(q * float(n - 1) * 0.75 + age * 2.4 - v * 0.8 + 0.4)
			out["c"] = ramp[n - 1 - clampi(ci, 0, n - 1)]
			out["a"] = minf(1.0, v / 0.4)
		)
		var u_step := 0.0
		while u_step <= span:
			var pt := _on_arc(s, r_max - w_val * 0.4, ta + dir * u_step)
			p.glow(pt.x, pt.y, 5.0 + w_val, ramp[n - 3], 0.22 * (1.0 - age) * (u_step / span))
			u_step += 0.3

	func _draw_slash(p: PFPainter, s: Dictionary, t: float) -> void:
		var u := t - float(s["t0"])
		if u < 0.0:
			return
		var a0 := float(s["a0"])
		var span := float(s["a1"]) - a0
		var sweep := float(s["sweep"])
		var hold := float(s["hold"])
		var trail_t := float(s["trail"])
		var head := PFMath.ease_out_expo(PFMath.clamp01(u / sweep))
		var tail := PFMath.smooth(sweep + hold, sweep + hold + trail_t, u)
		var age := PFMath.clamp01(u / (sweep + hold + trail_t))
		if tail < 1.0:
			_crescent(p, s, a0 + span * tail, span * (head - tail), float(s["W"]) * (1.0 - tail * 0.55), age)
		var th := 0.7 * (1.0 - PFMath.clamp01((u - sweep - hold) / (trail_t + 0.2)))
		if tail > 0.02 and th > 0.0:
			var ramp: PackedInt32Array = s["ramp"]
			var step := 0.6 / (absf(span) * float(s["R"]))
			var k := 0.0
			while k <= tail:
				var pt := _on_arc(s, float(s["R"]) - 0.5, a0 + span * k)
				p.dot(pt.x, pt.y, ramp[1], th * (0.4 + 0.6 * k))
				k += step

	func update(dt: float, _o: Dictionary) -> void:
		_t += dt
		if not _landed and _t >= float(_a["sweep"]):
			_landed = true
			var base_a := atan2(float(_tip["dy"]), float(_tip["dx"]))
			for _i in 10:
				var a := base_a + _r.range_f(-0.5, 0.5)
				var sp := _r.range_f(150.0, 400.0)
				_ps.spawn(PFSim.Kind.SPARK, float(_tip["x"]), float(_tip["y"]), cos(a) * sp, sin(a) * sp, _r.range_f(0.12, 0.35))
			var a0 := float(_a["a0"])
			var a1 := float(_a["a1"])
			for _i in 16:
				var a := a0 + (a1 - a0) * _r.range_f(0.3, 1.0)
				var pt := _on_arc(_a, float(_a["R"]), a)
				var ox := pt.x - float(_a["cx"])
				var oy := pt.y - float(_a["cy"])
				var l := sqrt(ox * ox + oy * oy)
				if l <= 0.0:
					l = 1.0
				var sp := _r.range_f(30.0, 100.0)
				_ps.spawn(PFSim.Kind.MOTE, pt.x, pt.y, (ox / l) * sp, (oy / l) * sp - 10.0, _r.range_f(0.25, 0.55), _c[4 + _r.int_range(0, 1)], 0.6)
		_ps.update(dt)

	func draw(p: PFPainter, t: float, _o: Dictionary) -> void:
		_draw_slash(p, _e, t)
		_draw_slash(p, _a, t)
		var sweep := float(_a["sweep"])
		var g := t - sweep * 0.6
		if g > 0.0 and g < 0.22:
			PFSim.sparkle(p, float(_tip["x"]), float(_tip["y"]), 9.0 * PFMath.ease_out_back(minf(1.0, g / 0.05)) * (1.0 - g / 0.22), _c[5], _c[3], 0.6)
		if t < 0.3:
			var a0 := float(_a["a0"])
			var a1 := float(_a["a1"])
			var pt := _on_arc(_a, float(_a["R"]) - 4.0, a0 + (a1 - a0) * PFMath.ease_out_expo(PFMath.clamp01(t / sweep)))
			p.glow(pt.x, pt.y, 40.0, _c[3], 0.5 * (1.0 - t / 0.3))
		_ps.draw(p)
