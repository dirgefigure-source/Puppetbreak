class_name PFRig
extends RefCounted

const DEG := PI / 180.0
const W0 := 24
const H0 := 38
const BW := 300
const BH := 240
const OX := 150
const OY := 180

const M := {
	"pelvis": 19.7, "spine1": 2.8, "spine2": 4.6, "shoulder_up": 2.5, "shoulder_out": 5.9,
	"neck_up": 4.0, "head_up": 3.1, "hip_down": 1.1, "hip_out": 2.8,
	"thigh": 8.6, "shin": 8.3, "upper": 7.6, "fore": 7.4, "turn": 36.0 * DEG,
}

const STAND := {
	"lean": 0.0, "crouch": 0.0, "yaw": 0.0,
	"fx": -3.0, "fy": -15.0, "bx": 5.0, "by": -15.0,
	"ffx": -2.0, "ffy": -4.0, "fbx": 3.0, "fby": -4.0,
}

enum Part {
	NONE = 0, PELVIS = 1, WAIST = 2, CHEST = 3, NECK = 4, HEAD = 5, FACE = 6,
	UPPER_N = 7, ELBOW_N = 8, FORE_N = 9, HAND_N = 10,
	UPPER_F = 11, ELBOW_F = 12, FORE_F = 13, HAND_F = 14,
	THIGH_N = 15, KNEE_N = 16, SHIN_N = 17, FOOT_N = 18,
	THIGH_F = 19, KNEE_F = 20, SHIN_F = 21, FOOT_F = 22,
	WEAPON = 23, OFF_WEAPON = 24,
}

const FRAME_IDS := [
	"pelvis", "waist", "chest", "head", "neck",
	"upperN", "foreN", "upperF", "foreF",
	"thighN", "shinN", "thighF", "shinF", "footN", "footF",
]

const WEAPON_META := {
	"sword": {"two": -4.4, "across": false},
	"greatsword": {"two": -4.8, "across": false},
	"dagger": {"across": false},
	"spear": {"two": -12.0, "across": false},
	"hammer": {"two": -7.0, "across": false},
	"scythe": {"two": -11.0, "across": false},
	"claw": {"across": false},
	"bow": {"across": true},
	"pistol": {"across": true},
	"launcher": {"two": -9.0, "across": false},
	"handle": {"across": false},
}

static var _inited := false
static var _ink: int
static var _seam: int
static var _mark: int
static var _shell: PackedInt32Array
static var _core: PackedInt32Array
static var _steel: Dictionary = {}
static var _light_dir := Vector3(-0.55, 0.72, 0.5).normalized()

static var _zb: PackedFloat32Array
static var _tone: PackedFloat32Array
static var _part: PackedByteArray
static var _mat: PackedByteArray
static var _fr: PackedInt32Array
static var _col: PackedInt32Array
static var _touched: PackedInt32Array

static var _clip_body := false
static var _clip_weapon := false
static var _cur_frame_idx := 0
static var _only_part := 0
static var _rest_frames: Dictionary = {}
static var _cache: Dictionary = {}


static func _ensure_init() -> void:
	if _inited:
		return
	_inited = true
	var dp := PFActor.DUMMY_PAL
	_ink = PFColor.hex(dp["k"])
	_seam = PFColor.hex(dp["J"])
	_mark = PFColor.hex(dp["m"])
	_shell = PackedInt32Array([PFColor.hex(dp["A"]), PFColor.hex(dp["B"]), PFColor.hex(dp["C"]), PFColor.hex(dp["D"])])
	_core = PackedInt32Array([PFColor.hex(dp["E"]), PFColor.hex(dp["F"]), PFColor.hex(dp["G"]), PFColor.hex(dp["G"])])
	var steel_src := {
		"hi": "#ffffff", "a": "#e8edf6", "b": "#a4afc6", "d": "#68748f",
		"gold": "#ffd84a", "goldD": "#b8862a", "grip": "#7a3a2a", "gripD": "#4a2018",
		"wood": "#8a5a32", "woodD": "#5a3820", "dark": "#3a3448", "darkD": "#262033",
		"olive": "#58663f", "oliveA": "#7d8c58", "oliveD": "#3a4529",
	}
	for k in steel_src.keys():
		_steel[k] = PFColor.hex(steel_src[k])

	var n := BW * BH
	_zb.resize(n)
	_tone.resize(n)
	_part.resize(n)
	_mat.resize(n)
	_fr.resize(n)
	_col.resize(n)
	_part.fill(0)
	_rest_frames = _solve({})["B"]


static func _rot_y(t: float) -> Basis:
	var c := cos(t)
	var s := sin(t)
	return Basis(Vector3(c, 0.0, -s), Vector3(0.0, 1.0, 0.0), Vector3(s, 0.0, c))


static func _rot_z(t: float) -> Basis:
	var c := cos(t)
	var s := sin(t)
	return Basis(Vector3(c, s, 0.0), Vector3(-s, c, 0.0), Vector3(0.0, 0.0, 1.0))


static func _unit(v: Vector3) -> Vector3:
	var l := v.length()
	return v / (l if l > 1e-6 else 1e-6)


