class_name PFFxHammerSmash
extends PFFx.PFFxEffect

const DROP := 0.15


func _merge(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in extra.keys():
		out[k] = extra[k]
	return out


func get_fx_meta() -> Dictionary:
	var rest := _merge(PFActor.READY, {"weapon": "hammer", "two": true, "sa": 0.62, "fx": 11.0, "fy": -21.0, "crouch": 3.0})
	var top := _merge(rest, {"x": -3.0, "crouch": 0.0, "lean": -3.0, "fx": 3.0, "fy": -41.0, "sa": -2.1, "ffx": 8.0, "ffy": -8.0, "fbx": -5.0, "toeB": true})
	var slam := _merge(rest, {"x": -1.0, "crouch": 7.0, "lean": 6.0, "fx": 14.0, "fy": -19.0, "sa": 0.62, "ffx": 11.0, "fbx": -10.0})
	return {
		"id": "melee/hammer-smash",
		"name": "Hammer smash",
		"category": "melee",
		"desc": "A hammer drops in front in a wedge of motion: a white slam with rays, a dome of force, a dent with cracks, rocks thrown up that bounce and settle, and dust.",
		"size": Vector2i(208, 112),
		"origin": Vector2i(80, 92),
		"duration": 2.0,
		"loop": false,
		"fps": 30,
		"bg": "ground",
		"actor": 2,
		"act": {
			"target": {"x": 66.0},
			"poses": [
				[-0.72, _merge(rest, {"x": -3.0})],
				[-0.44, _merge(rest, {"x": -3.0, "crouch": 5.0, "lean": -1.0, "fx": 16.0, "fy": -28.0, "sa": -0.9})],
				[-0.2, top],
				[-0.03, _merge(top, {"y": -2.0})],
				[0.06, _merge(rest, {"x": 0.0, "y": -3.0, "crouch": -1.0, "lean": 2.0, "fx": 13.0, "fy": -41.0, "sa": -1.2, "ffx": 11.0, "ffy": -8.0, "ghost": 1}), "snap"],
				[0.11, _merge(rest, {"x": 0.0, "y": -1.0, "crouch": 3.0, "lean": 5.0, "fx": 19.0, "fy": -30.0, "sa": -0.15, "ffx": 13.0, "ghost": 1}), "snap"],
				[0.15, slam, "snap"],
				[0.62, _merge(slam, {"crouch": 6.0, "lean": 5.0})],
				[1.02, _merge(rest, {"x": -2.0, "crouch": 5.0, "lean": 2.0, "fx": 14.0, "fy": -24.0, "sa": 0.3})],
				[1.4, _merge(rest, {"x": -3.0})],
			],
			"hits": [{"t": 0.15, "stop": 0.2, "shake": 0.34, "amp": 3.0, "push": 3.0, "straw": 26, "y": -8.0}],
			"dust": [{"t": 0.15, "x": 10.0, "n": 8}, {"t": 0.15, "x": -12.0, "n": 5, "dir": -1}],
		},
		"options": {
			"palette": ["#141834", "#242c5c", "#38479a", "#5a72d0", "#8fa8f0", "#c4d4ff", "#eef3ff", "#ffffff"],
			"stone": "#4a3f69",
			"seed": 9,
		},
	}


func create_runner(opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new(opts)


class Runner extends PFFx.PFFxRunner:
	var _c: PackedInt32Array
	var _hot: PackedInt32Array
	var _soot: int
	var _r: PFMath.PFRng
	var _st: Dictionary
	var _ps: PFSim.PFParticlePool
	var _bits: PFSim.PFBits
	var _chips: PFSim.PFBits
	var _lights: PFSim.PFLights
	var _swing: Dictionary
	var _u1: float = 0.0
	var _hw: float = 13.0
	var _x: float = 0.0
	var _lines: Array[Dictionary] = []
	var _rays: Array[Dictionary] = []
	var _t: float = 0.0
	var _hit: bool = false

	func _init(o: Dictionary) -> void:
		_c = PFColor.fit(o["palette"], 8)
		_hot = PFColor.ramp(["#fff3a6", "#ffc23d", "#ff8a2a", "#c9281f"])
		_soot = PFColor.hex("#0d0a12")
		_r = PFMath.PFRng.new(int(o["seed"]))
		_st = PFMeleeLib.stone(o["stone"])
		var floor_fn := func(_gx: float) -> float: return 0.0
		_ps = PFSim.PFParticlePool.new({"rng": _r, "ground": floor_fn})
		_bits = PFSim.PFBits.new({"ground": floor_fn})
		_chips = PFSim.PFBits.new({"ground": floor_fn})
		_lights = PFSim.PFLights.new()
		_swing = PFMeleeLib.swing({"cx": 5.0, "cy": -25.0, "R": 32.0, "sy": 1.0, "rot": 0.0, "a0": -2.25, "dir": 1.0})
		while PFMeleeLib.on_swing(_swing, float(_swing["R"]), _u1).y < -0.5 and _u1 < 4.0:
			_u1 += 0.005
		_x = PFMeleeLib.on_swing(_swing, float(_swing["R"]) - _hw * 0.5, _u1).x
		_lines = PFMeleeLib.cracks(_r, _x, 5, 24.0, 6.0, 0.0)
		var ray_angles := [-0.95, -0.6, -0.3, -0.05, 0.22, 0.5, 0.85]
		for i in ray_angles.size():
			var d := float(ray_angles[i])
			var base_l := 34.0 if i == 3 else (26.0 if (i == 2 or i == 4) else (18.0 if (i == 1 or i == 5) else 12.0))
			_rays.append({"a": -PI * 0.5 + d + _r.range_f(-0.06, 0.06), "L": base_l * _r.range_f(0.9, 1.1)})

	func _head(t_val: float) -> float:
		var x := PFMath.clamp01((t_val + 0.03) / (DROP + 0.03))
		return 0.28 * x + 0.72 * x * x

	func _wedge(p: PFPainter, t: float) -> void:
		var n := _c.size()
		var rm := float(_swing["R"]) - _hw * 0.5
		var h := _head(t)
		var u_end := _u1 * h
		var after := PFMath.smooth(DROP, DROP + 0.07, t)
		var lag_u := maxf(0.0, u_end - (0.3 + 1.05 * h))
		var t_start := lag_u + (u_end - lag_u) * after * 0.8
		if u_end - t_start < 0.03 or after >= 1.0:
			return
		var length := (u_end - t_start) * rm
		PFMeleeLib.smear(p, _swing, t_start, u_end, _hw + 1.0, func(u: float, r: float, out: Dictionary, _a: float) -> void:
			var lead := (u_end - u) * rm
			var f := lead / length
			var w := _hw * (1.0 if lead < 3.0 else pow(maxf(0.0, 1.0 - (lead - 3.0) / maxf(1.0, length - 3.0)), 0.85)) * (1.0 - after * 0.5)
			var off := (r - rm) / (w * 0.5 + 0.01)
			if w < 0.6 or absf(off) > 1.0:
				return
			var ci := 0 if lead < 2.0 else roundi(1.0 + f * 3.4 + absf(off) * 1.4 - (1.0 if off > 0.55 else 0.0) + after * 3.0)
			if ci > n - 3:
				return
			out["c"] = _c[n - 1 - maxi(0, ci)]
		)
		if after < 0.6:
			for sp_line in [[-_hw * 0.5 - 2.0, 3.0, 26.0], [-_hw * 0.5 - 5.0, 9.0, 16.0], [_hw * 0.5 + 2.0, 2.0, 30.0], [_hw * 0.5 + 5.0, 8.0, 18.0], [-1.0, length + 2.0, 14.0], [3.0, length + 4.0, 9.0]]:
				var dr := float(sp_line[0])
				var l0 := float(sp_line[1])
				var l_len := float(sp_line[2])
				var r := rm + dr
				var d := l0
				while d < l0 + l_len * (1.0 - after):
					var u := u_end - d / r
					var k := (d - l0) / l_len
					if u < 0.0:
						break
					var pt := PFMeleeLib.on_swing(_swing, r, u)
					p.dot(pt.x, pt.y, _c[6] if k < 0.25 else (_c[5] if k < 0.6 else _c[4]), (1.0 - k) * (1.0 - after))
					d += 0.5
		var hpt := PFMeleeLib.on_swing(_swing, rm, u_end)
		p.glow(hpt.x, hpt.y, 34.0, _c[4], 0.5 * (1.0 - PFMath.smooth(DROP - 0.03, DROP, t)))

	func update(dt: float, _o: Dictionary) -> void:
		_t += dt
		if not _hit and _t >= DROP:
			_hit = true
			_lights.add(_x, -5.0, 16.0, PFColor.WHITE, 0.35, 0.08)
			_lights.add(_x, -10.0, 64.0, _c[4], 0.42, 0.6)
			for _i in 15:
				var s := float(_r.sign_val())
				_bits.add({"kind": PFSim.PFBits.BitKind.CHUNK, "x": _x + s * _r.range_f(0.0, 5.0), "y": -2.0, "vx": s * _r.range_f(20.0, 105.0), "vy": -_r.range_f(110.0, 300.0), "g": 1.0, "drag": 0.35, "bounce": 0.38, "life": _r.range_f(1.25, 1.65), "a": _r.range_f(0.0, TAU), "va": _r.range_f(-16.0, 16.0), "s": float(_r.pick([1, 1, 2, 2, 3]))})
			for _i in 11:
				var a := -PI * 0.5 + _r.range_f(-1.2, 1.2)
				var sp := _r.range_f(90.0, 230.0)
				_chips.add({"kind": PFSim.PFBits.BitKind.SHARD, "x": _x + _r.range_f(-4.0, 4.0), "y": -2.0, "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 0.9, "drag": 0.5, "bounce": 0.35, "life": _r.range_f(0.9, 1.5), "s": 1.0})
			for _i in 40:
				var a := -PI * 0.5 + _r.range_f(-1.1, 1.1)
				var sp := _r.range_f(50.0, 210.0)
				var col: int = _r.pick([_st["light"], _st["body"], _st["body"], _st["shade"]])
				_ps.spawn(PFSim.Kind.GRIT, _x + _r.range_f(-4.0, 4.0), -1.0, cos(a) * sp, sin(a) * sp, _r.range_f(0.9, 1.5), col, 2.0 if _r.chance(0.4) else 1.0)
			for i in 14:
				var s := -1.0 if (i % 2) != 0 else 1.0
				var sp := _r.range_f(120.0, 260.0)
				_ps.spawn(PFSim.Kind.MOTE, _x + s * 6.0, -_r.range_f(1.0, 4.0), s * sp, -_r.range_f(0.0, 30.0), _r.range_f(0.18, 0.34), _c[6] if _r.chance(0.5) else _c[5], 0.8, _r.range_f(0.02, 0.05))
			for _i in 24:
				var a := -PI * 0.5 + _r.range_f(-1.4, 1.4)
				var sp := _r.range_f(150.0, 380.0)
				_ps.spawn(PFSim.Kind.SPARK, _x + cos(a) * 6.0, -2.0 + sin(a) * 4.0, cos(a) * sp, sin(a) * sp - 30.0, _r.range_f(0.12, 0.42), 0, 1.0, _r.range_f(0.035, 0.08))
			for i in 20:
				var s := -1.0 if (i % 2) != 0 else 1.0
				_ps.spawn(PFSim.Kind.SMOKE, _x + s * _r.range_f(2.0, 10.0), -_r.range_f(2.0, 7.0), s * _r.range_f(40.0, 125.0), -_r.range_f(2.0, 14.0), _r.range_f(0.95, 1.5), _st["dust"], _r.range_f(6.0, 9.0), _r.range_f(0.02, 0.08), PFSim.PF_BIG)
			for _i in 7:
				_ps.spawn(PFSim.Kind.SMOKE, _x + _r.range_f(-6.0, 6.0), -_r.range_f(3.0, 9.0), _r.range_f(-20.0, 20.0), -_r.range_f(30.0, 80.0), _r.range_f(1.0, 1.4), _st["dust"], _r.range_f(5.0, 7.5), _r.range_f(0.04, 0.14), PFSim.PF_BIG)
			for _i in 8:
				_ps.spawn(PFSim.Kind.DUST, _x + _r.range_f(-6.0, 6.0), -_r.range_f(1.0, 4.0), _r.range_f(-70.0, 70.0), -_r.range_f(8.0, 30.0), _r.range_f(0.35, 0.7), _st["dust"], _r.range_f(2.0, 3.5))

		_bits.update(dt)
		_chips.update(dt)
		if _hit and _t > DROP + 0.4 and _t < DROP + 1.2 and _r.chance(0.08) and not _bits.list.is_empty():
			var b: Dictionary = _r.pick(_bits.list)
			if bool(b["rest"]):
				_ps.spawn(PFSim.Kind.STAR, float(b["x"]) + _r.range_f(-1.0, 1.0), float(b["y"]) - 1.5 - float(b["s"]), 0.0, -2.0, _r.range_f(0.25, 0.45), _hot[0] if _r.chance(0.5) else PFColor.WHITE, _r.range_f(0.6, 1.6))
		for b in _bits.list:
			if bool(b["rest"]) and not bool(b["dusted"]):
				b["dusted"] = true
				for _i in 3:
					_ps.spawn(PFSim.Kind.DUST, float(b["x"]) + _r.range_f(-1.5, 1.5), -0.5, float(_r.sign_val()) * _r.range_f(8.0, 35.0), -_r.range_f(2.0, 14.0), _r.range_f(0.3, 0.6), _st["dust"], _r.range_f(1.3, 2.6))
		_ps.update(dt)
		_lights.update(dt)

	func draw_back(p: PFPainter, t: float, _o: Dictionary) -> void:
		var q := t - DROP
		if q >= 0.0:
			var fade := 1.0 - PFMath.smooth(1.3, 1.7, q)
			for x in range(-11, 12):
				var u := float(x) / 10.0
				var d := 0 if absi(x) > 10 else roundi(3.2 * (1.0 - u * u) + (PFMath.rand2(x, 4) - 0.5) * 0.8)
				for y in d:
					p.dot(_x + x, y, _soot if y == 0 else int(_st["dark"]), fade)
				if d > 0:
					p.dot(_x + x, d, int(_st["light"]) if absi(x) < 7 else int(_st["body"]), fade)
				if absi(x) >= 8:
					p.dot(_x + x, -1, int(_st["body"]) if absi(x) >= 10 else int(_st["light"]), fade)
				if absi(x) == 9 and PFMath.rand2(x, 7) < 0.7:
					p.dot(_x + x, -2, int(_st["body"]), fade)
			var k := q / 0.5
			if k < 1.0:
				var band_r := PackedInt32Array([int(_st["body"]), _c[3], _c[5], _c[7]])
				PFSim.band(p, _x, 0.5, 6.0 + 50.0 * PFMath.ease_out_cubic(k), 0.16, maxf(1.0, 2.0 * (1.0 - k)), 1.15 - k, band_r, func(g: float) -> bool: return sin(g) < 0.0)
		_ps.draw(p, "back")

	func draw(p: PFPainter, t: float, _o: Dictionary) -> void:
		var q := t - DROP
		_wedge(p, t)
		if q >= 0.0:
			var fade := 1.0 - PFMath.smooth(1.3, 1.7, q)
			for c_d in _lines:
				var reach := 30.0 * PFMath.ease_out_cubic(PFMath.clamp01((q - float(c_d["at"]) * 0.06) / 0.08)) * (0.3 if bool(c_d["fork"]) else 1.0)
				if reach > 0.0:
					PFMeleeLib.along(c_d["pts"], reach, func(x0: float, y0: float, x1: float, y1: float, _d: float) -> void:
						if q >= 0.12:
							p.line(x0, y0 + 3.0, x1, y1 + 3.0, int(_st["shade"]), fade)
						p.line(x0, y0 + 2.0, x1, y1 + 2.0, PFColor.WHITE if q < 0.05 else (_c[5] if q < 0.12 else _soot), fade)
					)
			var k := q / 0.5
			if k < 1.0:
				var band_r := PackedInt32Array([int(_st["body"]), _c[3], _c[5], _c[7]])
				PFSim.band(p, _x, 0.5, 6.0 + 50.0 * PFMath.ease_out_cubic(k), 0.16, maxf(1.0, 2.0 * (1.0 - k)), 1.15 - k, band_r, func(g: float) -> bool: return sin(g) >= 0.0)
			var d := (q - 0.045) / 0.4
			if d >= 0.0 and d < 1.0:
				var r := 12.0 + 30.0 * PFMath.ease_out_cubic(d)
				var th := maxf(1.0, 3.6 * pow(1.0 - d, 0.8))
				var a := 1.0 if d < 0.6 else (1.0 - d) / 0.4
				p.shade(_x - r - 1.0, -r - 1.0, _x + r + 1.0, 0.0, func(x: float, y: float, out: Dictionary) -> void:
					var e := r - sqrt((x - _x) * (x - _x) + y * y)
					if e < 0.0 or e > th or y > -0.5:
						return
					var v := e / th
					out["c"] = (PFColor.WHITE if v < 0.6 else _c[6]) if d < 0.1 else ((PFColor.WHITE if d < 0.45 else _c[6]) if v < 0.34 else (_c[5] if v < 0.67 else _c[4]))
					out["a"] = a
				)
				for i in 7:
					var g := -PI * (0.08 + (float(i) / 6.0) * 0.84)
					p.glow(_x + cos(g) * r, sin(g) * r, 14.0, _c[4], 0.36 * (1.0 - d))
			if q < 0.2:
				for ry in _rays:
					var rl := float(ry["L"])
					var d1 := rl * PFMath.ease_out_cubic(minf(1.0, q / 0.05))
					var d0 := rl * PFMath.smooth(0.04, 0.2, q)
					if d1 - d0 < 1.0:
						continue
					var ca := cos(float(ry["a"]))
					var sa := sin(float(ry["a"]))
					p.line(_x + ca * (2.0 + d0), -1.0 + sa * (2.0 + d0), _x + ca * d1, -1.0 + sa * d1, func(u: float) -> int:
						return PFColor.WHITE if u < 0.5 else (_c[6] if u < 0.8 else _c[5])
					)
					p.glow_line(_x + ca * d0, -1.0 + sa * d0, _x + ca * d1, -1.0 + sa * d1, 4.0, _c[5], 0.18 * (1.0 - q / 0.2))
			if q < 0.07:
				var hot := q < 0.035
				var rx := 16.0 if hot else 12.0
				var ry := 3.0 if hot else 2.0
				p.ellipse(_x, 0.0, rx + 2.0, ry + 1.0, _c[6] if hot else _c[5])
				p.ellipse(_x, 0.0, rx, ry, PFColor.WHITE if hot else _c[7])
			if q < 0.2:
				p.glow(_x, -5.0, 26.0, _c[5], 0.3 * exp(-q / 0.05))
			p.glow(_x, -1.0, 16.0, _hot[2], 0.28 * exp(-q / 0.35))

		for b in _bits.list:
			PFMeleeLib.rock(p, b, _st)
		for b in _chips.list:
			var k := float(b["life"]) / float(b["max"])
			var c := _hot[0] if k > 0.7 else (_hot[1] if k > 0.45 else (_hot[2] if k > 0.25 else _hot[3]))
			var aa := minf(1.0, k * 4.0)
			p.dot(float(b["x"]), float(b["y"]), c, aa)
			if not bool(b["rest"]):
				p.dot(float(b["x"]) - float(b["vx"]) * 0.012, float(b["y"]) - float(b["vy"]) * 0.012, _hot[3], aa)
			p.glow(float(b["x"]), float(b["y"]), 4.0, c, 0.35 * k)
		_ps.draw(p, "front")
		_lights.draw(p)
