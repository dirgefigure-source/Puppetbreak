class_name HD2DPlayer
extends CharacterBody3D

## 3D CharacterBody3D wrapper for the 2D PixelBaker hero sprite in an HD-2D scene.

const HD2DSpriteScript := preload("res://game/hd2d/hd2d_sprite.gd")

const MOVE_SPEED := 5.6
const JUMP_VELOCITY := 7.2
const GRAVITY := 20.0
const PIXEL_SIZE := 0.045

var _sprite: MeshInstance3D
var _chest_light: OmniLight3D
var _weapon: String = "sword"
var _facing_right: bool = true
var _attack_timer: float = 0.0
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0


func _ready() -> void:
	var col := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.4
	col.shape = capsule
	col.position = Vector3(0.0, 0.7, 0.0)
	add_child(col)

	_sprite = HD2DSpriteScript.new()
	_sprite.setup_frames(PixelBaker.get_hero_frames(), "idle", PIXEL_SIZE, true)
	# Align feet (ANCHOR_Y=66 in 76px frame) to local y = 0
	_sprite.position = Vector3(0.0, (float(PixelBaker.ANCHOR_Y) - float(PixelBaker.FRAME_H) * 0.5) * PIXEL_SIZE, 0.0)
	_sprite.rotation_degrees.x = -8.0
	add_child(_sprite)

	# Subtle cyan glow from hero chest core
	_chest_light = OmniLight3D.new()
	_chest_light.light_color = Color("#42f5ff")
	_chest_light.light_energy = 0.75
	_chest_light.omni_range = 3.2
	_chest_light.shadow_enabled = false
	_chest_light.position = Vector3(0.0, 1.0, 0.35)
	add_child(_chest_light)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_C or event.keycode == KEY_TAB:
			_weapon = "hammer" if _weapon == "sword" else "sword"
		elif event.keycode == KEY_J:
			_trigger_attack()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_trigger_attack()


func _physics_process(delta: float) -> void:
	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer == 0.0:
			_combo_step = 0

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_key_pressed(KEY_SPACE):
		velocity.y = JUMP_VELOCITY

	var move_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_dir.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_dir.y += 1.0

	if move_dir.length_squared() > 0.0:
		move_dir = move_dir.normalized()
		if absf(move_dir.x) > 0.05:
			_facing_right = move_dir.x > 0.0

	var speed := MOVE_SPEED * (0.45 if _attack_timer > 0.0 else 1.0)
	velocity.x = move_dir.x * speed
	velocity.z = move_dir.y * speed

	move_and_slide()
	_update_animation(move_dir)


func _trigger_attack() -> void:
	if _attack_timer > 0.08:
		return
	if _weapon == "sword":
		var anims := ["slash_1", "slash_2", "slash_3"]
		_sprite.play(anims[_combo_step % 3])
		_combo_step = (_combo_step + 1) % 3
		_combo_reset_timer = 0.75
		_attack_timer = 0.24
	else:
		var anim := "hammer_slam" if not is_on_floor() else "hammer_swing"
		_sprite.play(anim)
		_attack_timer = 0.34


func _update_animation(move_dir: Vector2) -> void:
	_sprite.flip_h = not _facing_right
	if _attack_timer > 0.0:
		return

	var prefix := "hammer_" if _weapon == "hammer" else ""
	var desired := ""
	if not is_on_floor():
		desired = "%s%s" % [prefix, "jump" if velocity.y > 0.0 else "fall"]
	elif move_dir.length_squared() > 0.01:
		desired = "%srun" % prefix
	else:
		desired = "%sidle" % prefix

	if _sprite.animation != desired:
		_sprite.play(desired)
