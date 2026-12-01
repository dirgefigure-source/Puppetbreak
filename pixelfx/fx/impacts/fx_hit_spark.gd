class_name PFFxHitSpark
extends PFFx.PFFxEffect


func get_fx_meta() -> Dictionary:
	return {
		"id": "impacts/hit-spark",
		"name": "Hit spark",
		"category": "impacts",
		"desc": "The everyday hit: a sharp, lopsided cross flare with one long ray along the blow round a white diamond core, then a cone of sparks and hot chips that fall and bounce.",
		"size": Vector2i(136, 80),
		"origin": Vector2i(44, 64),
		"duration": 0.5,
		"loop": false,
		"fps": 30,
		"bg": "ground",
		"options": {
			"palette": ["#4a1712", "#c9281f", "#f2561d", "#ff8a2a", "#ffe26b", "#fff3a6", "#ffffff"],
			"height": 20.0,
			"aim": 0.1,
			"seed": 4,
		},
	}


func create_runner(opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new(opts)


class Runner extends PFFx.PFFxRunner:
	var _c: PackedInt32Array
	var _cool_c: PackedInt32Array
	var _x: float = 0.0
	var _y: float
	var _aim: float
	var _ps: PFSim.PFParticlePool
	var _lights: PFSim.PFLights
	var _rays: Array[Dictionary] = []

	func _init(o: Dictionary) -> void:
		_c = PFColor.fit(o["palette"], 7)
		_cool_c = PackedInt32Array([_c[0], _c[1], _c[2], _c[3], _c[3], _c[4]])
		var r := PFMath.PFRng.new(int(o["seed"]))
		_y = -float(o["height"])
		_aim = float(o["aim"])
		_ps = PFSim.PFParticlePool.new({"rng": r, "ground": func(_gx: float) -> float: return 0.0, "sparks": [_c[6], _c[5], _c[4], _c[2]]})
		_lights = PFSim.PFLights.new()
		var tilt := r.range_f(-0.08, 0.08)
		_rays = [
			{"a": _aim + tilt, "L": r.range_f(33.0, 37.0), "w": 2.2},
			{"a": _aim + PI + tilt, "L": r.range_f(8.0, 10.0), "w": 2.2},
			{"a": _aim - PI * 0.5 + tilt, "L": r.range_f(15.0, 18.0), "w": 2.6},
			{"a": _aim + PI * 0.5 + tilt, "L": r.range_f(10.0, 12.0), "w": 2.3},
			{"a": _aim - PI * 0.25 + tilt, "L": r.range_f(5.0, 7.0), "w": 1.0},
		]
		_lights.add(_x, _y, 38.0, _c[4], 0.35, 0.18)
		_lights.add(_x + cos(_aim) * 10.0, _y + sin(_aim) * 10.0, 22.0, _c[5], 0.45, 0.1)
		_lights.add(_x, -2.0, 26.0, _c[3], 0.22, 0.22)
		for i in 9:
			var a := _aim + r.range_f(-0.6, 0.6) - 0.15
			var v := r.range_f(170.0, 360.0)
			_ps.spawn(PFSim.Kind.SPARK, _x + 1.0, _y, cos(a) * v, sin(a) * v - 40.0, r.range_f(0.25, 0.45), PFColor.WHITE, 1.0, r.range_f(0.01, 0.03) if i > 6 else 0.0)
		for _i in 6:
			var a := _aim + r.range_f(-1.1, 0.5) - 0.3
			var v := r.range_f(70.0, 170.0)
			var col: int = r.pick([_c[5], _c[4], _c[4], _c[3]])
			_ps.spawn(PFSim.Kind.GRIT, _x + 1.0, _y, cos(a) * v, sin(a) * v - r.range_f(30.0, 80.0), r.range_f(0.35, 0.45), col, 1.0)

	func _ray(p: PFPainter, x: float, y: float, a: float, l: float, w: float, c_ramp: PackedInt32Array, from_u: float = 0.0) -> void:
		var c := cos(a)
		var s := sin(a)
		var d := from_u * l
		while d <= l:
			var u := d / l
			var hw := w * pow(1.0 - u, 1.6)
			var col := PFColor.WHITE if u < 0.3 else (c_ramp[5] if u < 0.62 else (c_ramp[4] if u < 0.88 else c_ramp[3]))
			p.px(x + c * d, y + s * d, col)
			if hw > 0.45:
				var o := 0.5
				while o <= hw:
					for e in [-o, o]:
						p.px(x + c * d - s * e, y + s * d + c * e, c_ramp[5] if (u < 0.3 and o < 1.0) else c_ramp[4])
					o += 0.5
			d += 0.5

	func _diamond(p: PFPainter, x: float, y: float, r: int) -> void:
		for dy in range(-r - 1, r + 2):
			for dx in range(-r - 1, r + 2):
				var m := absi(dx) + absi(dy)
				if m <= r:
					p.px(x + dx, y + dy, PFColor.WHITE)
				elif m == r + 1:
					p.px(x + dx, y + dy, _c[3])

	func update(dt: float, _o: Dictionary) -> void:
		_ps.update(dt)
		_lights.update(dt)

	func draw(p: PFPainter, t: float, _o: Dictionary) -> void:
		_ps.draw(p)
		if t < 0.025:
			for r in _rays:
				_ray(p, _x, _y, float(r.a), float(r.L), float(r.w), _c)
			_diamond(p, _x, _y, 4)
		elif t < 0.058:
			for r in _rays:
				_ray(p, _x, _y, float(r.a), float(r.L) * 1.2, float(r.w) * 0.55, _c, 0.12)
			_diamond(p, _x, _y, 3)
		elif t < 0.092:
			var r := _rays[0]
			_ray(p, _x, _y, float(r.a), float(r.L) * 1.3, 0.6, _cool_c, 0.4)
		var pop := exp(-t / 0.045)
		if pop > 0.02:
			p.glow(_x, _y, 22.0, _c[4], 0.3 * pop)
			p.glow(_x, _y, 7.0, PFColor.WHITE, 0.15 * pop)
			p.glow_line(_x, _y, _x + cos(_aim) * 26.0, _y + sin(_aim) * 26.0, 4.0, _c[5], 0.25 * pop)
		_lights.draw(p)
