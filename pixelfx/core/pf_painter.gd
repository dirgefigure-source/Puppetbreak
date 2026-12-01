class_name PFPainter
extends RefCounted

const BAYER := [
	0.5 / 16.0, 8.5 / 16.0, 2.5 / 16.0, 10.5 / 16.0,
	12.5 / 16.0, 4.5 / 16.0, 14.5 / 16.0, 6.5 / 16.0,
	3.5 / 16.0, 11.5 / 16.0, 1.5 / 16.0, 9.5 / 16.0,
	15.5 / 16.0, 7.5 / 16.0, 13.5 / 16.0, 5.5 / 16.0,
]

var frame: PFFrame
var w: int
var h: int
var ox: int
var oy: int
var tx: float = 0.0
var ty: float = 0.0
var fx: float = 1.0
var cs: float = 1.0
var sn: float = 0.0
var fade: float = 1.0
var light_k: float = 1.0
var layer: String = "front"

var _out := {"c": 0, "a": 1.0, "l": 0, "k": 0.0}


func _init(f: PFFrame) -> void:
	frame = f
	reset()


func reset() -> PFPainter:
	w = frame.w
	h = frame.h
	ox = frame.ox
	oy = frame.oy
	tx = 0.0
	ty = 0.0
	fx = 1.0
	cs = 1.0
	sn = 0.0
	fade = 1.0
	light_k = 1.0
	layer = "front"
	return self


func place(x: float, y: float, flip: bool = false, angle: float = 0.0) -> PFPainter:
	tx = x
	ty = y
	fx = -1.0 if flip else 1.0
	cs = cos(angle)
	sn = sin(angle)
	return self


func to_x(x: float, y: float) -> float:
	return tx + x * fx * cs - y * sn


func to_y(x: float, y: float) -> float:
	return ty + x * fx * sn + y * cs


func from_x(sx: float, sy: float) -> float:
	var dx := sx - tx
	var dy := sy - ty
	return (dx * cs + dy * sn) * fx


func from_y(sx: float, sy: float) -> float:
	var dx := sx - tx
	var dy := sy - ty
	return -dx * sn + dy * cs


func cell_x(x: float, y: float) -> int:
	return int(floor(to_x(floor(x) + 0.5, floor(y) + 0.5)))


func cell_y(x: float, y: float) -> int:
	return int(floor(to_y(floor(x) + 0.5, floor(y) + 0.5)))


static func bayer_at(sx: int, sy: int) -> float:
	return BAYER[((sy & 3) << 2) | (sx & 3)]


func put(sx: int, sy: int, c: int, a: float = 1.0) -> void:
	if c == 0:
		return
	a *= fade
	if a <= 0.0:
		return
	if a < 1.0 and a <= BAYER[((sy & 3) << 2) | (sx & 3)]:
		return
	var x := sx - ox
	var y := sy - oy
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	frame.color[y * w + x] = c


func add(sx: int, sy: int, c: int, k: float = 1.0) -> void:
	k *= fade * light_k
	if k <= 0.004 or c == 0:
		return
	var x := sx - ox
	var y := sy - oy
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	var i := y * w + x
	var d := frame.light[i]
	var r := mini(255, int(float(d & 255) + float(c & 255) * k))
	var g := mini(255, int(float((d >> 8) & 255) + float((c >> 8) & 255) * k))
	var b := mini(255, int(float((d >> 16) & 255) + float((c >> 16) & 255) * k))
	frame.light[i] = PFColor.rgba(r, g, b, 255)


func blend_px(sx: int, sy: int, c: int, a: float) -> void:
	a *= fade
	if c == 0 or a <= 0.004:
		return
	var x := sx - ox
	var y := sy - oy
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	var i := y * w + x
	var d := frame.color[i]
	var da := float((d >> 24) & 255) / 255.0
	var oa := minf(1.0, a + da * (1.0 - a))
	if oa <= 0.0:
		return
	var k := a / oa
	var inv_k := 1.0 - k
	var r := int(float(c & 255) * k + float(d & 255) * inv_k) & 255
	var g := int(float((c >> 8) & 255) * k + float((d >> 8) & 255) * inv_k) & 255
	var b := int(float((c >> 16) & 255) * k + float((d >> 16) & 255) * inv_k) & 255
	frame.color[i] = PFColor.rgba(r, g, b, clampi(int(oa * 255.0), 0, 255))


