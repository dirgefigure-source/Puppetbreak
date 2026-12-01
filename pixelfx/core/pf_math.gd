class_name PFMath
extends RefCounted

const U32_MASK := 0xFFFFFFFF
const U32_DIV := 4294967296.0


static func clamp01(x: float) -> float:
	return clampf(x, 0.0, 1.0)


static func inv_lerp(a: float, b: float, x: float) -> float:
	if is_equal_approx(a, b):
		return 0.0
	return (x - a) / (b - a)


static func remap_val(x: float, a0: float, a1: float, b0: float, b1: float) -> float:
	return lerpf(b0, b1, inv_lerp(a0, a1, x))


static func fract(x: float) -> float:
	return x - floor(x)


static func wrap_f(x: float, m: float) -> float:
	return fposmod(x, m)


static func wrap_i(x: int, m: int) -> int:
	return posmod(x, m)


static func seg(t: float, t0: float, t1: float) -> float:
	if is_equal_approx(t1, t0):
		return 1.0 if t >= t1 else 0.0
	return clamp01((t - t0) / (t1 - t0))


static func smooth(e0: float, e1: float, x: float) -> float:
	var t := seg(x, e0, e1)
	return t * t * (3.0 - 2.0 * t)


static func bump(t: float, t0: float, t1: float) -> float:
	if t <= t0 or t >= t1:
		return 0.0
	return sin(PI * seg(t, t0, t1))


static func pingpong_f(x: float) -> float:
	return 1.0 - abs(wrap_f(x, 2.0) - 1.0)


static func hypot_f(dx: float, dy: float) -> float:
	return sqrt(dx * dx + dy * dy)


static func dist(x0: float, y0: float, x1: float, y1: float) -> float:
	return sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0))


static func angle_to(x0: float, y0: float, x1: float, y1: float) -> float:
	return atan2(y1 - y0, x1 - x0)


# ---- Easing curves (0..1 -> 0..1)
static func ease_linear(t: float) -> float:
	return t

static func ease_in_quad(t: float) -> float:
	return t * t

static func ease_out_quad(t: float) -> float:
	var u := 1.0 - t
	return 1.0 - u * u

static func ease_in_out_quad(t: float) -> float:
	if t < 0.5:
		return 2.0 * t * t
	return 1.0 - pow(-2.0 * t + 2.0, 2.0) * 0.5

static func ease_in_cubic(t: float) -> float:
	return t * t * t

static func ease_out_cubic(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)

static func ease_in_out_cubic(t: float) -> float:
	if t < 0.5:
		return 4.0 * t * t * t
	return 1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5

static func ease_in_quart(t: float) -> float:
	return t * t * t * t

static func ease_out_quart(t: float) -> float:
	return 1.0 - pow(1.0 - t, 4.0)

static func ease_in_expo(t: float) -> float:
	return 0.0 if t <= 0.0 else pow(2.0, 10.0 * t - 10.0)

static func ease_out_expo(t: float) -> float:
	return 1.0 if t >= 1.0 else 1.0 - pow(2.0, -10.0 * t)

static func ease_in_sine(t: float) -> float:
	return 1.0 - cos((t * PI) * 0.5)

static func ease_out_sine(t: float) -> float:
	return sin((t * PI) * 0.5)

static func ease_in_out_sine(t: float) -> float:
	return -(cos(PI * t) - 1.0) * 0.5

static func ease_in_back(t: float, s: float = 1.70158) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return (s + 1.0) * t * t * t - s * t * t

static func ease_out_back(t: float, s: float = 1.70158) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	var u := t - 1.0
	return 1.0 + (s + 1.0) * u * u * u + s * u * u

static func ease_out_elastic(t: float) -> float:
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return pow(2.0, -10.0 * t) * sin((t * 10.0 - 0.75) * (TAU / 3.0)) + 1.0

static func ease_out_bounce(t: float) -> float:
	var n := 7.5625
	var d := 2.75
	if t < 1.0 / d:
		return n * t * t
	if t < 2.0 / d:
		t -= 1.5 / d
		return n * t * t + 0.75
	if t < 2.5 / d:
		t -= 2.25 / d
		return n * t * t + 0.9375
	t -= 2.625 / d
	return n * t * t + 0.984375


# ---- 32-bit unsigned helpers (safe in 64-bit signed GDScript)
static func mul32(a: int, b: int) -> int:
	var ua := a & U32_MASK
	var ub := b & U32_MASK
	var al := ua & 0xFFFF
	var ah := (ua >> 16) & 0xFFFF
	var bl := ub & 0xFFFF
	var bh := (ub >> 16) & 0xFFFF
	var lo := al * bl
	var mid := ((al * bh + ah * bl) & 0xFFFF) << 16
	return (lo + mid) & U32_MASK


static func hash_ints(ns: Array) -> int:
	var h := 0x9E3779B9
	for n in ns:
		h = mul32(h ^ (int(n) & U32_MASK), 0x85EBCA6B)
		h ^= (h >> 13) & U32_MASK
		h = mul32(h, 0xC2B2AE35)
		h ^= (h >> 16) & U32_MASK
	return h & U32_MASK


