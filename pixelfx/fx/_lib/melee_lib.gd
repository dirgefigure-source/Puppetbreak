class_name PFMeleeLib
extends RefCounted

static var _outline: int = 0


static func _ensure_init() -> void:
	if _outline == 0:
		_outline = PFColor.hex("#1a1422")


static func swing(o: Dictionary) -> Dictionary:
	var out := {"cx": 0.0, "cy": 0.0, "R": 30.0, "sy": 1.0, "rot": 0.0, "a0": 0.0, "dir": 1.0, "k": 0.0}
	for k in o.keys():
		out[k] = o[k]
	return out


static func on_swing(s: Dictionary, r: float, u: float) -> Vector2:
	var a := float(s["a0"]) + float(s["dir"]) * u
	var lx := cos(a) * r
	var ly := sin(a) * r * float(s["sy"]) - float(s["k"]) * (float(s["R"]) - r)
	var c := cos(float(s["rot"]))
	var n := sin(float(s["rot"]))
	return Vector2(float(s["cx"]) + lx * c - ly * n, float(s["cy"]) + lx * n + ly * c)


static func plane(s: Dictionary, x: float, y: float) -> Vector2:
	var rot := float(s["rot"])
	var c := cos(rot)
	var n := sin(rot)
	var dx := x - float(s["cx"])
	var dy := y - float(s["cy"])
	var lx := dx * c + dy * n
	var ly := -dx * n + dy * c
	var sy := float(s["sy"])
	var k := float(s["k"])
	if is_zero_approx(k):
		return Vector2(sqrt(lx * lx + (ly / sy) * (ly / sy)), atan2(ly / sy, lx))
	var m := ly + k * float(s["R"])
	var a_v := sy * sy - k * k
	var b_v := 2.0 * m * k
	var c_v := lx * lx * sy * sy + m * m
	var r := (-b_v + sqrt(maxf(0.0, b_v * b_v + 4.0 * a_v * c_v))) / (2.0 * a_v)
	return Vector2(r, atan2((m - k * r) / sy, lx))


static func smear(p: PFPainter, s: Dictionary, u0: float, u1: float, w_max: float, fn: Callable, half: int = 0, pad: float = 1.0) -> void:
	if u1 - u0 < 0.005:
		return
	var rot := float(s["rot"])
	var c := cos(rot)
	var n := sin(rot)
	var r_val := float(s["R"])
	var sy := float(s["sy"])
	var k := float(s["k"])
	var cx := float(s["cx"])
	var cy := float(s["cy"])
	var a_v := r_val + pad + 1.0
	var b_v := a_v * sy + k * (w_max + 2.0)
	var hx := sqrt((a_v * c) * (a_v * c) + (b_v * n) * (b_v * n)) + 1.0
	var hy := sqrt((a_v * n) * (a_v * n) + (b_v * c) * (b_v * c)) + 1.0
	var r_in := r_val - w_max - 1.0
	var over := absf(n) * a_v + k * (w_max + 2.0) + 2.0
	var y0 := cy - over if half > 0 else cy - hy
	var y1 := cy + over if half < 0 else cy + hy
	var a0 := float(s["a0"])
	var dir := float(s["dir"])
	p.shade(cx - hx, y0, cx + hx, y1, func(x: float, y: float, out: Dictionary) -> void:
		var pl := plane(s, x, y)
		var r := pl.x
		var a := pl.y
		if r > r_val + pad or r < r_in:
			return
		if half != 0 and (-1 if sin(a) < 0.0 else 1) != half:
			return
		var u := fposmod(dir * (a - a0), TAU)
		while u < u0:
			u += TAU
		if u > u1:
			return
		fn.call(u, r, out, a)
	)


static func stone(c_in: Variant) -> Dictionary:
	var c := PFColor.hex(c_in)
	return {
		"light": PFColor.mix_col(PFColor.scale_col(c, 1.35), PFColor.WHITE, 0.08),
		"body": c,
		"shade": PFColor.scale_col(c, 0.64),
		"dust": PFColor.mix_col(PFColor.scale_col(c, 1.2), PFColor.rgb(150, 140, 150), 0.3),
		"dark": PFColor.scale_col(c, 0.42),
	}


static func rock(p: PFPainter, b: Dictionary, st: Dictionary) -> void:
	_ensure_init()
	var s := float(b["s"])
	var r := 0.6 + s * 0.75
	var fade := minf(1.0, float(b["life"]) / 0.5)
	var a := float(b["a"])
	var lx := cos(a) * r * 0.4
	var ly := sin(a) * r * 0.4
	var bx := float(b["x"])
	var by := float(b["y"])
	p.shade(bx - r - 1.0, by - r - 1.0, bx + r + 1.0, by + r + 1.0, func(x: float, y: float, out: Dictionary) -> void:
		var dx := x - bx
		var dy := y - by
		var d := sqrt((dx * 1.15) * (dx * 1.15) + dy * dy)
		if d > r + 0.9:
			return
		var lit := dx * lx + dy * ly
		out["c"] = _outline if d > r else (int(st["light"]) if lit < -0.4 else (int(st["shade"]) if lit > 0.6 else int(st["body"])))
		out["a"] = fade
	)


static func cracks(r: PFMath.PFRng, x0: float, n: int, reach: float, depth: float = 7.0, bias: float = 0.3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in n:
		var side := 1.0 if r.chance(0.5 + bias * 0.5) else -1.0
		var length := reach * r.range_f(0.45, 1.0) * (1.0 if i < 2 else 0.7)
		var pts := [[x0 + side * r.range_f(0.0, 1.5), 0.0]]
		var x := float(pts[0][0])
		var y := 0.0
		while absf(x - x0) < length and y < depth:
			x += side * r.range_f(1.5, 3.5)
			y = clampf(y + r.range_f(-0.6, 1.6) * (1.0 if absf(x - x0) > 3.0 else 0.3), 0.0, depth)
			pts.append([float(roundi(x)), float(roundi(y))])
			if r.chance(0.18) and pts.size() > 3 and y < depth - 2.0:
				var f := [[float(roundi(x)), float(roundi(y))]]
				var fx := x
				var fy := y
				for _j in range(r.int_range(1, 3), 0, -1):
					fx += side * r.range_f(1.0, 3.0)
					fy += r.range_f(0.8, 2.0)
					f.append([float(roundi(fx)), float(roundi(minf(depth + 1.0, fy)))])
				out.append({"pts": f, "at": absf(x - x0) / reach, "fork": true})
		out.append({"pts": pts, "at": 0.0, "fork": false})
	return out


static func along(pts: Array, length: float, fn: Callable) -> void:
	var d := 0.0
	for i in range(1, pts.size()):
		if d >= length:
			break
		var x0 := float(pts[i - 1][0])
		var y0 := float(pts[i - 1][1])
		var x1 := float(pts[i][0])
		var y1 := float(pts[i][1])
		var l := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
		if l <= 0.0:
			continue
		var f := minf(1.0, (length - d) / l)
		fn.call(x0, y0, x0 + (x1 - x0) * f, y0 + (y1 - y0) * f, d)
		d += l
