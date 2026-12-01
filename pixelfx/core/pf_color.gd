class_name PFColor
extends RefCounted

# Packed 32-bit color layout matching Image.FORMAT_RGBA8 on little-endian:
# byte 0 = R, byte 1 = G, byte 2 = B, byte 3 = A
const WHITE := -1 # 0xFFFFFFFF -> (255, 255, 255, 255)
const BLACK := -16777216 # 0xFF000000 -> (0, 0, 0, 255)
const INK := -15726069 # #0b0a10
const PATCH := -3000075 # #f53cd1

const PAL := {
	"fire": ["#1f0b10", "#4a1118", "#8c1d1c", "#cc3a1a", "#f2701f", "#ffae35", "#ffe27a", "#fff8d6"],
	"ember": ["#1a0a0e", "#3d1012", "#701a14", "#a8301a", "#e0561e", "#ff8a2a", "#ffc46a"],
	"lava": ["#14060a", "#380a10", "#6e1210", "#ac2410", "#e8501a", "#ff8c2a", "#ffd25a"],
	"smoke": ["#0e0c12", "#1d1a22", "#2e2a35", "#433e4b", "#5c5664", "#7b7484", "#a39cab"],
	"dust": ["#1c1610", "#33281c", "#4f3f2c", "#6e5a40", "#927a58", "#b89f78", "#dcc8a2"],
	"ice": ["#0c1430", "#162c5c", "#1f4f94", "#2f7fcc", "#58b4ec", "#9bdcff", "#d8f4ff", "#ffffff"],
	"water": ["#081830", "#0e2e5a", "#14508c", "#1c76bc", "#36a2e0", "#78ccf4", "#c4ecff", "#ffffff"],
	"electric": ["#0a0f2e", "#172a78", "#2550d0", "#3f8cff", "#7cc8ff", "#c8f0ff", "#ffffff"],
	"volt": ["#24160a", "#5e3a0c", "#a8680f", "#e8a218", "#ffd23c", "#fff08a", "#ffffff"],
	"poison": ["#0d1a0c", "#173a14", "#265e18", "#3f8a1e", "#6cb82a", "#a8e04a", "#e0ff8a"],
	"holy": ["#2a1c08", "#5a3e10", "#9a6c18", "#d8a428", "#ffd84a", "#fff09a", "#fffbe6", "#ffffff"],
	"heal": ["#08201a", "#0f3f2c", "#17663e", "#24924e", "#3ec466", "#7ee88a", "#c8ffc4", "#ffffff"],
	"arcane": ["#140a26", "#2b1252", "#481c88", "#6b2cc0", "#9a48ec", "#c684ff", "#ecc8ff", "#ffffff"],
	"shadow": ["#050308", "#0f0a18", "#1c1230", "#2c1a4a", "#432468", "#5e3290", "#8048b8", "#a970e0"],
	"blood": ["#14040a", "#3a0a14", "#6a101c", "#a01824", "#d42a30", "#ff5a50", "#ff9a8a"],
	"earth": ["#140e0a", "#2a1e14", "#47321e", "#69492a", "#8e6638", "#b88a52", "#dcb47c"],
	"stone": ["#0e0e12", "#1c1c24", "#2c2c38", "#42424f", "#5c5c6b", "#7d7d8c", "#a4a4b2", "#d0d0da"],
	"gold": ["#1e1206", "#4a2c08", "#86520c", "#c48412", "#f0b424", "#ffe066", "#fff6c4", "#ffffff"],
	"leaf": ["#0c1a0e", "#163418", "#225224", "#357530", "#4f9a3a", "#7cc048", "#b4e070", "#e4ffb0"],
	"wood": ["#160c06", "#2e1a0c", "#4a2c14", "#6a421e", "#8e5c2c", "#b47c40", "#d8a464"],
	"metal": ["#0c0e14", "#1c2230", "#2e3648", "#4a5468", "#6e7a90", "#9aa6ba", "#d0d8e6", "#ffffff"],
	"bone": ["#1a1814", "#3a352c", "#5e5648", "#8a806c", "#b8ad96", "#e4dcc8", "#fffaf0"],
	"neon": ["#1a0516", "#3d0a33", "#701560", "#b0228f", "#f53cd1", "#ff86e6", "#ffd2f6", "#ffffff"],
	"cyber": ["#041418", "#08303a", "#0c5260", "#108088", "#18b4b0", "#4ce8d8", "#b4fff0", "#ffffff"],
	"matrix": ["#020a04", "#05200c", "#0a3c16", "#106624", "#1a9a34", "#3cd650", "#a4ffa8", "#e8ffe8"],
	"candy": ["#ff4a5a", "#ff9a2a", "#ffe03c", "#5ad84a", "#3cc8ff", "#7a6cff", "#f53cd1"],
	"night": ["#07060d", "#0c0a18", "#131026", "#1b1734", "#241f44", "#2f2956"],
}


