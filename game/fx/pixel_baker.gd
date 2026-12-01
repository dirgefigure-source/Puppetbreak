class_name PixelBaker
extends RefCounted

const FRAME_W := 108
const FRAME_H := 76
const ANCHOR_X := 54
const ANCHOR_Y := 66
const FX_BAKE_DIR := "res://assets/baked/"

const FX_BAKE_SPECS := {
	"water/waterfall": {"id": "water/waterfall", "fps": 20.0, "light": 1.1, "cols": 8},
	"arcane/portal": {"id": "arcane/portal", "fps": 20.0, "light": 1.1, "cols": 8},
	"fire/campfire": {"id": "fire/campfire", "fps": 20.0, "light": 1.1, "cols": 8},
	"fire/torch": {"id": "fire/torch", "fps": 20.0, "light": 1.1, "cols": 8},
	"slash_default": {"id": "melee/sword-slash", "fps": 30.0, "angle_deg": 0.0, "palette": "", "seed": 2, "light": 1.25, "cols": 8},
	"slash_cyber": {"id": "melee/sword-slash", "fps": 30.0, "angle_deg": -26.0, "palette": "cyber", "seed": 3, "light": 1.25, "cols": 8},
	"slash_gold": {"id": "melee/sword-slash", "fps": 30.0, "angle_deg": 18.0, "palette": "gold", "seed": 5, "light": 1.25, "cols": 8},
	"slash_blood": {"id": "melee/sword-slash", "fps": 30.0, "angle_deg": 8.0, "palette": "blood", "seed": 7, "light": 1.25, "cols": 8},
	"hit_default": {"id": "impacts/hit-spark", "fps": 30.0, "palette": "", "seed": 4, "light": 1.25, "cols": 8},
	"hit_blood": {"id": "impacts/hit-spark", "fps": 30.0, "palette": "blood", "seed": 6, "light": 1.25, "cols": 8},
	"hit_arcane": {"id": "impacts/hit-spark", "fps": 30.0, "palette": "arcane", "seed": 9, "light": 1.25, "cols": 8},
	"frost_nova": {"id": "ice/frost-nova", "fps": 20.0, "duration_cap": 1.8, "seed": 4, "light": 1.25, "cols": 6},
	"small_explosion": {"id": "explosions/small-explosion", "fps": 20.0, "duration_cap": 1.6, "seed": 7, "light": 1.25, "cols": 8},
	"cartoon_pow": {"id": "explosions/cartoon-pow", "fps": 24.0, "seed": 5, "light": 1.25, "cols": 8},
	"hammer_smash": {"id": "melee/hammer-smash", "fps": 24.0, "duration_cap": 1.15, "seed": 2, "light": 1.25, "cols": 8},
	"lightning_strike": {"id": "lightning/lightning-strike", "fps": 24.0, "duration_cap": 1.4, "seed": 5, "light": 1.25, "cols": 6},
}

static var _cache: Dictionary = {}
static var _fx_cache: Dictionary = {}
static var _dummy_tex: ImageTexture = null
static var _flash_shader: Shader = null


