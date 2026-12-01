class_name PFFxFrostNova
extends PFFx.PFFxEffect

const CHARGE := 0.42
const SPREAD := 0.62
const HOLD := 1.95
const MELT := 0.7
const CORE_Y := -24.0
const RINGS := [
	{"q": [0.15, 0.24], "h": [24.0, 32.0], "w": [10.0, 13.0], "n": 2, "kids": 2},
	{"q": [0.36, 0.52], "h": [13.0, 19.0], "w": [7.0, 9.0], "n": 3, "kids": 1},
	{"q": [0.62, 0.9], "h": [5.0, 10.0], "w": [4.0, 6.0], "n": 4, "kids": 0},
]


func _merge(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in extra.keys():
		out[k] = extra[k]
	return out


func get_fx_meta() -> Dictionary:
	var high := {"turn": 1.15, "crouch": 0.0, "fx": -7.0, "fy": -44.0, "bx": 8.0, "by": -44.0, "ffx": -5.0, "fbx": 6.0}
	var slam := {"turn": 1.15, "crouch": 8.0, "lean": 3.0, "fx": -9.0, "fy": -8.0, "bx": 11.0, "by": -8.0, "ffx": -8.0, "fbx": 9.0}
	var ease_p := {"turn": 1.0, "crouch": 2.0, "fx": -8.0, "fy": -17.0, "bx": 9.0, "by": -17.0, "ffx": -4.0, "fbx": 5.0}
	return {
		"id": "ice/frost-nova",
		"name": "Frost nova",
		"category": "ice",
		"desc": "Frost spirals into a spinning snowflake, then a wave blooms three rings of ice crystals round the caster; snow drifts, frost creeps, and the ice melts back into the floor.",
		"size": Vector2i(288, 192),
		"origin": Vector2i(144, 150),
		"duration": 3.4,
		"loop": false,
		"fps": 30,
		"bg": "ground",
		"actor": 2,
		"act": {
			"target": {"x": 76.0},
			"poses": [
				[-0.34, PFActor.READY.duplicate()],
				[-0.04, _merge(high, {"crouch": 2.0, "fy": -36.0, "by": -36.0})],
				[0.36, high],
				[0.42, slam, "snap"],
				[0.9, _merge(slam, {"crouch": 7.0})],
				[1.9, _merge(slam, {"crouch": 6.0})],
				[2.6, ease_p],
				[3.4, PFActor.READY.duplicate()],
			],
			"hits": [
				{"t": 0.42, "stop": 0.1, "shake": 0.26, "amp": 2.0, "target": false},
				{"t": 0.66, "push": 0.9, "straw": 6, "y": -10.0, "skin": "ice", "shiver": 1.7},
				{"t": 2.9, "push": 0.2, "straw": 0, "flash": 0.0, "skin": null},
			],
			"dust": [{"t": 0.42, "x": 10.0, "n": 5, "dir": 1, "c": "#d8f2ff"}, {"t": 0.42, "x": -10.0, "n": 5, "dir": -1, "c": "#d8f2ff"}],
		},
		"options": {
			"palette": ["#151a3d", "#212f6b", "#2c58aa", "#3a8bd8", "#62c8f4", "#a6ecff", "#dcfbff", "#ffffff"],
			"reach": 104.0,
			"seed": 4,
		},
	}


func create_runner(opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new(opts)


class Runner extends PFFx.PFFxRunner:
	var _c: PackedInt32Array
	var _dim: PackedInt32Array
	var _reach: float
	var _r: PFMath.PFRng
	var _ps: PFSim.PFParticlePool
	var _bits: PFSim.PFBits
	var _lights: PFSim.PFLights
	var _sites: Array[Dictionary] = []
	var _t: float = 0.0
	var _released: bool = false

	func _init(o: Dictionary) -> void:
		_c = PFColor.fit(o["palette"], 8)
		_dim = PackedInt32Array([_c[0], _c[0], _c[1], _c[2], _c[3], _c[4], _c[5], _c[6]])
		_reach = float(o["reach"])
		_r = PFMath.PFRng.new(int(o["seed"]))
		var floor_fn := func(_x: float) -> float: return 0.0
		_ps = PFSim.PFParticlePool.new({"rng": _r, "ground": floor_fn, "sparks": [_c[7], _c[6], _c[5], _c[4]], "haze": _c[5]})
		_bits = PFSim.PFBits.new({"ground": floor_fn})
		_lights = PFSim.PFLights.new()

		for side in [-1, 1]:
			for ri in RINGS.size():
				var ring_d: Dictionary = RINGS[ri]
				var q_arr: Array = ring_d["q"]
				var h_arr: Array = ring_d["h"]
				var w_arr: Array = ring_d["w"]
				var n_cnt := int(ring_d["n"])
				var kids := int(ring_d["kids"])
				for i in n_cnt:
					var q := float(q_arr[0]) + ((float(q_arr[1]) - float(q_arr[0])) * (float(i) + _r.range_f(0.2, 0.8))) / float(n_cnt)
					var h := _r.range_f(float(h_arr[0]), float(h_arr[1]))
					var w := _r.range_f(float(w_arr[0]), float(w_arr[1]))
					var parts := [{"dx": 0.0, "h": h, "w": w, "lean": float(side) * h * _r.range_f(0.1, 0.28)}]
					for k in kids:
						var s: int = -side if (k % 2) != 0 else side
						var kh := h * _r.range_f(0.4, 0.62)
						parts.push_front({"dx": float(s) * _r.range_f(0.3, 0.5) * w, "h": kh, "w": w * 0.62, "lean": float(s) * kh * _r.range_f(0.35, 0.6)})
					_sites.append({
						"x": float(side) * q * _reach,
						"d": q * _reach,
						"h": h,
						"back": ((i + ri + (1 if side > 0 else 0)) % 2) == 1,
						"t0": _reached_at(q * _reach) + _r.range_f(0.0, 0.03),
						"up": false,
						"parts": parts,
						"phase": _r.next(),
					})

	func _front(t_val: float) -> float:
		if t_val < CHARGE:
			return 0.0
		return _reach * (1.0 - pow(1.0 - PFMath.clamp01((t_val - CHARGE) / SPREAD), 3.0))

	func _reached_at(d: float) -> float:
		return CHARGE + SPREAD * (1.0 - pow(1.0 - minf(1.0, d / _reach), 1.0 / 3.0))

	func _sink(tt: float) -> float:
		return PFMath.smooth(HOLD, HOLD + MELT, tt)

	func _frost(p: PFPainter, x0: float, x1: float, a: float, edge: float) -> void:
		for x in range(int(floor(x0)), int(ceil(x1)) + 1):
			var d := absf(float(x) + 0.5)
			var q := d / _reach
			var k := PFMath.clamp01((a * 1.15 - q) / 0.15)
			if k <= 0.0:
				continue
			var h := PFMath.rand2(x, 17)
			var fresh := edge > 0.0 and d > edge - 3.0
			var tuft := roundi((1.0 + PFMath.rand2(x, 5) * 3.0) * (1.0 - q * 0.6)) if h < 0.45 else 0
			var depth := (4.0 + PFMath.rand2(x, 11) * 4.0) * (1.0 - q * 0.5)
			p.dot(x, 0, PFColor.WHITE if (fresh or h < 0.25) else _c[6], k)
			for j in range(1, tuft + 1):
				p.dot(x, -j, PFColor.WHITE if j == tuft else _c[5], k)
			if tuft > 1 and PFMath.rand2(x, 9) < 0.5:
				p.dot(x + (-1 if PFMath.rand2(x, 3) < 0.5 else 1), -tuft + 1, _c[6], k)
			for j in range(1, int(floor(depth)) + 1):
				var v := float(j) / depth
				var col := PFColor.WHITE if PFMath.rand2(x * 31 + j, 7) < 0.06 else (_c[6] if v < 0.25 else (_c[5] if v < 0.55 else _c[4]))
				p.dot(x, j, col, k * (1.1 - v) * (1.3 if fresh else 1.0))

	func _snowflake(p: PFPainter, x: float, y: float, l: float, spin: float, k: float) -> void:
		if l < 0.8:
			return
		for i in 6:
			var a := spin + (float(i) * TAU) / 6.0
			var ca := cos(a)
			var sa := sin(a)
			var d := 0.0
			while d <= l:
				p.dot(x + ca * d, y + sa * d, PFColor.WHITE if d < l * 0.4 else _c[6], k + 0.2)
				d += 0.5
			if l > 3.0:
				for s: float in [-1.0, 1.0]:
					var bx := x + ca * l * 0.6
					var by := y + sa * l * 0.6
					var ba: float = a + s * 0.9
					var bd := 0.0
					while bd <= l * 0.35:
						p.dot(bx + cos(ba) * bd, by + sin(ba) * bd, _c[5], k)
						bd += 0.5
		p.px(x, y, PFColor.WHITE)
		p.glow(x, y, 10.0 + l * 3.0, _c[5], 0.35 + 0.5 * k)

	func _draw_crystals(p: PFPainter, back: bool) -> void:
		var m := _sink(_t)
		if m >= 1.0:
			return
		for s in _sites:
			if not bool(s["up"]) or bool(s["back"]) != back:
				continue
			var g := PFMath.ease_out_back(PFMath.clamp01((_t - float(s["t0"])) / 0.1), 2.6)
			var is_white := _t < float(s["t0"]) + 0.03
			var sw := fposmod((_t - float(s["t0"])) * 0.7 + float(s["phase"]) * 3.0, 1.6) / 0.5
			for q in s["parts"]:
				PFSim.crystal(p, float(s["x"]) + float(q["dx"]), -1.0 if back else 0.0, float(q["h"]) * g * (1.0 - m), float(q["w"]) * (1.0 - m * 0.3), float(q["lean"]) * g * (1.0 - m), _dim if back else _c, {"white": is_white, "glint": sw if sw <= 1.0 else -1.0})

	func _draw_ring(p: PFPainter, back: bool) -> void:
		if _t < CHARGE:
			return
		var u := PFMath.clamp01((_t - CHARGE) / (SPREAD + 0.15))
		if u >= 1.0:
			return
		var fr := _front(_t)
		PFSim.band(p, 0.0, 0.0, fr + 2.0, 0.16, maxf(2.0, 10.0 * pow(1.0 - u, 0.7)), 1.0 if u < 0.75 else (1.0 - u) / 0.25, _c, func(g: float) -> bool: return (sin(g) < 0.0) == back, _t - CHARGE < 0.1)
		if not back:
			for s in [-1.0, 1.0]:
				p.glow(s * (fr + 2.0), -2.0, 22.0, _c[5], 0.55 * (1.0 - u))

	func update(dt: float, _o: Dictionary) -> void:
		_t += dt
		if _t < CHARGE - 0.06:
			if _r.chance(0.9):
				var a := _r.range_f(0.0, TAU)
				var d := _r.range_f(26.0, 58.0)
				var tm := _r.range_f(0.2, 0.3)
				var v := (d * 3.0) / (exp(3.0 * tm) - 1.0)
				var x := cos(a) * d
				var y := minf(CORE_Y + sin(a) * d * 0.8, -2.0)
				var l := sqrt(x * x + (y - CORE_Y) * (y - CORE_Y))
				if l <= 0.0:
					l = 1.0
				_ps.spawn(PFSim.Kind.STREAK, x, y, (-x / l) * v, ((CORE_Y - y) / l) * v, tm, _c[6] if _r.chance(0.5) else _c[5])
			if _r.chance(0.14):
				var s := float(_r.sign_val())
				_ps.spawn(PFSim.Kind.VAPOUR, s * _r.range_f(28.0, 60.0), -_r.range_f(0.0, 2.0), -s * _r.range_f(35.0, 70.0), -_r.range_f(0.0, 3.0), _r.range_f(0.35, 0.5), _c[6], _r.range_f(2.0, 3.0))

		if _t >= CHARGE and not _released:
			_released = true
			_lights.add(0.0, CORE_Y, 84.0, _c[4], 0.8, 0.55)
			_lights.add(0.0, CORE_Y, 45.0, PFColor.WHITE, 0.7, 0.12)
			for _i in 22:
				var a := _r.range_f(-PI, 0.25)
				var sp := _r.range_f(110.0, 280.0)
				_bits.add({"kind": PFSim.PFBits.BitKind.SHARD, "x": _r.range_f(-3.0, 3.0), "y": CORE_Y, "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 0.7, "drag": 0.6, "bounce": 0.3, "life": _r.range_f(0.9, 1.5), "a": _r.range_f(0.0, TAU), "va": _r.range_f(-20.0, 20.0), "s": _r.range_f(1.5, 3.5), "c": _r.pick([_c[7], _c[6], _c[5]])})
			for _i in 14:
				var a := _r.range_f(-PI, 0.0)
				var sp := _r.range_f(40.0, 160.0)
				_ps.spawn(PFSim.Kind.FLAKE, 0.0, CORE_Y, cos(a) * sp, sin(a) * sp, _r.range_f(1.2, 1.8), PFColor.WHITE if _r.chance(0.6) else _c[6], _r.range_f(0.5, 1.6))

		var fr := _front(_t)
		if _t > CHARGE and _t < CHARGE + SPREAD:
			for s in [-1.0, 1.0]:
				_ps.spawn(PFSim.Kind.VAPOUR, s * fr + _r.range_f(-2.0, 2.0), -_r.range_f(0.0, 5.0), s * _r.range_f(15.0, 75.0), -_r.range_f(2.0, 15.0), _r.range_f(0.6, 1.0), _c[6] if _r.chance(0.7) else _c[5], _r.range_f(3.0, 5.5) * (1.0 - 0.4 * (fr / _reach)))
				if _r.chance(0.45):
					_ps.spawn(PFSim.Kind.FLAKE, s * fr, -2.0, s * _r.range_f(10.0, 45.0), -_r.range_f(30.0, 85.0), _r.range_f(1.1, 1.9), PFColor.WHITE if _r.chance(0.5) else _c[6], _r.range_f(0.5, 1.2))

		for s in _sites:
			if not bool(s["up"]) and _t >= float(s["t0"]):
				s["up"] = true
				var sh := float(s["h"])
				for _i in 2 + roundi(sh / 8.0):
					var a := -PI * 0.5 + _r.range_f(-1.3, 1.3)
					var sp := _r.range_f(60.0, 200.0) * (0.5 + sh / 40.0)
					_bits.add({"kind": PFSim.PFBits.BitKind.SHARD, "x": float(s["x"]) + _r.range_f(-3.0, 3.0), "y": 0.0, "vx": cos(a) * sp, "vy": sin(a) * sp, "g": 0.8, "drag": 0.6, "bounce": 0.3, "life": _r.range_f(0.9, 1.6), "a": _r.range_f(0.0, TAU), "va": _r.range_f(-18.0, 18.0), "s": _r.range_f(1.5, 3.0), "c": _r.pick([_c[7], _c[6], _c[5]])})
				_ps.spawn(PFSim.Kind.VAPOUR, float(s["x"]), -1.0, _r.range_f(-30.0, 30.0), -_r.range_f(2.0, 8.0), _r.range_f(0.5, 0.9), _c[6], _r.range_f(2.5, 4.0))
				if sh > 10.0:
					_ps.spawn(PFSim.Kind.STAR, float(s["x"]) + _r.range_f(-3.0, 3.0), -_r.range_f(4.0, sh * 0.8), 0.0, -3.0, _r.range_f(0.3, 0.6), _c[6], _r.range_f(1.0, 2.4))

		if _t > CHARGE + 0.2 and _t < HOLD + 0.2:
			if _r.chance(0.5) and not _sites.is_empty():
				var s: Dictionary = _r.pick(_sites)
				if bool(s["up"]):
					_ps.spawn(PFSim.Kind.STAR, float(s["x"]) + _r.range_f(-3.0, 3.0), -_r.range_f(2.0, float(s["h"]) * 0.9), 0.0, -3.0, _r.range_f(0.3, 0.6), _c[6] if _r.chance(0.6) else PFColor.WHITE, _r.range_f(0.6, 2.2))
			if _t < HOLD - 0.3 and _r.chance(0.16):
				_ps.spawn(PFSim.Kind.FLAKE, _r.range_f(-1.0, 1.0) * fr, -_r.range_f(40.0, 90.0), _r.range_f(-5.0, 5.0), _r.range_f(3.0, 10.0), _r.range_f(1.1, 1.5), PFColor.WHITE if _r.chance(0.5) else _c[6], _r.range_f(0.5, 1.4))

		if _t > HOLD and _t < HOLD + MELT:
			if _r.chance(0.5) and not _sites.is_empty():
				var s: Dictionary = _r.pick(_sites)
				_bits.add({"kind": PFSim.PFBits.BitKind.DRIP, "x": float(s["x"]) + _r.range_f(-3.0, 3.0), "y": -_r.range_f(3.0, float(s["h"]) * 0.6 * (1.0 - _sink(_t))), "vy": 10.0, "g": 0.6, "life": 1.0, "c": _c[5]})
			if _r.chance(0.25):
				_ps.spawn(PFSim.Kind.VAPOUR, _r.range_f(-1.0, 1.0) * _reach * 0.8, -_r.range_f(0.0, 3.0), _r.range_f(-10.0, 10.0), -_r.range_f(6.0, 16.0), _r.range_f(0.6, 1.0), _c[5], _r.range_f(3.0, 5.0))

		_ps.update(dt)
		_bits.update(dt)
		_lights.update(dt)

	func draw_back(p: PFPainter, t: float, _o: Dictionary) -> void:
		var out_a := 1.0 - PFMath.smooth(HOLD + 0.2, HOLD + MELT + 0.6, t)
		var fr := _front(t)
		if out_a > 0.0 and t > CHARGE:
			_frost(p, -maxf(12.0, fr + 1.0), maxf(12.0, fr + 1.0), out_a, fr)
		_draw_ring(p, true)
		_draw_crystals(p, true)
		_ps.draw(p, "back")

	func draw(p: PFPainter, t: float, _o: Dictionary) -> void:
		_draw_ring(p, false)
		_draw_crystals(p, false)
		if t < CHARGE:
			var k := t / CHARGE
			var beat := 1.0 + 0.25 * exp(-pow(t - CHARGE * 0.55, 2.0) / 0.002) + 0.3 * exp(-pow(t - CHARGE * 0.85, 2.0) / 0.002)
			_snowflake(p, 0.0, CORE_Y, (2.0 + 5.5 * k * k) * beat, t * 4.0, k)
		elif t < CHARGE + 0.22:
			var a := (t - CHARGE) / 0.22
			PFSim.flare(p, 0.0, CORE_Y, 36.0 * pow(1.0 - a, 1.5), 1.0 - a, _c)
			p.glow(0.0, CORE_Y, 46.0, PFColor.WHITE, 0.6 * (1.0 - a))
		if t > CHARGE:
			var k := (1.0 - PFMath.smooth(HOLD, HOLD + MELT + 0.3, t)) * (0.85 + 0.15 * sin(t * 2.4))
			var fr := _front(t)
			for i in range(-3, 4):
				p.glow((float(i) / 3.5) * fr, -4.0, 26.0, _c[4], 0.16 * k)
		_bits.draw(p)
		_ps.draw(p, "front")
		_lights.draw(p)
