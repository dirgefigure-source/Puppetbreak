class_name HD2DSprite
extends MeshInstance3D

## QuadMesh-based 3D pixel sprite with Nearest filtering, alpha-scissor shadows,
## SpriteFrames playback, and consistent lighting across Vulkan/Compatibility renderers.

signal animation_finished(anim_name: String)

var sprite_frames: SpriteFrames = null
var animation: String = ""
var frame: int = 0
var pixel_size: float = 0.045
var shaded: bool = true
var flip_h: bool = false:
	set(value):
		if flip_h == value:
			return
		flip_h = value
		_apply_uv_transform()
var tint: Color = Color.WHITE

var _quad: QuadMesh
var _mat: StandardMaterial3D
var _playing: bool = false
var _frame_timer: float = 0.0
var _last_tex: Texture2D = null
var _base_uv_scale: Vector2 = Vector2.ONE
var _base_uv_offset: Vector2 = Vector2.ZERO
var _flash_timer: float = 0.0
var _flash_col: Color = Color.WHITE


func _ready() -> void:
	_ensure_setup()
	_apply_current_frame()


func setup_static(tex: Texture2D, px_size: float = 0.045, is_shaded: bool = true, color_tint: Color = Color.WHITE) -> void:
	pixel_size = px_size
	shaded = is_shaded
	tint = color_tint
	_ensure_setup()
	_set_texture(tex)


func setup_frames(frames: SpriteFrames, initial_anim: String = "idle", px_size: float = 0.045, is_shaded: bool = true, color_tint: Color = Color.WHITE) -> void:
	sprite_frames = frames
	pixel_size = px_size
	shaded = is_shaded
	tint = color_tint
	_ensure_setup()
	if not initial_anim.is_empty():
		play(initial_anim)


func play(anim_name: String, force_restart: bool = false) -> void:
	if sprite_frames == null or not sprite_frames.has_animation(anim_name):
		return
	if animation != anim_name or force_restart:
		animation = anim_name
		frame = 0
		_frame_timer = 0.0
	_playing = true
	_apply_current_frame()


func set_tint(c: Color) -> void:
	tint = c
	if _mat != null:
		_mat.albedo_color = tint


func flash_hit(col: Color = Color(1.0, 0.95, 0.9, 1.0), dur: float = 0.11) -> void:
	_ensure_setup()
	_flash_col = col
	_flash_timer = dur
	_mat.emission_enabled = true
	_mat.emission = _flash_col
	_mat.emission_energy_multiplier = 2.4


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer == 0.0 and _mat != null:
			_mat.emission_enabled = false
			_mat.emission_energy_multiplier = 0.0

	if not _playing or sprite_frames == null or animation.is_empty():
		return
	if not sprite_frames.has_animation(animation):
		return
	var count := sprite_frames.get_frame_count(animation)
	if count <= 1:
		return
	var fps := maxf(0.1, sprite_frames.get_animation_speed(animation))
	var dur := sprite_frames.get_frame_duration(animation, frame) / fps
	_frame_timer += delta
	if _frame_timer >= dur:
		_frame_timer -= dur
		if frame + 1 < count:
			frame += 1
			_apply_current_frame()
		elif sprite_frames.get_animation_loop(animation):
			frame = 0
			_apply_current_frame()
		else:
			_playing = false
			_apply_current_frame()
			animation_finished.emit(animation)


func _ensure_setup() -> void:
	if _quad != null:
		return
	_quad = QuadMesh.new()
	_mat = StandardMaterial3D.new()
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_color = tint
	if shaded:
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_mat.alpha_scissor_threshold = 0.5
		_mat.roughness = 0.85
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	else:
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _quad
	material_override = _mat


func _apply_current_frame() -> void:
	if sprite_frames == null or animation.is_empty():
		return
	if not sprite_frames.has_animation(animation):
		return
	var count := sprite_frames.get_frame_count(animation)
	if count <= 0:
		return
	var idx := clampi(frame, 0, count - 1)
	_set_texture(sprite_frames.get_frame_texture(animation, idx))


func _set_texture(tex: Texture2D) -> void:
	if tex == null or tex == _last_tex:
		return
	_last_tex = tex
	if tex is AtlasTexture:
		var at := tex as AtlasTexture
		if at.atlas != null:
			var atlas_sz := at.atlas.get_size()
			_mat.albedo_texture = at.atlas
			_base_uv_scale = Vector2(at.region.size.x / atlas_sz.x, at.region.size.y / atlas_sz.y)
			_base_uv_offset = Vector2(at.region.position.x / atlas_sz.x, at.region.position.y / atlas_sz.y)
			_quad.size = at.region.size * pixel_size
			_apply_uv_transform()
			return
	_mat.albedo_texture = tex
	_base_uv_scale = Vector2.ONE
	_base_uv_offset = Vector2.ZERO
	_quad.size = tex.get_size() * pixel_size
	_apply_uv_transform()


func _apply_uv_transform() -> void:
	if _mat == null:
		return
	if flip_h:
		_mat.uv1_scale = Vector3(-_base_uv_scale.x, _base_uv_scale.y, 1.0)
		_mat.uv1_offset = Vector3(_base_uv_offset.x + _base_uv_scale.x, _base_uv_offset.y, 0.0)
	else:
		_mat.uv1_scale = Vector3(_base_uv_scale.x, _base_uv_scale.y, 1.0)
		_mat.uv1_offset = Vector3(_base_uv_offset.x, _base_uv_offset.y, 0.0)