static func create_flash_material() -> ShaderMaterial:
	if _flash_shader == null:
		_flash_shader = Shader.new()
		_flash_shader.code = """
shader_type canvas_item;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(tex.rgb, flash_color.rgb, flash_amount), tex.a);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _flash_shader
	return mat


static func _merge(base: Dictionary, extra: Dictionary) -> Dictionary:
	var out := base.duplicate()
	for k in extra.keys():
		out[k] = extra[k]
	return out


static func _build_palette_remap(spec: Dictionary) -> Dictionary:
	var out := {}
	for key in spec.keys():
		if PFActor.DUMMY_PAL.has(key):
			var src_col := PFColor.hex(PFActor.DUMMY_PAL[key])
			var dst_col := PFColor.hex(str(spec[key]))
			out[src_col] = dst_col
	return out


static func _pose_to_texture(pose: Dictionary, remap: Dictionary = {}) -> ImageTexture:
	var rig := PFRig.posed(pose)
	var n := int(rig["n"])
	var xs: PackedInt32Array = rig["xs"]
	var ys: PackedInt32Array = rig["ys"]
	var colors: PackedInt32Array = rig["color"]

	var img := Image.create(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bytes := img.get_data()

	for i in n:
		var px := ANCHOR_X + xs[i]
		var py := ANCHOR_Y + ys[i]
		if px < 0 or py < 0 or px >= FRAME_W or py >= FRAME_H:
			continue
		var c := colors[i]
		if remap.has(c):
			c = int(remap[c])
		var a := (c >> 24) & 255
		if a == 0:
			continue
		var j := (py * FRAME_W + px) * 4
		bytes[j] = c & 255
		bytes[j + 1] = (c >> 8) & 255
		bytes[j + 2] = (c >> 16) & 255
		bytes[j + 3] = a

	img.set_data(FRAME_W, FRAME_H, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(img)


static func _add_anim(frames: SpriteFrames, anim_name: String, poses: Array, fps: float, loop: bool, remap: Dictionary) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_speed(anim_name, fps)
	frames.set_animation_loop(anim_name, loop)
	for p in poses:
		var tex := _pose_to_texture(p as Dictionary, remap)
		frames.add_frame(anim_name, tex)


static func get_hero_frames() -> SpriteFrames:
	if _cache.has("hero"):
		return _cache["hero"]

	# Cool silver/cobalt knight with glowing cyan chest core
	var remap := _build_palette_remap({
		"A": "#f0f7ff",
		"B": "#b8cde8",
		"C": "#7a93ba",
		"D": "#4d6185",
		"E": "#5f6e8a",
		"F": "#3f4b63",
		"G": "#283145",
		"J": "#202636",
		"m": "#42f5ff",
	})

	var guard := _merge(PFActor.READY, {"weapon": "sword", "fx": 12.0, "fy": -21.0, "sa": -0.82})
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	# Idle (breathing + subtle blade poise)
	_add_anim(sf, "idle", [
		_merge(guard, {"crouch": 2.5, "fy": -21.0, "by": -21.0}),
		_merge(guard, {"crouch": 3.5, "fy": -20.0, "by": -20.0, "sa": -0.78}),
		_merge(guard, {"crouch": 4.2, "fy": -19.5, "by": -19.5, "sa": -0.74}),
		_merge(guard, {"crouch": 3.2, "fy": -20.5, "by": -20.5, "sa": -0.79}),
	], 6.0, true, remap)

	# Run cycle (6 frames at 12 fps)
	_add_anim(sf, "run", [
		_merge(guard, {"lean": 4.5, "crouch": 3.5, "ffx": 10.0, "ffy": -6.0, "fbx": -10.0, "fby": -2.0, "fx": -5.0, "fy": -19.0, "sa": 0.48, "bx": 8.0, "by": -20.0, "toeB": true}),
		_merge(guard, {"lean": 5.0, "crouch": 5.0, "ffx": 4.0, "ffy": -1.5, "fbx": -4.0, "fby": -7.5, "fx": -3.0, "fy": -18.0, "sa": 0.56, "bx": 5.0, "by": -21.0}),
		_merge(guard, {"lean": 4.5, "crouch": 2.0, "ffx": -4.0, "ffy": -1.0, "fbx": 7.0, "fby": -8.0, "fx": 0.0, "fy": -20.0, "sa": 0.42, "bx": -2.0, "by": -21.0}),
		_merge(guard, {"lean": 4.5, "crouch": 3.5, "ffx": -10.0, "ffy": -2.0, "fbx": 10.0, "fby": -6.0, "fx": -4.0, "fy": -19.5, "sa": 0.50, "bx": -7.0, "by": -19.0, "toeF": true}),
		_merge(guard, {"lean": 5.0, "crouch": 5.0, "ffx": -4.0, "ffy": -7.5, "fbx": 4.0, "fby": -1.5, "fx": -2.0, "fy": -18.0, "sa": 0.58, "bx": -4.0, "by": -20.0}),
		_merge(guard, {"lean": 4.5, "crouch": 2.0, "ffx": 7.0, "ffy": -8.0, "fbx": -4.0, "fby": -1.0, "fx": -1.0, "fy": -20.0, "sa": 0.44, "bx": 6.0, "by": -21.0}),
	], 12.0, true, remap)

	# Jump / Fall
	_add_anim(sf, "jump", [
		_merge(guard, {"y": -6.0, "lean": 3.0, "crouch": 4.0, "ffx": 8.0, "ffy": -10.0, "fbx": -6.0, "fby": -4.0, "fx": 10.0, "fy": -27.0, "sa": -1.25, "bx": -7.0, "by": -24.0}),
		_merge(guard, {"y": -8.0, "lean": 2.0, "crouch": 2.0, "ffx": 6.0, "ffy": -9.0, "fbx": -8.0, "fby": -2.5, "fx": 11.0, "fy": -28.0, "sa": -1.35, "bx": -8.0, "by": -25.0}),
	], 10.0, false, remap)

	_add_anim(sf, "fall", [
		_merge(guard, {"y": -6.0, "lean": -1.5, "crouch": 1.0, "ffx": 6.0, "ffy": -3.0, "fbx": -6.0, "fby": -5.0, "fx": 12.0, "fy": -23.0, "sa": -0.55, "bx": -9.0, "by": -25.0}),
		_merge(guard, {"y": -6.0, "lean": -2.0, "crouch": 2.0, "ffx": 5.0, "ffy": -2.0, "fbx": -7.0, "fby": -6.0, "fx": 13.0, "fy": -22.0, "sa": -0.45, "bx": -10.0, "by": -24.0}),
	], 8.0, true, remap)

	# Dash
	_add_anim(sf, "dash", [
		_merge(guard, {"y": -2.0, "lean": 8.0, "crouch": 6.0, "ffx": 11.0, "ffy": -5.0, "fbx": -13.0, "fby": -4.0, "fx": -8.0, "fy": -18.0, "sa": 0.14, "bx": 10.0, "by": -22.0}),
		_merge(guard, {"y": -2.0, "lean": 9.0, "crouch": 6.5, "ffx": 12.0, "ffy": -6.0, "fbx": -14.0, "fby": -3.0, "fx": -9.0, "fy": -17.0, "sa": 0.18, "bx": 11.0, "by": -21.0}),
	], 12.0, true, remap)

	# Slash 1 (wind -> cut -> down -> follow)
	_add_anim(sf, "slash_1", [
		_merge(guard, {"crouch": 4.5, "lean": -4.0, "fx": -7.0, "fy": -35.0, "sa": -2.65, "bx": 9.0, "by": -25.0, "armsFront": true, "ffx": 9.0, "fbx": -8.0}),
		_merge(guard, {"crouch": 2.0, "lean": 3.5, "fx": 16.0, "fy": -36.0, "sa": -1.35, "bx": -7.0, "by": -24.0, "ffx": 11.0, "fbx": -10.0}),
		_merge(guard, {"crouch": 5.0, "lean": 5.5, "fx": 20.0, "fy": -20.0, "sa": 0.62, "bx": -9.0, "by": -24.0, "ffx": 13.0, "fbx": -10.0, "toeB": true}),
		_merge(guard, {"crouch": 3.0, "lean": 2.0, "fx": 15.0, "fy": -21.0, "sa": 0.25, "bx": -5.0, "by": -21.0, "ffx": 9.0, "fbx": -7.0}),
	], 18.0, false, remap)

	# Slash 2 (reverse upward sweep)
	_add_anim(sf, "slash_2", [
		_merge(guard, {"crouch": 5.5, "lean": 4.0, "fx": 4.0, "fy": -14.0, "sa": 1.35, "bx": -8.0, "by": -20.0, "ffx": 10.0, "fbx": -9.0}),
		_merge(guard, {"crouch": 2.5, "lean": 5.0, "fx": 18.0, "fy": -24.0, "sa": -0.25, "bx": -8.0, "by": -25.0, "ffx": 12.0, "fbx": -10.0}),
		_merge(guard, {"crouch": 1.0, "lean": -2.0, "fx": 12.0, "fy": -38.0, "sa": -1.95, "bx": -7.0, "by": -27.0, "ffx": 9.0, "fbx": -8.0}),
		_merge(guard, {"crouch": 2.5, "lean": 0.0, "fx": 11.0, "fy": -29.0, "sa": -1.25, "bx": 6.0, "by": -23.0, "ffx": 7.0, "fbx": -7.0}),
	], 18.0, false, remap)

	# Slash 3 (heavy overhead finisher)
	_add_anim(sf, "slash_3", [
		_merge(guard, {"crouch": 5.0, "lean": -5.0, "fx": -5.0, "fy": -39.0, "sa": -2.35, "bx": 10.0, "by": -26.0, "armsFront": true, "ffx": 8.0, "fbx": -8.0}),
		_merge(guard, {"y": -4.0, "crouch": 1.0, "lean": -3.0, "fx": 2.0, "fy": -42.0, "sa": -1.85, "bx": 4.0, "by": -32.0, "armsFront": true, "ffx": 10.0, "ffy": -7.0, "fbx": -8.0}),
		_merge(guard, {"crouch": 3.5, "lean": 6.5, "fx": 19.0, "fy": -32.0, "sa": -0.85, "bx": -9.0, "by": -25.0, "ffx": 13.0, "fbx": -11.0, "toeB": true}),
		_merge(guard, {"crouch": 6.5, "lean": 7.0, "fx": 21.0, "fy": -13.0, "sa": 0.85, "bx": -11.0, "by": -23.0, "ffx": 14.0, "fbx": -11.0, "toeB": true}),
		_merge(guard, {"crouch": 4.0, "lean": 3.0, "fx": 16.0, "fy": -18.0, "sa": 0.35, "bx": -6.0, "by": -21.0, "ffx": 10.0, "fbx": -8.0}),
	], 18.0, false, remap)

	# Cast Frost Nova
	_add_anim(sf, "cast", [
		_merge(guard, {"crouch": 5.5, "lean": 1.5, "fx": 4.0, "fy": -22.0, "bx": 4.0, "by": -22.0, "sa": -0.5}),
		_merge(guard, {"crouch": 1.0, "lean": -2.0, "fx": 8.0, "fy": -38.0, "bx": -9.0, "by": -36.0, "sa": -1.6}),
		_merge(guard, {"crouch": 4.0, "lean": 3.0, "fx": 14.0, "fy": -16.0, "bx": -12.0, "by": -18.0, "sa": 0.35}),
		_merge(guard, {"crouch": 3.0, "lean": 0.0, "fx": 12.0, "fy": -21.0, "sa": -0.85}),
	], 14.0, false, remap)

	# Hurt
	_add_anim(sf, "hurt", [
		_merge(guard, {"lean": -6.0, "crouch": 3.0, "fx": -6.0, "fy": -28.0, "bx": 10.0, "by": -26.0, "sa": -2.1, "ffx": 6.0, "fbx": -9.0}),
		_merge(guard, {"lean": -4.0, "crouch": 4.5, "fx": -4.0, "fy": -24.0, "bx": 8.0, "by": -22.0, "sa": -1.7, "ffx": 7.0, "fbx": -8.0}),
	], 10.0, false, remap)

	# Parry guard stance
	_add_anim(sf, "parry", [
		_merge(guard, {"crouch": 5.0, "lean": -2.5, "fx": 10.0, "fy": -31.0, "sa": -1.15, "bx": 6.0, "by": -26.0, "armsFront": true, "ffx": 8.0, "fbx": -7.0}),
		_merge(guard, {"crouch": 4.0, "lean": -1.0, "fx": 12.0, "fy": -29.0, "sa": -0.95, "bx": 7.0, "by": -24.0, "armsFront": true, "ffx": 8.0, "fbx": -7.0}),
	], 16.0, false, remap)

	# Aerial downward pogo slash
	_add_anim(sf, "pogo", [
		_merge(guard, {"y": -8.0, "crouch": 3.0, "lean": 2.0, "fx": 4.0, "fy": -14.0, "sa": 1.55, "bx": -8.0, "by": -28.0, "ffx": 6.0, "ffy": -10.0, "fbx": -6.0, "fby": -8.0}),
		_merge(guard, {"y": -8.0, "crouch": 4.0, "lean": 3.0, "fx": 5.0, "fy": -11.0, "sa": 1.62, "bx": -9.0, "by": -29.0, "ffx": 7.0, "ffy": -11.0, "fbx": -7.0, "fby": -9.0}),
	], 18.0, false, remap)

	# Heavy Hammer animations (two-handed hammer from PFRig)
	var h_rest := _merge(PFActor.READY, {"weapon": "hammer", "two": true, "sa": 0.62, "fx": 11.0, "fy": -21.0, "crouch": 3.5})
	_add_anim(sf, "hammer_idle", [
		_merge(h_rest, {"crouch": 3.5, "fy": -21.0}),
		_merge(h_rest, {"crouch": 4.8, "fy": -19.5, "sa": 0.68}),
	], 4.5, true, remap)

	_add_anim(sf, "hammer_run", [
		_merge(h_rest, {"lean": 4.0, "crouch": 4.5, "ffx": 9.0, "ffy": -5.0, "fbx": -9.0, "fby": -2.0, "fx": 4.0, "fy": -21.0, "sa": 0.85, "toeB": true}),
		_merge(h_rest, {"lean": 5.0, "crouch": 5.5, "ffx": 3.0, "ffy": -1.5, "fbx": -3.0, "fby": -7.0, "fx": 5.0, "fy": -20.0, "sa": 0.92}),
		_merge(h_rest, {"lean": 4.0, "crouch": 4.5, "ffx": -9.0, "ffy": -2.0, "fbx": 9.0, "fby": -5.0, "fx": 4.0, "fy": -21.0, "sa": 0.85, "toeF": true}),
		_merge(h_rest, {"lean": 5.0, "crouch": 5.5, "ffx": -3.0, "ffy": -7.0, "fbx": 3.0, "fby": -1.5, "fx": 5.0, "fy": -20.0, "sa": 0.90}),
	], 10.0, true, remap)

	_add_anim(sf, "hammer_jump", [
		_merge(h_rest, {"y": -6.0, "lean": 2.0, "crouch": 4.0, "ffx": 7.0, "ffy": -9.0, "fbx": -6.0, "fby": -4.0, "fx": 6.0, "fy": -35.0, "sa": -1.85}),
	], 8.0, false, remap)

	_add_anim(sf, "hammer_fall", [
		_merge(h_rest, {"y": -6.0, "lean": -1.0, "crouch": 2.0, "ffx": 5.0, "ffy": -3.0, "fbx": -7.0, "fby": -5.0, "fx": 8.0, "fy": -28.0, "sa": -0.9}),
	], 8.0, true, remap)

	_add_anim(sf, "hammer_swing", [
		_merge(h_rest, {"crouch": 5.0, "lean": -4.0, "fx": 16.0, "fy": -28.0, "sa": -1.25}),
		_merge(h_rest, {"crouch": 2.0, "lean": 5.0, "fx": 19.0, "fy": -26.0, "sa": 0.15, "ffx": 12.0, "fbx": -10.0}),
		_merge(h_rest, {"crouch": 6.0, "lean": 6.0, "fx": 15.0, "fy": -18.0, "sa": 0.72, "ffx": 11.0, "fbx": -10.0}),
	], 14.0, false, remap)

	_add_anim(sf, "hammer_slam", [
		_merge(h_rest, {"crouch": 0.0, "lean": -3.0, "fx": 3.0, "fy": -41.0, "sa": -2.1, "ffx": 8.0, "ffy": -8.0, "fbx": -5.0, "toeB": true}),
		_merge(h_rest, {"y": -3.0, "crouch": -1.0, "lean": 2.0, "fx": 13.0, "fy": -41.0, "sa": -1.2, "ffx": 11.0, "ffy": -8.0}),
		_merge(h_rest, {"y": -1.0, "crouch": 3.0, "lean": 5.0, "fx": 19.0, "fy": -30.0, "sa": -0.15, "ffx": 13.0}),
		_merge(h_rest, {"crouch": 7.0, "lean": 6.0, "fx": 14.0, "fy": -19.0, "sa": 0.62, "ffx": 11.0, "fbx": -10.0}),
	], 16.0, false, remap)

	_cache["hero"] = sf
	return sf


static func get_enemy_frames(kind: String = "raider") -> SpriteFrames:
	var cache_key := "enemy_%s" % kind
	if _cache.has(cache_key):
		return _cache[cache_key]

	var presets := {
		"raider": {
			"weapon": "dagger", "fx": 11.0, "fy": -20.0, "sa": -0.65, "two": false, "walk_fps": 10.0,
			"pal": {"A": "#c6788e", "B": "#8c3b54", "C": "#5c2238", "D": "#3a1324", "E": "#4e3447", "F": "#342031", "G": "#211220", "J": "#1a0e18", "m": "#ff2e4d"},
		},
		"brute": {
			"weapon": "greatsword", "fx": 10.0, "fy": -22.0, "sa": -1.1, "two": true, "walk_fps": 8.0,
			"pal": {"A": "#d4889c", "B": "#9e4d63", "C": "#6b2d42", "D": "#45192b", "E": "#4e3447", "F": "#342031", "G": "#211220", "J": "#1a0e18", "m": "#ff8c2a"},
		},
		"archer": {
			"weapon": "bow", "fx": 13.0, "fy": -24.0, "sa": 0.0, "two": false, "walk_fps": 10.0,
			"pal": {"A": "#7fd4b8", "B": "#469682", "C": "#296058", "D": "#173838", "E": "#324d4a", "F": "#1e3333", "G": "#122022", "J": "#0d1618", "m": "#ffd84a"},
		},
		"bomber": {
			"weapon": "claw", "fx": 12.0, "fy": -19.0, "sa": 0.2, "two": false, "walk_fps": 13.0,
			"pal": {"A": "#ffbe7a", "B": "#d6682c", "C": "#8c3219", "D": "#4d1712", "E": "#5c2e1e", "F": "#3a1b14", "G": "#240f0c", "J": "#1a0a08", "m": "#fff3a6"},
		},
		"boss": {
			"weapon": "hammer", "fx": 11.0, "fy": -22.0, "sa": 0.55, "two": true, "walk_fps": 7.5,
			"pal": {"A": "#d8c4ff", "B": "#8b66cc", "C": "#513485", "D": "#2c1952", "E": "#4a3868", "F": "#2d2045", "G": "#1a112b", "J": "#120b1f", "m": "#ffd84a"},
		},
	}
	var cfg: Dictionary = presets.get(kind, presets["raider"])
	var remap := _build_palette_remap(cfg["pal"])
	var two_hand := bool(cfg["two"])
	var base := _merge(PFActor.READY, {
		"weapon": str(cfg["weapon"]),
		"two": two_hand,
		"fx": float(cfg["fx"]),
		"fy": float(cfg["fy"]),
		"sa": float(cfg["sa"]),
	})

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	_add_anim(sf, "idle", [
		_merge(base, {"crouch": 3.5}),
		_merge(base, {"crouch": 4.8, "fy": float(cfg["fy"]) + 1.0}),
	], 4.0, true, remap)

	_add_anim(sf, "walk", [
		_merge(base, {"lean": 3.5, "crouch": 4.0, "ffx": 8.0, "ffy": -4.0, "fbx": -8.0, "fby": -1.5}),
		_merge(base, {"lean": 4.0, "crouch": 5.0, "ffx": 2.0, "ffy": -1.0, "fbx": -2.0, "fby": -6.0}),
		_merge(base, {"lean": 3.5, "crouch": 4.0, "ffx": -8.0, "ffy": -1.5, "fbx": 8.0, "fby": -4.0}),
		_merge(base, {"lean": 4.0, "crouch": 5.0, "ffx": -2.0, "ffy": -6.0, "fbx": 2.0, "fby": -1.0}),
	], float(cfg["walk_fps"]), true, remap)

	if kind == "archer":
		_add_anim(sf, "windup", [
			_merge(base, {"lean": -2.0, "crouch": 4.0, "fx": 14.0, "fy": -24.0, "bx": 2.0, "by": -24.0, "sa": 0.0}),
			_merge(base, {"lean": -3.0, "crouch": 4.5, "fx": 15.0, "fy": -24.0, "bx": -3.0, "by": -24.0, "sa": 0.0}),
		], 8.0, false, remap)
		_add_anim(sf, "attack", [
			_merge(base, {"lean": 1.0, "crouch": 3.5, "fx": 16.0, "fy": -24.0, "bx": -6.0, "by": -25.0, "sa": -0.08}),
			_merge(base, {"lean": 0.0, "crouch": 3.5, "fx": 13.0, "fy": -24.0, "bx": 4.0, "by": -22.0, "sa": 0.0}),
		], 12.0, false, remap)
	else:
		_add_anim(sf, "windup", [
			_merge(base, {"lean": -4.5, "crouch": 5.0, "fx": -3.0 if two_hand else -6.0, "fy": -38.0 if two_hand else -34.0, "sa": -2.2 if two_hand else -2.55, "bx": 8.0, "by": -24.0, "armsFront": two_hand}),
			_merge(base, {"lean": -5.5, "crouch": 5.5, "fx": 2.0 if two_hand else -7.0, "fy": -41.0 if two_hand else -36.0, "sa": -2.0 if two_hand else -2.7, "bx": 9.0, "by": -25.0, "armsFront": two_hand}),
		], 8.0, false, remap)
		_add_anim(sf, "attack", [
			_merge(base, {"lean": 5.0, "crouch": 3.0, "fx": 17.0, "fy": -31.0, "sa": -1.0, "bx": -8.0, "by": -23.0, "ffx": 12.0, "fbx": -9.0}),
			_merge(base, {"lean": 6.0, "crouch": 6.0, "fx": 19.0, "fy": -18.0, "sa": 0.65, "bx": -9.0, "by": -22.0, "ffx": 13.0, "fbx": -10.0, "toeB": true}),
			_merge(base, {"lean": 3.0, "crouch": 4.0, "fx": 14.0, "fy": -20.0, "sa": 0.15, "bx": -5.0, "by": -20.0}),
		], 14.0, false, remap)

	_add_anim(sf, "hurt", [
		_merge(base, {"y": -2.0, "lean": -6.5, "crouch": 3.0, "fx": -5.0, "fy": -29.0, "bx": 10.0, "by": -26.0, "sa": -2.0, "ffx": 6.0, "fbx": -8.0}),
		_merge(base, {"lean": -4.0, "crouch": 4.0, "fx": -3.0, "fy": -25.0, "bx": 8.0, "by": -23.0, "sa": -1.5}),
	], 10.0, false, remap)

	_add_anim(sf, "dead", [
		_merge(base, {"lean": -9.0, "crouch": 10.0, "fx": -8.0, "fy": -16.0, "bx": 9.0, "by": -14.0, "sa": -2.4, "ffx": 9.0, "fbx": -8.0}),
		_merge(base, {"lean": -12.0, "crouch": 14.0, "fx": -11.0, "fy": -8.0, "bx": 10.0, "by": -7.0, "sa": -2.7, "ffx": 12.0, "fbx": -10.0}),
	], 10.0, false, remap)

	_cache[cache_key] = sf
	return sf


static func get_straw_dummy_texture() -> ImageTexture:
	if _dummy_tex != null:
		return _dummy_tex
	PFAct._ensure_init()
	var w := PFAct.TW
	var h := PFAct.TH
	var buf := PFAct._dummy_buf
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	for i in w * h:
		var c := buf[i]
		var j := i * 4
		if c == 0:
			bytes[j] = 0
			bytes[j + 1] = 0
			bytes[j + 2] = 0
			bytes[j + 3] = 0
		else:
			bytes[j] = c & 255
			bytes[j + 1] = (c >> 8) & 255
			bytes[j + 2] = (c >> 16) & 255
			bytes[j + 3] = (c >> 24) & 255
	img.set_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	_dummy_tex = ImageTexture.create_from_image(img)
	return _dummy_tex


static func _fx_slug(key: String) -> String:
	return key.replace("/", "_")


static func resolve_fx_key(effect_id: String, opts: Dictionary = {}) -> String:
	var pal := str(opts.get("palette", ""))
	if effect_id == "melee/sword-slash":
		if pal == "cyber":
			return "slash_cyber"
		if pal == "gold":
			return "slash_gold"
		if pal == "blood":
			return "slash_blood"
		return "slash_default"
	if effect_id == "impacts/hit-spark":
		if pal == "blood":
			return "hit_blood"
		if pal == "arcane":
			return "hit_arcane"
		return "hit_default"
	if effect_id == "ice/frost-nova":
		return "frost_nova"
	if effect_id == "explosions/small-explosion":
		return "small_explosion"
	if effect_id == "explosions/cartoon-pow":
		return "cartoon_pow"
	if effect_id == "melee/hammer-smash":
		return "hammer_smash"
	if effect_id == "lightning/lightning-strike":
		return "lightning_strike"
	if FX_BAKE_SPECS.has(effect_id):
		return effect_id
	return ""


static func _slice_atlas_frames(tex: Texture2D, bw: int, bh: int, frame_count: int, grid_cols: int, fps: float, loop: bool) -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("play")
	sf.set_animation_speed("play", fps)
	sf.set_animation_loop("play", loop)
	for i in frame_count:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2((i % grid_cols) * bw, int(i / grid_cols) * bh, bw, bh)
		sf.add_frame("play", at)
	return sf


static func bake_fx_preset(key: String, save_to_disk: bool = true) -> Dictionary:
	if not FX_BAKE_SPECS.has(key):
		return {}
	var spec: Dictionary = FX_BAKE_SPECS[key]
	var fx := PFRegistry.get_effect(str(spec["id"]))
	if fx == null:
		return {}
	var meta := fx.get_fx_meta()
	var sz: Vector2i = meta.get("size", Vector2i(128, 128))
	var orig: Vector2i = meta.get("origin", sz / 2)
	var bw := sz.x
	var bh := sz.y
	var fps := float(spec.get("fps", meta.get("fps", 24.0)))
	var dur := float(meta.get("duration", 1.0))
	if spec.has("duration_cap"):
		dur = minf(dur, float(spec["duration_cap"]))
	var frame_count := maxi(1, roundi(dur * fps))
	var loop := bool(meta.get("loop", false))
	var grid_cols := mini(int(spec.get("cols", 8)), frame_count)
	var grid_rows := ceili(float(frame_count) / float(grid_cols))

	var light_k := float(spec.get("light", 1.1))
	var opts := {
		"x": 0.0,
		"y": 0.0,
		"flip": false,
		"angle": deg_to_rad(float(spec.get("angle_deg", 0.0))),
		"light": light_k,
	}
	if spec.has("seed"):
		opts["seed"] = int(spec["seed"])
	var pal := str(spec.get("palette", ""))
	if not pal.is_empty() and PFColor.PAL.has(pal):
		opts["palette"] = PFColor.PAL[pal]

	var inst := PFFx.PFFxInstance.new(fx, opts)
	var temp_frame := PFFrame.new(bw, bh, -orig.x, -orig.y)
	var sheet := Image.create(grid_cols * bw, grid_rows * bh, false, Image.FORMAT_RGBA8)
	var cell_img: Image = null
	var dt := 1.0 / fps

	for i in frame_count:
		temp_frame.clear()
		inst.draw(temp_frame)
		cell_img = temp_frame.update_image(cell_img, -1, light_k)
		sheet.blit_rect(cell_img, Rect2i(0, 0, bw, bh), Vector2i((i % grid_cols) * bw, int(i / grid_cols) * bh))
		inst.update(dt)

	if save_to_disk:
		var slug := _fx_slug(key)
		var abs_dir := ProjectSettings.globalize_path(FX_BAKE_DIR)
		DirAccess.make_dir_recursive_absolute(abs_dir)
		sheet.save_png(abs_dir.path_join("fx_%s.png" % slug))
		var meta_dict := {
			"w": bw, "h": bh, "ox": orig.x, "oy": orig.y,
			"fps": fps, "loop": loop, "frames": frame_count, "cols": grid_cols,
		}
		var fa := FileAccess.open(abs_dir.path_join("fx_%s.json" % slug), FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(meta_dict))
			fa.close()

	var tex := ImageTexture.create_from_image(sheet)
	var entry := {
		"frames": _slice_atlas_frames(tex, bw, bh, frame_count, grid_cols, fps, loop),
		"w": bw, "h": bh, "ox": orig.x, "oy": orig.y, "loop": loop,
	}
	_fx_cache[key] = entry
	return entry


static func bake_all_fx(save_to_disk: bool = true) -> int:
	var count := 0
	for k in FX_BAKE_SPECS.keys():
		if not bake_fx_preset(str(k), save_to_disk).is_empty():
			count += 1
	return count


static func get_fx_entry(key: String) -> Dictionary:
	if _fx_cache.has(key):
		return _fx_cache[key]
	var slug := _fx_slug(key)
	var png_res := "%sfx_%s.png" % [FX_BAKE_DIR, slug]
	var json_res := "%sfx_%s.json" % [FX_BAKE_DIR, slug]
	if FileAccess.file_exists(json_res) and FileAccess.file_exists(png_res):
		var fa := FileAccess.open(json_res, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(fa.get_as_text()) if fa != null else null
		if fa != null:
			fa.close()
		if parsed is Dictionary:
			var m: Dictionary = parsed
			var tex: Texture2D = null
			if ResourceLoader.exists(png_res):
				tex = ResourceLoader.load(png_res) as Texture2D
			if tex == null:
				var img := Image.load_from_file(ProjectSettings.globalize_path(png_res))
				if img != null:
					tex = ImageTexture.create_from_image(img)
			if tex != null:
				var bw := int(m["w"])
				var bh := int(m["h"])
				var frames := int(m["frames"])
				var cols := int(m["cols"])
				var fps := float(m["fps"])
				var loop := bool(m["loop"])
				var entry := {
					"frames": _slice_atlas_frames(tex, bw, bh, frames, cols, fps, loop),
					"w": bw, "h": bh, "ox": int(m["ox"]), "oy": int(m["oy"]), "loop": loop,
				}
				_fx_cache[key] = entry
				return entry
	return bake_fx_preset(key, false)