func blend(x: float, y: float, c: int, a: float) -> void:
	blend_px(cell_x(x, y), cell_y(x, y), c, a)


func disc(cx: float, cy: float, r: float, c: Variant, a: Variant) -> void:
	var cf := c is Callable
	var af := a is Callable
	if r < 0.5:
		var cc: int = int(c.call(0.0, 0.0)) if cf else int(c)
		var aa: float = float(a.call(0.0, 0.0)) if af else float(a)
		blend(cx, cy, cc, aa)
		return
	var r2 := r * r
	each(cx - r, cy - r, cx + r, cy + r, func(x: float, y: float, sx: int, sy: int) -> void:
		var dx := x - cx
		var dy := y - cy
		var d2 := dx * dx + dy * dy
		if d2 > r2:
			return
		var d := sqrt(d2) / r
		var ang := atan2(dy, dx)
		var cc: int = int(c.call(d, ang)) if cf else int(c)
		var aa: float = float(a.call(d, ang)) if af else float(a)
		blend_px(sx, sy, cc, aa)
	)


func get_px(x: float, y: float) -> int:
	var sx := cell_x(x, y) - ox
	var sy := cell_y(x, y) - oy
	if sx < 0 or sy < 0 or sx >= w or sy >= h:
		return 0
	return frame.color[sy * w + sx]


func px(x: float, y: float, c: int) -> void:
	put(cell_x(x, y), cell_y(x, y), c, 1.0)


func dot(x: float, y: float, c: int, a: float = 1.0) -> void:
	if a > 0.0:
		put(cell_x(x, y), cell_y(x, y), c, a)


func light_px(x: float, y: float, c: int, k: float = 1.0) -> void:
	add(cell_x(x, y), cell_y(x, y), c, k)


