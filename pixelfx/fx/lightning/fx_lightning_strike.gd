class_name PFFxLightningStrike
extends PFFx.PFFxEffect

const W_HALF := 120.0
const TOP_Y := -224.0
const RX := 28.0
const SY := 0.22
const REACH := 52.0
const LEAD0 := 0.48
const STEPS := 9
const MEET := -30.0
const STROKES := [{"t": 0.76, "k": 1.0}, {"t": 1.04, "k": 0.8}, {"t": 1.26, "k": 0.55}]
const FLICK := [1.0, 0.72, 0.3, 0.95, 0.5, 0.8, 0.22]


func get_fx_meta() -> Dictionary:
	return {
		"id": "lightning/lightning-strike",
		"name": "Lightning strike",
		"category": "lightning",
		"desc": "A targeted strike: a sigil charges on the floor, the scene darkens, a thick bolt slams into it, arcs race out along the cracks it splits, the channel crumbles to a scorch.",
		"size": Vector2i(240, 264),
		"origin": Vector2i(120, 228),
		"duration": 3.0,
		"loop": false,
		"fps": 30,
		"bg": "ground",
		"options": {
			"palette": PFLightningLib.VOLT.duplicate(),
			"sparks": PFLightningLib.PLASMA.duplicate(),
			"seed": 5,
		},
	}