static func rand1(a: int) -> float:
	return float(hash_ints([a])) / U32_DIV


static func rand2(a: int, b: int) -> float:
	return float(hash_ints([a, b])) / U32_DIV


static func rand3(a: int, b: int, c: int) -> float:
	return float(hash_ints([a, b, c])) / U32_DIV


static func rand4(a: int, b: int, c: int, d: int) -> float:
	return float(hash_ints([a, b, c, d])) / U32_DIV


static func rand_ints(ns: Array) -> float:
	return float(hash_ints(ns)) / U32_DIV


class PFRng extends RefCounted:
	var s: int

	func _init(seed_val: int = 1) -> void:
		var v := seed_val & 0xFFFFFFFF
		s = v if v != 0 else 1

	func next() -> float:
		s = (s + 0x6D2B79F5) & 0xFFFFFFFF
		var t := s
		t = PFMath.mul32(t ^ ((t >> 15) & 0xFFFFFFFF), t | 1)
		var t2 := PFMath.mul32(t ^ ((t >> 7) & 0xFFFFFFFF), t | 61)
		t = (t ^ ((t + t2) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return float((t ^ ((t >> 14) & 0xFFFFFFFF)) & 0xFFFFFFFF) / 4294967296.0

	func range_f(a: float, b: float) -> float:
		return a + (b - a) * next()

	func int_range(a: int, b: int) -> int:
		return int(floor(range_f(float(a), float(b) + 1.0)))

	func chance(p: float) -> bool:
		return next() < p

	func sign_val() -> int:
		return -1 if next() < 0.5 else 1

	func pick(list: Array) -> Variant:
		if list.is_empty():
			return null
		return list[int(floor(next() * float(list.size())))]

	func gauss() -> float:
		return (next() + next() + next() + next() - 2.0) * 1.732


static func rng(ns: Array) -> PFRng:
	return PFRng.new(hash_ints(ns))


static func noise(x: float, seed_val: int = 0) -> float:
	var i := int(floor(x))
	var f := x - float(i)
	var u := f * f * (3.0 - 2.0 * f)
	return lerpf(rand2(i, seed_val), rand2(i + 1, seed_val), u) * 2.0 - 1.0


static func pnoise(x: float, period: int, seed_val: int = 0) -> float:
	var i := int(floor(x))
	var f := x - float(i)
	var u := f * f * (3.0 - 2.0 * f)
	var a := rand2(wrap_i(i, period), seed_val)
	var b := rand2(wrap_i(i + 1, period), seed_val)
	return (a + (b - a) * u) * 2.0 - 1.0


static func noise2(x: float, y: float, seed_val: int = 0) -> float:
	var ix := int(floor(x))
	var iy := int(floor(y))
	var fx := x - float(ix)
	var fy := y - float(iy)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var a := rand3(ix, iy, seed_val)
	var b := rand3(ix + 1, iy, seed_val)
	var c := rand3(ix, iy + 1, seed_val)
	var d := rand3(ix + 1, iy + 1, seed_val)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy) * 2.0 - 1.0


static func fbm(x: float, y: float, seed_val: int = 0, octaves: int = 3) -> float:
	var s := 0.0
	var a := 0.5
	var n := 0.0
	for o in octaves:
		s += noise2(x, y, seed_val + o * 101) * a
		n += a
		x *= 2.03
		y *= 2.03
		a *= 0.5
	return s / n


static func tile_noise(x: float, y: float, px: int = 0, py: int = 0, seed_val: int = 0) -> float:
	var ix := int(floor(x))
	var iy := int(floor(y))
	var fx := x - float(ix)
	var fy := y - float(iy)
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	var x0 := wrap_i(ix, px) if px != 0 else ix
	var x1 := wrap_i(ix + 1, px) if px != 0 else ix + 1
	var y0 := wrap_i(iy, py) if py != 0 else iy
	var y1 := wrap_i(iy + 1, py) if py != 0 else iy + 1
	var a := rand3(x0, y0, seed_val)
	var b := rand3(x1, y0, seed_val)
	var c := rand3(x0, y1, seed_val)
	var d := rand3(x1, y1, seed_val)
	return lerpf(lerpf(a, b, ux), lerpf(c, d, ux), uy) * 2.0 - 1.0


static func tile_fbm(x: float, y: float, px: int = 0, py: int = 0, seed_val: int = 0, octaves: int = 3) -> float:
	var s := 0.0
	var a := 0.5
	var n := 0.0
	var k := 1
	for o in octaves:
		s += tile_noise(x * k, y * k, px * k, py * k, seed_val + o * 101) * a
		n += a
		a *= 0.5
		k *= 2
	return s / n


static func loop_noise(phase: float, radius: float = 1.0, seed_val: int = 0) -> float:
	var a := phase * TAU
	return noise2(cos(a) * radius + 50.0, sin(a) * radius + 50.0, seed_val)
