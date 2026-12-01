class_name DamageNumber
extends Sprite2D

var _vel := Vector2.ZERO
var _life := 0.58
var _age := 0.0


static func spawn(parent: Node, world_pos: Vector2, text_str: String, fill_color: Color = Color(1.0, 0.95, 0.55), big: bool = false) -> DamageNumber:
	if parent == null:
		return null
	var dn := DamageNumber.new()
	dn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dn.texture = _render_text_tex(text_str, "big" if big else "mini", fill_color, Color(0.06, 0.05, 0.1, 1.0))
	dn.position = Vector2(roundf(world_pos.x), roundf(world_pos.y))
	dn.z_index = 40
	dn._vel = Vector2(randf_range(-18.0, 18.0), -62.0 if big else -48.0)
	parent.add_child(dn)
	return dn


static func _render_text_tex(text_str: String, font_name: String, fill: Color, outline: Color) -> ImageTexture:
	var f := PFFont.get_font(font_name)
	var tw := PFFont.text_width(text_str, font_name)
	var th := int(f["h"])
	var w := maxi(1, tw + 2)
	var h := th + 2
	var mask := PackedByteArray()
	mask.resize(w * h)
	mask.fill(0)

	PFFont.raster_text(text_str, font_name, func(px: int, py: int) -> void:
		var ix := px + 1
		var iy := py + 1
		if ix >= 0 and iy >= 0 and ix < w and iy < h:
			mask[iy * w + ix] = 1
	)

	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	for y in h:
		for x in w:
			if mask[y * w + x] == 1:
				img.set_pixel(x, y, fill)
			else:
				var near := false
				for dy: int in [-1, 0, 1]:
					for dx: int in [-1, 0, 1]:
						if dx == 0 and dy == 0:
							continue
						var nx := x + dx
						var ny := y + dy
						if nx >= 0 and ny >= 0 and nx < w and ny < h and mask[ny * w + nx] == 1:
							near = true
							break
					if near:
						break
				if near:
					img.set_pixel(x, y, outline)

	return ImageTexture.create_from_image(img)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		queue_free()
		return
	_vel.y += 140.0 * delta
	position += _vel * delta
	var u := _age / _life
	modulate.a = 1.0 - maxf(0.0, (u - 0.55) / 0.45)
