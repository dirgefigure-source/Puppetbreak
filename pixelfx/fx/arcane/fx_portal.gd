class_name PFFxPortal
extends PFFx.PFFxEffect

const D := 2.4


func get_fx_meta() -> Dictionary:
	return {
		"id": "arcane/portal",
		"name": "Portal",
		"category": "arcane",
		"desc": "An upright rift: fibrous spiral arms wind down into the dark, a lit rim wobbles, motes and streaks are pulled in, the floor glows.",
		"size": Vector2i(152, 116),
		"origin": Vector2i(76, 106),
		"duration": D,
		"loop": true,
		"fps": 30,
		"bg": "ground",
		"options": {
			"palette": PFColor.PAL["arcane"].duplicate(),
			"width": 17.0,
			"height": 29.0,
			"seed": 4,
		},
	}


func create_runner(_opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new()


class Runner extends PFFx.PFFxRunner:
	static func _wrap_pi(a: float) -> float:
		return a - TAU * floor((a + PI) / TAU)

	func _setup(t: float, o: Dictionary) -> Dictionary:
		var c := PFColor.fit(o["palette"], 8)
		var rx := float(o["width"])
		var ry := float(o["height"])
		var ph := t / D
		var s := int(o["seed"])
		var cy := -(ry + 5.0)
		var rim_fn := func(th: float) -> float:
			return 1.0 + 0.05 * PFMath.tile_noise((th / TAU) * 10.0 + ph * 10.0, ph * 4.0, 10, 4, s) + 0.018 * sin(th * 3.0 - ph * TAU * 2.0)
		var at_fn := func(th: float, rho: float) -> Vector2:
			var out_v := maxf(0.0, rho - 1.0)
			var k := minf(1.0, rho)
			return Vector2(cos(th) * (k * rx + out_v * 21.0), minf(-1.0, cy + sin(th) * (k * ry + out_v * 16.0)))
		var spots := [ph * TAU * 2.0 - 0.6, ph * TAU * 2.0 + PI - 0.6]
		var hot_fn := func(th: float) -> float:
			var d0 := _wrap_pi(th - float(spots[0]))
			var d1 := _wrap_pi(th - float(spots[1]))
			return maxf(exp(-(d0 * d0) / 0.12), 0.85 * exp(-(d1 * d1) / 0.08)) + 0.35 * maxf(0.0, cos(th + 2.3))
		return {"C": c, "rx": rx, "ry": ry, "ph": ph, "S": s, "CY": cy, "rim": rim_fn, "at": at_fn, "hot": hot_fn, "spots": spots}

	func _rift(p: PFPainter, s: Dictionary) -> void:
		var c: PackedInt32Array = s["C"]
		var rx := float(s["rx"])
		var ry := float(s["ry"])
		var ph := float(s["ph"])
		var cy := float(s["CY"])
		var rim_fn: Callable = s["rim"]
		var hot_fn: Callable = s["hot"]

		p.shade(-rx - 4.0, cy - ry - 4.0, rx + 4.0, cy + ry + 4.0, func(x: float, y: float, out: Dictionary) -> void:
			var u := x / rx
			var v := (y - cy) / ry
			var r := sqrt(u * u + v * v)
			if r < 1e-6:
				r = 1e-6
			var th := atan2(v, u)
			var r0 := float(rim_fn.call(th))
			var g := sqrt((u / rx) * (u / rx) + (v / ry) * (v / ry)) / r
			var e := (r - r0) / g
			var h := float(hot_fn.call(th))
			if e > 2.5:
				return
			if e > 1.5:
				if h > 0.6:
					out["c"] = c[3]
					out["a"] = 0.5
				return
			if e > 0.5:
				out["c"] = c[4] if h > 0.5 else c[2]
				return
			if e > -0.5:
				out["c"] = PFColor.WHITE if h > 0.42 else c[6]
				out["k"] = 0.25 + 0.4 * h
				return
			var d := r / r0
			var z := -log(maxf(0.02, d))
			var phi := 3.0 * th + 6.5 * z - TAU * 3.0 * ph
			var c1 := 0.5 + 0.5 * cos(phi)
			var c2 := 0.5 + 0.5 * cos(phi + PI + 0.6 * z)
			var lit := pow(d, 1.5)
			var sink := PFMath.smooth(0.2, 0.62, d)
			var knot := pow(maxf(0.0, cos(4.0 * z - phi / 3.0 + TAU * 5.0 * ph)), 6.0)
			var st := PFMath.smooth(0.4, 0.7, d) + 0.6 * PFMath.smooth(0.8, 0.95, d)
			var crest := pow(c1, 16.0) * (0.6 + 5.6 * lit) * (1.0 + 0.5 * knot) * sink
			st += crest + pow(c1, 5.0) * 1.1 * lit
			st += pow(c2, 18.0) * (0.3 + 1.8 * lit) * sink
			st += pow(0.5 + 0.5 * cos(TAU * (z * 1.5 - ph * 2.0)), 20.0) * 1.3 * sink * (1.0 - 0.5 * c1)
			st += pow(0.5 + 0.5 * cos(3.0 * phi + 2.0 * z + 1.3), 10.0) * 1.1 * lit * sink
			st += 2.2 * pow(PFMath.smooth(0.8, 1.0, d), 2.0) * (0.75 + 0.45 * h)
			out["c"] = PFArcaneLib.tone(c, st / 7.0, x, y, 0.0, 0.65)
			if crest > 2.2:
				out["k"] = 0.12 + 0.05 * crest
		)

	func _well(p: PFPainter, s: Dictionary) -> void:
		var c: PackedInt32Array = s["C"]
		var rx := float(s["rx"])
		var ry := float(s["ry"])
		var ph := float(s["ph"])
		var s_seed := int(s["S"])
		var cy := float(s["CY"])
		var rim_fn: Callable = s["rim"]
		PFSim.cycle(ph * D, D, 18, s_seed * 7 + 5, func(g: PFMath.PFRng) -> float: return g.range_f(1.1, 1.8), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var q := age / life
			var th := r.range_f(0.0, TAU) + q * 2.6
			var rho := 0.92 * (1.0 - PFMath.ease_in_quad(q) * 0.9)
			var r0 := float(rim_fn.call(th))
			var x := cos(th) * rho * r0 * rx
			var y := cy + sin(th) * rho * r0 * ry
			var tw := sin(ph * TAU * float(r.int_range(14, 22)) + r.range_f(0.0, TAU))
			var a := minf(1.0, q * 6.0) * (1.0 if rho > 0.25 else rho / 0.25)
			if tw > -0.3:
				p.dot(x, y, PFColor.WHITE if (rho > 0.6 and tw > 0.6) else (c[6] if rho > 0.45 else c[5]), a)
		)

	func _orbit(p: PFPainter, s: Dictionary) -> void:
		var c: PackedInt32Array = s["C"]
		var rx := float(s["rx"])
		var ry := float(s["ry"])
		var ph := float(s["ph"])
		var s_seed := int(s["S"])
		var cy := float(s["CY"])
		for i in 7:
			var k := fposmod(ph * 2.0 + float(i) / 7.0, 1.0)
			var th := fmod(float(i) * 2.39 + float(s_seed), TAU) + ph * TAU * 2.0 + k * 2.5
			var rho := 1.2 + 0.35 * fmod(float(i) * 0.618, 1.0) - 0.3 * PFMath.ease_in_quad(k)
			var x := cos(th) * rho * rx
			var y := cy + sin(th) * rho * ry
			var a := minf(1.0, sin(k * PI) * 2.2)
			PFArcaneLib.mote(p, x, y, -sin(th) * rx * 10.0, cos(th) * ry * 10.0, c[6] if (i % 3) != 0 else PFColor.WHITE, 0.6, a, 0.3)

	func _infall(p: PFPainter, s: Dictionary) -> void:
		var c: PackedInt32Array = s["C"]
		var ph := float(s["ph"])
		var s_seed := int(s["S"])
		var rim_fn: Callable = s["rim"]
		var at_fn: Callable = s["at"]
		var t := ph * D

		PFSim.cycle(t, D, 60, s_seed * 7 + 1, func(g: PFMath.PFRng) -> float: return g.range_f(0.3, 0.5), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var a0 := r.range_f(0.0, TAU)
			var d0 := r.range_f(1.8, 3.0)
			var spin := r.range_f(0.8, 1.8) * (1.0 if r.chance(0.8) else 0.35)
			var sz := r.range_f(0.8, 1.5)
			var hue := r.next()
			var q := age / life
			var q2 := minf(1.0, q + 0.015)
			var p1: Vector2 = at_fn.call(a0 + spin * q * q, d0 * (1.0 - pow(q, 1.4)))
			var p2: Vector2 = at_fn.call(a0 + spin * q2 * q2, d0 * (1.0 - pow(q2, 1.4)))
			var vx := (p2.x - p1.x) / (0.015 * life)
			var vy := (p2.y - p1.y) / (0.015 * life)
			var rho := d0 * (1.0 - pow(q, 1.4))
			var r0 := float(rim_fn.call(a0 + spin * q * q))
			var fade := minf(1.0, q * 5.0)
			if rho > r0 + 0.06:
				var col := PFColor.WHITE if hue < 0.25 else (c[6] if hue < 0.55 else (c[5] if hue < 0.8 else c[4]))
				PFArcaneLib.mote(p, p1.x, p1.y, vx, vy, col, sz if hue < 0.8 else sz * 1.4, fade, 0.4 if hue < 0.8 else 0.15)
			elif rho > 0.3:
				p.dot(p1.x, p1.y, c[6] if rho > 0.65 else c[5], rho)
		)

		PFSim.cycle(t, D, 12, s_seed * 7 + 2, func(g: PFMath.PFRng) -> float: return g.range_f(0.36, 0.5), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var a0 := r.range_f(0.0, TAU)
			var d0 := r.range_f(2.3, 3.0)
			var spin := r.range_f(0.2, 0.5)
			var qc := sqrt(1.0 - 1.05 / d0)
			var q := age / life
			if q < qc:
				var p1: Vector2 = at_fn.call(a0 + spin * q * q, d0 * (1.0 - q * q))
				var p2: Vector2 = at_fn.call(a0 + spin * (q + 0.015) * (q + 0.015), d0 * (1.0 - (q + 0.015) * (q + 0.015)))
				PFArcaneLib.streak(p, p1.x, p1.y, (p2.x - p1.x) / (0.015 * life), (p2.y - p1.y) / (0.015 * life), c[6], minf(1.0, q * 5.0))
			else:
				var k := 1.0 - (q - qc) / (1.0 - qc)
				var pc: Vector2 = at_fn.call(a0 + spin * qc * qc, d0 * (1.0 - qc * qc))
				if k > 0.55:
					p.px(pc.x, pc.y, PFColor.WHITE)
				p.glow(pc.x, pc.y, 7.0, c[6], 0.6 * k * k)
		)

	func _skaters(p: PFPainter, s: Dictionary) -> void:
		var c: PackedInt32Array = s["C"]
		var ph := float(s["ph"])
		var s_seed := int(s["S"])
		var foot := float(s["CY"]) + float(s["ry"])
		PFSim.cycle(ph * D, D, 14, s_seed * 7 + 3, func(g: PFMath.PFRng) -> float: return g.range_f(0.7, 1.1), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var side := float(r.sign_val())
			var x0 := side * r.range_f(22.0, 50.0)
			var y0 := -1.0 - r.range_f(0.0, 1.5)
			var q := age / life
			var e := PFMath.ease_in_cubic(q)
			var x := x0 * (1.0 - e)
			var y := y0 + (foot + 2.0) * PFMath.smooth(0.55, 1.0, q)
			var qb := maxf(0.0, q - 0.04)
			var xb := x0 * (1.0 - PFMath.ease_in_cubic(qb))
			var yb := y0 + (foot + 2.0) * PFMath.smooth(0.55, 1.0, qb)
			var big := r.chance(0.3)
			PFArcaneLib.mote(p, x, y, (x - xb) * 25.0, (y - yb) * 25.0, c[6] if big else c[5], 0.9 if big else 0.6, minf(1.0, q * 4.0) * (1.0 - PFMath.smooth(0.85, 1.0, q)), 0.3)
		)

	func _floor(p: PFPainter, s: Dictionary) -> void:
		var c: PackedInt32Array = s["C"]
		var ph := float(s["ph"])
		var pulse := 0.85 + 0.15 * sin(ph * TAU * 2.0)
		for x in range(-36, 37):
			var u := absf(float(x) + 0.5) / 36.0
			var a := (1.0 if u < 0.55 else 1.0 - (u - 0.55) / 0.45) * (0.8 + 0.2 * pulse)
			p.dot(x, 0, PFColor.WHITE if u < 0.2 else (c[6] if u < 0.5 else c[5]), a)
			if u < 0.3:
				p.dot(x, 1, c[5] if u < 0.15 else c[4], 1.0 if u < 0.15 else 0.5)

	func draw_back(p: PFPainter, t: float, o: Dictionary) -> void:
		_floor(p, _setup(t, o))

	func draw(p: PFPainter, t: float, o: Dictionary) -> void:
		var s := _setup(t, o)
		var c: PackedInt32Array = s["C"]
		var cy := float(s["CY"])
		var rx := float(s["rx"])
		var ry := float(s["ry"])
		var ph := float(s["ph"])
		var rim_fn: Callable = s["rim"]
		var spots: Array = s["spots"]
		var pulse := 0.85 + 0.15 * sin(ph * TAU * 2.0)

		_rift(p, s)
		_well(p, s)
		_orbit(p, s)
		_infall(p, s)
		_skaters(p, s)

		p.glow(0.0, cy, ry * 5.0, c[4], 0.17 * pulse)
		p.glow(0.0, cy, ry * 2.6, c[4], 0.1 * pulse)
		for i in 16:
			var th := (float(i) / 16.0) * TAU
			var r0 := float(rim_fn.call(th)) * 1.08
			p.glow(cos(th) * r0 * rx, cy + sin(th) * r0 * ry, 15.0, c[4], 0.15 * pulse)
		for th_v in spots:
			var th := float(th_v)
			var r0 := float(rim_fn.call(th))
			p.glow(cos(th) * r0 * rx, cy + sin(th) * r0 * ry, 16.0, c[6], 0.42)
		for i in range(-3, 4):
			p.glow(float(i * 7), -1.0, 16.0, c[5], 0.12 * pulse)
