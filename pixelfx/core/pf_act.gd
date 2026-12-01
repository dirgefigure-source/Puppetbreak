class_name PFAct
extends RefCounted

const TW := 38
const TH := 52
const GHOST_LIFE := 0.16

static var _inited := false
static var _dummy_buf: PackedInt32Array
static var _straw_cols: PackedInt32Array
static var _dust_cols: PackedInt32Array
static var _skins: Dictionary = {}
static var _rest_mask: PackedByteArray
static var _rest_px: PackedInt32Array
static var _nearest: PackedInt32Array


static func _ensure_init() -> void:
	if _inited:
		return
	_inited = true
	var tp_src := {
		"ink": "#0b0a1a", "wood": "#724c2e", "woodL": "#a0703a", "woodD": "#4e331f",
		"straw": "#d2aa55", "strawL": "#f0d98a", "burlapD": "#86643a", "burlap": "#b38b57",
		"burlapL": "#c9a26c", "red": "#9a2f3c", "redL": "#c4434f", "white": "#ffffff",
	}
	var tp := {}
	for k in tp_src.keys():
		tp[k] = PFColor.hex(tp_src[k])

	_dust_cols = PFColor.ramp(["#efe7dc", "#c9bfb8", "#8f8693", "#5a5468"])
	_straw_cols = PackedInt32Array([tp["strawL"], tp["straw"], tp["straw"], tp["burlapD"], tp["burlapD"]])
	_skins = {
		"flash": [tp["white"], 1.0],
		"char": [PFColor.hex("#1a0c0e"), 0.72],
		"ice": [PFColor.hex("#a8e8ff"), 0.72],
		"shadow": [PFColor.hex("#3a1a70"), 0.5],
		"holy": [PFColor.hex("#fff4c0"), 0.5],
		"red": [PFColor.hex("#ff2040"), 0.45],
		"shock": [PFColor.hex("#8fd6ff"), 0.6],
		"poison": [PFColor.hex("#58c43a"), 0.5],
	}

	_dummy_buf.resize(TW * TH)
	_dummy_buf.fill(0)
	var px_fn := func(x: int, y: int, c: int) -> void:
		if x >= 0 and y >= 0 and x < TW and y < TH:
			_dummy_buf[y * TW + x] = c
	var rect_fn := func(x: int, y: int, w: int, h: int, c: int) -> void:
		for j in h:
			for i in w:
				px_fn.call(x + i, y + j, c)

	rect_fn.call(15, 38, 8, 14, tp["ink"])
	rect_fn.call(16, 34, 6, 18, tp["wood"])
	rect_fn.call(16, 34, 2, 18, tp["woodL"])
	rect_fn.call(20, 34, 2, 18, tp["woodD"])
	rect_fn.call(1, 18, 36, 1, tp["ink"])
	rect_fn.call(1, 23, 36, 1, tp["ink"])
	rect_fn.call(1, 19, 36, 4, tp["wood"])
	rect_fn.call(1, 19, 36, 1, tp["woodL"])
	rect_fn.call(1, 22, 36, 1, tp["woodD"])

	for arm in [[0, -1], [33, 1]]:
		var bx := int(arm[0])
		var s := int(arm[1])
		rect_fn.call(bx, 17, 5, 8, tp["straw"])
		for pt in [[2, 16, "straw"], [3, 15, "strawL"], [1, 17, "strawL"], [2, 25, "straw"], [1, 26, "strawL"], [3, 25, "burlapD"], [2, 19, "strawL"], [3, 21, "strawL"], [1, 22, "burlapD"], [2, 23, "strawL"]]:
			px_fn.call(bx + int(pt[0]), int(pt[1]), tp[pt[2]])
		px_fn.call(bx - 1 if s < 0 else bx + 5, 19, tp["straw"])
		px_fn.call(bx - 1 if s < 0 else bx + 5, 22, tp["strawL"])

	var sack_fn := func(x: int, y: int, w: int, h: int) -> void:
		rect_fn.call(x + 1, y, w - 2, 1, tp["ink"])
		rect_fn.call(x + 1, y + h - 1, w - 2, 1, tp["ink"])
		rect_fn.call(x, y + 1, 1, h - 2, tp["ink"])
		rect_fn.call(x + w - 1, y + 1, 1, h - 2, tp["ink"])
		rect_fn.call(x + 1, y + 1, w - 2, h - 2, tp["burlap"])
		rect_fn.call(x + w - 4, y + 1, 3, h - 2, tp["burlapD"])
		rect_fn.call(x + 1, y + h - 3, w - 2, 2, tp["burlapD"])
		rect_fn.call(x + 1, y + 1, 1, h - 4, tp["burlapL"])
		rect_fn.call(x + 1, y + 1, w - 6, 1, tp["burlapL"])
		var j := y + 2
		while j < y + h - 2:
			var i := x + 3 + (j % 2)
			while i < x + w - 4:
				px_fn.call(i, j, tp["burlapD"])
				i += 4
			j += 3

	sack_fn.call(9, 17, 20, 24)
	for y in range(19, 36):
		for x in range(11, 27):
			var d := sqrt((float(x) - 18.5) * (float(x) - 18.5) + (float(y) - 27.0) * (float(y) - 27.0))
			if (d > 4.0 and d < 5.4) or d < 1.9:
				px_fn.call(x, y, tp["redL"] if (x + y) < 45 else tp["red"])
	for x in range(10, 28):
		px_fn.call(x, 36, tp["woodL"] if (x & 1) != 0 else tp["straw"])
		px_fn.call(x, 37, tp["woodD"] if (x & 1) != 0 else tp["wood"])
	for pt in [[11, 41, "straw"], [12, 42, "strawL"], [14, 41, "strawL"], [15, 42, "straw"], [23, 41, "straw"], [24, 42, "strawL"], [26, 41, "straw"], [13, 43, "straw"], [25, 43, "straw"]]:
		px_fn.call(int(pt[0]), int(pt[1]), tp[pt[2]])
	sack_fn.call(10, 1, 18, 16)
	for ex in [14, 23]:
		for d in range(-2, 3):
			px_fn.call(ex + d, 7 + d, tp["ink"])
			px_fn.call(ex - d, 7 + d, tp["ink"])
	for x in range(14, 24):
		px_fn.call(x, 12, tp["ink"] if (x & 1) != 0 else tp["burlapD"])
	for x in [15, 18, 21]:
		px_fn.call(x, 11, tp["ink"])
		px_fn.call(x, 13, tp["ink"])
	for x in range(12, 26):
		px_fn.call(x, 16, tp["woodL"] if (x & 1) != 0 else tp["straw"])
		px_fn.call(x, 17, tp["wood"] if (x & 1) != 0 else tp["woodD"])
	for pt in [[13, 0, "straw"], [15, 0, "strawL"], [18, 0, "straw"], [21, 0, "strawL"], [24, 0, "straw"], [9, 4, "straw"], [28, 6, "straw"], [8, 7, "strawL"], [29, 3, "strawL"]]:
		px_fn.call(int(pt[0]), int(pt[1]), tp[pt[2]])

	_rest_mask.resize(24 * 38)
	_rest_mask.fill(0)
	_rest_px.resize(24 * 38)
	_rest_px.fill(0)
	for r in 38:
		var row_str: String = str(PFActor.HERO2[r])
		for c in 24:
			var ch: String = row_str[c]
			if ch != ".":
				_rest_mask[r * 24 + c] = 1
				_rest_px[r * 24 + c] = PFColor.hex(PFActor.DUMMY_PAL[ch])

	_nearest.resize(24 * 38)
	_nearest.fill(-1)
	for r in 38:
		for c in 24:
			var best := -1
			var bd := 1000000000
			for y in range(maxi(0, r - 7), mini(38, r + 8)):
				for x in range(maxi(0, c - 7), mini(24, c + 8)):
					var d := (x - c) * (x - c) + (y - r) * (y - r)
					if _rest_mask[y * 24 + x] == 1 and d < bd:
						bd = d
						best = y * 24 + x
			_nearest[r * 24 + c] = best


