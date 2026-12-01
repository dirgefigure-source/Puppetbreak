class_name PFFxHologram
extends PFFx.PFFxEffect

const D := 4.0
const OY := -50.0
const RAD := 16.0
const LENS := -6.0
const GLITCHES := [[0.92, 0.12, 1.0], [2.55, 0.2, 1.4], [3.42, 0.06, 0.7]]


func get_fx_meta() -> Dictionary:
	return {
		"id": "scifi/hologram",
		"name": "Hologram",
		"category": "scifi",
		"desc": "A floor projector throws a cone of light holding a turning wireframe model: scanlines roll through it, a data ring circles it, and it flickers, tears and jitters.",
		"size": Vector2i(112, 104),
		"origin": Vector2i(56, 92),
		"duration": D,
		"loop": true,
		"fps": 30,
		"bg": "ground",
		"options": {
			"palette": ["#050c1e", "#0a1f48", "#123b80", "#1d64b8", "#2e98e8", "#6cd0ff", "#c8f0ff", "#ffffff"],
			"metal": ["#0e0d14", "#1e1c27", "#312e3e", "#4b4759", "#6f6a82", "#9d98b0"],
			"split": "#ff4fd8",
			"seed": 21,
		},
	}


func create_runner(_opts: Dictionary) -> PFFx.PFFxRunner:
	return Runner.new()


