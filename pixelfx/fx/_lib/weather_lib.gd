class_name PFWeatherLib
extends RefCounted

static var _fields: Dictionary = {}


static func box(meta: Dictionary) -> Dictionary:
	var sz: Vector2i = meta["size"]
	var org: Vector2i = meta["origin"]
	return {"x0": -org.x, "y0": -org.y, "x1": sz.x - org.x, "y1": sz.y - org.y, "w": sz.x, "h": sz.y}


static func field(seed_val: int, w: int = 256, h: int = 128, cells: Array = [4, 8, 16, 32]) -> Dictionary:
	var key := "%d|%d|%d|%s" % [seed_val, w, h, str(cells)]
	if _fields.has(key):
		return _fields[key]
	var d := PackedFloat32Array()
	d.resize(w * h)
	d.fill(0.0)
	var amp := 0.5
	var total := 0.0
	for n_val in cells:
		var n := int(n_val)
		var cs := float(w) / float(n)
		var rows := maxi(1, roundi(float(h) / cs))
		for y in h:
			var gy := (float(y) / float(h)) * float(rows)
			var iy := int(floor(gy))
			var v := gy - float(iy)
			var sv := v * v * (3.0 - 2.0 * v)
			var iy0 := PFMath.wrap_i(iy, rows)
			var iy1 := PFMath.wrap_i(iy + 1, rows)
			for x in w:
				var gx := float(x) / cs
				var ix := int(floor(gx))
				var u := gx - float(ix)
				var su := u * u * (3.0 - 2.0 * u)
				var ix0 := PFMath.wrap_i(ix, n)
				var ix1 := PFMath.wrap_i(ix + 1, n)
				var a00 := PFMath.rand4(ix0, iy0, seed_val, n)
				var a10 := PFMath.rand4(ix1, iy0, seed_val, n)
				var a01 := PFMath.rand4(ix0, iy1, seed_val, n)
				var a11 := PFMath.rand4(ix1, iy1, seed_val, n)
				var top := a00 + (a10 - a00) * su
				var bot := a01 + (a11 - a01) * su
				d[y * w + x] += (top + (bot - top) * sv) * amp
		total += amp
		amp *= 0.5
	for i in d.size():
		d[i] /= total
	var f := {"w": w, "h": h, "d": d}
	_fields[key] = f
	return f


static func sample(f: Dictionary, u: float, v: float) -> float:
	var x := int(floor(u))
	var y := int(floor(v))
	var fx := u - float(x)
	var fy := v - float(y)
	var w := int(f["w"])
	var h := int(f["h"])
	var m := w - 1
	var n := h - 1
	var d: PackedFloat32Array = f["d"]
	var x0 := x & m
	var x1 := (x + 1) & m
	var y0 := (y & n) * w
	var y1 := ((y + 1) & n) * w
	var a := d[y0 + x0]
	var b := d[y0 + x1]
	var c := d[y1 + x0]
	var e := d[y1 + x1]
	return a + (b - a) * fx + (c - a + (a - b - c + e) * fx) * fy


static func trips(t: float, duration: float, n: int, seed_val: int, m0: int, m1: int, fn: Callable) -> void:
	for i in n:
		var m := m0 + int(floor(PFMath.rand3(seed_val, i, 72) * float(m1 - m0 + 1)))
		var s := (t / duration) * float(m) + PFMath.rand3(seed_val, i, 71)
		var k := int(floor(s))
		fn.call(s - float(k), k, m, i)


static func crown(p: PFPainter, x: float, z: float, age: float, size: float, hot: int, cool: int, white: int, h_val: float) -> bool:
	var l := 0.22 + 0.14 * size
	var u := age / l
	if u >= 1.0:
		return false
	var xi := roundi(x)
	var zi := roundi(z)
	if age < 0.1:
		var up := 1 if age < 0.033 else (2 if age < 0.067 else 2 + (1 if size > 0.5 else 0))
		p.px(xi, zi - 1, white if age < 0.05 else hot)
		var max_d := mini(up, 3 if size > 0.5 else 1)
		for d in range(1, max_d + 1):
			var dy := d - 1 if d > 1 else 0
			var col := hot if d == 1 else cool
			p.px(xi - d, zi - 1 - dy, col)
			p.px(xi + d, zi - 1 - dy, col)
	if u > 0.15:
		var w := roundi(1.0 + (1.5 + 3.5 * size) * sqrt(u))
		var gap := maxi(0, w - 2) if u > 0.55 else -1
		for d in range(-w, w + 1):
			if absi(d) > gap:
				p.px(xi + d, zi, hot if (absi(d) >= w - 1 and u < 0.6) else cool)
	var nd := 2 if size > 0.5 else 1
	var hv := int(floor(h_val * 1000000.0))
	for d in nd:
		var vx := (PFMath.rand3(hv, d, 1) - 0.5) * 2.0 * (20.0 + 30.0 * size)
		var vy := -(50.0 + PFMath.rand3(hv, d, 2) * 60.0 * (0.4 + size))
		var y := float(zi) - 1.0 + vy * age + 475.0 * age * age
		if y < float(zi) - 0.5 and age < 0.3:
			p.px(x + vx * age, y, white if age < 0.1 else hot)
	return true
