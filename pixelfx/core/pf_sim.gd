class_name PFSim
extends RefCounted

const GRAVITY := 950.0
const CROSS := [[1, 0], [-1, 0], [0, 1], [0, -1]]
const DIAG := [[1, 1], [1, -1], [-1, 1], [-1, -1]]

enum Kind { SPARK = 0, MOTE = 1, STREAK = 2, FLAKE = 3, VAPOUR = 4, DUST = 5, STAR = 6, EMBER = 7, SMOKE = 8, FIRE = 9, BRAND = 10, GRIT = 11 }
const PF_SMOKES := 1
const PF_BIG := 2
const PF_BACK := 4

static var _hot: PackedInt32Array
static var _fire_ramp: PackedInt32Array
static var _smoke_ramp: PackedInt32Array


static func _ensure_ramps() -> void:
	if _hot.is_empty():
		_hot = PFColor.ramp(["#fff3a6", "#ffe26b", "#ff8a2a", "#f2561d"])
		_fire_ramp = PFColor.ramp(["#ffffff", "#fff3a6", "#ffe26b", "#ffc23d", "#ff8a2a", "#f2561d", "#c9281f", "#8a1f17", "#4a1712"])
		_smoke_ramp = PFColor.ramp(["#7b6f72", "#5d5660", "#433d48", "#2b2630", "#1a171e"])


static func fly(x: float, y: float, vx: float, vy: float, t: float, g: float = 0.0, drag: float = 0.0) -> Vector2:
	if drag <= 0.0:
		return Vector2(x + vx * t, y + vy * t + 0.5 * g * t * t)
	var f := (1.0 - exp(-drag * t)) / drag
	var vt := g / drag
	return Vector2(x + vx * f, y + vt * t + (vy - vt) * f)


static func fly_v(vx: float, vy: float, t: float, g: float = 0.0, drag: float = 0.0) -> Vector2:
	if drag <= 0.0:
		return Vector2(vx, vy + g * t)
	var e := exp(-drag * t)
	var vt := g / drag
	return Vector2(vx * e, vt + (vy - vt) * e)


static func cycle(t: float, period: float, count: int, seed_val: int, life: Variant, fn: Callable) -> void:
	var life_fn := life is Callable
	for i in count:
		var g := PFMath.rng([seed_val, i, 911])
		var born := g.next() * period
		var l: float = float(life.call(g)) if life_fn else float(life)
		var age := fposmod(t - born, period)
		while age < l:
			fn.call(age, l, PFMath.rng([seed_val, i]), i)
			age += period


static func sparkle(p: PFPainter, x: float, y: float, arm: float, c: int, tip: int = -1, k: float = 0.6) -> void:
	if tip == -1:
		tip = c
	var n := roundi(arm)
	if n < 1:
		return
	var cx := int(floor(x))
	var cy := int(floor(y))
	for d in range(1, n + 1):
		var cc := tip if float(d) > float(n) * 0.6 else c
		for off in CROSS:
			p.px(cx + int(off[0]) * d, cy + int(off[1]) * d, cc)
	if n >= 3:
		for off in DIAG:
			p.px(cx + int(off[0]), cy + int(off[1]), c)
	if n >= 6:
		for off in DIAG:
			p.px(cx + int(off[0]) * 2, cy + int(off[1]) * 2, tip)
	p.px(cx, cy, PFColor.WHITE)
	p.glow(x, y, 4.0 + float(n) * 2.0, c, k)


static func flare(p: PFPainter, x: float, y: float, l: float, k: float, ramp: PackedInt32Array) -> void:
	if l < 1.0 or ramp.is_empty():
		return
	var n := ramp.size()
	for i in 8:
		var an := float(i) * PI * 0.25
		var length := l if (i % 4) == 0 else (l * 0.6 if (i % 2) == 0 else l * 0.3)
		var ca := cos(an)
		var sa := sin(an)
		var d := 0.0
		while d <= length:
			var u := d / length
			var col := PFColor.WHITE if u < 0.35 else (ramp[maxi(0, n - 2)] if u < 0.7 else ramp[maxi(0, n - 3)])
			var a := 1.0 if u < 0.6 else k * 1.5 * (1.0 - u) + 0.2
			p.dot(x + ca * d, y + sa * d, col, a)
			d += 0.5


