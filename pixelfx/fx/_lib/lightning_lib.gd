class_name PFLightningLib
extends RefCounted

const VOLT := ["#120a33", "#2a1b78", "#4630c0", "#5a62f0", "#58a6ff", "#9ed8ff", "#e4f6ff", "#ffffff"]
const PLASMA := ["#ffffff", "#c8f8ff", "#7ff3ff", "#1ab8e6"]
const CROSS := [[1, 0], [-1, 0], [0, 1], [0, -1]]
const N := 1024
const HALF := 512

static var _grid: PackedByteArray
static var _hit: PackedInt32Array
static var _soot: int = 0
static var _soot2: int = 0


static func _ensure_init() -> void:
	if _grid.is_empty():
		_grid.resize(N * N)
		_grid.fill(0)
		_soot = PFColor.hex("#110c16")
		_soot2 = PFColor.hex("#1c1522")


static func zigzag(r: PFMath.PFRng, x0: float, y0: float, x1: float, y1: float, jag: float = 0.32, forks_prob: float = 0.35, w: float = 1.0, depth: int = 0) -> Dictionary:
	var out := {"paths": []}
	var l := sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))
	var pts := [[x0, y0], [x1, y1]]
	var off := l * jag
	while float(pts.size()) < 2.0 + l / 3.0:
		var nxt := [pts[0]]
		for i in pts.size() - 1:
			var ax := float(pts[i][0])
			var ay := float(pts[i][1])
			var bx := float(pts[i + 1][0])
			var by := float(pts[i + 1][1])
			var seg_l := sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay))
			if seg_l <= 0.0:
				seg_l = 1.0
			var o := r.range_f(-off, off)
			nxt.append([(ax + bx) * 0.5 + (-(by - ay) / seg_l) * o, (ay + by) * 0.5 + ((bx - ax) / seg_l) * o])
			nxt.append([bx, by])
		pts = nxt
		off *= 0.52
	out["paths"].append({"pts": pts, "w": w})
	if depth < 2:
		for i in range(2, pts.size() - 3):
			if r.chance(forks_prob / float(1 + depth) / maxf(4.0, float(pts.size()) / 6.0)):
				var ax := float(pts[i][0])
				var ay := float(pts[i][1])
				var j := mini(pts.size() - 1, i + 3)
				var bx := float(pts[j][0])
				var by := float(pts[j][1])
				var a := atan2(by - ay, bx - ax) + float(r.sign_val()) * r.range_f(0.35, 0.9)
				var fl := (l - (float(i) / float(pts.size())) * l) * r.range_f(0.25, 0.55)
				var sub := zigzag(r, ax, ay, ax + cos(a) * fl, ay + sin(a) * fl, jag * 1.1, forks_prob, w * 0.55, depth + 1)
				for sp in sub["paths"]:
					out["paths"].append(sp)
	return out


static func bend(b: Dictionary, fn: Callable) -> Dictionary:
	var new_paths := []
	for q in b["paths"]:
		var npts := []
		for pt in q["pts"]:
			npts.append(fn.call(float(pt[0]), float(pt[1])))
		new_paths.append({"w": q["w"], "pts": npts})
	return {"paths": new_paths}


static func _mark(x: float, y: float, lvl: int) -> void:
	var xi := int(floor(x)) + HALF
	var yi := int(floor(y)) + HALF
	if xi < 0 or yi < 0 or xi >= N or yi >= N:
		return
	var idx := yi * N + xi
	var v := _grid[idx]
	if v == 0:
		_hit.append(idx)
	if lvl > v:
		_grid[idx] = lvl


static func _stamp(x: float, y: float, r: float, lvl: int) -> void:
	if r <= 0.5:
		_mark(roundf(x), roundf(y), lvl)
		return
	var r2 := r * r
	for py in range(int(floor(y - r)), int(ceil(y + r)) + 1):
		var dy := float(py) + 0.5 - y
		for px_i in range(int(floor(x - r)), int(ceil(x + r)) + 1):
			var dx := float(px_i) + 0.5 - x
			if dx * dx + dy * dy <= r2:
				_mark(px_i, py, lvl)


static func _flush(p: PFPainter, cols: PackedInt32Array, alphas: Array[float]) -> void:
	for i in _hit:
		var v := _grid[i]
		_grid[i] = 0
		var x := (i % N) - HALF
		var y := int(i / N) - HALF
		var a := alphas[v - 1]
		if a >= 1.0:
			p.px(x, y, cols[v - 1])
		elif a > 0.0:
			p.dot(x, y, cols[v - 1], a)
	_hit.clear()


static func _walk(pts: Array, fn: Callable) -> void:
	for i in pts.size() - 1:
		var ax := float(pts[i][0])
		var ay := float(pts[i][1])
		var bx := float(pts[i + 1][0])
		var by := float(pts[i + 1][1])
		var l := maxf(1.0, sqrt((bx - ax) * (bx - ax) + (by - ay) * (by - ay)))
		var d := 0.0
		while d <= l:
			fn.call(ax + ((bx - ax) * d) / l, ay + ((by - ay) * d) / l, i)
			d += 0.5