static func lerp_pose(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var out := PFRig._merge_stand(a)
	var b_full := PFRig._merge_stand(b)
	for k in b_full.keys():
		var v: Variant = b_full[k]
		if (v is float or v is int) and out.has(k) and (out[k] is float or out[k] is int):
			out[k] = lerpf(float(out[k]), float(v), u)
		elif not out.has(k) and (v is float or v is int):
			out[k] = v
	for k in ["hx", "hy", "lean", "crouch"]:
		if not b.has(k) and out.has(k) and (out[k] is float or out[k] is int):
			out[k] = lerpf(float(out[k]), 0.0, u)
	if not b.has("wl") and out.has("wl") and (out["wl"] is float or out["wl"] is int):
		out["wl"] = lerpf(float(out["wl"]), 1.0, u)
	return out


static func _ease_pose(how: String, u: float) -> float:
	match how:
		"out":
			return 1.0 - (1.0 - u) * (1.0 - u)
		"in":
			return u * u
		"line":
			return u
		_:
			return u * u * (3.0 - 2.0 * u)


static func pose_at(track: Array, t: float) -> Dictionary:
	if track.is_empty():
		return PFRig.STAND.duplicate()
	if t <= float(track[0][0]):
		return track[0][1]
	for i in track.size() - 1:
		var k0: Array = track[i]
		var k1: Array = track[i + 1]
		var t0 := float(k0[0])
		var a: Dictionary = k0[1]
		var t1 := float(k1[0])
		var b: Dictionary = k1[1]
		var how := str(k1[2]) if k1.size() > 2 else "smooth"
		if t >= t1:
			continue
		if how == "snap":
			return a
		var span := maxf(1e-5, t1 - t0)
		var stepped: float = t0 + floor((t - t0) * 12.0 + 1e-6) / 12.0
		var out := lerp_pose(a, b, _ease_pose(how, (stepped - t0) / span))
		var u := _ease_pose(how, (t - t0) / span)
		out["x"] = lerpf(float(a.get("x", 0.0)), float(b.get("x", 0.0)), u)
		out["y"] = lerpf(float(a.get("y", 0.0)), float(b.get("y", 0.0)), u)
		return out
	return track[track.size() - 1][1]


static func _is_held(track: Array, t: float) -> bool:
	if track.is_empty() or t >= float(track[track.size() - 1][0]) or t < float(track[0][0]):
		return true
	for i in track.size() - 1:
		var k0: Array = track[i]
		var k1: Array = track[i + 1]
		if t >= float(k1[0]):
			continue
		if float(k1[0]) - float(k0[0]) <= 0.4:
			return false
		var a := PFRig._merge_stand(k0[1])
		var b := PFRig._merge_stand(k1[1])
		for f in ["fx", "fy", "bx", "by", "crouch", "lean", "x", "y"]:
			if absf(float(a.get(f, 0.0)) - float(b.get(f, 0.0))) >= 1.5:
				return false
		return true
	return true


static func _carry(v: int, rest: int, own: int) -> int:
	var lv := PFColor.luma(v)
	if lv > 0.9 or PFColor.alpha(v) < 255:
		return v
	var k := clampf(PFColor.luma(own) / maxf(0.08, PFColor.luma(rest)), 0.45, 1.5)
	return PFColor.rgb(
		mini(255, roundi(float(PFColor.red(v)) * k)),
		mini(255, roundi(float(PFColor.green(v)) * k)),
		mini(255, roundi(float(PFColor.blue(v)) * k))
	)


class PFTarget extends RefCounted:
	var x: float
	var theta: float = 0.0
	var omega: float = 0.0
	var flash_t: float = 0.0
	var skin: String = ""
	var shiver: float = 0.0
	var clock: float = 0.0
	var rng: PFMath.PFRng
	var straw: Array[Dictionary] = []

	func _init(tx: float, seed_val: int = 5) -> void:
		PFAct._ensure_init()
		x = tx
		rng = PFMath.PFRng.new(seed_val)

	func hit(h: Dictionary) -> void:
		var push := float(h.get("push", 1.2))
		var straw_n := int(h.get("straw", 8))
		var flash := float(h.get("flash", 0.05))
		var y_pos := float(h.get("y", -26.0))
		omega += push
		flash_t = maxf(flash_t, flash)
		if h.has("skin"):
			var sk: Variant = h["skin"]
			skin = "" if sk == null else str(sk)
		if h.has("shiver") and float(h["shiver"]) > 0.0:
			shiver = float(h["shiver"])
		for _k in straw_n:
			var back := rng.next() < 0.3
			straw.append({
				"x": x + rng.range_f(-3.0, 3.0),
				"y": y_pos + rng.range_f(-3.0, 3.0),
				"vx": rng.range_f(-60.0, -5.0) if back else rng.range_f(10.0, 130.0),
				"vy": rng.range_f(-120.0, -5.0),
				"age": 0.0,
				"life": rng.range_f(1.2, 2.2),
				"big": rng.next() < 0.5,
			})

	func step(dt: float) -> void:
		clock += dt
		omega += (-60.0 * theta - 3.4 * omega) * dt
		theta = clampf(theta + omega * dt, -0.4, 0.42)
		if flash_t > 0.0:
			flash_t -= dt
		if shiver > 0.0:
			shiver -= dt
		for i in range(straw.size() - 1, -1, -1):
			var s := straw[i]
			s["age"] = float(s["age"]) + dt
			if float(s["age"]) >= float(s["life"]):
				straw.remove_at(i)
				continue
			s["vy"] = float(s["vy"]) + 210.0 * dt
			s["x"] = float(s["x"]) + float(s["vx"]) * dt
			s["y"] = float(s["y"]) + float(s["vy"]) * dt
			if float(s["y"]) >= 0.0:
				s["y"] = 0.0
				s["vx"] = float(s["vx"]) * 0.2
				s["vy"] = 0.0

	func draw(frame: PFFrame, fx_x: int, fx_y: int, flip: bool) -> void:
		var t_tan := tan(theta)
		var sv := (1 if (int(floor(clock * 30.0)) & 1) != 0 else -1) if shiver > 0.0 else 0
		var sk_name := "flash" if flash_t > 0.0 else skin
		var sk: Variant = PFAct._skins.get(sk_name, null)
		var base := fx_x + (-roundi(x) - 1 if flip else roundi(x))
		var w := frame.w
		var h := frame.h
		for r in TH:
			var o := roundi(float(TH - 1 - r) * t_tan * 0.8) + sv
			var py := fx_y - TH + r
			if py < 0 or py >= h:
				continue
			for xi in TW:
				var c := PFAct._dummy_buf[r * TW + xi]
				if c == 0:
					continue
				var px_i := base + (-(xi - 19 + o) - 1 if flip else (xi - 19 + o))
				if px_i >= 0 and px_i < w:
					frame.color[py * w + px_i] = PFColor.mix_col(c, int(sk[0]), float(sk[1])) if sk != null else c

	func draw_straw(frame: PFFrame, fx_x: int, fx_y: int, flip: bool) -> void:
		var w := frame.w
		var h := frame.h
		for s in straw:
			var c := PFAct._straw_cols[mini(4, int(floor((float(s["age"]) / float(s["life"])) * 5.0)))]
			var lx := roundi(float(s["x"]))
			var ly := roundi(float(s["y"])) - 1
			var py := fx_y + ly
			if py < 0 or py >= h:
				continue
			for i in (2 if bool(s["big"]) else 1):
				var px_i := fx_x + (-lx - i - 1 if flip else lx + i)
				if px_i >= 0 and px_i < w:
					frame.color[py * w + px_i] = c


class PFActInstance extends RefCounted:
	var fx: PFFx.PFFxInstance
	var meta: Dictionary
	var act: Dictionary
	var targets: Array[PFTarget] = []
	var hits: Array[Dictionary] = []
	var dust: Array[Dictionary] = []
	var track: Array = []
	var span_from: float = 0.0
	var span_to: float = 1.0
	var duration: float = 1.0
	var is_loop: bool = false
	var flip: bool = false
	var x: float = 0.0
	var y: float = 0.0

	var t: float = 0.0
	var stop_t: float = 0.0
	var stopped: bool = false
	var shake_t: float = 0.0
	var shake_0: float = 0.0
	var amp: float = 0.0
	var _nh: int = 0
	var _nd: int = 0
	var _loop_n: int = 0
	var _g_acc: float = 0.0
	var _rng: PFMath.PFRng
	var _specks: Array[Dictionary] = []
	var _ghosts: Array[Dictionary] = []
	var _ghost_col: int
	var _last_pose: Dictionary
	var _scratch_a: PFFrame
	var _scratch_b: PFFrame

	func _init(effect: PFFx.PFFxEffect, opts: Dictionary = {}) -> void:
		PFAct._ensure_init()
		fx = PFFx.PFFxInstance.new(effect, opts)
		meta = effect.get_fx_meta()
		act = meta.get("act", {})
		duration = float(meta.get("duration", 1.0))
		is_loop = bool(meta.get("loop", false))
		flip = bool(opts.get("flip", false))
		x = float(opts.get("x", 0.0))
		y = float(opts.get("y", 0.0))
		var seed_val := int(opts.get("seed", meta.get("options", {}).get("seed", 1)))
		_rng = PFMath.PFRng.new(seed_val + 9)

		track = act.get("poses", [[0.0, PFRig.STAND.duplicate()]])
		span_from = minf(0.0, float(track[0][0])) if not track.is_empty() else 0.0
		span_to = INF if is_loop else maxf(duration, float(track[track.size() - 1][0]) if not track.is_empty() else 0.0)

		var tgt_defs: Array = act.get("targets", [act["target"]] if act.has("target") else [])
		for i in tgt_defs.size():
			var g: Dictionary = tgt_defs[i]
			targets.append(PFTarget.new(float(g.get("x", 66.0)), seed_val + 4 + i))

		for h in act.get("hits", []):
			hits.append((h as Dictionary).duplicate())
		hits.sort_custom(func(a_h: Dictionary, b_h: Dictionary) -> bool: return float(a_h["t"]) < float(b_h["t"]))
		for d in act.get("dust", []):
			dust.append((d as Dictionary).duplicate())

		var ramp: Array = opts.get("palette", meta.get("options", {}).get("palette", []))
		var def_gc: Variant = act.get("ghost", ramp[int(float(ramp.size()) * 0.7)] if not ramp.is_empty() else "#8fb4ff")
		_ghost_col = PFColor.hex(def_gc)

		reset()

	func reset() -> void:
		t = span_from
		stop_t = 0.0
		stopped = false
		shake_t = 0.0
		shake_0 = 0.0
		amp = 0.0
		_nh = 0
		_nd = 0
		_loop_n = 0
		_g_acc = 0.0
		_specks.clear()
		_ghosts.clear()
		for tgt in targets:
			tgt.theta = 0.0
			tgt.omega = 0.0
			tgt.flash_t = 0.0
			tgt.skin = ""
			tgt.shiver = 0.0
			tgt.straw.clear()
		fx.reset()
		_pose_now()

	func get_shake() -> Vector2i:
		if shake_t <= 0.0 or shake_0 <= 0.0:
			return Vector2i.ZERO
		var k := amp * (shake_t / shake_0)
		var f := int(floor(shake_t * 60.0))
		return Vector2i(roundi(sin(float(f) * 2.4) * k), roundi(cos(float(f) * 3.7) * k * 0.7))

	func _pose_now() -> Dictionary:
		var tt := fposmod(t, duration) if (is_loop and t >= duration) else t
		var q := PFAct.pose_at(track, tt)
		if not is_loop and PFAct._is_held(track, tt):
			var up := float(int(floor(tt * 3.0)) & 1)
			var m := PFRig._merge_stand(q)
			m["crouch"] = float(m["crouch"]) + up
			m["fy"] = float(m["fy"]) + up
			m["by"] = float(m["by"]) + up
			q = m
		_last_pose = q
		return q

	func update(dt: float) -> void:
		if shake_t > 0.0:
			shake_t -= dt
		if stop_t > 0.0:
			stop_t -= dt
			return
		var t0 := t
		t += dt
		if t >= 0.0:
			fx.update(t if t0 < 0.0 else dt)
		if is_loop and t >= duration:
			var n := int(floor(t / duration))
			if n != _loop_n:
				_loop_n = n
				_nh = 0
				_nd = 0
		var tt := fposmod(t, duration) if (is_loop and t >= duration) else t

		while _nh < hits.size() and float(hits[_nh]["t"]) <= tt:
			var h := hits[_nh]
			_nh += 1
			if h.has("stop"):
				stop_t = maxf(stop_t, float(h["stop"]))
			if h.has("shake"):
				shake_t = float(h["shake"])
				shake_0 = shake_t
				amp = float(h.get("amp", 2.0))
			if h.get("target", true) != false:
				for i in targets.size():
					if not h.has("at") or int(h["at"]) == i:
						targets[i].hit(h)

		while _nd < dust.size() and float(dust[_nd]["t"]) <= tt:
			var d := dust[_nd]
			_nd += 1
			var n := int(d.get("n", 6))
			for _i in n:
				var dir := int(d["dir"]) if d.has("dir") else (-1 if _rng.next() < 0.5 else 1)
				_specks.append({
					"x": float(d["x"]) + _rng.range_f(-3.0, 3.0),
					"y": -1.0 - _rng.range_f(0.0, 2.0),
					"vx": float(dir) * _rng.range_f(22.0, 90.0),
					"vy": _rng.range_f(-34.0, -6.0),
					"age": 0.0,
					"life": _rng.range_f(0.16, 0.4),
					"big": _rng.next() < 0.45,
					"c": PFColor.hex(d["c"]) if d.has("c") else 0,
				})

		for i in range(_specks.size() - 1, -1, -1):
			var sp := _specks[i]
			sp["age"] = float(sp["age"]) + dt
			if float(sp["age"]) >= float(sp["life"]):
				_specks.remove_at(i)
				continue
			sp["vx"] = float(sp["vx"]) * (1.0 - 5.0 * dt)
			sp["vy"] = float(sp["vy"]) + 110.0 * dt
			sp["x"] = float(sp["x"]) + float(sp["vx"]) * dt
			sp["y"] = minf(-1.0, float(sp["y"]) + float(sp["vy"]) * dt)

		var q := _pose_now()
		for tgt in targets:
			tgt.step(dt)
		_g_acc += dt
		if bool(q.get("ghost", false)) and _g_acc >= (1.0 / 30.0):
			_g_acc = 0.0
			_ghosts.append({"q": q, "age": 0.0})
			if _ghosts.size() > 7:
				_ghosts.pop_front()
		for g in _ghosts:
			g["age"] = float(g["age"]) + dt
		while not _ghosts.is_empty() and float(_ghosts[0]["age"]) > GHOST_LIFE:
			_ghosts.pop_front()

	func _draw_dust(frame: PFFrame, fx_x: int, fx_y: int) -> void:
		var w := frame.w
		var h := frame.h
		for k in _specks:
			var col := int(k["c"]) if int(k["c"]) != 0 else PFAct._dust_cols[mini(3, int(floor((float(k["age"]) / float(k["life"])) * 4.0)))]
			var lx := roundi(float(k["x"]))
			var py := fx_y + roundi(float(k["y"]))
			if py < 0 or py >= h:
				continue
			for i in (2 if bool(k["big"]) else 1):
				var px_i := fx_x - lx - i - 1 if flip else fx_x + lx + i
				if px_i >= 0 and px_i < w:
					frame.color[py * w + px_i] = col

	func _draw_ghosts(frame: PFFrame, fx_x: int, fx_y: int) -> void:
		var w := frame.w
		var h := frame.h
		var gr_r := float(PFColor.red(_ghost_col))
		var gr_g := float(PFColor.green(_ghost_col))
		var gr_b := float(PFColor.blue(_ghost_col))
		for g in _ghosts:
			var gq: Dictionary = g["q"]
			var gr := PFRig.posed(gq)
			var gqx := roundi(float(gq.get("x", 0.0)))
			var gqy := roundi(float(gq.get("y", 0.0)))
			var gx := fx_x + (-gqx if flip else gqx)
			var gy := fx_y + gqy
			var k := 0.5 * (1.0 - float(g["age"]) / GHOST_LIFE)
			var r0 := gr_r * k
			var g0 := gr_g * k
			var b0 := gr_b * k
			var gxs: PackedInt32Array = gr["xs"]
			var gys: PackedInt32Array = gr["ys"]
			for i in int(gr["n"]):
				var px_i := gx - gxs[i] - 1 if flip else gx + gxs[i]
				var py := gy + gys[i]
				if px_i < 0 or py < 0 or px_i >= w or py >= h:
					continue
				var j := py * w + px_i
				var d := frame.light[j]
				frame.light[j] = PFColor.rgb(
					mini(255, int(float(PFColor.red(d)) + r0)),
					mini(255, int(float(PFColor.green(d)) + g0)),
					mini(255, int(float(PFColor.blue(d)) + b0))
				)

	func _draw_shadow(frame: PFFrame, fx_x: int, fx_y: int, rx: int, ry: int, q: Dictionary) -> void:
		var w := frame.w
		var h := frame.h
		if fx_y < 0 or fx_y >= h:
			return
		var cx := fx_x + (-rx if flip else rx)
		var ffx := roundi(float(q.get("ffx", PFRig.STAND["ffx"])))
		var fbx := roundi(float(q.get("fbx", PFRig.STAND["fbx"])))
		var hw := 10 + (absi(ffx - fbx) >> 1) - mini(8, absi(ry) >> 1)
		for dy in 2:
			if fx_y + dy >= h:
				break
			for xi in range(-hw + dy * 2, hw - dy * 2 + 1):
				var px_i := cx + xi
				if px_i < 0 or px_i >= w:
					continue
				var idx := (fx_y + dy) * w + px_i
				var cur := frame.color[idx]
				var na := maxi(PFColor.alpha(cur), 110)
				frame.color[idx] = PFColor.rgba(PFColor.red(cur), PFColor.green(cur), PFColor.blue(cur), na)

	func draw(frame: PFFrame, show_body: bool = true, show_target: bool = true) -> void:
		var w := frame.w
		var h := frame.h
		var q := _last_pose if not _last_pose.is_empty() else _pose_now()
		var active := t >= 0.0
		var fx_x := int(x) - frame.ox
		var fx_y := int(y) - frame.oy

		if not show_body:
			if active:
				fx.draw(frame, "back")
			if show_target:
				for tgt in targets:
					tgt.draw(frame, fx_x, fx_y, flip)
			if active:
				fx.draw(frame, "front")
			if show_target:
				for tgt in targets:
					tgt.draw_straw(frame, fx_x, fx_y, flip)
			return

		var rx := roundi(float(q.get("x", 0.0)))
		var ry := roundi(float(q.get("y", 0.0)))
		var bx := fx_x + (-rx if flip else rx)
		var by := fx_y + ry
		var r := PFRig.posed(q)
		var rxs: PackedInt32Array = r["xs"]
		var rys: PackedInt32Array = r["ys"]
		var rcols: PackedInt32Array = r["color"]
		var rsrcs: PackedInt32Array = r["src"]
		var r_n := int(r["n"])

		var paint_fn := func(i: int, col: int) -> void:
			var px_i := bx - rxs[i] - 1 if flip else bx + rxs[i]
			var py := by + rys[i]
			if px_i < 0 or py < 0 or px_i >= w or py >= h:
				return
			frame.color[py * w + px_i] = col
			if not _ghosts.is_empty():
				frame.light[py * w + px_i] = 0

		if not bool(act.get("onBody", false)):
			if active:
				fx.draw(frame, "back")
			if show_target:
				for tgt in targets:
					tgt.draw(frame, fx_x, fx_y, flip)
			_draw_shadow(frame, fx_x, fx_y, rx, ry, q)
			_draw_ghosts(frame, fx_x, fx_y)
			for i in r_n:
				paint_fn.call(i, rcols[i])
			if active:
				fx.draw(frame, "front")
			if show_target:
				for tgt in targets:
					tgt.draw_straw(frame, fx_x, fx_y, flip)
			_draw_dust(frame, fx_x, fx_y)
			return

		if _scratch_a == null or _scratch_a.w != w or _scratch_a.h != h:
			_scratch_a = PFFrame.new(w, h, frame.ox, frame.oy)
			_scratch_b = PFFrame.new(w, h, frame.ox, frame.oy)
		_scratch_a.clear()
		_scratch_b.clear()
		if active:
			fx.draw(_scratch_a, "back")
		_scratch_b.color = _scratch_a.color.duplicate()
		_scratch_b.light = _scratch_a.light.duplicate()
		var p_b := PFPainter.new(_scratch_b).place(x, y, flip)
		PFActor.draw_actor(p_b, fx.options.get("actor", PFActor.stock_actor(2)), 1.0)
		if active:
			fx.draw(_scratch_b, "front")

		var follow := float(act.get("follow", 1.0))
		var lean := float(q.get("lean", 0.0)) * follow
		var cr := float(q.get("crouch", 0.0)) * follow
		var copy_px := func(is_light: bool, sx: int, sy: int, s_col: int) -> void:
			var ly := float(sy - fx_y)
			var k_s := clampf((-11.0 - ly) / 7.0, 0.0, 1.0)
			var f_s := clampf((-1.0 - ly) / 6.0, 0.0, 1.0)
			var dx := roundi(lean * k_s + float(rx) * f_s)
			var dy := roundi(cr * k_s + float(ry) * f_s)
			var px_i := sx + (-dx if flip else dx)
			var py := sy + dy
			if px_i < 0 or py < 0 or px_i >= w or py >= h:
				return
			var idx := py * w + px_i
			if is_light:
				var d := frame.light[idx]
				frame.light[idx] = PFColor.rgb(
					mini(255, PFColor.red(d) + PFColor.red(s_col)),
					mini(255, PFColor.green(d) + PFColor.green(s_col)),
					mini(255, PFColor.blue(d) + PFColor.blue(s_col))
				)
			elif PFColor.alpha(s_col) == 255 or frame.color[idx] == 0:
				frame.color[idx] = s_col
			else:
				var a_k := float(PFColor.alpha(s_col)) / 255.0
				var d := frame.color[idx]
				frame.color[idx] = PFColor.rgba(
					roundi(float(PFColor.red(s_col)) * a_k + float(PFColor.red(d)) * (1.0 - a_k)),
					roundi(float(PFColor.green(s_col)) * a_k + float(PFColor.green(d)) * (1.0 - a_k)),
					roundi(float(PFColor.blue(s_col)) * a_k + float(PFColor.blue(d)) * (1.0 - a_k)),
					maxi(PFColor.alpha(s_col), PFColor.alpha(d))
				)

		if show_target:
			for tgt in targets:
				tgt.draw(frame, fx_x, fx_y, flip)
		_draw_shadow(frame, fx_x, fx_y, rx, ry, q)
		for sy in h:
			for sx in w:
				var c := _scratch_a.color[sy * w + sx]
				if c != 0:
					copy_px.call(false, sx, sy, c)
		_draw_ghosts(frame, fx_x, fx_y)

		for i in r_n:
			var s_idx := PFAct._nearest[rsrcs[i]] if rsrcs[i] >= 0 else -1
			if s_idx < 0:
				paint_fn.call(i, rcols[i])
				continue
			var sc := s_idx % 24
			var sr := int(s_idx / 24)
			var sx := (fx_x - (sc - 12) - 1) if flip else (fx_x + sc - 12)
			var sy := fx_y + sr - 38
			var v := _scratch_b.color[sy * w + sx] if (sx >= 0 and sy >= 0 and sx < w and sy < h) else PFAct._rest_px[s_idx]
			if v == 0:
				continue
			paint_fn.call(i, rcols[i] if v == PFAct._rest_px[s_idx] else PFAct._carry(v, PFAct._rest_px[s_idx], rcols[i]))

		for sy in h:
			for sx in w:
				var j := sy * w + sx
				var bc := _scratch_b.color[j]
				if bc != 0 and bc != _scratch_a.color[j]:
					var rc := (fx_x - sx - 1 if flip else sx - fx_x) + 12
					var rr := sy - fx_y + 38
					var on_rest := rc >= 0 and rr >= 0 and rc < 24 and rr < 38 and PFAct._rest_mask[rr * 24 + rc] == 1
					if not on_rest:
						copy_px.call(false, sx, sy, bc)
				var bl := _scratch_b.light[j]
				if (bl & 0xFFFFFF) != 0:
					copy_px.call(true, sx, sy, bl)

		if show_target:
			for tgt in targets:
				tgt.draw_straw(frame, fx_x, fx_y, flip)
		_draw_dust(frame, fx_x, fx_y)

	func done() -> bool:
		if stopped:
			return fx.done()
		return t >= span_to and stop_t <= 0.0
