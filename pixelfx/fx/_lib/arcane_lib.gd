class_name PFArcaneLib
extends RefCounted


static func tone(r: PackedInt32Array, intensity: float, x: float, y: float, lo: float = 0.06, sharp: float = 0.0) -> int:
	var b := PFPainter.bayer_at(int(floor(x)), int(floor(y)))
	if intensity < lo and b > intensity / maxf(0.0001, lo):
		return 0
	var n := r.size() - 1
	var f := clampf(intensity, 0.0, 1.0) * float(n)
	var i := int(floor(f))
	var q := clampf((f - float(i) - 0.5) / (1.0 - sharp) + 0.5, 0.0, 1.0) if sharp > 0.0 else (f - float(i))
	if q > b:
		i = mini(n, i + 1)
	return r[i]


static func mote(p: PFPainter, x: float, y: float, vx: float, vy: float, c: int, size: float = 1.0, k: float = 1.0, glow_val: float = 0.4) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp <= 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var length := minf(16.0, 0.5 + sp * 0.026) * size
	var a := k / 0.35 if k < 0.35 else 1.0
	if length > 1.2:
		p.line(x - ux * length, y - uy * length, x - ux * length * 0.35, y - uy * length * 0.35, PFColor.scale_col(c, 0.55), a)
	p.line(x - ux * length * 0.4, y - uy * length * 0.4, x, y, c, a)
	if glow_val > 0.0:
		p.glow(x, y, 2.5 + size, c, glow_val * k)


static func streak(p: PFPainter, x: float, y: float, vx: float, vy: float, c: int, a: float = 1.0, max_len: float = 7.0, glow_val: float = 0.4) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp <= 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var l := clampf(sp / 30.0, 1.0, max_len)
	var d := l
	while d >= 0.0:
		var col := PFColor.WHITE if d < 1.0 else (c if d < l * 0.5 else PFColor.scale_col(c, 0.6))
		var aa := (1.0 if d < l * 0.5 else 1.2 - d / l) * a
		p.dot(x - ux * d, y - uy * d, col, aa)
		d -= 0.5
	if glow_val > 0.0:
		p.glow(x, y, 4.0, c, glow_val * a)