static func stroke(p: PFPainter, b: Dictionary, k: float, c_ramp: PackedInt32Array, s: float = 1.0, o: Dictionary = {}) -> void:
	if k <= 0.02:
		return
	_ensure_init()
	var lk := float(o.get("light", 0.5))
	var has_up_to := o.has("upTo")
	var up_to := float(o.get("upTo", 1.0))
	var core_r := float(o.get("core", 0.0))
	var has_min_y := o.has("minY")
	var min_y := float(o.get("minY", -1e9))
	var is_hero := bool(o.get("hero", false))
	var a := float(o.get("a", 1.0))

	for q in b["paths"]:
		var trunk := float(q["w"]) >= 1.0
		if not trunk and k < 0.5:
			continue
		var rh := (2.1 if k > 0.6 else 1.6) * s if trunk else 1.1 * s
		var rb := (1.3 if k > 0.6 else 0.8) * s if trunk else 0.5 * s
		var pts: Array = q["pts"]
		if has_up_to and trunk:
			pts = pts.slice(0, maxi(2, int(ceil(float(pts.size()) * up_to))))
		_walk(pts, func(x: float, y: float, _idx: int) -> void:
			_stamp(x, y, rh, 1)
			_stamp(x, y, rb, 3 if trunk else 2)
			if trunk and k > 0.3:
				if core_r > 0.0:
					_stamp(x, y, core_r, 4)
				else:
					_mark(x, y, 4)
		)
		var i := 0
		while i < pts.size() - 1:
			if not has_min_y or float(pts[i][1]) > min_y:
				p.glow(float(pts[i][0]), float(pts[i][1]), (14.0 if trunk else 7.0) * s, c_ramp[4], lk * k * float(q["w"]))
			i += 3

	var cols := PackedInt32Array([c_ramp[3], c_ramp[6], c_ramp[7], c_ramp[7]]) if is_hero else PackedInt32Array([c_ramp[2], c_ramp[4], c_ramp[5], c_ramp[7]])
	_flush(p, cols, [a, a, a, a])


static func crackle(p: PFPainter, b: Dictionary, k: float, c_ramp: PackedInt32Array, glow_k: float = 0.5, a: float = 1.0) -> void:
	if k <= 0.02:
		return
	_ensure_init()
	for q in b["paths"]:
		var thick := float(q["w"]) >= 1.0
		var pts: Array = q["pts"]
		_walk(pts, func(x: float, y: float, _idx: int) -> void:
			if k > 0.45 and thick:
				for off in CROSS:
					_mark(x + float(off[0]) * 1.5, y + float(off[1]) * 1.5, 1)
			if k > 0.25 and (thick or float(q["w"]) > 0.4):
				_mark(x + 1.0, y, 2)
				_mark(x, y + 1.0, 2)
			_mark(x, y, 4 if (thick and k > 0.3) else 3)
		)
		var i := 0
		while i < pts.size() - 1:
			p.glow(float(pts[i][0]), float(pts[i][1]), (9.0 if thick else 5.0) * (0.5 + k * 0.5), c_ramp[4], glow_k * k * float(q["w"]))
			i += 3
	_flush(p, PackedInt32Array([c_ramp[3], c_ramp[5], c_ramp[5], c_ramp[7]]), [minf(1.0, (k - 0.45) * 1.6) * a, a, a, a])


static func trace(p: PFPainter, pts: Array, c: int, a: float = 1.0, from_i: int = 0, to_i: int = -1) -> void:
	var end_i := pts.size() - 1 if to_i < 0 else mini(to_i, pts.size() - 1)
	for i in range(maxi(0, from_i), end_i):
		p.line(float(pts[i][0]), float(pts[i][1]), float(pts[i + 1][0]), float(pts[i + 1][1]), c, a)


static func heat(t_val: float) -> int:
	PFSim._ensure_ramps()
	if t_val <= 0.06:
		return 0
	var fr := PFSim._fire_ramp
	return fr[mini(fr.size() - 1, int(floor((1.0 - minf(1.0, t_val)) * float(fr.size() - 1))))]


static func scorch(p: PFPainter, cx: float, cy: float, rx: float, t0: float, fade: float = 1.0, ry: float = -1.0) -> void:
	if fade <= 0.0:
		return
	_ensure_init()
	if ry < 0.0:
		ry = maxf(2.5, rx * 0.12)
	for y in range(int(floor(cy)), int(floor(cy + ry)) + 1):
		for x in range(int(floor(cx - rx)), int(ceil(cx + rx)) + 1):
			var dx := (float(x) + 0.5 - cx) / rx
			var dy := (float(y) + 0.5 - cy) / ry
			var d := sqrt(dx * dx + dy * dy)
			if d > 1.0:
				continue
			var n := PFMath.rand3(x, y, 41)
			var t_val := t0 * (1.25 - d) - n * 0.35
			if t_val > 0.06:
				var c := heat(t_val)
				p.dot(x, y, c, fade)
				if (x & 3) == 0:
					p.glow(float(x) + 0.5, y, 6.0, c, 0.18 * t_val * fade)
			else:
				p.dot(x, y, _soot if d < 0.5 else _soot2, (1.0 if d < 0.95 - n * 0.3 else 1.0 - d) * fade)