func create_runner(opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new(opts)


class Runner extends PFFx.PFFxRunner:
	var _c: PackedInt32Array
	var _seed: int
	var _r: PFMath.PFRng
	var _ps: PFSim.PFParticlePool
	var _hot: PFSim.PFParticlePool
	var _lights: PFSim.PFLights
	var _x0: float
	var _main: Dictionary
	var _bolts: Array[Dictionary] = []
	var _tree: Array[Dictionary] = []
	var _gone: Array[float] = []
	var _t: float = 0.0
	var _struck: int = -1
	var _night := PFColor.hex("#04030a")
	var _dust := PFColor.hex("#6e6382")
	var _ash := PFColor.hex("#5b5566")
	var _stone := PFColor.ramp(["#655b7a", "#4a4263", "#342d45"])

	func _init(o: Dictionary) -> void:
		PFLightningLib._ensure_init()
		_c = PFColor.fit(o["palette"], 8)
		_seed = int(o["seed"])
		_r = PFMath.PFRng.new(_seed)
		var floor_fn := func(_x: float) -> float: return 0.0
		_ps = PFSim.PFParticlePool.new({"rng": _r, "ground": floor_fn, "sparks": o["sparks"]})
		_hot = PFSim.PFParticlePool.new({"rng": _r, "ground": floor_fn})
		_lights = PFSim.PFLights.new()
		_x0 = _r.range_f(8.0, 18.0) * (1.0 if _r.chance(0.5) else -1.0)
		_main = _keep(PFLightningLib.zigzag(_r, _x0, TOP_Y, 0.0, -1.0, 0.17, 0.5))
		var trunk: Array = _main["paths"][0]["pts"]
		var drift_fn := func(dx: float) -> Callable:
			return func(x: float, y: float) -> Array:
				return [x + dx * sin((PI * y) / TOP_Y), y]
		_bolts = [
			_main,
			PFLightningLib.bend({"paths": [{"pts": trunk, "w": 1.0}]}, drift_fn.call(1.5)),
			PFLightningLib.bend({"paths": [{"pts": trunk, "w": 1.0}]}, drift_fn.call(3.0)),
		]
		_tree = _cracks()
		var last_s: Dictionary = STROKES[STROKES.size() - 1]
		var end_pts: Array = _chan(STROKES.size() - 1)
		for i in end_pts.size():
			var y := float(end_pts[i][1])
			_gone.append(float(last_s["t"]) + 0.25 + 0.75 * (0.55 * PFMath.rand3(_seed, i, 5) + 0.45 * (1.0 - y / TOP_Y)))

	func _chan(idx: int) -> Array:
		return _bolts[idx]["paths"][0]["pts"]

	func _keep(b: Dictionary) -> Dictionary:
		var paths := []
		for q in b["paths"]:
			var pts := []
			for pt in q["pts"]:
				if absf(float(pt[0])) > W_HALF - 5.0 or float(pt[1]) > -3.0 or float(pt[1]) < TOP_Y + 6.0:
					break
				pts.append(pt)
			if float(q["w"]) >= 1.0 or pts.size() > 3:
				paths.append({"w": q["w"], "pts": q["pts"] if float(q["w"]) >= 1.0 else pts})
		return {"paths": paths}

	func _grow_crack(out: Array[Dictionary], x: float, y: float, a: float, length: float, w: float, d: float, depth: int) -> void:
		var pts := [[x, y, d]]
		var s := 0.0
		while s < length:
			a += _r.range_f(-0.32, 0.32)
			x += cos(a) * 1.5
			y = clampf(y + sin(a) * 0.45, 0.0, 5.0)
			d += 1.5
			pts.append([x, y, d])
			if depth < 2 and s > 3.0 and _r.chance(0.09):
				_grow_crack(out, x, y, a + float(_r.sign_val()) * _r.range_f(0.5, 1.2), (length - s) * _r.range_f(0.3, 0.6), w * 0.6, d, depth + 1)
			s += 1.5
		out.append({"pts": pts, "w": w})

	func _cracks() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for i in 6:
			var a := _r.range_f(-0.5, 0.7) if (i % 2) != 0 else PI + _r.range_f(-0.7, 0.5)
			_grow_crack(out, _r.range_f(-1.0, 1.0), _r.range_f(0.0, 1.0), a, REACH * _r.range_f(0.55, 1.0), 1.0, 0.0, 0)
		return out

	func _level(a: float) -> float:
		if a < 0.0:
			return 0.0
		var idx := int(floor(a * 30.0 + 0.0001))
		return float(FLICK[idx]) if idx < FLICK.size() else 0.0

	func _now() -> Dictionary:
		for i in range(STROKES.size() - 1, -1, -1):
			var st: Dictionary = STROKES[i]
			if _t >= float(st["t"]):
				var a := _t - float(st["t"])
				return {"i": i, "s": st, "a": a, "k": _level(a) * float(st["k"])}
		return {}

	func _charge() -> float:
		return pow(PFMath.clamp01(_t / float(STROKES[0]["t"])), 1.5)

	func _heat_at() -> float:
		if _struck < 0:
			return 0.0
		var best := 0.0
		for i in _struck + 1:
			var st: Dictionary = STROKES[i]
			var val := float(st["k"]) * pow(PFMath.clamp01(1.0 - (_t - float(st["t"])) / 1.6), 1.4)
			if val > best:
				best = val
		return best

	func _sigil(p: PFPainter, t: float, k: float, is_near: bool) -> void:
		var s1 := float(STROKES[0]["t"])
		var reveal := PFMath.clamp01(t / 0.22)
		var spin := t * 0.8
		var burnt := t - s1 if t > s1 else -1.0
		if burnt > 0.45:
			return
		var a0 := 1.0 if (burnt < 0.0 or burnt < 0.07) else 1.0 - (burnt - 0.07) / 0.38
		var hot := burnt >= 0.0 and burnt < 0.07
		for i in 22:
			var a := (float(i) / 22.0) * TAU + spin
			if (sin(a) >= 0.0) != is_near:
				continue
			var from_u := absf(fposmod(a - PI * 0.5 + PI, TAU) - PI) / PI
			if from_u > reveal:
				continue
			for da in [0.0, 0.06, 0.12]:
				var x := cos(a + da) * RX
				var y := sin(a + da) * RX * SY
				var col := PFColor.WHITE if hot else ((_c[6] if k > 0.7 else _c[5]) if is_near else (_c[4] if k > 0.7 else _c[3]))
				p.dot(x, y, col, a0)
				if is_near:
					p.dot(x, y + 1.0, _c[6] if hot else _c[2], a0)
			if (i % 3) == 0:
				p.glow(cos(a) * RX, sin(a) * RX * SY, 5.0, _c[4], 0.3 * k * a0)
		for j in 4:
			var a := spin * -0.5 + (float(j) * TAU) / 4.0 + PI * 0.25
			if (sin(a) >= 0.0) != is_near or reveal < 1.0:
				continue
			p.line(cos(a) * (RX - 5.0), sin(a) * (RX - 5.0) * SY, cos(a) * (RX + 5.0), sin(a) * (RX + 5.0) * SY, PFColor.WHITE if hot else (_c[6] if is_near else _c[4]), a0)
		if t > 0.3:
			var a_step := 0.0
			while a_step < TAU:
				if (sin(a_step) >= 0.0) == is_near:
					p.dot(cos(a_step) * 14.0, sin(a_step) * 14.0 * SY, PFColor.WHITE if hot else (_c[4] if is_near else _c[2]), a0 * PFMath.clamp01((t - 0.3) / 0.12))
				a_step += 0.09
		if is_near and burnt < 0.0:
			var pulse := 0.6 + 0.4 * sin(t * (10.0 + 30.0 * k))
			p.px(0.0, 0.0, PFColor.WHITE if k > 0.5 else _c[6])
			for off in [[1, 0], [-1, 0], [0, -1]]:
				p.px(float(off[0]), float(off[1]), _c[5])
			p.glow(0.0, -1.0, 10.0 + 10.0 * k, _c[5], 0.3 + 0.4 * k * pulse)

	func update(dt: float, _o: Dictionary) -> void:
		_t += dt
		for i in STROKES.size():
			var s: Dictionary = STROKES[i]
			if _struck >= i or _t < float(s["t"]):
				continue
			_struck = i
			var k := float(s["k"])
			_lights.add(0.0, -50.0, 120.0, _c[4], 0.55 * k, 0.4)
			_lights.add(0.0, -3.0, 24.0, PFColor.WHITE, 0.5 * k, 0.1)
			for _j in roundi(44.0 * k):
				var a := -PI * 0.5 + _r.range_f(-1.3, 1.3)
				var sp := _r.range_f(110.0, 320.0) * (0.65 + 0.35 * k)
				_ps.spawn(PFSim.Kind.SPARK, _r.range_f(-1.5, 1.5), -2.0, cos(a) * sp, sin(a) * sp, _r.range_f(0.2, 0.55))
			for _j in roundi(12.0 * k):
				var a := -PI * 0.5 + _r.range_f(-1.2, 1.2)
				var sp := _r.range_f(70.0, 220.0)
				_hot.spawn(PFSim.Kind.SPARK, _r.range_f(-2.0, 2.0), -1.0, cos(a) * sp, sin(a) * sp, _r.range_f(0.5, 1.0))
			for _j in roundi(5.0 * k):
				_hot.spawn(PFSim.Kind.EMBER, _r.range_f(-4.0, 4.0), -2.0, _r.range_f(-25.0, 25.0), -_r.range_f(30.0, 80.0), _r.range_f(0.8, 1.5))
			for _j in roundi(18.0 * k):
				var a := -PI * 0.5 + _r.range_f(-1.1, 1.1)
				var sp := _r.range_f(50.0, 190.0)
				var col: int = _stone[_r.int_range(0, _stone.size() - 1)]
				_ps.spawn(PFSim.Kind.GRIT, _r.range_f(-3.0, 3.0), -1.0, cos(a) * sp, sin(a) * sp, _r.range_f(1.0, 1.5), col, 2.0 if _r.chance(0.35) else 1.0)
			for _j in 8:
				_ps.spawn(PFSim.Kind.DUST, _r.range_f(-3.0, 3.0), -1.0, float(_r.sign_val()) * _r.range_f(30.0, 110.0), -_r.range_f(4.0, 24.0), _r.range_f(0.4, 0.8), _dust, _r.range_f(1.5, 3.0))
			for _j in roundi(4.0 * k):
				_ps.spawn(PFSim.Kind.SMOKE, _r.range_f(-8.0, 8.0), -4.0, _r.range_f(-10.0, 10.0), -_r.range_f(10.0, 25.0), _r.range_f(1.1, 1.6), PFColor.mix_col(_ash, _c[2], 0.3), _r.range_f(3.0, 6.0), _r.range_f(0.05, 0.25))

		if _struck >= 0 and _t < 1.7 and _r.chance(6.0 * dt):
			_ps.spawn(PFSim.Kind.SMOKE, _r.range_f(-8.0, 8.0), -2.0, _r.range_f(-4.0, 4.0), -_r.range_f(9.0, 17.0), _r.range_f(1.0, 1.3), 0, _r.range_f(2.0, 3.5))
		var end_pts := _chan(STROKES.size() - 1)
		for i in _gone.size() - 1:
			if _gone[i] <= _t and _gone[i] > _t - dt and PFMath.rand3(_seed, i, 6) < 0.5:
				var pt: Array = end_pts[i]
				_ps.spawn(PFSim.Kind.MOTE, float(pt[0]), float(pt[1]), _r.range_f(-8.0, 8.0), _r.range_f(6.0, 22.0), _r.range_f(0.4, 0.8), _c[5] if _r.chance(0.5) else _c[4], _r.range_f(0.5, 0.9))
		_ps.update(dt)
		_hot.update(dt)
		_lights.update(dt)

	func draw_back(p: PFPainter, t: float, _o: Dictionary) -> void:
		var s1 := float(STROKES[0]["t"])
		var dark := 0.5 * PFMath.smooth(0.46, 0.66, t) * (1.0 - PFMath.smooth(s1 - 0.01, s1 + 0.02, t))
		if dark > 0.01:
			for y in range(-228, 36):
				for x in range(-120, 120):
					var d := sqrt((float(x) / W_HALF) * (float(x) / W_HALF) + ((float(y) + 96.0) / 132.0) * ((float(y) + 96.0) / 132.0))
					var a := dark * (1.0 - PFMath.smooth(0.55, 1.0, d))
					if a > 0.01:
						p.blend(float(x) + 0.5, float(y) + 0.5, _night, a)

		_sigil(p, t, _charge(), false)
		if _struck >= 0:
			var s := _now()
			var front := REACH * PFMath.ease_out_cubic(PFMath.clamp01((t - s1) / 0.35))
			var t0_heat := _heat_at()
			var fade := 1.0 - PFMath.smooth(2.3, 2.95, t)
			var elec := 0.0
			if not s.is_empty() and float(s["a"]) < 0.14:
				elec = float(s["s"]["k"]) * (1.0 - float(s["a"]) / 0.14)
			for br in _tree:
				for pt in br["pts"]:
					var x := float(pt[0])
					var y := float(pt[1])
					var d := float(pt[2])
					if d > front:
						break
					var q := d / REACH
					var n := PFMath.rand3(roundi(x * 2.0), roundi(y * 2.0), 9)
					var fresh := d > front - 6.0 and front < REACH
					var tv := t0_heat * (1.15 - q) * (0.8 if float(br["w"]) < 1.0 else 1.0) - n * 0.25
					var c: int
					if fresh or (elec > 0.3 and n < 0.85):
						c = PFColor.WHITE if q < 0.5 else _c[6]
					else:
						var hc := PFLightningLib.heat(tv)
						c = hc if hc != 0 else PFLightningLib._soot2
					p.dot(x, y + 1.0, PFLightningLib._soot, fade)
					p.dot(x, y, c, fade)
					if float(br["w"]) >= 1.0 and d < 9.0:
						p.dot(x, y + 2.0, PFLightningLib._soot, fade)
					if (fresh or elec > 0.3) and (roundi(d) & 3) == 0:
						p.glow(x, y, 7.0, _c[5], 0.4)
					elif tv > 0.2 and (roundi(d) & 3) == 0:
						p.glow(x, y, 5.0, c, 0.2 * tv)
			PFLightningLib.scorch(p, 0.0, 0.0, 12.0, t0_heat, fade)
			if t0_heat > 0.0:
				p.glow(0.0, -2.0, 34.0, PFLightningLib.heat(0.55), 0.3 * t0_heat)
		_ps.draw(p, "back")
		_hot.draw(p, "back")

	func draw(p: PFPainter, t: float, _o: Dictionary) -> void:
		var s := _now()
		var f := int(floor(t * 30.0 + 0.0001))
		var k := _charge()
		var s1 := float(STROKES[0]["t"])
		_sigil(p, t, k, true)

		if t > 0.15 and t < s1:
			var r := PFMath.rng([_seed, 61, f])
			for _i in roundi(1.0 + 4.0 * k):
				var a := r.range_f(0.0, TAU)
				var x := cos(a) * RX
				var y := sin(a) * RX * SY
				PFLightningLib.crackle(p, PFLightningLib.zigzag(r, x, y, x + r.range_f(-2.5, 2.5), y - r.range_f(4.0, 9.0) * (0.6 + k), 0.45, 0.3), 0.45 + 0.4 * k, _c, 0.3)
			p.glow(0.0, -2.0, 36.0, _c[4], 0.12 + 0.3 * k)

		if t >= LEAD0 and t < s1:
			var u := PFMath.clamp01((t - LEAD0) / (s1 - LEAD0))
			var st := mini(STEPS, int(floor(u * float(STEPS))) + 1)
			var fresh := 1.0 - fmod(u * float(STEPS), 1.0)
			var reach_y := TOP_Y + (MEET - TOP_Y) * pow(float(st) / float(STEPS), 1.2)
			var prev_y := TOP_Y + (MEET - TOP_Y) * pow(float(st - 1) / float(STEPS), 1.2)
			for q in _main["paths"]:
				var tk := float(q["w"]) >= 1.0
				var pts: Array = q["pts"]
				for i in pts.size() - 1:
					var ax := float(pts[i][0])
					var ay := float(pts[i][1])
					var bx := float(pts[i + 1][0])
					var by := float(pts[i + 1][1])
					if by > reach_y:
						if ay <= reach_y and i > 0:
							p.px(ax, ay, PFColor.WHITE)
							p.glow(ax, ay, 7.0, _c[5], 0.5 * fresh + 0.15)
						break
					var young := by > prev_y
					var col := ((_c[6] if tk else _c[5]) if fresh > 0.4 else _c[4]) if young else (_c[3] if tk else _c[2])
					p.line(ax, ay, bx, by, col)
					if (i % 4) == 0 and ay > TOP_Y + 14.0:
						p.glow(ax, ay, 8.0 if young else 5.0, _c[4], 0.3 * fresh + 0.1 if young else 0.12)
			if t > 0.62:
				var h := -MEET * PFMath.ease_out_quad((t - 0.62) / (s1 - 0.62))
				var r := PFMath.rng([_seed, 77, f])
				var b := PFLightningLib.zigzag(r, 0.0, -1.0, r.range_f(-2.0, 2.0), -maxf(3.0, h), 0.3, 0.3)
				var bpts: Array = b["paths"][0]["pts"]
				var tip: Array = bpts[bpts.size() - 1]
				PFLightningLib.crackle(p, b, 0.85, _c, 0.45)
				p.px(float(tip[0]), float(tip[1]), PFColor.WHITE)
				p.glow(float(tip[0]), float(tip[1]), 9.0, _c[5], 0.5)

		var next_idx := -1
		for i in STROKES.size():
			if float(STROKES[i]["t"]) > t:
				next_idx = i
				break
		if next_idx > 0 and t > float(STROKES[next_idx]["t"]) - 0.06:
			var next_t := float(STROKES[next_idx]["t"])
			var tr := _chan(next_idx)
			var u := (t - (next_t - 0.06)) / 0.06
			var i1 := int(floor(u * float(tr.size())))
			PFLightningLib.trace(p, tr, _c[3], 1.0)
			PFLightningLib.trace(p, tr, _c[6], 1.0, i1 - 18, i1)
			var gi := maxi(0, i1 - 18)
			while gi < mini(tr.size(), i1):
				if float(tr[gi][1]) > TOP_Y + 14.0:
					p.glow(float(tr[gi][0]), float(tr[gi][1]), 9.0, _c[4], 0.35)
				gi += 4
		elif not s.is_empty() and float(s["k"]) > 0.0:
			var si := int(s["i"])
			var sa := float(s["a"])
			var sk := float(s["k"])
			var hero := si == 0 and sa < (1.0 / 30.0)
			PFLightningLib.stroke(p, _bolts[si], sk, _c, 1.5 if si == 0 else 1.2, {"hero": hero, "core": (1.2 if hero else 0.8) if sk > 0.6 else 0.0, "minY": TOP_Y + 14.0})
			var r := 4.5 * sk
			p.circle(0.0, -1.0, r + 1.5, _c[2])
			p.circle(0.0, -1.0, r + 0.5, _c[5])
			p.circle(0.0, -1.0, r * 0.65, PFColor.WHITE)
			if sa < 0.07:
				PFSim.sparkle(p, 0.0, -2.0, roundi(12.0 * sk * (1.0 - sa / 0.07)), _c[6], _c[4], 0.25)
			p.glow(0.0, -16.0, 96.0, _c[3], 0.42 * sk)
			p.glow(0.0, -3.0, 22.0, _c[5], 0.3 * sk)
			if hero:
				p.glow(_x0 * 0.5, -110.0, 170.0, _c[3], 0.3)
		elif not s.is_empty():
			var si := int(s["i"])
			var sa := float(s["a"])
			var crumble := si == STROKES.size() - 1
			var cool := PFMath.clamp01((sa - 0.23) / 0.45)
			var tr := _chan(si)
			var last_t := float(STROKES[STROKES.size() - 1]["t"])
			for i in tr.size() - 1:
				if crumble and t >= _gone[i]:
					continue
				var h := (1.0 - PFMath.clamp01((t - last_t - 0.23) / maxf(0.001, _gone[i] - last_t - 0.23))) if crumble else (1.0 - cool)
				p.line(float(tr[i][0]), float(tr[i][1]), float(tr[i + 1][0]), float(tr[i + 1][1]), _c[5] if h > 0.7 else (_c[4] if h > 0.4 else (_c[3] if h > 0.15 else _c[2])))
				if (i % 6) == 0 and h > 0.3 and float(tr[i][1]) > TOP_Y + 14.0:
					p.glow(float(tr[i][0]), float(tr[i][1]), 6.0, _c[4], 0.15 * h)

		if not s.is_empty() and float(s["a"]) < 0.4:
			var si := int(s["i"])
			var sa := float(s["a"])
			var r := PFMath.rng([_seed, 91, f])
			var run := REACH * PFMath.ease_out_cubic(PFMath.clamp01(sa / 0.35)) if si == 0 else REACH * PFMath.clamp01(sa / 0.22)
			for br in _tree:
				if float(br["w"]) < 1.0 or r.next() < 0.3:
					continue
				var bpts: Array = br["pts"]
				var i1 := -1
				for idx in bpts.size():
					if float(bpts[idx][2]) > run:
						i1 = idx
						break
				var j1 := bpts.size() if i1 < 0 else i1
				var j0 := maxi(0, j1 - r.int_range(7, 13))
				var pts := []
				for idx in range(j0, j1):
					pts.append([float(bpts[idx][0]) + r.range_f(-0.6, 0.6), float(bpts[idx][1]) - 1.5 - r.range_f(0.0, 2.5)])
				if pts.size() > 1:
					PFLightningLib.crackle(p, {"paths": [{"pts": pts, "w": 1.0}]}, 0.9 * (1.0 - sa / 0.4) + 0.1, _c, 0.35)

		_ps.draw(p, "front")
		_hot.draw(p, "front")
		_lights.draw(p)
