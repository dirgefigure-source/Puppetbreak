class_name PFWaterLib
extends RefCounted

const WATER := ["#0a1630", "#123063", "#1b5596", "#2a7fc4", "#45a9e3", "#86d3f5", "#cdf1ff", "#ffffff"]
const ROCK := ["#141219", "#221f2b", "#34303f", "#4a4558", "#655f74", "#8a8498"]


static func bead(p: PFPainter, x: float, y: float, vx: float, vy: float, s: int, c_ramp: PackedInt32Array, a: float = 1.0) -> void:
	var sp := sqrt(vx * vx + vy * vy)
	if sp <= 0.0:
		sp = 1.0
	var ux := vx / sp
	var uy := vy / sp
	var tail := minf(5.0, sp * 0.011)
	if tail >= 1.0:
		p.line(x - ux * (tail + 1.0), y - uy * (tail + 1.0), x - ux * 1.2, y - uy * 1.2, func(u: float) -> int:
			return c_ramp[3] if u < 0.45 else (c_ramp[5] if s > 1 else c_ramp[4])
		, a)
	if s >= 3:
		p.circle(x, y, 1.75, c_ramp[4], a)
		p.circle(x - 0.25, y - 0.25, 1.15, c_ramp[6], a)
		p.dot(x - 0.7, y - 0.7, PFColor.WHITE, a)
	elif s >= 2:
		var xi := int(floor(x))
		var yi := int(floor(y))
		p.dot(xi, yi, PFColor.WHITE, a)
		p.dot(xi + 1, yi, c_ramp[6], a)
		p.dot(xi, yi + 1, c_ramp[5], a)
		p.dot(xi + 1, yi + 1, c_ramp[4], a)
	else:
		p.dot(x, y, c_ramp[6] if sp > 160.0 else c_ramp[5], a)


static func ring(p: PFPainter, cx: float, cy: float, r: float, sy: float, k: float, c_ramp: PackedInt32Array, opts: Dictionary = {}) -> void:
	if k <= 0.02 or r < 0.5:
		return
	var n := int(opts.get("n", 2))
	var gap := float(opts.get("gap", 3.0))
	var half := int(opts.get("half", 0))
	var hot := bool(opts.get("hot", false))
	var glint := float(opts.get("glint", 0.0))
	var seed_val := int(opts.get("seed", 0))
	var wob := float(opts.get("wob", 0.0))

	for j in n:
		var rr := r - float(j) * gap
		if rr < 0.6:
			break
		var kj := k * (1.0 - float(j) * 0.42)
		var m := maxi(6, int(ceil(rr * TAU * 1.3)))
		var need := 1.15 - 2.3 * minf(1.0, kj * 1.25)
		for i in m:
			var a := (float(i) / float(m)) * TAU
			var s := sin(a)
			var is_near := s > 0.0
			if (half > 0 and not is_near) or (half < 0 and is_near):
				continue
			var n_val := PFMath.noise(a * 4.7 + float(seed_val) * 13.1 + float(j) * 5.3, seed_val) * 0.65 + PFMath.noise(a * 11.3 + float(seed_val) * 7.7, seed_val + 3) * 0.35
			if n_val < need:
				continue
			var lit := kj * (1.0 if is_near else 0.7) * (0.88 - 0.12 * cos(a))
			var c := PFColor.WHITE if (hot and is_near and j == 0) else c_ramp[6 if lit > 0.7 else (5 if lit > 0.38 else 4)]
			var ra := rr + wob * PFMath.noise(a * 2.6 + float(seed_val) * 1.9 + float(j), seed_val + 11) if wob != 0.0 else rr
			var x := cx + cos(a) * ra
			var y := cy + s * ra * sy
			p.dot(x, y, c)
			if j == 0:
				p.light_px(x, y, c_ramp[4], 0.3 * lit)
	if glint > 0.0 and half >= 0:
		var gx := cx + cos(2.05) * r
		var gy := cy + sin(2.05) * r * sy
		p.px(gx, gy, PFColor.WHITE)
		p.glow(gx, gy, 3.0 + glint * 2.0, c_ramp[5], 0.35 * glint)


static func billow(p: PFPainter, x: float, y: float, r: float, c_ramp: PackedInt32Array, a: float = 1.0) -> void:
	if r < 0.9:
		p.dot(x, y, c_ramp[6], a)
		return
	p.circle(x + r * 0.12, y + r * 0.2, r, c_ramp[4], a)
	p.circle(x, y, r * 0.84, c_ramp[6], a)
	if r > 1.6:
		p.circle(x - r * 0.3, y - r * 0.32, r * 0.46, PFColor.WHITE, a)


static func rock_ramp() -> PackedInt32Array:
	return PFColor.ramp(ROCK)