class Runner extends PFFx.PFFxRunner:
	var _verts := []
	var _faces := []
	var _edges := []

	func _init() -> void:
		_verts.append([0.0, 1.45, 0.0])
		_verts.append([0.0, -1.45, 0.0])
		for i in 6:
			var a := (float(i) / 6.0) * TAU
			_verts.append([cos(a) * 0.9, 0.12, sin(a) * 0.9])
		for i in 6:
			var ni := 2 + ((i + 1) % 6)
			_faces.append([0, 2 + i, ni])
			_faces.append([1, ni, 2 + i])
			_edges.append([0, 2 + i])
			_edges.append([1, 2 + i])
			_edges.append([2 + i, ni])

	func draw(p: PFPainter, t: float, o: Dictionary) -> void:
		var c := PFColor.fit(o["palette"], 8)
		var h := PFColor.fit(o["metal"], 6)
		var split := PFColor.hex(o["split"])
		var s := int(o["seed"])
		var ph := t / D
		var frame_idx := int(floor(t * 30.0))

		var gl := 0.0
		for g_arr in GLITCHES:
			var g0 := float(g_arr[0])
			var glen := float(g_arr[1])
			if t >= g0 and t < g0 + glen:
				gl = maxf(gl, float(g_arr[2]))
		var flick := gl > 0.0 and PFMath.rand2(s, frame_idx) < 0.5
		var cx := (-2.0 if PFMath.rand3(s, frame_idx, 2) < 0.5 else 2.0) * gl if gl > 0.0 else 0.0
		var cy := OY + 1.5 * sin(TAU * ph * 2.0)

		var tears := []
		if gl > 0.0:
			for i in 2:
				tears.append([
					int(floor(cy - RAD + PFMath.rand3(s, frame_idx, i) * RAD * 2.0)),
					2 + int(floor(PFMath.rand4(s, frame_idx, i, 1) * 4.0)),
					roundi((PFMath.rand4(s, frame_idx, i, 2) - 0.5) * 10.0 * gl),
				])

		var tear_at := func(y: int) -> int:
			for tr in tears:
				if y >= int(tr[0]) and y < int(tr[0]) + int(tr[1]):
					return int(tr[2])
			return 0

		var put_fn := func(x: float, y: float, col: int, a: float = 1.0) -> void:
			var yy := int(floor(y))
			if flick and (yy & 1) != 0:
				return
			var dx := int(tear_at.call(yy))
			if dx != 0:
				p.dot(x + float(dx), y, split, a * 0.8)
				p.dot(x + float(dx + (1 if dx > 0 else -1)), y, col, a)
				return
			p.dot(x, y, col, a)

		p.shade(-16.0, -8.0, 16.0, 2.0, func(x: float, y: float, out: Dictionary) -> void:
			var top_d := (x / 15.0) * (x / 15.0) + ((y + 5.0) / 3.0) * ((y + 5.0) / 3.0)
			var is_top := top_d <= 1.0
			var is_side := absf(x) <= 15.0 and y > -5.0 and y <= 0.0
			if not is_top and not is_side:
				return
			if is_top:
				out["c"] = h[0] if top_d > 0.8 else (h[5] if y < -6.0 else h[3])
			else:
				out["c"] = h[0] if (absf(x) > 14.0 or is_zero_approx(y)) else (h[4] if is_equal_approx(y, -4.0) else (h[3] if x < -6.0 else (h[1] if x > 6.0 else h[2])))
		)
		p.ellipse(0.0, LENS + 0.5, 5.5, 1.6, func(d: float, _ang: float) -> int:
			return PFColor.WHITE if d < 0.4 else (c[6] if d < 0.8 else c[4])
		)
		for i in 4:
			var k := 0.5 + 0.5 * cos(TAU * (2.0 * ph - float(i) / 4.0))
			p.px(-9.0 + float(i * 6), -2.0, c[6] if k > 0.7 else c[3])

		var top_y := cy + RAD * 1.3
		for y in range(int(ceil(top_y)), int(LENS)):
			var v := (float(y) - LENS) / (top_y - LENS)
			var w := lerpf(4.0, RAD + 4.0, v)
			var line_on := fposmod(float(y) + t * 24.0, 5.0) < 1.0
			for x in range(int(floor(-w)), int(ceil(w)) + 1):
				var q := absf(float(x) + 0.5) / w
				if q > 1.0:
					continue
				if q > 1.0 - 1.0 / w:
					put_fn.call(float(x), float(y), c[5] if v < 0.5 else c[4])
				else:
					p.blend(float(x) + 0.5, float(y) + 0.5, c[5] if line_on else c[4], (0.05 + 0.12 * (1.0 - v)) * (1.0 - 0.6 * q * q) + (0.06 if line_on else 0.0))

		p.glow(0.0, LENS, 12.0, c[5], 0.6)

		for i in 56:
			var a := (float(i) / 56.0) * TAU - ph * TAU
			var x := cos(a) * (RAD + 4.0)
			var y := top_y + sin(a) * 3.0
			if (i % 7) < 5:
				put_fn.call(x, y, c[6] if sin(a) > 0.0 else c[4], 1.0 if sin(a) > 0.0 else 0.7)
		p.glow_line(-RAD - 4.0, top_y, RAD + 4.0, top_y, 4.0, c[4], 0.2)

		PFSim.cycle(t, D, 18, s + 1, func(r: PFMath.PFRng) -> float: return r.range_f(0.8, 1.4), func(age: float, life: float, r: PFMath.PFRng, _i: int) -> void:
			var k := age / life
			var y := lerpf(LENS - 2.0, top_y, k)
			var w := lerpf(4.0, RAD + 2.0, k)
			put_fn.call(r.range_f(-0.8, 0.8) * w, y, PFColor.WHITE if r.chance(0.3) else c[5], minf(1.0, (1.0 - k) * 2.0))
		)

		var spin := TAU * ph
		var tilt := 0.32
		var cs := cos(spin)
		var ss := sin(spin)
		var ct := cos(tilt)
		var st := sin(tilt)
		var p3: Array[Vector3] = []
		for v_arr in _verts:
			var vx := float(v_arr[0])
			var vy := float(v_arr[1])
			var vz := float(v_arr[2])
			var x1 := vx * cs + vz * ss
			var z1 := -vx * ss + vz * cs
			var y2 := vy * ct - z1 * st
			var z2 := vy * st + z1 * ct
			p3.append(Vector3(cx + x1 * RAD, cy - y2 * RAD, z2))

		var scan_y := lerpf(cy + RAD * 1.5, cy - RAD * 1.5, fposmod(ph * 2.0, 1.0) / 0.8)
		for f_arr in _faces:
			var a := p3[int(f_arr[0])]
			var b := p3[int(f_arr[1])]
			var cp := p3[int(f_arr[2])]
			var nz := (b.x - a.x) * (cp.y - a.y) - (b.y - a.y) * (cp.x - a.x)
			if nz >= 0.0:
				continue
			var shade := PFMath.clamp01(0.3 + 0.7 * ((a.z + b.z + cp.z) / 3.0 + 0.5))
			p.poly([[a.x, a.y], [b.x, b.y], [cp.x, cp.y]], func(_x: float, y: float) -> int:
				return c[6] if absf(y - scan_y) < 2.0 else (c[4] if shade > 0.6 else c[3])
			, func(_x: float, y: float) -> float:
				var yy := int(floor(y))
				var on := ((yy % 3) == 0 and not (flick and (yy & 1) != 0)) or absf(y - scan_y) < 1.5
				return 1.0 if on else 0.0
			)

		var edge_list: Array[Dictionary] = []
		for e_arr in _edges:
			var pa := p3[int(e_arr[0])]
			var pb := p3[int(e_arr[1])]
			edge_list.append({"a": pa, "b": pb, "z": (pa.z + pb.z) * 0.5})
		edge_list.sort_custom(func(ea: Dictionary, eb: Dictionary) -> bool: return float(ea["z"]) < float(eb["z"]))
		for ed in edge_list:
			var pa: Vector3 = ed["a"]
			var pb: Vector3 = ed["b"]
			var z := float(ed["z"])
			var l := sqrt((pb.x - pa.x) * (pb.x - pa.x) + (pb.y - pa.y) * (pb.y - pa.y))
			var d := 0.0
			while d <= l:
				var u := d / maxf(1e-5, l)
				var x := lerpf(pa.x, pb.x, u)
				var y := lerpf(pa.y, pb.y, u)
				var hot := absf(y - scan_y) < 1.5
				if z < -0.15:
					put_fn.call(x, y, c[5] if hot else c[3], 0.7)
				else:
					put_fn.call(x, y, PFColor.WHITE if hot else (c[6] if z > 0.4 else c[5]))
				d += 0.5

		for pt in p3:
			if pt.z < -0.15:
				continue
			put_fn.call(pt.x, pt.y, PFColor.WHITE)
			p.glow(pt.x, pt.y, 4.0, c[5], 0.3)

		for i in 64:
			var a := (float(i) / 64.0) * TAU + ph * TAU * 2.0
			var x := cx + cos(a) * (RAD + 9.0)
			var y := cy + 3.0 + sin(a) * 4.0
			if (int(floor(float(i) / 3.0)) % 3) == 2:
				continue
			var is_near := sin(a) > 0.0
			var col := (PFColor.WHITE if (i % 9) == 0 else c[5]) if is_near else c[3]
			put_fn.call(x, y, col, 1.0 if is_near else 0.6)

		var lk := 0.5 if flick else 1.0
		p.glow(cx, cy, RAD * 2.2, c[4], 0.36 * lk)
		p.glow(cx, cy - RAD * 0.6, RAD, c[5], 0.15 * lk)
		if absf(scan_y - cy) < RAD * 1.4:
			p.glow_line(cx - RAD, scan_y, cx + RAD, scan_y, 5.0, c[5], 0.3 * lk)
		p.glow(0.0, -2.0, 22.0, c[4], 0.2)
