class_name PFFrame
extends RefCounted

var w: int
var h: int
var ox: int
var oy: int
var color: PackedInt32Array
var light: PackedInt32Array
var _rgba_cache: PackedByteArray


func _init(width: int = 128, height: int = 128, origin_x: int = 0, origin_y: int = 0) -> void:
	resize(width, height, origin_x, origin_y)


func resize(width: int, height: int, origin_x: int = 0, origin_y: int = 0) -> void:
	w = maxi(1, width)
	h = maxi(1, height)
	ox = origin_x
	oy = origin_y
	var n := w * h
	color.resize(n)
	light.resize(n)
	_rgba_cache.resize(n * 4)
	clear()


func clear() -> void:
	color.fill(0)
	light.fill(0)


func composite_bytes(bg_color: int = -1, light_k: float = 1.0) -> PackedByteArray:
	var n := w * h
	var out := _rgba_cache
	var has_bg := bg_color != -1
	var bg_r := bg_color & 255
	var bg_g := (bg_color >> 8) & 255
	var bg_b := (bg_color >> 16) & 255

	for i in n:
		var c := color[i]
		var l := light[i] & 0xFFFFFF
		var j := i * 4

		if c == 0 and l == 0:
			if has_bg:
				out[j] = bg_r
				out[j + 1] = bg_g
				out[j + 2] = bg_b
				out[j + 3] = 255
			else:
				out[j] = 0
				out[j + 1] = 0
				out[j + 2] = 0
				out[j + 3] = 0
			continue

		var ca := (c >> 24) & 255
		var r: float
		var g: float
		var b: float
		var a: float

		if ca == 255:
			r = float(c & 255)
			g = float((c >> 8) & 255)
			b = float((c >> 16) & 255)
			a = 255.0
		elif not has_bg:
			r = float(c & 255)
			g = float((c >> 8) & 255)
			b = float((c >> 16) & 255)
			a = float(ca)
		else:
			var f := float(ca) / 255.0
			var inv_f := 1.0 - f
			r = float(c & 255) * f + float(bg_r) * inv_f
			g = float((c >> 8) & 255) * f + float(bg_g) * inv_f
			b = float((c >> 16) & 255) * f + float(bg_b) * inv_f
			a = 255.0

		if l != 0:
			var lr := float(l & 255) * light_k
			var lg := float((l >> 8) & 255) * light_k
			var lb := float((l >> 16) & 255) * light_k
			if a < 255.0:
				var pa := a / 255.0
				var pr := r * pa + lr
				var pg := g * pa + lg
				var pb := b * pa + lb
				var na := minf(1.0, maxf(pa, maxf(lr, maxf(lg, lb)) / 255.0))
				if na > 0.0:
					r = minf(255.0, pr / na)
					g = minf(255.0, pg / na)
					b = minf(255.0, pb / na)
					a = na * 255.0
			else:
				r = minf(255.0, r + lr)
				g = minf(255.0, g + lg)
				b = minf(255.0, b + lb)

		out[j] = clampi(int(r), 0, 255)
		out[j + 1] = clampi(int(g), 0, 255)
		out[j + 2] = clampi(int(b), 0, 255)
		out[j + 3] = clampi(int(a), 0, 255)

	return out


func update_image(img: Image, bg_color: int = -1, light_k: float = 1.0) -> Image:
	var bytes := composite_bytes(bg_color, light_k)
	if img == null or img.get_width() != w or img.get_height() != h or img.get_format() != Image.FORMAT_RGBA8:
		return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	img.set_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	return img