static func band(p: PFPainter, cx: float, cy: float, r: float, sy: float, th: float, k: float, ramp: PackedInt32Array, keep: Callable = Callable(), hot: bool = false) -> void:
	if r <= 0.0 or k <= 0.0 or ramp.is_empty():
		return
	var n := ramp.size()
	var m := int(ceil(r * TAU * 1.2))
	var has_keep := keep.is_valid()
	for j in m:
		var ang := (float(j) / float(m)) * TAU
		if has_keep and not bool(keep.call(ang)):
			continue
		var ca := cos(ang)
		var sa := sin(ang)
		var o := th
		while o >= 0.0:
			var u := o / maxf(0.001, th)
			var col: int
			if u < 0.15:
				col = PFColor.WHITE if hot else ramp[n - 1]
			elif u < 0.4:
				col = ramp[maxi(0, n - 2)]
			elif u < 0.7:
				col = ramp[maxi(0, n - 3)]
			else:
				col = ramp[maxi(0, n - 4)]
			var aa := k * (1.2 if u < 0.4 else (1.15 - u))
			p.dot(cx + ca * (r - o), cy + sa * (r - o) * sy, col, aa)
			o -= 0.5


static func crystal(p: PFPainter, x: float, base: float, h: float, w: float, lean: float, ramp: PackedInt32Array, opts: Dictionary = {}) -> void:
	if h < 1.5 or ramp.is_empty():
		return
	var n := ramp.size()
	var a := float(opts.get("a", 1.0))
	var is_white := bool(opts.get("white", false))
	var glint := float(opts.get("glint", -1.0))
	var top := base - h
	var ridge0 := x - w * 0.14
	var py0 := int(floor(top)) - 1
	var py1 := int(ceil(base)) - 1
	var px0 := int(floor(x - w * 0.5 - absf(lean) - 2.0))
	var px1 := int(ceil(x + w * 0.5 + absf(lean) + 2.0))

	for py in range(py0, py1 + 1):
		for px_i in range(px0, px1 + 1):
			var u := (base - (float(py) + 0.5)) / h
			var inside := u >= 0.0 and u <= 1.0 and absf(float(px_i) + 0.5 - (x + lean * u)) <= (w * 0.5) * (1.0 - u) + 0.35
			if not inside:
				var adj := false
				for delta in [[-1, 0], [1, 0], [0, 1], [0, -1]]:
					var tx := px_i + int(delta[0])
					var ty := py + int(delta[1])
					if delta[1] == -1 and py >= int(base) - 1:
						continue
					var tu := (base - (float(ty) + 0.5)) / h
					if tu >= 0.0 and tu <= 1.0 and absf(float(tx) + 0.5 - (x + lean * tu)) <= (w * 0.5) * (1.0 - tu) + 0.35:
						adj = true
						break
				if adj:
					p.dot(px_i, py, ramp[0], a)
				continue

			if is_white:
				p.dot(px_i, py, PFColor.WHITE, a)
				continue

			var rx := ridge0 + (x + lean - ridge0) * u
			var c_x := x + lean * u
			var hw := (w * 0.5) * (1.0 - u) + 0.35
			var fx := float(px_i) + 0.5
			var col: int
			if u > 0.9:
				col = PFColor.WHITE
			elif absf(fx - rx) < 0.55:
				col = ramp[maxi(0, n - 2)]
			elif fx < rx:
				if fx - (c_x - hw) < 1.0:
					col = ramp[maxi(0, n - 2)]
				elif (fx - (c_x - hw)) / maxf(1.0, rx - (c_x - hw)) > 0.55:
					col = ramp[maxi(0, n - 3)]
				else:
					col = ramp[maxi(0, n - 4)]
			else:
				if c_x + hw - fx < 1.2:
					col = ramp[maxi(0, n - 1 - mini(n - 2, 6))]
				elif (fx - rx) / maxf(1.0, c_x + hw - rx) > 0.5:
					col = ramp[maxi(0, n - 6)]
				else:
					col = ramp[maxi(0, n - 5)]

			if glint >= 0.0 and fx <= rx + 0.6:
				var g := absf(u - glint)
				if g < 0.05:
					col = PFColor.WHITE
				elif g < 0.1:
					col = ramp[maxi(0, n - 2)]
			p.dot(px_i, py, col, a)


