class_name PFFxCartoonPow
extends PFFx.PFFxEffect

const N_SPIKES := 14
const IN_T := 0.05
const GO_T := 0.66
const END_T := 0.8


func get_fx_meta() -> Dictionary:
	return {
		"id": "explosions/cartoon-pow",
		"name": "Cartoon POW",
		"category": "explosions",
		"desc": "A comic-book hit: a jagged two-tone burst star slams in with a shake and boiling edges, POW! drops in letter by letter, action lines fly, then it all snaps away.",
		"size": Vector2i(184, 144),
		"origin": Vector2i(92, 72),
		"duration": 1.05,
		"loop": false,
		"fps": 30,
		"bg": "dark",
		"options": {
			"palette": ["#1a0e14", "#6e1a12", "#c8361a", "#f47a24", "#ffc23c", "#fff07a", "#ffffff"],
			"text": "POW!",
			"seed": 5,
		},
	}


func create_runner(opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new(opts)


class Runner extends PFFx.PFFxRunner:
	var _c: PackedInt32Array
	var _ink: int
	var _r: PFMath.PFRng
	var _ps: PFSim.PFParticlePool
	var _spikes: Array[Dictionary] = []
	var _lines: Array[Dictionary] = []
	var _t: float = 0.0
	var _popped: bool = false
	var _burst: bool = false

	func _init(o: Dictionary) -> void:
		_c = PFColor.fit(o["palette"], 7)
		_ink = _c[0]
		_r = PFMath.PFRng.new(int(o["seed"]))
		_ps = PFSim.PFParticlePool.new({"rng": _r, "sparks": [_c[6], _c[5], _c[4], _c[3]]})
		for i in N_SPIKES * 2:
			_spikes.append({"r": _r.range_f(0.5, 0.6) if (i % 2) != 0 else _r.range_f(0.85, 1.05), "j": _r.next() * 100.0})
		for i in 16:
			_lines.append({
				"a": ((float(i) + _r.range_f(0.2, 0.8)) / 16.0) * TAU,
				"r": _r.range_f(0.92, 1.08),
				"L": _r.range_f(10.0, 17.0),
				"t0": _r.range_f(0.0, 0.06),
			})

	func update(dt: float, _o: Dictionary) -> void:
		_t += dt
		if not _burst and _t >= IN_T:
			_burst = true
			for _i in 22:
				var a := _r.range_f(0.0, TAU)
				var sp := _r.range_f(180.0, 360.0)
				_ps.spawn(PFSim.Kind.SPARK, cos(a) * 14.0, sin(a) * 10.0, cos(a) * sp, sin(a) * sp, _r.range_f(0.12, 0.3))
		if not _popped and _t >= GO_T:
			_popped = true
			for _i in 14:
				var a := _r.range_f(0.0, TAU)
				var sp := _r.range_f(60.0, 150.0)
				var col: int = _r.pick([_c[6], _c[5], _c[4]])
				_ps.spawn(PFSim.Kind.STAR, cos(a) * 26.0, sin(a) * 18.0, cos(a) * sp, sin(a) * sp, _r.range_f(0.25, 0.42), col, _r.range_f(1.2, 2.4))
		_ps.update(dt)
		_ps.cull(-89.0, -69.0, 89.0, 69.0)

	func draw(p: PFPainter, t: float, o: Dictionary) -> void:
		var k := PFMath.clamp01(t / IN_T)
		var s: float
		if t < IN_T:
			s = 0.25 + 0.95 * PFMath.ease_out_cubic(k)
		elif t < GO_T:
			s = 1.0 + 0.18 * exp(-(t - IN_T) * 18.0) * cos((t - IN_T) * 40.0)
		else:
			s = 1.0 - PFMath.ease_in_back(PFMath.clamp01((t - GO_T) / (END_T - GO_T)), 2.0)

		var shake := (1.0 - t / 0.3) * 2.2 if t < 0.3 else 0.0
		var sx := roundf(sin(t * 97.0) * shake)
		var sy := roundf(cos(t * 83.0) * shake)

		if s > 0.02:
			var boil := int(floor(t * 12.0))
			var outer := 50.0 * s
			var rot := -0.1 + ((t - GO_T) * 3.0 if t > GO_T else 0.0)
			var m := N_SPIKES * 2
			var rad: Array[float] = []
			for i in m:
				rad.append(float(_spikes[i].r) * (1.0 + (PFMath.rand3(i, boil, 7) - 0.5) * 0.08))
			p.shade(sx - outer - 4.0, sy - outer - 4.0, sx + outer + 4.0, sy + outer + 4.0, func(x: float, y: float, _out: Dictionary) -> Variant:
				var dx := x - sx
				var dy := (y - sy) / 0.82
				var d := sqrt(dx * dx + dy * dy)
				var u := fposmod((atan2(dy, dx) - rot) / TAU, 1.0) * float(m)
				var idx: int = int(floor(u)) % m
				var f: float = u - floor(u)
				var r_val: float = rad[idx] + (rad[(idx + 1) % m] - rad[idx]) * f
				var e: float = d / r_val
				if e > outer + 2.5:
					return 0
				if e > outer:
					return _ink
				if e > outer * 0.66 + 2.0:
					var ht := dx * 0.6 + dy * 0.8 > outer * 0.25 and ((int(floor(x)) + int(floor(y)) * 2) % 4) == 0 and (int(floor(y)) % 2) == 0
					return _c[4] if ht else _c[5]
				if e > outer * 0.66:
					return _ink
				return _c[3] if e > outer * 0.44 else _c[4]
			)
			p.glow(sx, sy, outer * 1.3, _c[5], 0.3 * minf(1.0, s))

		for q in _lines:
			var u := (t - IN_T - float(q["t0"])) / 0.32
			if u <= 0.0 or u >= 1.0:
				continue
			var r0 := (46.0 + 22.0 * PFMath.ease_out_cubic(u)) * float(q["r"])
			var l := float(q["L"]) * 0.7 * (1.0 - u)
			var ca := cos(float(q["a"]))
			var sa := sin(float(q["a"])) * 0.82
			p.line(ca * r0, sa * r0, ca * (r0 + l), sa * (r0 + l), func(v: float) -> int:
				return PFColor.WHITE if v < 0.5 else _c[5]
			)

		var ru := (t - IN_T) / 0.24
		if ru > 0.0 and ru < 1.0:
			p.ring(0.0, 0.0, 30.0 + 34.0 * PFMath.ease_out_cubic(ru), maxf(1.0, 2.5 * (1.0 - ru)), PFColor.WHITE if ru < 0.4 else _c[5], 1.1 - ru)

		var word := str(o.get("text", "POW!"))
		var scale_k := 3
		var widths: Array[int] = []
		var total_w := -scale_k
		for i in word.length():
			var w_ch := p.measure(word[i], {"font": "big", "scale": scale_k}).x
			widths.append(w_ch)
			total_w += w_ch + scale_k
		var lx_cur := -float(total_w) * 0.5
		for i in word.length():
			var ch := word[i]
			var u := (t - IN_T - 0.04 - float(i) * 0.05) / 0.12
			var away := PFMath.clamp01((t - GO_T) / (END_T - GO_T - 0.04))
			if u > 0.0 and away < 1.0:
				var drop := (1.0 - PFMath.ease_out_back(PFMath.clamp01(u), 2.4)) * -14.0
				var y := roundf(-11.0 + drop - float(i) * 1.5 + sy + away * 6.0)
				var lx := roundf(lx_cur + sx)
				var a := 1.0 - away
				for d in range(4, 0, -1):
					p.text(ch, lx + float(d), y + float(d), _ink if d >= 3 else _c[1], {"font": "big", "scale": scale_k, "a": a, "outline": _ink if d == 4 else null})
				for off in [[-2, 0], [2, 0], [0, -2], [0, 2], [-1, -1], [1, -1], [-1, 1], [1, 1]]:
					p.text(ch, lx + float(off[0]), y + float(off[1]), _ink, {"font": "big", "scale": scale_k, "a": a})
				p.text(ch, lx, y, func(_gx: int, gy: int) -> int:
					return _c[6] if gy < 4 else (_c[5] if gy < 6 else _c[4])
				, {"font": "big", "scale": scale_k, "a": a})
			lx_cur += float(widths[i] + scale_k)

		_ps.draw(p)
		if t > IN_T and t < IN_T + 0.12:
			PFSim.sparkle(p, sx + 34.0, sy - 22.0, 6.0 * (1.0 - (t - IN_T) / 0.12), _c[6], _c[5], 0.6)