static func rgb(r: int, g: int, b: int) -> int:
	return rgba(r, g, b, 255)


static func rgba(r: int, g: int, b: int, a: int) -> int:
	var val := (r & 255) | ((g & 255) << 8) | ((b & 255) << 16) | ((a & 255) << 24)
	if (val & 0x80000000) != 0:
		val -= 0x100000000
	return val


static func red(c: int) -> int:
	return c & 255


static func green(c: int) -> int:
	return (c >> 8) & 255


static func blue(c: int) -> int:
	return (c >> 16) & 255


static func alpha(c: int) -> int:
	return (c >> 24) & 255


static func hex(h: Variant) -> int:
	if h is int:
		return h
	if h is Color:
		var col: Color = h
		return rgba(roundi(col.r * 255.0), roundi(col.g * 255.0), roundi(col.b * 255.0), roundi(col.a * 255.0))
	var s := str(h).strip_edges()
	if s.begins_with("#"):
		s = s.substr(1)
	if s.length() == 3:
		s = s[0] + s[0] + s[1] + s[1] + s[2] + s[2]
	if s.length() < 6:
		return 0
	var v := s.substr(0, 6).hex_to_int()
	return rgb((v >> 16) & 255, (v >> 8) & 255, v & 255)


static func to_hex(c: int) -> String:
	return "#%02x%02x%02x" % [red(c), green(c), blue(c)]


static func to_godot_color(c: int) -> Color:
	return Color8(red(c), green(c), blue(c), alpha(c))


static func mix_col(a: int, b: int, t: float) -> int:
	t = clampf(t, 0.0, 1.0)
	var r := int(float(red(a)) + float(red(b) - red(a)) * t)
	var g := int(float(green(a)) + float(green(b) - green(a)) * t)
	var bl := int(float(blue(a)) + float(blue(b) - blue(a)) * t)
	return rgb(r, g, bl)


static func scale_col(c: int, k: float) -> int:
	return rgb(
		mini(255, int(float(red(c)) * k)),
		mini(255, int(float(green(c)) * k)),
		mini(255, int(float(blue(c)) * k))
	)


static func luma(c: int) -> float:
	return (0.299 * float(red(c)) + 0.587 * float(green(c)) + 0.114 * float(blue(c))) / 255.0


static func ramp(list: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(list.size())
	for i in list.size():
		out[i] = hex(list[i])
	return out


static func fit(list: Variant, n: int) -> PackedInt32Array:
	var src := PackedInt32Array()
	if list is PackedInt32Array:
		src = list
	elif list is Array:
		src = ramp(list)
	if src.size() == n:
		return src
	var out := PackedInt32Array()
	if src.is_empty():
		out.resize(n)
		return out
	out.resize(n)
	var denom := maxi(1, n - 1)
	for i in n:
		var idx := roundi(float(i * (src.size() - 1)) / float(denom))
		out[i] = src[idx]
	return out


static func at(r: PackedInt32Array, t: float) -> int:
	if r.is_empty():
		return 0
	var idx := clampi(int(floor(t * float(r.size()))), 0, r.size() - 1)
	return r[idx]


static func blend_ramp(r: PackedInt32Array, t: float) -> int:
	if r.is_empty():
		return 0
	if r.size() == 1:
		return r[0]
	var x := clampf(t, 0.0, 1.0) * float(r.size() - 1)
	var i := mini(r.size() - 2, int(floor(x)))
	return mix_col(r[i], r[i + 1], x - float(i))


static func reverse_ramp(r: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := r.size()
	out.resize(n)
	for i in n:
		out[i] = r[n - 1 - i]
	return out