class PFParticlePool extends RefCounted:
	var rng: PFMath.PFRng
	var list: Array[Dictionary] = []
	var t: float = 0.0
	var ground: Callable
	var sparks: PackedInt32Array
	var haze: int = 0
	var on_land: Callable

	func _init(opts: Dictionary = {}) -> void:
		PFSim._ensure_ramps()
		rng = opts.get("rng", PFMath.PFRng.new(int(opts.get("seed", 1))))
		ground = opts.get("ground", func(_x: float) -> float: return INF)
		sparks = PFColor.ramp(opts.get("sparks", [])) if opts.has("sparks") else PFSim._hot
		if opts.has("haze") and opts["haze"] != null:
			haze = PFColor.hex(opts["haze"])
		if opts.has("on_land"):
			on_land = opts["on_land"]

	func spawn(k: int, x: float, y: float, vx: float, vy: float, life: float, col: Variant = PFColor.WHITE, size: float = 1.0, delay: float = 0.0, flag: int = 0) -> void:
		var c_val := 0
		if col is int:
			c_val = col
		elif col != null:
			c_val = PFColor.hex(col)
		list.append({
			"k": k, "x": x, "y": y, "vx": vx, "vy": vy,
			"life": life, "max": life, "col": c_val,
			"size": size, "seed": rng.next() * 100.0, "delay": delay, "flag": flag,
		})

	func cull(x0: float, y0: float, x1: float, y1: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var p := list[i]
			if p.x < x0 or p.x > x1 or p.y < y0 or p.y > y1:
				list.remove_at(i)

	func update(dt: float) -> void:
		t += dt
		for i in range(list.size() - 1, -1, -1):
			var p := list[i]
			if p.delay > 0.0:
				p.delay -= dt
				continue
			p.life -= dt
			if p.life <= 0.0:
				if p.k == Kind.FIRE and (int(p.flag) & PF_SMOKES) != 0:
					var big := (int(p.flag) & PF_BIG) != 0
					spawn(
						Kind.SMOKE, p.x, p.y,
						p.vx * 0.6, p.vy * 0.6 - 6.0,
						rng.range_f(1.3, 2.3) if big else rng.range_f(0.8, 1.4),
						0, p.size * (0.85 if big else 0.7), 0.0,
						PF_BIG if big else 0
					)
				list.remove_at(i)
				continue

			match int(p.k):
				Kind.FIRE:
					p.vy -= 95.0 * dt
					p.vx += sin(t * 17.0 + p.seed) * 30.0 * dt
					p.vx -= p.vx * 5.0 * dt
					p.vy -= p.vy * 3.2 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
				Kind.GRIT:
					p.vy += GRAVITY * dt
					p.vx -= p.vx * 0.8 * dt
					var g := float(ground.call(p.x))
					var ny: float = p.y + p.vy * dt
					p.x += p.vx * dt
					if p.vy > 0.0 and p.y <= g and ny >= g:
						p.y = g - 0.25
						if p.vy > 130.0 and rng.chance(0.4):
							p.vy = -p.vy * 0.25
							p.vx = p.vx * 0.5 + rng.range_f(-10.0, 10.0)
						else:
							p.vx = 0.0
							p.vy = 0.0
							p.life = minf(p.life, 0.5)
					else:
						p.y = ny
				Kind.BRAND:
					p.vy += GRAVITY * 0.8 * dt
					p.vx -= p.vx * 0.9 * dt
					if rng.chance(0.9 * minf(1.0, dt * 60.0)):
						spawn(
							Kind.FIRE, p.x, p.y,
							p.vx * 0.1 + rng.range_f(-7.0, 7.0), p.vy * 0.1 - 10.0,
							rng.range_f(0.16, 0.32), 0,
							rng.range_f(0.9, 1.7) * (0.5 + (p.life / p.max) * 0.6),
							0.0, PF_SMOKES if rng.chance(0.4) else 0
						)
					var g := float(ground.call(p.x))
					var ny: float = p.y + p.vy * dt
					p.x += p.vx * dt
					if p.vy > 0.0 and p.y <= g and ny >= g:
						if on_land.is_valid():
							on_land.call(p.x, g)
						list.remove_at(i)
					else:
						p.y = ny
				Kind.SPARK:
					p.vy += GRAVITY * 0.45 * dt
					p.vx -= p.vx * 2.2 * dt
					p.vy -= p.vy * 2.2 * dt
					var g := float(ground.call(p.x))
					var ny: float = p.y + p.vy * dt
					p.x += p.vx * dt
					if p.vy > 0.0 and p.y <= g and ny >= g:
						p.vy = -p.vy * 0.45
						p.vx *= 0.7
						p.y = g - 0.25
					else:
						p.y = ny
				Kind.STREAK:
					p.vx += p.vx * 3.0 * dt
					p.vy += p.vy * 3.0 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
				Kind.FLAKE:
					p.vx -= p.vx * 2.2 * dt
					p.vy -= p.vy * 2.2 * dt - 35.0 * dt
					p.x += sin(t * 2.5 + p.seed) * 7.0 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
				Kind.EMBER:
					p.vy += (-30.0 + sin(t * 3.0 + p.seed) * 20.0) * dt
					p.vx += cos(t * 2.3 + p.seed) * 45.0 * dt
					p.vx -= p.vx * 1.6 * dt
					p.vy -= p.vy * 1.6 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
				Kind.SMOKE:
					var big := (int(p.flag) & PF_BIG) != 0
					p.vy -= (23.0 if big else 16.0) * dt
					p.vx += sin(t * 1.3 + p.seed) * 8.0 * dt
					p.vx -= p.vx * 1.6 * dt
					p.vy -= p.vy * 1.2 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
				Kind.MOTE:
					p.vx -= p.vx * 0.6 * dt
					p.vy -= p.vy * 0.6 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt
				_:
					var pk := int(p["k"])
					var is_soft := pk == Kind.VAPOUR or pk == Kind.DUST
					var drag := 4.0 if is_soft else 1.6
					p.vx -= p.vx * drag * dt
					p.vy -= p.vy * drag * dt + 5.0 * dt
					p.x += p.vx * dt
					p.y += p.vy * dt

	func draw(p: PFPainter, layer_filter: String = "") -> void:
		PFSim._ensure_ramps()
		for q in list:
			if float(q["delay"]) > 0.0:
				continue
			var qk := int(q["k"])
			var is_soft := qk == Kind.VAPOUR or qk == Kind.DUST or qk == Kind.SMOKE
			var q_layer := "back" if (is_soft or (int(q["flag"]) & PF_BACK) != 0) else "front"
			if not layer_filter.is_empty() and q_layer != layer_filter:
				continue

			var k := float(q["life"]) / float(q["max"])
			var x := float(q["x"])
			var y := float(q["y"])
			var vx_v := float(q["vx"])
			var vy_v := float(q["vy"])
			var sp := sqrt(vx_v * vx_v + vy_v * vy_v)
			if sp <= 0.0:
				sp = 1.0
			var ux := vx_v / sp
			var uy := vy_v / sp

			match int(q.k):
				Kind.SPARK:
					var head := sparks[0] if k > 0.6 else (sparks[1] if k > 0.3 else sparks[2])
					var tail := head if k > 0.5 else sparks[sparks.size() - 1]
					var length := minf(9.0, 1.0 + sp * 0.022)
					p.line(x - ux * length, y - uy * length, x - ux * length * 0.4, y - uy * length * 0.4, tail)
					p.line(x - ux * length * 0.45, y - uy * length * 0.45, x, y, head)
					p.glow(x, y, 3.0, head, 0.45 * k)
				Kind.MOTE:
					var length := minf(16.0, 0.5 + sp * 0.026) * float(q.size)
					var a := k / 0.35 if k < 0.35 else 1.0
					p.line(x - ux * length, y - uy * length, x - ux * length * 0.35, y - uy * length * 0.35, PFColor.scale_col(q.col, 0.55), a)
					p.line(x - ux * length * 0.4, y - uy * length * 0.4, x, y, q.col, a)
					p.glow(x, y, 2.5 + float(q.size), q.col, 0.4 * k)
				Kind.STREAK:
					var l := clampf(sp / 30.0, 1.0, 7.0)
					var d := l
					while d >= 0.0:
						var col := PFColor.WHITE if d < 1.0 else (int(q["col"]) if d < l * 0.5 else PFColor.scale_col(int(q["col"]), 0.6))
						var aa := 1.0 if d < l * 0.5 else 1.2 - d / l
						p.dot(x - ux * d, y - uy * d, col, aa)
						d -= 0.5
					p.glow(x, y, 4.0, q.col, 0.4)
				Kind.FLAKE:
					var a := minf(1.0, k * 3.0)
					p.dot(x, y, q.col, a)
					if float(q.size) > 1.3:
						for off in CROSS:
							p.dot(x + float(off[0]), y + float(off[1]), PFColor.scale_col(q.col, 0.8), a * 0.8)
				Kind.VAPOUR:
					var r := float(q.size) * (0.6 + (1.0 - k) * 0.9)
					p.disc(x, y, r, q.col, pow(k, 1.3) * 0.45)
					if haze != 0:
						p.glow(x, y, r * 1.8, haze, 0.16 * k)
				Kind.DUST:
					p.disc(x, y, float(q.size) * (0.6 + (1.0 - k) * 0.9), q.col, pow(k, 1.3) * 0.7)
				Kind.SMOKE:
					var age := 1.0 - k
					var big := (int(q.flag) & PF_BIG) != 0
					var r := float(q.size) * (0.65 + minf(1.0, age * 2.5) * 0.45 + age * (0.5 if big else 0.4))
					var a := minf(1.0, age * 12.0) * minf(1.0, k * 2.4) * (0.7 if big else 0.58)
					var sr := PFSim._smoke_ramp
					var c := PFColor.mix_col(q.col, PFColor.at(sr, age), age) if q.col != 0 else PFColor.at(sr, age * 1.05)
					p.disc(x, y, r, c, a * 0.45)
					p.disc(x + r * 0.05, y + r * 0.06, r * 0.74, c, a * 0.62)
					if age < 0.5:
						p.disc(x - r * 0.22, y - r * 0.3, r * 0.5, PFColor.mix_col(c, PFColor.WHITE, 0.12), a * 0.4 * (1.0 - age * 2.0))
				Kind.FIRE:
					var age := 1.0 - k
					var heat := minf(0.999, pow(age, 0.62) + fmod(float(q.seed), 1.0) * 0.1)
					var fr := PFSim._fire_ramp
					var n := fr.size()
					var idx := mini(n - 2, int(floor(heat * float(n - 1))))
					var r := float(q.size) * (0.55 + 0.45 * minf(1.0, age * 7.0)) * (1.0 - age * 0.55)
					var c := fr[idx]
					if idx >= n - 2:
						p.disc(x, y, r, c, minf(1.0, k * 3.0) * 0.85)
					else:
						p.circle(x, y, r, fr[mini(n - 1, idx + 2)])
						p.circle(x - r * 0.16, y - r * 0.22, r * 0.78, c)
						if r > 1.6:
							p.circle(x, y - r * 0.9, r * 0.42, c)
						if idx <= 3 and r > 1.8:
							p.circle(x - r * 0.28, y - r * 0.34, r * 0.36, fr[maxi(0, idx - 1)])
						if idx < 6:
							p.glow(x, y, r * 2.4 + 2.0, c, 0.18 * k)
				Kind.BRAND:
					var h_cols := PFSim._hot
					p.circle(x, y, 1.6, h_cols[3])
					p.px(x, y, h_cols[0] if sin(t * 40.0 + float(q.seed)) > 0.0 else h_cols[1])
					p.px(x + 1.0, y, h_cols[1])
					p.glow(x, y, 7.0, h_cols[2], 0.45)
				Kind.GRIT:
					if k > 0.25 or k * 4.0 > 0.5:
						p.px(x, y, q.col)
						if float(q.size) >= 2.0:
							p.px(x + 1.0, y, q.col)
							p.px(x, y + 1.0, PFColor.scale_col(q.col, 0.8))
							p.px(x + 1.0, y + 1.0, PFColor.scale_col(q.col, 0.7))
				Kind.EMBER:
					var c := sparks[0] if k > 0.6 else (sparks[1] if k > 0.3 else sparks[2])
					if k < 0.25 and sin(t * 40.0 + float(q.seed)) < 0.0:
						continue
					p.px(x, y, c)
					if float(q.size) > 1.5:
						p.px(x, y + 1.0, sparks[sparks.size() - 1])
					p.glow(x, y, 3.0 + float(q.size), c, 0.35 * k)
				_:
					var tw := 0.6 + 0.4 * sin(t * (8.0 + fmod(float(q.seed), 5.0)) + float(q.seed))
					if float(q.size) < 1.0:
						if tw * k > 0.25:
							p.px(x, y, PFColor.WHITE if tw > 0.8 else q.col)
						p.glow(x, y, 3.0, q.col, 0.4 * k * tw)
					else:
						PFSim.sparkle(p, x, y, float(q.size) * tw * minf(1.0, k * 3.0), q.col, PFColor.scale_col(q.col, 0.75), 0.5 * k * tw)


class PFBlazes extends RefCounted:
	var ps: PFParticlePool
	var list: Array[Dictionary] = []

	func _init(particle_pool: PFParticlePool) -> void:
		ps = particle_pool

	func add(x: float, y: float, life: float, power: float) -> void:
		list.append({"x": x, "y": y, "life": life, "max": life, "acc": ps.rng.next(), "power": power})

	func update(dt: float) -> void:
		var r := ps.rng
		for i in range(list.size() - 1, -1, -1):
			var b := list[i]
			b.life -= dt
			if b.life <= 0.0:
				list.remove_at(i)
				continue
			var k := float(b.life) / float(b.max)
			var intensity := float(b.power) * (1.0 if k > 0.7 else 0.35 + (k / 0.7) * 0.65)
			b.acc += dt * (6.0 + 16.0 * intensity)
			while b.acc > 1.0:
				b.acc -= 1.0
				var s := r.range_f(1.2, 2.8) * intensity
				var flag := PF_BACK | (PF_SMOKES if r.chance(0.3) else 0)
				ps.spawn(Kind.FIRE, b.x + r.range_f(-1.5, 1.5), b.y - s * 0.6, r.range_f(-6.0, 6.0), r.range_f(-30.0, -12.0), r.range_f(0.28, 0.6), 0, s, 0.0, flag)
				if r.chance(0.06):
					ps.spawn(Kind.EMBER, b.x, b.y - 1.5, r.range_f(-15.0, 15.0), r.range_f(-45.0, -15.0), r.range_f(0.6, 1.4), PFSim._hot[2], 1.0, 0.0, PF_BACK)

	func draw_back(p: PFPainter) -> void:
		PFSim._ensure_ramps()
		var h_cols := PFSim._hot
		for b in list:
			var k := float(b.life) / float(b.max)
			var c := (h_cols[1] if sin(float(b.life) * 31.0 + float(b.x)) > 0.0 else h_cols[2]) if k > 0.4 else h_cols[3]
			p.px(b.x, b.y, c)
			p.glow(b.x, b.y, 6.0 + 5.0 * k * float(b.power), h_cols[2], 0.3 * k * float(b.power))


class PFBits extends RefCounted:
	enum BitKind { SHARD = 0, CHUNK = 1, DRIP = 2 }
	var list: Array[Dictionary] = []
	var ground: Callable

	func _init(opts: Dictionary = {}) -> void:
		ground = opts.get("ground", func(_x: float) -> float: return INF)

	func add(b: Dictionary) -> void:
		var life := float(b.get("life", 1.0))
		list.append({
			"kind": int(b.get("kind", BitKind.SHARD)),
			"x": float(b.get("x", 0.0)),
			"y": float(b.get("y", 0.0)),
			"vx": float(b.get("vx", 0.0)),
			"vy": float(b.get("vy", 0.0)),
			"a": float(b.get("a", 0.0)),
			"va": float(b.get("va", 0.0)),
			"s": float(b.get("s", 1.0)),
			"c": PFColor.hex(b.get("c", PFColor.WHITE)),
			"ramp": b.get("ramp", null),
			"g": float(b.get("g", 1.0)),
			"drag": float(b.get("drag", 0.0)),
			"bounce": float(b.get("bounce", 0.0)),
			"rest": false,
			"dusted": false,
			"life": life,
			"max": life,
		})

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			var b := list[i]
			b.life -= dt
			if b.life <= 0.0:
				list.remove_at(i)
				continue
			if b.rest:
				continue
			b.vy += GRAVITY * float(b.g) * dt
			b.vx -= b.vx * float(b.drag) * dt
			b.vy -= b.vy * float(b.drag) * dt
			b.x += b.vx * dt
			b.y += b.vy * dt
			b.a += b.va * dt
			var floor_y := float(ground.call(b.x))
			var sp := float(b.vy)
			if float(b.g) <= 0.0 or b.y < floor_y or sp <= 0.0:
				continue
			b.y = floor_y - 0.01
			if int(b.kind) == BitKind.DRIP:
				b.life = 0.0
			elif float(b.bounce) > 0.0 and sp > 70.0:
				b.vy = -sp * float(b.bounce)
				b.vx *= 0.7
				b.va *= 0.6
			else:
				b.rest = true
				b.vx = 0.0
				b.vy = 0.0

	func draw(p: PFPainter) -> void:
		for b in list:
			var a := minf(1.0, float(b.life) / 0.4)
			var ca := cos(float(b.a))
			var sa := sin(float(b.a))
			if int(b.kind) == BitKind.SHARD:
				var s := float(b.s)
				var d := -s * 0.5
				while d <= s * 0.5:
					p.dot(b.x + ca * d, b.y + sa * d, PFColor.WHITE if d > s * 0.5 - 0.6 else int(b.c), a)
					d += 0.5
			elif int(b.kind) == BitKind.DRIP:
				p.dot(b.x, b.y, int(b.c), a)
				p.dot(b.x, b.y - 1.0, int(b.c), a * 0.5)
			else:
				var r_arr: PackedInt32Array = b.ramp if b.ramp != null else PFColor.ramp(["#1c2030", "#3a4a66", "#6e86a8", "#a8c0dc", "#e8f2ff"])
				var n := r_arr.size()
				var x := roundi(float(b.x))
				var y := roundi(float(b.y))
				var r := int(ceil(float(b.s))) + 1
				for py in range(-r, r + 1):
					for px_i in range(-r, r + 1):
						var u := (float(px_i) + 0.5) * ca + (float(py) + 0.5) * sa
						var v := -(float(px_i) + 0.5) * sa + (float(py) + 0.5) * ca
						var d := absf(u) / float(b.s) + absf(v) / (float(b.s) * 0.62)
						if d > 1.3:
							continue
						var col := r_arr[0] if d > 1.0 else (
							(r_arr[n - 1] if u < 0.0 else r_arr[n - 2]) if v < 0.0 else (r_arr[n - 3] if u < 0.0 else r_arr[maxi(1, n - 4)])
						)
						p.dot(x + px_i, y + py, col, a)


class PFLights extends RefCounted:
	var list: Array[Dictionary] = []

	func add(x: float, y: float, r: float, color: Variant, k: float, life: float) -> void:
		list.append({"x": x, "y": y, "r": r, "color": PFColor.hex(color), "k": k, "life": life, "max": life})

	func update(dt: float) -> void:
		for i in range(list.size() - 1, -1, -1):
			list[i].life -= dt
			if list[i].life <= 0.0:
				list.remove_at(i)

	func draw(p: PFPainter) -> void:
		for l in list:
			var k := float(l.life) / float(l.max)
			p.glow(l.x, l.y, float(l.r) * (0.55 + 0.45 * k), int(l.color), float(l.k) * k * k)
