class_name HD2DTextures
extends RefCounted

## Procedural pixel-art textures, normal/roughness maps, and water shader
## for the HD-2D sample scene. All textures use Nearest sampling.


static func make_stone_tile_material(uv_scale: Vector3 = Vector3(1, 1, 1), tint: Color = Color.WHITE) -> StandardMaterial3D:
	var size := 32
	var albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var height := Image.create(size, size, false, Image.FORMAT_RF)
	var rough := Image.create(size, size, false, Image.FORMAT_L8)

	var rng := RandomNumberGenerator.new()
	rng.seed = 1042

	var c_mortar := Color("#232533")
	var c_base := Color("#464b63")
	var c_hi := Color("#5c6380")
	var c_lo := Color("#35394d")

	for y in size:
		for x in size:
			var row := y / 8
			var offset_x := 8 if (row % 2 == 1) else 0
			var bx := (x + offset_x) % 16
			var by := y % 8
			var is_mortar := (bx == 0 or by == 0)

			var col: Color
			var h: float
			var r: float
			if is_mortar:
				col = c_mortar
				h = 0.2
				r = 0.95
			else:
				var noise := rng.randf()
				if by == 1 or bx == 1:
					col = c_hi if noise > 0.25 else c_base
					h = 0.85
					r = 0.62
				elif by == 7 or bx == 15:
					col = c_lo
					h = 0.52
					r = 0.82
				else:
					if noise < 0.15:
						col = c_lo
						h = 0.60
					elif noise > 0.85:
						col = c_hi
						h = 0.78
					else:
						col = c_base
						h = 0.68 + rng.randf_range(-0.04, 0.04)
					r = 0.72 + rng.randf_range(-0.06, 0.06)

			albedo.set_pixel(x, y, col * tint)
			height.set_pixel(x, y, Color(h, h, h, 1.0))
			rough.set_pixel(x, y, Color(r, r, r, 1.0))

	return _build_pbr_material(albedo, height, rough, uv_scale, 0.7)


static func make_grass_material(uv_scale: Vector3 = Vector3(1, 1, 1)) -> StandardMaterial3D:
	var size := 32
	var albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var height := Image.create(size, size, false, Image.FORMAT_RF)
	var rough := Image.create(size, size, false, Image.FORMAT_L8)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2077

	var palette := [
		Color("#253b37"),
		Color("#2e4d42"),
		Color("#3a614c"),
		Color("#4a7554"),
		Color("#1f302e"),
	]

	for y in size:
		for x in size:
			var n := rng.randf()
			var idx := 1
			var h := 0.55
			if n < 0.18:
				idx = 4
				h = 0.42
			elif n < 0.45:
				idx = 0
				h = 0.50
			elif n < 0.78:
				idx = 1
				h = 0.58
			elif n < 0.93:
				idx = 2
				h = 0.68
			else:
				idx = 3
				h = 0.78

			# Occasional tiny moss/clover tuft
			if (x * 7 + y * 13) % 29 == 0:
				idx = 3
				h = 0.82

			albedo.set_pixel(x, y, palette[idx])
			height.set_pixel(x, y, Color(h, h, h, 1.0))
			rough.set_pixel(x, y, Color(0.92, 0.92, 0.92, 1.0))

	return _build_pbr_material(albedo, height, rough, uv_scale, 0.5)


static func make_wall_material(uv_scale: Vector3 = Vector3(1, 1, 1), tint: Color = Color.WHITE) -> StandardMaterial3D:
	var size := 32
	var albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var height := Image.create(size, size, false, Image.FORMAT_RF)
	var rough := Image.create(size, size, false, Image.FORMAT_L8)

	var rng := RandomNumberGenerator.new()
	rng.seed = 3311

	for y in size:
		for x in size:
			var row := y / 16
			var ox := 8 if (row % 2 == 1) else 0
			var bx := (x + ox) % 16
			var by := y % 16
			var edge := (bx == 0 or by == 0)
			var col: Color
			var h: float
			if edge:
				col = Color("#1b1d29")
				h = 0.22
			elif by == 1:
				col = Color("#4a506b")
				h = 0.85
			elif by == 15:
				col = Color("#26293a")
				h = 0.45
			else:
				var jitter := rng.randf_range(-0.04, 0.04)
				col = Color(0.21 + jitter, 0.23 + jitter, 0.31 + jitter)
				h = 0.68 + jitter
			albedo.set_pixel(x, y, col * tint)
			height.set_pixel(x, y, Color(h, h, h, 1.0))
			rough.set_pixel(x, y, Color(0.84, 0.84, 0.84, 1.0))

	return _build_pbr_material(albedo, height, rough, uv_scale, 0.8)


