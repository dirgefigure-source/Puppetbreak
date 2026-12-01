class_name PFFxSmallExplosion
extends PFFx.PFFxEffect

const DUR := 5.4


func get_fx_meta() -> Dictionary:
	return {
		"id": "explosions/small-explosion",
		"name": "Explosion",
		"category": "explosions",
		"desc": "A ground blast: a white flash and shock rings, fire that cools into a rolling smoke column, sparks, burning brands that land and keep burning, tumbling rocks and a glowing scorch.",
		"size": Vector2i(300, 240),
		"origin": Vector2i(150, 196),
		"duration": DUR,
		"loop": false,
		"fps": 30,
		"bg": "ground",
		"options": {
			"palette": ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffc23d", "#ffe26b", "#fff3a6", "#ffffff"],
			"stone": "#4a3f69",
			"size": 1.0,
			"seed": 7,
		},
	}


func create_runner(opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new(opts)


class Runner extends PFFx.PFFxRunner:
	var _f_ramp: PackedInt32Array
	var _s_size: float
	var _rad: float
	var _y_center: float
	var _st: Dictionary
	var _rng: PFMath.PFRng
	var _ps: PFSim.PFParticlePool
	var _blazes: PFSim.PFBlazes
	var _rocks: PFSim.PFBits
	var _lights: PFSim.PFLights
	var _flashes: Array[Dictionary] = []
	var _rings: Array[Dictionary] = []
	var _t: float = 0.0
	var _soot := PFColor.hex("#0d0a12")
	var _soot2 := PFColor.hex("#17121d")
	var _outline := PFColor.hex("#1a1422")
	var _warm := PFColor.rgb(255, 176, 96)

	func _init(o: Dictionary) -> void:
		_f_ramp = PFColor.fit(o["palette"], 8)
		_s_size = float(o["size"])
		_rad = 18.0 * _s_size
		var power := 0.9 * pow(_s_size, 0.8)
		var earth := 1.6
		var c := PFColor.hex(o["stone"])
		_st = {
			"light": PFColor.mix_col(PFColor.scale_col(c, 1.35), PFColor.WHITE, 0.08),
			"body": c,
			"shade": PFColor.scale_col(c, 0.64),
			"dust": PFColor.mix_col(PFColor.scale_col(c, 1.2), PFColor.rgb(150, 140, 150), 0.3),
		}
		_rng = PFMath.PFRng.new(int(o["seed"]))
		var floor_fn := func(_x: float) -> float: return 0.0
		_ps = PFSim.PFParticlePool.new({
			"rng": _rng,
			"ground": floor_fn,
			"sparks": [_f_ramp[6], _f_ramp[5], _f_ramp[3], _f_ramp[2]],
			"on_land": func(x: float, y: float) -> void:
				_blazes.add(x, y - 0.25, _rng.range_f(0.9, 1.5), _rng.range_f(0.55, 0.85)),
		})
		_blazes = PFSim.PFBlazes.new(_ps)
		_rocks = PFSim.PFBits.new({"ground": floor_fn})
		_lights = PFSim.PFLights.new()
		_y_center = -_rad * 0.3

		_flashes.append({"r": _rad * 1.05, "life": 0.06, "max": 0.06})
		_rings.append({"r0": _rad * 0.45, "r1": _rad * 2.7, "life": 0.34, "max": 0.34, "thick": 3.0, "c": _f_ramp[5]})
		_rings.append({"r0": _rad * 0.3, "r1": _rad * 1.6, "life": 0.22, "max": 0.22, "thick": 1.8, "c": _f_ramp[3]})
		_lights.add(0.0, _y_center, _rad * 3.4, _warm, 0.6 * power, 0.7)
		_lights.add(0.0, _y_center, _rad * 1.6, PFColor.WHITE, 0.6, 0.08)

		for _i in 5:
			_ps.spawn(PFSim.Kind.FIRE, _rng.range_f(-2.5, 2.5), _y_center + _rng.range_f(-2.5, 2.5), _rng.range_f(-20.0, 20.0), _rng.range_f(-40.0, -10.0), _rng.range_f(0.18, 0.3), 0, _rng.range_f(_rad * 0.4, _rad * 0.55))
		for _i in roundi(28.0 * power):
			var a := _rng.range_f(0.0, TAU)
			var d := _rng.range_f(0.0, _rad * 0.55)
			var sp := _rng.range_f(40.0, 210.0) * power
			_ps.spawn(PFSim.Kind.FIRE, cos(a) * d, _y_center + sin(a) * d, cos(a) * sp, sin(a) * sp * 0.8 - 40.0, _rng.range_f(0.55, 1.15), 0, _rng.range_f(_rad * 0.22, _rad * 0.46), 0.0, (PFSim.PF_SMOKES | PFSim.PF_BIG) if _rng.chance(0.45) else 0)
		for _i in 5:
			var a := _rng.range_f(0.0, TAU)
			var d := _rng.range_f(_rad * 0.1, _rad * 0.5)
			_ps.spawn(PFSim.Kind.SMOKE, cos(a) * d, _y_center + sin(a) * d, cos(a) * 30.0, sin(a) * 20.0 - 30.0, _rng.range_f(0.9, 1.5), PFColor.rgb(34, 29, 38), _rng.range_f(_rad * 0.15, _rad * 0.26), _rng.range_f(0.06, 0.2), PFSim.PF_BIG)
		for _i in 5:
			_ps.spawn(PFSim.Kind.FIRE, _rng.range_f(-_rad * 0.25, _rad * 0.25), _y_center, _rng.range_f(-12.0, 12.0), _rng.range_f(-180.0, -100.0), _rng.range_f(0.8, 1.3), 0, _rng.range_f(_rad * 0.24, _rad * 0.36), _rng.range_f(0.0, 0.1), (PFSim.PF_SMOKES | PFSim.PF_BIG) if _rng.chance(0.6) else 0)
		for _i in roundi(10.0 * power):
			var a := _rng.range_f(0.0, TAU)
			var d := _rng.range_f(0.0, _rad * 0.7)
			var sp := _rng.range_f(15.0, 100.0)
			_ps.spawn(PFSim.Kind.SMOKE, cos(a) * d, _y_center + sin(a) * d, cos(a) * sp, sin(a) * sp * 0.6 - 35.0, _rng.range_f(1.8, 2.8), 0, _rng.range_f(_rad * 0.26, _rad * 0.44), _rng.range_f(0.12, 0.45), PFSim.PF_BIG)
		for _i in roundi(80.0 * power):
			var a := _rng.range_f(0.0, TAU)
			var sp := _rng.range_f(140.0, 380.0) * power
			_ps.spawn(PFSim.Kind.SPARK, 0.0, _y_center, cos(a) * sp, sin(a) * sp - 70.0, _rng.range_f(0.18, 0.6))
		for _i in roundi(40.0 * power):
			var a := _rng.range_f(0.0, TAU)
			var sp := _rng.range_f(30.0, 150.0)
			_ps.spawn(PFSim.Kind.EMBER, cos(a) * _rad * 0.4, _y_center + sin(a) * _rad * 0.4, cos(a) * sp, sin(a) * sp - 75.0, _rng.range_f(1.2, 2.6), _f_ramp[3])
		for _i in roundi(_rng.range_f(9.0, 14.0) * maxf(0.0, power - 0.55)):
			var a := -PI * 0.5 + _rng.range_f(-1.35, 1.35)
			var sp := _rng.range_f(170.0, 330.0)
			_ps.spawn(PFSim.Kind.BRAND, 0.0, _y_center, cos(a) * sp, sin(a) * sp, _rng.range_f(0.7, 1.3))

		for _i in roundi(_rad * 0.5):
			var s := float(_rng.sign_val())
			_ps.spawn(PFSim.Kind.SMOKE, s * _rng.range_f(0.0, _rad * 0.6), -_rng.range_f(1.0, 5.0 + _rad * 0.04), s * _rng.range_f(3.0, 9.5) * _rad, -_rng.range_f(2.0, 15.0), _rng.range_f(1.1, 2.0), _st["dust"], _rng.range_f(4.0, 7.0) + _rad / 6.0, _rng.range_f(0.0, 0.06), PFSim.PF_BIG)
		for _i in int(26.0 * minf(1.5, _s_size)):
			_rocks.add({
				"kind": PFSim.PFBits.BitKind.CHUNK,
				"x": _rng.range_f(-0.4, 0.4) * _rad, "y": -3.0,
				"vx": _rng.range_f(-9.0, 9.0) * _rad * 0.25, "vy": -_rng.range_f(7.0, 16.0) * _rad * 0.9,
				"g": 1.0, "drag": 0.4, "bounce": 0.3, "life": _rng.range_f(1.8, 2.6),
				"a": _rng.range_f(0.0, TAU), "va": _rng.range_f(-16.0, 16.0), "s": float(_rng.int_range(1, 3)),
			})
		for _i in roundi(earth * _rad * 4.0):
			var u := _rng.range_f(-1.0, 1.0)
			var a := -PI * 0.5 + u * 0.5
			var sp := _rng.range_f(5.0, 15.0) * _rad * (1.0 - 0.45 * absf(u))
			var col: int = _rng.pick([_st["light"], _st["body"], _st["body"], _st["shade"]])
			_ps.spawn(PFSim.Kind.GRIT, u * 0.25 * _rad, -1.0, cos(a) * sp, sin(a) * sp, _rng.range_f(1.2, 2.2), col, 2.0 if _rng.chance(0.45) else 1.0)
		for _i in roundi(earth * 12.0):
			_ps.spawn(PFSim.Kind.SMOKE, _rng.range_f(-0.3, 0.3) * _rad, -_rng.range_f(2.0, _rad * 0.6), _rng.range_f(-15.0, 15.0), -_rng.range_f(60.0, 190.0) * earth * 0.6, _rng.range_f(1.6, 2.6), _st["dust"], _rng.range_f(5.0, 9.0) * sqrt(_s_size) + _rad / 7.0, _rng.range_f(0.0, 0.15), PFSim.PF_BIG)

	func update(dt: float, _opts: Dictionary) -> void:
		_t += dt
		for arr in [_flashes, _rings]:
			for i in range(arr.size() - 1, -1, -1):
				arr[i].life -= dt
				if arr[i].life <= 0.0:
					arr.remove_at(i)
		_rocks.update(dt)
		for b in _rocks.list:
			if bool(b.rest) and not bool(b.dusted):
				b.dusted = true
				for _i in 3:
					_ps.spawn(PFSim.Kind.DUST, float(b.x) + _rng.range_f(-1.5, 1.5), -0.5, float(_rng.sign_val()) * _rng.range_f(10.0, 55.0) * 0.6, -_rng.range_f(2.0, 22.0), _rng.range_f(0.3, 0.65), _st["dust"], _rng.range_f(1.3, 2.8))
		_blazes.update(dt)
		_ps.update(dt)
		_lights.update(dt)

	func _scorch(p: PFPainter, rx0: float, cool: float, fade: float) -> void:
		if fade <= 0.0:
			return
		var rx := rx0 * minf(1.0, _t / 0.08)
		var ry := 4.0
		var heat := PFColor.reverse_ramp(_f_ramp)
		for y in range(0, 3):
			for x in range(int(floor(-rx)), int(ceil(rx)) + 1):
				var dx := (float(x) + 0.5) / rx
				var dy := (float(y) + 0.5) / ry
				var d := sqrt(dx * dx + dy * dy)
				if d > 1.0:
					continue
				var k := PFMath.rand2(x * 31 + y, 3)
				var tv := pow(PFMath.clamp01(1.0 - _t / cool), 1.4) * (1.25 - d) - k * 0.35
				if tv > 0.06:
					var c := heat[mini(heat.size() - 1, int(floor((1.0 - minf(1.0, tv)) * float(heat.size() - 1))))]
					p.dot(x, y, c, fade)
					if (x & 3) == 0:
						p.glow(float(x) + 0.5, y, 6.0, c, 0.18 * tv * fade)
				else:
					p.dot(x, y, _soot if d < 0.5 else _soot2, (1.0 if d < 0.95 - k * 0.3 else 1.0 - d) * fade)

	func _draw_rock(p: PFPainter, b: Dictionary) -> void:
		var r := 0.6 + float(b.s) * 0.75
		var fade := minf(1.0, float(b.life) / 0.5)
		var lx := cos(float(b.a)) * r * 0.4
		var ly := sin(float(b.a)) * r * 0.4
		var bx := float(b.x)
		var by := float(b.y)
		p.shade(bx - r - 1.0, by - r - 1.0, bx + r + 1.0, by + r + 1.0, func(x: float, y: float, out: Dictionary) -> void:
			var dx := x - bx
			var dy := y - by
			var d := sqrt((dx * 1.15) * (dx * 1.15) + dy * dy)
			if d > r + 0.9:
				return
			var lit := dx * lx + dy * ly
			out["c"] = _outline if d > r else (_st["light"] if lit < -0.4 else (_st["shade"] if lit > 0.6 else _st["body"]))
			out["a"] = fade
		)

	func draw_back(p: PFPainter, t: float, _o: Dictionary) -> void:
		_scorch(p, 22.0 * _s_size, 1.2 + _rad / 14.0, 1.0 - PFMath.smooth(DUR - 1.2, DUR - 0.2, t))
		_ps.draw(p, "back")
		_blazes.draw_back(p)
		var k := t / 0.5
		if k < 1.0:
			var band_r := PackedInt32Array([_st["body"], _st["light"], _f_ramp[3], _f_ramp[6]])
			PFSim.band(p, 0.0, 0.5, 80.0 * _s_size * PFMath.ease_out_cubic(k), 0.16, maxf(1.0, (2.0 + _rad / 9.0) * (1.0 - k)), 1.15 - k, band_r, func(g: float) -> bool: return sin(g) < 0.0)

	func draw(p: PFPainter, t: float, _o: Dictionary) -> void:
		var k := t / 0.5
		if k < 1.0:
			var band_r := PackedInt32Array([_st["body"], _st["light"], _f_ramp[3], _f_ramp[6]])
			PFSim.band(p, 0.0, 0.5, 80.0 * _s_size * PFMath.ease_out_cubic(k), 0.16, maxf(1.0, (2.0 + _rad / 9.0) * (1.0 - k)), 1.15 - k, band_r, func(g: float) -> bool: return sin(g) >= 0.0)
		for b in _rocks.list:
			_draw_rock(p, b)
		_ps.draw(p, "front")
		for f in _flashes:
			var k2 := float(f.life) / float(f.max)
			var r := float(f.r) * (0.8 + 0.2 * k2)
			p.circle(0.0, _y_center, r + 1.2, _f_ramp[2])
			p.circle(0.0, _y_center, r, _f_ramp[6] if k2 > 0.45 else _f_ramp[5])
			p.circle(0.0, _y_center, r * 0.6, PFColor.WHITE if k2 > 0.45 else _f_ramp[6])
		for r in _rings:
			var k2 := float(r.life) / float(r.max)
			var e := 1.0 - pow(k2, 3.0)
			p.ring(0.0, _y_center, float(r.r0) + (float(r.r1) - float(r.r0)) * e, maxf(1.0, float(r.thick) * k2 + 0.4), int(r.c), minf(1.0, k2 * 1.6))
		_lights.draw(p)