func each(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
	var ax := INF
	var bx := -INF
	var ay := INF
	var by := -INF
	for k in 4:
		var lx := x1 if (k & 1) != 0 else x0
		var ly := y1 if (k & 2) != 0 else y0
		var sx := to_x(lx, ly)
		var sy := to_y(lx, ly)
		if sx < ax: ax = sx
		if sx > bx: bx = sx
		if sy < ay: ay = sy
		if sy > by: by = sy
	var sx0 := maxi(int(floor(ax)), ox)
	var sx1 := mini(int(ceil(bx)), ox + w - 1)
	var sy0 := maxi(int(floor(ay)), oy)
	var sy1 := mini(int(ceil(by)), oy + h - 1)
	for sy in range(sy0, sy1 + 1):
		for sx in range(sx0, sx1 + 1):
			var cx := float(sx) + 0.5
			var cy := float(sy) + 0.5
			fn.call(from_x(cx, cy), from_y(cx, cy), sx, sy)


func shade(x0: float, y0: float, x1: float, y1: float, fn: Callable) -> void:
	var o := _out
	each(x0, y0, x1, y1, func(lx: float, ly: float, sx: int, sy: int) -> void:
		o["c"] = 0
		o["a"] = 1.0
		o["l"] = 0
		o["k"] = 0.0
		var res: Variant = fn.call(lx, ly, o)
		var c: int = int(res) if (res != null and int(res) != 0) else int(o["c"])
		if c != 0:
			put(sx, sy, c, float(o["a"]))
		var ok := float(o["k"])
		if ok > 0.0:
			var lc := int(o["l"])
			add(sx, sy, lc if lc != 0 else c, ok)
	)


func line(x0: float, y0: float, x1: float, y1: float, c: Variant, a: Variant = 1.0) -> void:
	var sx := cell_x(x0, y0)
	var sy := cell_y(x0, y0)
	var ex := cell_x(x1, y1)
	var ey := cell_y(x1, y1)
	var dx := absi(ex - sx)
	var dy := -absi(ey - sy)
	var stepx := 1 if sx < ex else -1
	var stepy := 1 if sy < ey else -1
	var n := float(maxi(dx, -dy))
	if n <= 0.0:
		n = 1.0
	var cf := c is Callable
	var af := a is Callable
	var err := dx + dy
	var i := 0
	while true:
		var u := float(i) / n
		i += 1
		var cc := int(c.call(u)) if cf else int(c)
		var aa := float(a.call(u)) if af else float(a)
		put(sx, sy, cc, aa)
		if sx == ex and sy == ey:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			sx += stepx
		if e2 <= dx:
			err += dx
			sy += stepy


func polyline(pts: Array, c: Variant, a: Variant = 1.0) -> void:
	for i in range(1, pts.size()):
		line(float(pts[i - 1][0]), float(pts[i - 1][1]), float(pts[i][0]), float(pts[i][1]), c, a)


func beam(x0: float, y0: float, x1: float, y1: float, width: float, c: Variant, a: Variant = 1.0) -> void:
	var r := width * 0.5
	var r2 := r * r
	var dx := x1 - x0
	var dy := y1 - y0
	var l2 := dx * dx + dy * dy
	if l2 < 1e-9:
		l2 = 1e-9
	var cf := c is Callable
	var af := a is Callable
	shade(minf(x0, x1) - r, minf(y0, y1) - r, maxf(x0, x1) + r, maxf(y0, y1) + r, func(x: float, y: float, o: Dictionary) -> void:
		var u := clampf(((x - x0) * dx + (y - y0) * dy) / l2, 0.0, 1.0)
		var px_v := x0 + dx * u - x
		var py_v := y0 + dy * u - y
		var d2 := px_v * px_v + py_v * py_v
		if d2 > r2:
			return
		var v := sqrt(d2) / r
		o["c"] = int(c.call(u, v)) if cf else int(c)
		o["a"] = float(a.call(u, v)) if af else float(a)
	)


func circle(cx: float, cy: float, r: float, c: Variant, a: Variant = 1.0) -> void:
	var cf := c is Callable
	var af := a is Callable
	if r < 0.6:
		dot(cx, cy, int(c.call(0.0, 0.0)) if cf else int(c), float(a.call(0.0, 0.0)) if af else float(a))
		return
	var r2 := r * r
	shade(cx - r, cy - r, cx + r, cy + r, func(x: float, y: float, o: Dictionary) -> void:
		var dx := x - cx
		var dy := y - cy
		var d2 := dx * dx + dy * dy
		if d2 > r2:
			return
		var d := sqrt(d2) / r
		var ang := atan2(dy, dx)
		o["c"] = int(c.call(d, ang)) if cf else int(c)
		o["a"] = float(a.call(d, ang)) if af else float(a)
	)


func ellipse(cx: float, cy: float, rx: float, ry: float, c: Variant, a: Variant = 1.0) -> void:
	if rx <= 0.0 or ry <= 0.0:
		return
	var cf := c is Callable
	var af := a is Callable
	shade(cx - rx, cy - ry, cx + rx, cy + ry, func(x: float, y: float, o: Dictionary) -> void:
		var dx := (x - cx) / rx
		var dy := (y - cy) / ry
		var d2 := dx * dx + dy * dy
		if d2 > 1.0:
			return
		var d := sqrt(d2)
		var ang := atan2(dy, dx)
		o["c"] = int(c.call(d, ang)) if cf else int(c)
		o["a"] = float(a.call(d, ang)) if af else float(a)
	)


func ring(cx: float, cy: float, r: float, width: float, c: Variant, a: Variant = 1.0) -> void:
	var r0 := maxf(0.0, r - width)
	var r2 := r * r
	var r02 := r0 * r0
	var cf := c is Callable
	var af := a is Callable
	var denom := r - r0
	if is_zero_approx(denom):
		denom = 1.0
	shade(cx - r, cy - r, cx + r, cy + r, func(x: float, y: float, o: Dictionary) -> void:
		var dx := x - cx
		var dy := y - cy
		var d2 := dx * dx + dy * dy
		if d2 > r2 or d2 < r02:
			return
		var v := (sqrt(d2) - r0) / denom if width > 0.0 else 1.0
		var ang := atan2(dy, dx)
		o["c"] = int(c.call(v, ang)) if cf else int(c)
		o["a"] = float(a.call(v, ang)) if af else float(a)
	)


func arc(cx: float, cy: float, r: float, width: Variant, a0: float, a1: float, c: Variant, a: Variant = 1.0) -> void:
	var span := a1 - a0
	if span <= 0.0:
		return
	var wf := width is Callable
	var cf := c is Callable
	var af := a is Callable
	shade(cx - r, cy - r, cx + r, cy + r, func(x: float, y: float, o: Dictionary) -> void:
		var dx := x - cx
		var dy := y - cy
		var d := sqrt(dx * dx + dy * dy)
		if d > r:
			return
		var ang := fposmod(atan2(dy, dx) - a0, TAU)
		if ang > span:
			return
		var u := ang / span
		var ww: float = float(width.call(u)) if wf else float(width)
		if ww <= 0.0 or d < r - ww:
			return
		var v := (d - (r - ww)) / ww
		o["c"] = int(c.call(u, v)) if cf else int(c)
		o["a"] = float(a.call(u, v)) if af else float(a)
	)


func rect(x: float, y: float, rw: float, rh: float, c: int, a: float = 1.0) -> void:
	if is_zero_approx(sn):
		var x0 := roundi(x)
		var y0 := roundi(y)
		var x1 := roundi(x + rw)
		var y1 := roundi(y + rh)
		for yy in range(y0, y1):
			for xx in range(x0, x1):
				put(cell_x(xx, yy), cell_y(xx, yy), c, a)
		return
	shade(x, y, x + rw, y + rh, func(lx: float, ly: float, o: Dictionary) -> void:
		if lx < x or ly < y or lx >= x + rw or ly >= y + rh:
			return
		o["c"] = c
		o["a"] = a
	)


func poly(pts: Array, c: Variant, a: Variant = 1.0) -> void:
	if pts.size() < 3:
		return
	var x0 := INF
	var y0 := INF
	var x1 := -INF
	var y1 := -INF
	for pt in pts:
		var px_v := float(pt[0])
		var py_v := float(pt[1])
		if px_v < x0: x0 = px_v
		if px_v > x1: x1 = px_v
		if py_v < y0: y0 = py_v
		if py_v > y1: y1 = py_v
	var n := pts.size()
	var cf := c is Callable
	var af := a is Callable
	shade(x0, y0, x1, y1, func(x: float, y: float, o: Dictionary) -> void:
		var inside := false
		var j := n - 1
		for i in n:
			var xi := float(pts[i][0])
			var yi := float(pts[i][1])
			var xj := float(pts[j][0])
			var yj := float(pts[j][1])
			if (yi > y) != (yj > y) and x < ((xj - xi) * (y - yi)) / (yj - yi) + xi:
				inside = not inside
			j = i
		if not inside:
			return
		o["c"] = int(c.call(x, y)) if cf else int(c)
		o["a"] = float(a.call(x, y)) if af else float(a)
	)


func tri(x0: float, y0: float, x1: float, y1: float, x2: float, y2: float, c: Variant, a: Variant = 1.0) -> void:
	poly([[x0, y0], [x1, y1], [x2, y2]], c, a)


func glow(x: float, y: float, r: float, c: int, k: float = 0.5) -> void:
	if r < 1.0 or k <= 0.004 or c == 0:
		return
	var cx := to_x(x, y)
	var cy := to_y(x, y)
	var x0 := maxi(int(floor(cx - r)), ox)
	var x1 := mini(int(ceil(cx + r)), ox + w - 1)
	var y0 := maxi(int(floor(cy - r)), oy)
	var y1 := mini(int(ceil(cy + r)), oy + h - 1)
	for sy in range(y0, y1 + 1):
		var dy := (float(sy) + 0.5 - cy) / r
		var dy2 := dy * dy
		for sx in range(x0, x1 + 1):
			var dx := (float(sx) + 0.5 - cx) / r
			var d := dx * dx + dy2
			if d >= 1.0:
				continue
			var f := 1.0 - sqrt(d)
			add(sx, sy, c, f * f * k)


func glow_line(x0: float, y0: float, x1: float, y1: float, r: float, c: int, k: float = 0.5) -> void:
	if r < 1.0 or k <= 0.004 or c == 0:
		return
	var ax := to_x(x0, y0)
	var ay := to_y(x0, y0)
	var bx := to_x(x1, y1)
	var by := to_y(x1, y1)
	var dx := bx - ax
	var dy := by - ay
	var l2 := dx * dx + dy * dy
	if l2 < 1e-9:
		l2 = 1e-9
	var sx0 := maxi(int(floor(minf(ax, bx) - r)), ox)
	var sx1 := mini(int(ceil(maxf(ax, bx) + r)), ox + w - 1)
	var sy0 := maxi(int(floor(minf(ay, by) - r)), oy)
	var sy1 := mini(int(ceil(maxf(ay, by) + r)), oy + h - 1)
	for sy in range(sy0, sy1 + 1):
		var py := float(sy) + 0.5
		for sx in range(sx0, sx1 + 1):
			var px_v := float(sx) + 0.5
			var u := clampf(((px_v - ax) * dx + (py - ay) * dy) / l2, 0.0, 1.0)
			var ex := ax + dx * u - px_v
			var ey := ay + dy * u - py
			var d := sqrt(ex * ex + ey * ey) / r
			if d >= 1.0:
				continue
			var f := 1.0 - d
			add(sx, sy, c, f * f * k)


func glow_ring(x: float, y: float, radius: float, r: float, c: int, k: float = 0.5) -> void:
	if r < 1.0 or k <= 0.004 or c == 0:
		return
	var cx := to_x(x, y)
	var cy := to_y(x, y)
	var ext := radius + r
	var sx0 := maxi(int(floor(cx - ext)), ox)
	var sx1 := mini(int(ceil(cx + ext)), ox + w - 1)
	var sy0 := maxi(int(floor(cy - ext)), oy)
	var sy1 := mini(int(ceil(cy + ext)), oy + h - 1)
	for sy in range(sy0, sy1 + 1):
		var dy := float(sy) + 0.5 - cy
		for sx in range(sx0, sx1 + 1):
			var dx := float(sx) + 0.5 - cx
			var d := absf(sqrt(dx * dx + dy * dy) - radius) / r
			if d >= 1.0:
				continue
			var f := 1.0 - d
			add(sx, sy, c, f * f * k)


func sprite(rows: Array, pal: Dictionary, x: float, y: float, opts: Dictionary = {}) -> void:
	var scale_k := int(opts.get("scale", 1))
	var a := float(opts.get("a", 1.0))
	var flip_x := bool(opts.get("flip", false))
	var flip_y := bool(opts.get("flipY", false))
	var has_tint := opts.has("tint")
	var tint_col := PFColor.hex(opts.get("tint", 0)) if has_tint else 0
	var row_count := rows.size()
	if row_count == 0:
		return
	var w_cols := str(rows[0]).length()
	for r in row_count:
		var line_str := str(rows[r])
		for q in line_str.length():
			var ch := line_str[q]
			if ch == "." or ch == " ":
				continue
			var c := tint_col if has_tint else (PFColor.hex(pal[ch]) if pal.has(ch) else 0)
			if c == 0:
				continue
			var col := (w_cols - 1 - q) if flip_x else q
			var row := (row_count - 1 - r) if flip_y else r
			if scale_k == 1:
				dot(x + col, y + row, c, a)
			else:
				rect(x + col * scale_k, y + row * scale_k, scale_k, scale_k, c, a)


func text(str_val: String, x: float, y: float, c: Variant, opts: Dictionary = {}) -> void:
	var font_name := str(opts.get("font", "mini"))
	var scale_k := int(opts.get("scale", 1))
	var a := float(opts.get("a", 1.0))
	var align := str(opts.get("align", "left"))
	var tw := PFFont.text_width(str_val, font_name) * scale_k
	var left: int
	if align == "center":
		left = roundi(x - float(tw) * 0.5)
	elif align == "right":
		left = roundi(x - float(tw))
	else:
		left = roundi(x)
	var top := roundi(y)
	if opts.has("outline") and opts["outline"] != null:
		var ol := PFColor.hex(opts["outline"])
		PFFont.raster_text(str_val, font_name, func(gx: int, gy: int) -> void:
			rect(left + gx * scale_k - 1, top + gy * scale_k - 1, scale_k + 2, scale_k + 2, ol, a)
		)
	if opts.has("shadow") and opts["shadow"] != null:
		var sh := PFColor.hex(opts["shadow"])
		PFFont.raster_text(str_val, font_name, func(gx: int, gy: int) -> void:
			rect(left + gx * scale_k + 1, top + gy * scale_k + 1, scale_k, scale_k, sh, a)
		)
	var cf := c is Callable
	PFFont.raster_text(str_val, font_name, func(gx: int, gy: int) -> void:
		var col := int(c.call(gx, gy)) if cf else int(c)
		rect(left + gx * scale_k, top + gy * scale_k, scale_k, scale_k, col, a)
	)


func measure(str_val: String, opts: Dictionary = {}) -> Vector2i:
	var font_name := str(opts.get("font", "mini"))
	var scale_k := int(opts.get("scale", 1))
	var f := PFFont.get_font(font_name)
	return Vector2i(PFFont.text_width(str_val, font_name) * scale_k, int(f.h) * scale_k)