static func _ik(a: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Dictionary:
	var to := target - a
	var d := to.length()
	var reach := l1 + l2 - 0.02
	if d > reach and d > 0.0:
		to = to * (reach / d)
		d = reach
	var u := _unit(to)
	var along := (l1 * l1 - l2 * l2 + d * d) / (2.0 * maxf(1e-5, d))
	var h := sqrt(maxf(0.0, l1 * l1 - along * along))
	var v := pole - u * pole.dot(u)
	v = _unit(u.cross(Vector3(0.0, 0.0, 1.0))) if v.length() < 1e-4 else _unit(v)
	return {"joint": a + u * along + v * h, "end": a + to, "u": u, "v": v}


static func _bone_frame(a: Vector3, b: Vector3, pole: Vector3) -> Dictionary:
	var x := _unit(b - a)
	var y := pole - x * pole.dot(pole)
	y = _unit(x.cross(Vector3(0.0, 0.0, 1.0))) if y.length() < 1e-4 else _unit(y)
	var z := x.cross(y)
	return {"t": a, "R": Basis(x, y, z)}


static func _merge_stand(pose: Dictionary) -> Dictionary:
	var q := STAND.duplicate()
	for k in pose.keys():
		if pose[k] != null:
			q[k] = pose[k]
	return q


static func _solve(pose: Dictionary) -> Dictionary:
	var q := _merge_stand(pose)
	var lean := float(q["lean"])
	var w_name := str(q.get("weapon", ""))
	var ow_name := str(q.get("offWeapon", ""))
	var has_w := not w_name.is_empty() and WEAPON_META.has(w_name)
	var has_ow := not ow_name.is_empty() and WEAPON_META.has(ow_name)
	var w_meta: Dictionary = WEAPON_META.get(w_name, {})

	var sa := float(q.get("sa", 0.0))
	var wl := float(q.get("wl", 1.0))
	var wz := float(q.get("wz", 1.0))
	var axis_z := sqrt(maxf(0.0, 1.0 - wl * wl)) * wz
	var axis := Vector3(cos(sa) * wl, -sin(sa) * wl, axis_z)
	var side := Vector3(-sin(sa), -cos(sa), 0.0)
	var two := bool(q.get("two", false)) and has_w and w_meta.has("two")
	var near_z := float(q.get("fz", 3.0 if two else 4.5))

	var fwd := (float(q["fx"]) - float(STAND["fx"])) / 24.0
	var far_fwd := 0.0 if two else (float(q["bx"]) - float(STAND["bx"])) / 22.0
	var turn: float = float(M["turn"]) + (-44.0 * DEG * minf(1.0, fwd) if fwd >= 0.0 else 28.0 * DEG * minf(1.0, -fwd * 1.8))
	turn += (34.0 * DEG * minf(1.0, far_fwd) if far_fwd > 0.0 else 0.0) + float(q.get("twist", 0.0)) * 4.0 * DEG
	if q.has("turn") and q["turn"] != null:
		turn = float(q["turn"])

	var hip_turn := float(M["turn"]) + (turn - float(M["turn"])) * 0.45
	var tilt := atan2(lean, 13.0)
	var rp := _rot_z(-tilt * 0.25) * _rot_y(-hip_turn)
	var rc := _rot_z(-tilt) * _rot_y(-turn)

	var ankle_n := Vector3(float(q["ffx"]), -float(q["ffy"]) - 1.8, float(q.get("fzz", 2.4)))
	var ankle_f := Vector3(float(q["fbx"]), -float(q["fby"]) - 1.8, float(q.get("bzz", -2.4)))
	var pelvis := Vector3(lean * 0.2, float(M["pelvis"]) - float(q["crouch"]), 0.0)

	var max_leg := (float(M["thigh"]) + float(M["shin"])) * 0.995
	for pair in [[1.0, ankle_n], [-1.0, ankle_f]]:
		var s := float(pair[0])
		var a: Vector3 = pair[1]
		var h := pelvis + rp * Vector3(0.0, -float(M["hip_down"]), s * float(M["hip_out"]))
		var dx := h.x - a.x
		var dz := h.z - a.z
		var flat := dx * dx + dz * dz
		if flat < max_leg * max_leg:
			var top := a.y + sqrt(max_leg * max_leg - flat)
			if h.y > top:
				pelvis.y -= (h.y - top)

	var hip_n := pelvis + rp * Vector3(0.0, -float(M["hip_down"]), float(M["hip_out"]))
	var hip_f := pelvis + rp * Vector3(0.0, -float(M["hip_down"]), -float(M["hip_out"]))
	var waist := pelvis + Vector3(sin(tilt * 0.45) * float(M["spine1"]), cos(tilt * 0.45) * float(M["spine1"]), 0.0)
	var chest := waist + Vector3(sin(tilt) * float(M["spine2"]), cos(tilt) * float(M["spine2"]), 0.0)
	var neck := chest + rc * Vector3(0.0, float(M["neck_up"]), 0.0)

	var head_turn := float(M["turn"]) * 0.9 + (turn - float(M["turn"])) * 0.35
	var nod := tilt * 0.35 + float(q.get("hy", 0.0)) * 7.0 * DEG
	var roll := float(q.get("hx", 0.0)) * 7.0 * DEG
	var rh := _rot_z(-nod - roll) * _rot_y(-head_turn)
	var head := neck + rh * Vector3(0.15, float(M["head_up"]), 0.0)

	var pick_shoulder := func(s: float, target: Vector3) -> Vector3:
		var base := chest + rc * Vector3(0.0, float(M["shoulder_up"]), s * float(M["shoulder_out"]))
		var to := target - base
		var d := to.length()
		return base + _unit(to) * minf(1.8, maxf(0.0, d - 11.0) * 0.35)

	var near_t := Vector3(float(q["fx"]), -float(q["fy"]), near_z)
	var far_t: Vector3
	if two:
		var two_d := float(w_meta["two"])
		far_t = near_t + axis * two_d
	else:
		var def_bz := 5.5 if bool(q.get("armsFront", false)) else -4.5
		far_t = Vector3(float(q["bx"]), -float(q["by"]), float(q.get("bz", def_bz)))

	var s_n: Vector3 = pick_shoulder.call(1.0, near_t)
	var s_f: Vector3 = pick_shoulder.call(-1.0, far_t)

	var pole_fn := func(s: float, target: Vector3, shoulder: Vector3, has_hold: bool, hold: Vector3) -> Vector3:
		var up := clampf((target.y - shoulder.y + 2.0) / 10.0, 0.0, 1.0)
		var base := Vector3(-0.55 + up * 1.1, -1.0 + up * 0.9, s * (0.45 + up * 0.5))
		if not has_hold:
			return base
		var u := _unit(target - shoulder)
		var best := base
		var score := INF
		var x_ax := _unit(u.cross(Vector3(0.3, 1.0, 0.2)))
		var y_ax := u.cross(x_ax)
		var base_u := _unit(base)
		for i in 16:
			var a := (float(i) / 16.0) * TAU
			var v := x_ax * cos(a) + y_ax * sin(a)
			var ik_res := _ik(shoulder, target, float(M["upper"]), float(M["fore"]), v)
			var f := _unit((ik_res["end"] as Vector3) - (ik_res["joint"] as Vector3))
			var cost := absf(f.dot(hold)) * 0.7 + (1.0 - base_u.dot(v)) * 0.55
			if cost < score:
				score = cost
				best = v
		return best

	var hold_n := (side if bool(w_meta.get("across", false)) else axis) if has_w else Vector3.ZERO
	var sb := float(q.get("sb", PI))
	var hold_f := hold_n if two else (Vector3(cos(sb), -sin(sb), 0.0) if has_ow else Vector3.ZERO)

	var arm_n := _ik(s_n, near_t, float(M["upper"]), float(M["fore"]), pole_fn.call(1.0, near_t, s_n, has_w, hold_n))
	var arm_f := _ik(s_f, far_t, float(M["upper"]), float(M["fore"]), pole_fn.call(-1.0, far_t, s_f, two or has_ow, hold_f))

	var leg_n := _ik(hip_n, ankle_n, float(M["thigh"]), float(M["shin"]), rp * Vector3(1.0, 0.0, 0.35))
	var leg_f := _ik(hip_f, ankle_f, float(M["thigh"]), float(M["shin"]), rp * Vector3(1.0, 0.0, -0.35))

	var fd_n := Vector3(cos(hip_turn * 0.6 + 8.0 * DEG), 0.0, sin(hip_turn * 0.6 + 8.0 * DEG))
	var fd_f := Vector3(cos(hip_turn * 0.6 - 8.0 * DEG), 0.0, sin(hip_turn * 0.6 - 8.0 * DEG))

	var b_frames := {
		"pelvis": {"t": pelvis, "R": rp},
		"waist": {"t": waist, "R": _rot_z(-tilt * 0.6) * _rot_y(-(turn + hip_turn) * 0.5)},
		"chest": {"t": chest, "R": rc},
		"head": {"t": head, "R": rh},
		"neck": {"t": neck, "R": rh},
		"upperN": _bone_frame(s_n, arm_n["joint"], arm_n["v"]),
		"foreN": _bone_frame(arm_n["joint"], arm_n["end"], arm_n["v"]),
		"upperF": _bone_frame(s_f, arm_f["joint"], arm_f["v"]),
		"foreF": _bone_frame(arm_f["joint"], arm_f["end"], arm_f["v"]),
		"thighN": _bone_frame(hip_n, leg_n["joint"], leg_n["v"]),
		"shinN": _bone_frame(leg_n["joint"], leg_n["end"], leg_n["v"]),
		"thighF": _bone_frame(hip_f, leg_f["joint"], leg_f["v"]),
		"shinF": _bone_frame(leg_f["joint"], leg_f["end"], leg_f["v"]),
		"footN": {"t": leg_n["end"], "R": _rot_y(-atan2(fd_n.z, fd_n.x)) * _rot_z(-55.0 * DEG if bool(q.get("toeF", false)) else 0.0)},
		"footF": {"t": leg_f["end"], "R": _rot_y(-atan2(fd_f.z, fd_f.x)) * _rot_z(-55.0 * DEG if bool(q.get("toeB", false)) else 0.0)},
	}
	return {
		"B": b_frames, "w_name": w_name if has_w else "", "ow_name": ow_name if has_ow else "",
		"q": q, "axis": axis, "side": side,
		"armN": arm_n, "armF": arm_f, "legN": leg_n, "legF": leg_f,
		"sN": s_n, "sF": s_f, "hipN": hip_n, "hipF": hip_f, "turn": turn,
	}


static func _turn_all(s: Dictionary, a: float) -> void:
	var r := _rot_y(-a)
	var b_map: Dictionary = s["B"]
	for k in b_map.keys():
		var f: Dictionary = b_map[k]
		f["t"] = r * (f["t"] as Vector3)
		f["R"] = r * (f["R"] as Basis)
	for ak in ["armN", "armF", "legN", "legF"]:
		var seg: Dictionary = s[ak]
		seg["joint"] = r * (seg["joint"] as Vector3)
		seg["end"] = r * (seg["end"] as Vector3)
	for vk in ["sN", "sF", "hipN", "hipF", "axis", "side"]:
		s[vk] = r * (s[vk] as Vector3)


static func _plot(i: int, z: float, tone_v: float, part: int, mat: int, color: int) -> void:
	if i < 0 or i >= BW * BH:
		return
	if _only_part != 0 and part != _only_part:
		return
	if _part[i] == 0:
		_touched.append(i)
	elif z <= _zb[i]:
		return
	_zb[i] = z
	_tone[i] = tone_v
	_part[i] = part
	_mat[i] = mat
	_fr[i] = _cur_frame_idx
	_col[i] = color


static func _sphere(c: Vector3, r: float, part: int, mat: int) -> void:
	var x0 := int(floor(c.x - r))
	var x1 := int(ceil(c.x + r))
	var y0 := int(floor(c.y - r))
	var y1 := int(ceil(c.y + r))
	var r2 := r * r
	for wy in range(y0, y1 + 1):
		if _clip_body and float(wy) < 1.5:
			continue
		var sy := OY - wy
		if sy < 0 or sy >= BH:
			continue
		var dy := float(wy) - c.y
		for wx in range(x0, x1 + 1):
			var sx := OX + wx
			if sx < 0 or sx >= BW:
				continue
			var dx := float(wx) - c.x
			var d2 := dx * dx + dy * dy
			if d2 > r2:
				continue
			var dz := sqrt(r2 - d2)
			var n := Vector3(dx / r, dy / r, dz / r)
			_plot(sy * BW + sx, c.z + dz, n.dot(_light_dir), part, mat, 0)


static func _sweep(a: Vector3, b: Vector3, ra: float, rb: float, part: int, mat: int, bulge: float = 0.0) -> void:
	var n := maxi(2, int(ceil((b - a).length() / 0.4)))
	for k in range(0, n + 1):
		var u := float(k) / float(n)
		_sphere(a.lerp(b, u), ra + (rb - ra) * u + bulge * sin(u * PI), part, mat)


static func _ellipsoid(c: Vector3, r_mat: Basis, r_rad: Vector3, part: int, mat: int) -> void:
	var big := maxf(r_rad.x, maxf(r_rad.y, r_rad.z))
	var x0 := int(floor(c.x - big))
	var x1 := int(ceil(c.x + big))
	var y0 := int(floor(c.y - big))
	var y1 := int(ceil(c.y + big))
	var d0 := 1.0 / (r_rad.x * r_rad.x)
	var d1 := 1.0 / (r_rad.y * r_rad.y)
	var d2 := 1.0 / (r_rad.z * r_rad.z)

	var r_rows := [
		[r_mat.x.x, r_mat.y.x, r_mat.z.x],
		[r_mat.x.y, r_mat.y.y, r_mat.z.y],
		[r_mat.x.z, r_mat.y.z, r_mat.z.z],
	]
	var a_mat := PackedFloat32Array()
	a_mat.resize(9)
	for i in 3:
		for j in 3:
			a_mat[i * 3 + j] = r_rows[i][0] * d0 * r_rows[j][0] + r_rows[i][1] * d1 * r_rows[j][1] + r_rows[i][2] * d2 * r_rows[j][2]

	var qa := a_mat[8]
	for wy in range(y0, y1 + 1):
		if _clip_body and float(wy) < 1.5:
			continue
		var sy := OY - wy
		if sy < 0 or sy >= BH:
			continue
		var dy := float(wy) - c.y
		for wx in range(x0, x1 + 1):
			var sx := OX + wx
			if sx < 0 or sx >= BW:
				continue
			var dx := float(wx) - c.x
			var qb := 2.0 * (a_mat[2] * dx + a_mat[5] * dy)
			var qc := a_mat[0] * dx * dx + 2.0 * a_mat[1] * dx * dy + a_mat[4] * dy * dy - 1.0
			var disc := qb * qb - 4.0 * qa * qc
			if disc < 0.0:
				continue
			var dz := (-qb + sqrt(disc)) / (2.0 * qa)
			var n := _unit(Vector3(
				a_mat[0] * dx + a_mat[1] * dy + a_mat[2] * dz,
				a_mat[3] * dx + a_mat[4] * dy + a_mat[5] * dz,
				a_mat[6] * dx + a_mat[7] * dy + a_mat[8] * dz
			))
			_plot(sy * BW + sx, c.z + dz, n.dot(_light_dir), part, mat, 0)


static func _use_frame(name: String) -> void:
	_cur_frame_idx = FRAME_IDS.find(name)


static func _draw_body(s: Dictionary) -> void:
	var b: Dictionary = s["B"]
	_use_frame("pelvis")
	var f_pelvis: Dictionary = b["pelvis"]
	_ellipsoid((f_pelvis["t"] as Vector3) + (f_pelvis["R"] as Basis) * Vector3(0.0, -0.2, 0.0), f_pelvis["R"], Vector3(2.9, 2.6, 4.2), Part.PELVIS, 0)
	_use_frame("waist")
	var f_chest: Dictionary = b["chest"]
	_sweep(f_pelvis["t"], f_chest["t"], 3.0, 3.3, Part.WAIST, 1)
	_use_frame("chest")
	_ellipsoid((f_chest["t"] as Vector3) + (f_chest["R"] as Basis) * Vector3(0.2, 0.9, 0.0), f_chest["R"], Vector3(3.4, 4.2, 5.5), Part.CHEST, 0)
	_use_frame("neck")
	var f_neck: Dictionary = b["neck"]
	var f_head: Dictionary = b["head"]
	_sweep(f_neck["t"], (f_neck["t"] as Vector3) + (f_head["R"] as Basis) * Vector3(0.0, 1.6, 0.0), 1.25, 1.15, Part.NECK, 1)
	_use_frame("head")
	_ellipsoid(f_head["t"], f_head["R"], Vector3(3.0, 3.3, 2.8), Part.HEAD, 0)
	_ellipsoid((f_head["t"] as Vector3) + (f_head["R"] as Basis) * Vector3(0.85, -0.45, 0.0), f_head["R"], Vector3(2.4, 2.7, 2.35), Part.FACE, 0)

	var draw_arm := func(a_dict: Dictionary, sh: Vector3, up_p: int, el_p: int, fo_p: int, ha_p: int, name_u: String, name_f: String) -> void:
		_use_frame(name_u)
		_sphere(sh, 2.5, up_p, 0)
		_sweep(sh, a_dict["joint"], 2.1, 1.6, up_p, 0)
		_sphere(a_dict["joint"], 1.45, el_p, 1)
		_use_frame(name_f)
		_sweep(a_dict["joint"], a_dict["end"], 1.6, 1.2, fo_p, 0, 0.15)
		_sphere(a_dict["end"], 1.9, ha_p, 0)

	draw_arm.call(s["armN"], s["sN"], Part.UPPER_N, Part.ELBOW_N, Part.FORE_N, Part.HAND_N, "upperN", "foreN")
	draw_arm.call(s["armF"], s["sF"], Part.UPPER_F, Part.ELBOW_F, Part.FORE_F, Part.HAND_F, "upperF", "foreF")

	var draw_leg := func(l_dict: Dictionary, hip: Vector3, th_p: int, kn_p: int, sh_p: int, fo_p: int, name_t: String, name_s: String, name_ft: String) -> void:
		_use_frame(name_t)
		_sweep(hip, l_dict["joint"], 3.2, 2.2, th_p, 0)
		_sphere(l_dict["joint"], 1.9, kn_p, 1)
		_use_frame(name_s)
		_sweep(l_dict["joint"], l_dict["end"], 2.15, 1.4, sh_p, 0, 0.4)
		_use_frame(name_ft)
		var f_ft: Dictionary = b[name_ft]
		var r_ft: Basis = f_ft["R"]
		var a_ft: Vector3 = f_ft["t"]
		_sweep(a_ft + r_ft * Vector3(-1.5, -0.6, 0.0), a_ft + r_ft * Vector3(4.6, -1.1, 0.0), 1.7, 1.25, fo_p, 0)

	draw_leg.call(s["legN"], s["hipN"], Part.THIGH_N, Part.KNEE_N, Part.SHIN_N, Part.FOOT_N, "thighN", "shinN", "footN")
	draw_leg.call(s["legF"], s["hipF"], Part.THIGH_F, Part.KNEE_F, Part.SHIN_F, Part.FOOT_F, "thighF", "shinF", "footF")


static func _weapon_plot(h: Vector3, axis: Vector3, side: Vector3, n: Vector3, part: int, i: float, k: float, c: int, lift: float = 0.0) -> void:
	var p := h + axis * i + side * k + n * lift
	var wx := roundi(p.x)
	var wy := roundi(p.y)
	if _clip_weapon and wy < 0:
		return
	var sx := OX + wx
	var sy := OY - wy
	if sx < 0 or sy < 0 or sx >= BW or sy >= BH:
		return
	_cur_frame_idx = -1
	_plot(sy * BW + sx, p.z + 0.05, 2.0, part, 2, c)


static func _weapon_at(h: Vector3, axis: Vector3, side: Vector3, i: float, k: float) -> Vector3:
	return h + axis * i + side * k


static func _w_blade(h: Vector3, axis: Vector3, side: Vector3, n: Vector3, part: int, from_i: float, length: float, w: float) -> void:
	var i := from_i
	while i <= from_i + length + 0.01:
		var r := i - from_i
		var wd := maxf(0.0, ((length - r) / 5.0) * w) if r > length - 5.0 else w
		var k := -wd
		while k <= wd + 0.01:
			var col: int = _steel["hi"] if k < -w * 0.4 else (_steel["d"] if k > w * 0.4 else _steel["a"])
			_weapon_plot(h, axis, side, n, part, i, k, col)
			k += 0.4
		i += 0.4


static func _w_haft(h: Vector3, axis: Vector3, side: Vector3, n: Vector3, part: int, from_i: float, to_i: float, a_col: int, d_col: int, r: float = 0.8) -> void:
	var i := from_i
	while i <= to_i:
		var k := -r
		while k <= r + 0.01:
			_weapon_plot(h, axis, side, n, part, i, k, d_col if k > 0.1 else a_col)
			k += 0.4
		i += 0.4


static func _draw_weapon(w_name: String, h: Vector3, axis: Vector3, side: Vector3, part: int, q: Dictionary, off_hand: Vector3) -> void:
	var n := axis.cross(side)
	match w_name:
		"sword":
			var end_i := -6.5 if bool(q.get("two", false)) else -2.6
			_w_haft(h, axis, side, n, part, end_i, 2.2, _steel["grip"], _steel["gripD"])
			var k := -1.4
			while k <= 1.4:
				_weapon_plot(h, axis, side, n, part, end_i - 0.4, k, _steel["gold"])
				k += 0.4
			k = -4.6
			while k <= 4.6:
				_weapon_plot(h, axis, side, n, part, 2.6, k, _steel["goldD"] if absf(k) > 3.8 else _steel["gold"])
				_weapon_plot(h, axis, side, n, part, 3.0, k, _steel["goldD"])
				k += 0.4
			_w_blade(h, axis, side, n, part, 3.2, 25.0, 2.2)
		"greatsword":
			_w_haft(h, axis, side, n, part, -7.2, 2.2, _steel["grip"], _steel["gripD"])
			var k := -1.8
			while k <= 1.8:
				_weapon_plot(h, axis, side, n, part, -7.6, k, _steel["gold"])
				k += 0.4
			k = -6.6
			while k <= 6.6:
				_weapon_plot(h, axis, side, n, part, 2.6, k, _steel["goldD"] if absf(k) > 5.6 else _steel["gold"])
				_weapon_plot(h, axis, side, n, part, 3.0, k, _steel["goldD"])
				k += 0.4
			_w_blade(h, axis, side, n, part, 3.2, 31.0, 3.0)
			var i := 4.0
			while i <= 28.0:
				_weapon_plot(h, axis, side, n, part, i, 0.0, _steel["b"])
				i += 0.4
		"dagger":
			_w_haft(h, axis, side, n, part, -2.4, 1.8, _steel["grip"], _steel["gripD"])
			var k := -2.6
			while k <= 2.6:
				_weapon_plot(h, axis, side, n, part, 2.2, k, _steel["goldD"])
				k += 0.4
			_w_blade(h, axis, side, n, part, 2.6, 10.0, 1.3)
		"spear":
			_w_haft(h, axis, side, n, part, -18.0, 36.0, _steel["wood"], _steel["woodD"], 0.5)
			_w_blade(h, axis, side, n, part, 36.0, 11.0, 2.0)
			var k := -2.4
			while k <= 2.4:
				_weapon_plot(h, axis, side, n, part, 36.0, k, _steel["goldD"])
				k += 0.4
		"hammer":
			for lift: float in [-0.8, 0.0, 0.8]:
				var i := -10.0
				while i <= 18.0:
					var k := -0.8
					while k <= 0.81:
						_weapon_plot(h, axis, side, n, part, i, k, _steel["woodD"] if k > 0.1 else _steel["wood"], lift)
						k += 0.4
					i += 0.4
			var hi := 18.0
			while hi <= 28.0:
				var hk := -9.0
				while hk <= 9.0:
					var face: int = (_steel["a"] if hk < 0.0 else _steel["d"]) if absf(hk) > 7.4 else (_steel["hi"] if hi < 20.0 else (_steel["d"] if hi > 26.4 else (_steel["gold"] if absf(hk) < 2.0 else _steel["b"])))
					_weapon_plot(h, axis, side, n, part, hi, hk, face, 4.5)
					_weapon_plot(h, axis, side, n, part, hi, hk, face, -4.5)
					if hi < 18.4 or hi > 27.6 or absf(hk) > 8.6:
						var l := -4.0
						while l <= 4.0:
							var sc: int = _steel["a"] if hk < 0.0 else (_steel["d"] if hi > 27.6 else _steel["b"])
							_weapon_plot(h, axis, side, n, part, hi, hk, sc, l)
							l += 0.4
					hk += 0.4
				hi += 0.4
		"scythe":
			_w_haft(h, axis, side, n, part, -16.0, 31.0, _steel["dark"], _steel["darkD"], 0.5)
			var j := 0.0
			while j <= 28.0:
				var u := j / 28.0
				var w := 3.2 * (1.0 - u) + 0.3
				var b := 31.5 - u * u * 12.0
				var k := -w
				while k <= w:
					var col: int = _steel["hi"] if k > w * 0.3 else (_steel["d"] if k < -w * 0.4 else _steel["b"])
					_weapon_plot(h, axis, side, n, part, b + k, j + 0.8, col)
					k += 0.4
				j += 0.4
		"claw":
			for q0: float in [-2.4, 0.0, 2.4]:
				var i := 2.0
				while i <= 9.5:
					var u := (i - 2.0) / 7.5
					var k := q0 + u * u * 1.8
					_weapon_plot(h, axis, side, n, part, i, k, _steel["hi"] if u > 0.55 else _steel["a"])
					if u < 0.6:
						_weapon_plot(h, axis, side, n, part, i, k + 0.8, _steel["d"])
					i += 0.4
		"bow":
			var u := -1.0
			while u <= 1.001:
				var k := u * 17.0
				var i := 6.0 * (1.0 - u * u) - 1.0
				_weapon_plot(h, axis, side, n, part, i, k, _steel["goldD"] if absf(u) > 0.85 else _steel["wood"])
				_weapon_plot(h, axis, side, n, part, i + 0.8, k, _steel["woodD"])
				u += 0.025
			var tip_a := _weapon_at(h, axis, side, -1.0, -17.0)
			var tip_b := _weapon_at(h, axis, side, -1.0, 17.0)
			var mid := off_hand if bool(q.get("pull", false)) else _weapon_at(h, axis, side, -1.0, 0.0)
			for tip_p: Vector3 in [tip_a, tip_b]:
				var seg_n := maxi(2, int(ceil((mid - tip_p).length() / 0.4)))
				for sk in range(0, seg_n + 1):
					var pt := tip_p.lerp(mid, float(sk) / float(seg_n))
					var wx := roundi(pt.x)
					var wy := roundi(pt.y)
					_cur_frame_idx = -1
					_plot((OY - wy) * BW + (OX + wx), pt.z + 0.05, 2.0, Part.WEAPON, 2, _steel["a"])
			if bool(q.get("nocked", false)):
				var tip_arr := _weapon_at(h, axis, side, 13.0, 0.0)
				var seg_n := maxi(2, int(ceil((tip_arr - mid).length() / 0.4)))
				for sk in range(0, seg_n + 1):
					var pt := mid.lerp(tip_arr, float(sk) / float(seg_n))
					var wx := roundi(pt.x)
					var wy := roundi(pt.y)
					_cur_frame_idx = -1
					_plot((OY - wy) * BW + (OX + wx), pt.z + 0.05, 2.0, Part.WEAPON, 2, _steel["wood"])
				var ai := 9.0
				while ai <= 13.0:
					var hw := (13.0 - ai) * 0.45
					var ak := -hw
					while ak <= hw:
						_weapon_plot(h, axis, side, n, part, ai, ak, _steel["hi"])
						ak += 0.4
					ai += 0.4
		"pistol":
			var i := -1.0
			while i <= 9.5:
				var k := -4.2
				while k <= -2.4:
					_weapon_plot(h, axis, side, n, part, i, k, _steel["a"] if k < -3.6 else (_steel["d"] if k > -2.9 else _steel["b"]))
					k += 0.4
				i += 0.4
			i = -1.2
			while i <= 1.2:
				var k := -2.4
				while k <= 2.4:
					_weapon_plot(h, axis, side, n, part, i, k, _steel["gripD"])
					k += 0.4
				i += 0.4
			_weapon_plot(h, axis, side, n, part, 9.0, -4.6, _steel["hi"])
		"launcher":
			var i := -14.0
			while i <= 22.0:
				var k := -6.0
				while k <= -1.0:
					var col: int = _steel["oliveA"] if k < -4.8 else (_steel["oliveD"] if k > -2.2 else (_steel["gold"] if absf(i - 3.0) < 1.4 else _steel["olive"]))
					_weapon_plot(h, axis, side, n, part, i, k, col)
					k += 0.4
				i += 0.4
			var rk := -6.8
			while rk <= -0.2:
				_weapon_plot(h, axis, side, n, part, 22.4, rk, _steel["b"])
				_weapon_plot(h, axis, side, n, part, -14.4, rk, _steel["d"])
				rk += 0.4
		"handle":
			_w_haft(h, axis, side, n, part, -2.6, 6.0, _steel["grip"], _steel["gripD"])
			var k := -1.6
			while k <= 1.6:
				_weapon_plot(h, axis, side, n, part, -3.0, k, _steel["gold"])
				_weapon_plot(h, axis, side, n, part, 6.4, k, _steel["gold"])
				k += 0.4


static func _finish(s: Dictionary) -> Dictionary:
	var tones := {}
	for i in _touched:
		var pt := _part[i]
		var dim := 1 if ((pt >= Part.UPPER_F and pt <= Part.HAND_F) or (pt >= Part.THIGH_F and pt <= Part.FOOT_F)) else 0
		var v := _tone[i]
		var t := 0 if v > 0.8 else (1 if v > 0.42 else (2 if v > 0.08 else 3))
		tones[i] = mini(3, t + dim)

	for i in _touched:
		if _mat[i] == 2:
			continue
		var t := int(tones[i])
		var votes := [0, 0, 0, 0]
		var same := false
		for d: int in [-1, 1, -BW, BW]:
			var j := i + d
			if j < 0 or j >= BW * BH:
				continue
			if _part[j] != _part[i] or not tones.has(j):
				continue
			var u := int(tones[j])
			votes[u] += 1
			if u == t:
				same = true
		if not same:
			var best_v := 0
			var best_u := t
			for u in 4:
				if votes[u] > best_v:
					best_v = votes[u]
					best_u = u
			if best_v > 0:
				tones[i] = best_u

	for i in _touched:
		if _mat[i] == 2:
			continue
		var t := int(tones[i])
		_col[i] = _core[t] if _mat[i] == 1 else _shell[t]

	var marks := {}
	for i in _touched:
		for d: int in [1, BW]:
			var j := i + d
			if j >= BW * BH:
				continue
			if _part[j] == 0 or _part[j] == _part[i]:
				continue
			var far := i if _zb[i] < _zb[j] else j
			var dz := absf(_zb[i] - _zb[j])
			var is_steel := _mat[i] == 2 or _mat[j] == 2
			if _mat[far] == 2 and dz < 1.0:
				continue
			if is_steel or dz > 2.2:
				marks[far] = _ink
			elif not marks.has(far):
				marks[far] = _seam
	for i in marks.keys():
		_col[int(i)] = int(marks[i])

	var b: Dictionary = s["B"]
	var chest_f: Dictionary = b["chest"]
	var chest_r: Basis = chest_f["R"]
	var chest_at := (chest_f["t"] as Vector3) + chest_r * Vector3(3.0, 1.6, -1.8)
	if (chest_r * Vector3(1.0, 0.0, 0.0)).z > 0.15:
		var ci := (OY - roundi(chest_at.y)) * BW + (OX + roundi(chest_at.x))
		if ci >= 0 and ci < BW * BH and _part[ci] == Part.CHEST:
			_col[ci] = _mark

	var ring := {}
	for i in _touched:
		for d: int in [-1, 1, -BW, BW]:
			var j := i + d
			if j >= 0 and j < BW * BH and _part[j] == 0 and not ring.has(j):
				ring[j] = i

	var n := _touched.size() + ring.size()
	var xs := PackedInt32Array()
	var ys := PackedInt32Array()
	var colors := PackedInt32Array()
	var srcs := PackedInt32Array()
	var inks := PackedByteArray()
	xs.resize(n)
	ys.resize(n)
	colors.resize(n)
	srcs.resize(n)
	inks.resize(n)

	var src_for := func(idx: int) -> int:
		var f := _fr[idx]
		if f < 0 or _rest_frames.is_empty():
			return -1
		var fname: String = FRAME_IDS[f]
		var a_f: Dictionary = b[fname]
		var r0_f: Dictionary = _rest_frames[fname]
		var wx := float((idx % BW) - OX)
		var wy := float(OY - int(idx / BW))
		var p_pt := Vector3(wx, wy, _zb[idx])
		var lp := (a_f["R"] as Basis).transposed() * (p_pt - (a_f["t"] as Vector3))
		var rp := (r0_f["t"] as Vector3) + (r0_f["R"] as Basis) * lp
		var c_col := roundi(rp.x) + 12
		var r_row := 38 - roundi(rp.y)
		return -1 if (c_col < 0 or r_row < 0 or c_col >= W0 or r_row >= H0) else (r_row * W0 + c_col)

	var k := 0
	var x0 := 1000000
	var y0 := 1000000
	var x1 := -1000000
	var y1 := -1000000
	var zs := 0.0

	for i in _touched:
		var x := (i % BW) - OX
		var y := int(i / BW) - OY
		xs[k] = x
		ys[k] = y
		colors[k] = _col[i]
		srcs[k] = int(src_for.call(i))
		inks[k] = 1 if _col[i] == _ink else 0
		if x < x0: x0 = x
		if x > x1: x1 = x
		if y < y0: y0 = y
		if y > y1: y1 = y
		zs += _zb[i]
		k += 1

	for j in ring.keys():
		var ji := int(j)
		var x := (ji % BW) - OX
		var y := int(ji / BW) - OY
		xs[k] = x
		ys[k] = y
		colors[k] = _ink
		srcs[k] = int(src_for.call(int(ring[j])))
		inks[k] = 1
		if x < x0: x0 = x
		if x > x1: x1 = x
		if y < y0: y0 = y
		if y > y1: y1 = y
		k += 1

	var avg_z := zs / float(_touched.size()) if not _touched.is_empty() else 0.0
	for i in _touched:
		_part[i] = 0
	_touched.clear()

	return {
		"n": n, "xs": xs, "ys": ys, "color": colors, "src": srcs, "ink": inks,
		"x0": x0, "y0": y0, "x1": x1, "y1": y1, "z": avg_z,
	}


static func _render(pose: Dictionary) -> Dictionary:
	_ensure_init()
	var s := _solve(pose)
	var q: Dictionary = s["q"]
	var whole := float(q.get("yaw", 0.0)) + (PI if int(q.get("face", 1)) == -1 else 0.0)
	if not is_zero_approx(whole):
		_turn_all(s, whole)
	var in_air := float(q.get("y", 0.0)) < -0.5
	_clip_body = not in_air
	_clip_weapon = not in_air
	_draw_body(s)
	_clip_body = false
	var w_name := str(s["w_name"])
	if not w_name.is_empty():
		_draw_weapon(w_name, s["armN"]["end"], s["axis"], s["side"], Part.WEAPON, q, s["armF"]["end"])
	var ow_name := str(s["ow_name"])
	if not ow_name.is_empty():
		var sb := float(q.get("sb", PI))
		var ax := Vector3(cos(sb), -sin(sb), 0.0)
		var sd := Vector3(-sin(sb), -cos(sb), 0.0)
		if not is_zero_approx(whole):
			var r := _rot_y(-whole)
			ax = r * ax
			sd = r * sd
		_draw_weapon(ow_name, s["armF"]["end"], ax, sd, Part.OFF_WEAPON, q, s["armF"]["end"])
	_clip_weapon = false
	return _finish(s)


static func _key_of(p: Dictionary) -> String:
	var s := "air," if float(p.get("y", 0.0)) < -0.5 else ""
	var keys := p.keys()
	keys.sort()
	for k_v in keys:
		var k := str(k_v)
		var v: Variant = p[k_v]
		if v == null or k == "x" or k == "y" or k == "ghost":
			continue
		if v is float or v is int:
			var f := float(v)
			var qv := roundi(f * 20.0) if (k == "sa" or k == "sb" or k == "wl" or k == "yaw" or k == "turn") else roundi(f)
			s += "%s%d," % [k, qv]
		else:
			s += "%s%s," % [k, str(v)]
	return s


static func posed(pose: Dictionary) -> Dictionary:
	var key := _key_of(pose)
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 6000:
		_cache.clear()
	var r := _render(pose)
	_cache[key] = r
	return r