static func make_wood_material(uv_scale: Vector3 = Vector3(1, 1, 1)) -> StandardMaterial3D:
	var size := 32
	var albedo := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var height := Image.create(size, size, false, Image.FORMAT_RF)
	var rough := Image.create(size, size, false, Image.FORMAT_L8)

	var rng := RandomNumberGenerator.new()
	rng.seed = 4096

	for y in size:
		for x in size:
			var plank_y := y % 8
			var seam := (plank_y == 0) or (x == 0 and (y / 8) % 2 == 0) or (x == 16 and (y / 8) % 2 == 1)
			var col: Color
			var h: float
			if seam:
				col = Color("#241712")
				h = 0.25
			elif plank_y == 1:
				col = Color("#6e4733")
				h = 0.82
			else:
				var grain := sin(float(x) * 0.65 + float(y / 8) * 1.9) * 0.03 + rng.randf_range(-0.02, 0.02)
				col = Color(0.35 + grain, 0.22 + grain * 0.7, 0.16 + grain * 0.5)
				h = 0.66 + grain
			albedo.set_pixel(x, y, col)
			height.set_pixel(x, y, Color(h, h, h, 1.0))
			rough.set_pixel(x, y, Color(0.76, 0.76, 0.76, 1.0))

	return _build_pbr_material(albedo, height, rough, uv_scale, 0.6)


static func make_water_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.14, 0.48, 0.62, 0.84);
uniform vec4 deep_color : source_color = vec4(0.05, 0.18, 0.30, 0.92);
uniform vec4 sparkle_color : source_color = vec4(0.85, 0.96, 1.0, 1.0);
uniform float pixel_density = 24.0;
uniform float flow_speed = 0.45;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 px_uv = floor(UV * vec2(pixel_density * 3.0, pixel_density)) / vec2(pixel_density * 3.0, pixel_density);
	float t = TIME * flow_speed;

	float w1 = sin(px_uv.x * 26.0 + t * 2.4 + sin(px_uv.y * 12.0 - t));
	float w2 = cos(px_uv.y * 30.0 - t * 1.9 + px_uv.x * 8.0);
	float wave = (w1 + w2) * 0.5;

	float edge = smoothstep(0.0, 0.16, UV.y) * smoothstep(1.0, 0.84, UV.y);
	vec4 base = mix(shallow_color, deep_color, edge * 0.75);

	float crest = step(0.68, wave);
	float sparkle = step(0.955, hash21(px_uv + floor(TIME * 3.0) * 0.13) + wave * 0.08);

	ALBEDO = mix(base.rgb, sparkle_color.rgb, crest * 0.18);
	ALPHA = base.a;
	ROUGHNESS = 0.12;
	METALLIC = 0.15;
	NORMAL_MAP_DEPTH = 0.6;
	EMISSION = sparkle_color.rgb * (sparkle * 1.35 + crest * 0.10);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func _build_pbr_material(
	albedo_img: Image,
	height_img: Image,
	rough_img: Image,
	uv_scale: Vector3,
	normal_scale: float
) -> StandardMaterial3D:
	var normal_img := height_img.duplicate()
	normal_img.bump_map_to_normal_map(2.5)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(albedo_img)
	mat.normal_enabled = true
	mat.normal_scale = normal_scale
	mat.normal_texture = ImageTexture.create_from_image(normal_img)
	mat.roughness_texture = ImageTexture.create_from_image(rough_img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	return mat
