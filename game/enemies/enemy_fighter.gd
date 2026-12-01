class_name EnemyFighter
extends CharacterBody2D

signal defeated(enemy: Node)
signal boss_hp_changed(hp: int, max_hp: int, title: String)

enum State { PATROL, CHASE, WINDUP, ATTACK, HURT, STUNNED, DEAD }

const GRAVITY := 880.0

const KIND_STATS := {
	"raider": {"hp": 55, "speed": 76.0, "dmg": 12, "range": 32.0, "windup": 0.34, "scale": 1.0, "w": 14, "h": 30},
	"brute": {"hp": 125, "speed": 50.0, "dmg": 22, "range": 42.0, "windup": 0.50, "scale": 1.16, "w": 16, "h": 34},
	"archer": {"hp": 45, "speed": 62.0, "dmg": 14, "range": 185.0, "windup": 0.56, "scale": 1.0, "w": 14, "h": 30},
	"bomber": {"hp": 40, "speed": 106.0, "dmg": 24, "range": 34.0, "windup": 0.65, "scale": 0.96, "w": 14, "h": 28},
	"boss": {"hp": 360, "speed": 66.0, "dmg": 24, "range": 56.0, "windup": 0.48, "scale": 1.38, "w": 20, "h": 42},
}

const AFFIX_NAMES := {
	"swift": "【疾风】",
	"storm": "【雷鸣】",
	"armored": "【铁壁】",
}

@export var enemy_kind: String = "raider"
@export var elite_affix: String = ""
var fx_layer: Node = null
var target_player: Node2D = null

var max_hp: int = 55
var hp: int = 55
var move_speed: float = 76.0
var attack_damage: int = 12
var aggro_range: float = 230.0
var attack_range: float = 32.0
var windup_dur: float = 0.34
var facing: int = -1
var is_boss := false

var _state: State = State.PATROL
var _state_t := 0.0
var _patrol_dir := -1.0
var _patrol_t := 1.4
var _attack_cd := 0.0
var _attack_hit_done := false
var _flash_t := 0.0
var _freeze_t := 0.0
var _last_hit_kind := ""
var _boss_pattern := 0
var _lightning_cd := 4.5

var _sprite: AnimatedSprite2D
var _flash_mat: ShaderMaterial
var _ledge_ray: RayCast2D
var _hurtbox: Area2D
var _hitbox: Area2D
var _hit_shape: RectangleShape2D
var _hp_bg: ColorRect
var _hp_fill: ColorRect
var _tag_label: Label


func _ready() -> void:
	add_to_group("damageable")
	add_to_group("enemies")

	var cfg: Dictionary = KIND_STATS.get(enemy_kind, KIND_STATS["raider"])
	is_boss = enemy_kind == "boss"
	max_hp = int(cfg["hp"])
	move_speed = float(cfg["speed"])
	attack_damage = int(cfg["dmg"])
	attack_range = float(cfg["range"])
	windup_dur = float(cfg["windup"])
	var sc := float(cfg["scale"])

	if elite_affix == "swift":
		move_speed *= 1.38
		windup_dur *= 0.78
		max_hp = roundi(float(max_hp) * 1.25)
	elif elite_affix == "storm":
		max_hp = roundi(float(max_hp) * 1.35)
	elif elite_affix == "armored":
		max_hp = roundi(float(max_hp) * 1.5)
	hp = max_hp

	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 4.0

	var bw := float(cfg["w"])
	var bh := float(cfg["h"])
	var body_col := CollisionShape2D.new()
	var body_shape := RectangleShape2D.new()
	body_shape.size = Vector2(bw, bh)
	body_col.shape = body_shape
	body_col.position = Vector2(0, -bh * 0.5)
	add_child(body_col)

	_flash_mat = PixelBaker.create_flash_material()
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = PixelBaker.get_enemy_frames(enemy_kind)
	_sprite.centered = true
	_sprite.offset = Vector2(0, -28)
	_sprite.scale = Vector2(sc, sc)
	_sprite.material = _flash_mat
	_sprite.play("idle")
	add_child(_sprite)

	_ledge_ray = RayCast2D.new()
	_ledge_ray.collision_mask = 1
	_ledge_ray.position = Vector2(facing * 12.0, -4.0)
	_ledge_ray.target_position = Vector2(0, 16.0)
	add_child(_ledge_ray)

	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 16
	_hurtbox.collision_mask = 0
	_hurtbox.set_meta("owner_actor", self)
	var hurt_col := CollisionShape2D.new()
	var hurt_shape := RectangleShape2D.new()
	hurt_shape.size = Vector2(bw + 4.0, bh + 4.0)
	hurt_col.shape = hurt_shape
	hurt_col.position = Vector2(0, -bh * 0.5)
	_hurtbox.add_child(hurt_col)
	add_child(_hurtbox)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 8
	_hitbox.monitoring = false
	_hitbox.monitorable = false
	var hit_col := CollisionShape2D.new()
	_hit_shape = RectangleShape2D.new()
	_hit_shape.size = Vector2(54, 34) if is_boss else (Vector2(36, 28) if enemy_kind == "brute" else Vector2(28, 28))
	hit_col.shape = _hit_shape
	_hitbox.add_child(hit_col)
	add_child(_hitbox)

	_hp_bg = ColorRect.new()
	_hp_bg.size = Vector2(22, 3)
	_hp_bg.position = Vector2(-11, -bh - 9.0)
	_hp_bg.color = Color(0.08, 0.06, 0.12, 0.88)
	_hp_bg.visible = false
	add_child(_hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.size = Vector2(20, 1)
	_hp_fill.position = Vector2(1, 1)
	_hp_fill.color = Color(0.95, 0.25, 0.32, 1.0)
	_hp_bg.add_child(_hp_fill)

	if not elite_affix.is_empty() or is_boss:
		_tag_label = Label.new()
		_tag_label.text = "暗影重锤领主" if is_boss else str(AFFIX_NAMES.get(elite_affix, ""))
		_tag_label.add_theme_font_size_override("font_size", 7)
		_tag_label.add_theme_color_override("font_color", Color("#ffd866") if is_boss else Color("#c684ff"))
		_tag_label.add_theme_color_override("font_outline_color", Color("#090812"))
		_tag_label.add_theme_constant_override("outline_size", 2)
		_tag_label.position = Vector2(-24, -bh - 20.0)
		add_child(_tag_label)

	if is_boss:
		aggro_range = 600.0
		boss_hp_changed.emit(hp, max_hp, "暗影重锤领主")


func _physics_process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
	if _freeze_t > 0.0:
		_freeze_t = maxf(0.0, _freeze_t - delta)
	if _attack_cd > 0.0:
		_attack_cd = maxf(0.0, _attack_cd - delta)

	_update_shader_tint()

	if _state == State.DEAD:
		_state_t -= delta
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		if _state_t <= 0.0:
			queue_free()
		return

	if _freeze_t > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		return

	if is_boss and hp < roundi(float(max_hp) * 0.55) and _state != State.STUNNED:
		_lightning_cd -= delta
		if _lightning_cd <= 0.0:
			_lightning_cd = 4.2
			_cast_boss_lightning()

	match _state:
		State.HURT:
			_state_t -= delta
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			if _state_t <= 0.0 and is_on_floor():
				_state = State.CHASE
		State.STUNNED:
			_state_t -= delta
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
			if _state_t <= 0.0:
				_state = State.CHASE
		State.WINDUP:
			_state_t -= delta
			velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
			if _state_t <= 0.0:
				_begin_attack()
		State.ATTACK:
			_process_attack(delta)
		State.PATROL, State.CHASE:
			_process_ai(delta)

	velocity.y += GRAVITY * delta
	move_and_slide()
	_update_anim()


func _update_shader_tint() -> void:
	if _flash_t > 0.0:
		_flash_mat.set_shader_parameter("flash_color", Color.WHITE)
		_flash_mat.set_shader_parameter("flash_amount", 1.0)
	elif _freeze_t > 0.0:
		_flash_mat.set_shader_parameter("flash_color", Color(0.65, 0.92, 1.0, 1.0))
		_flash_mat.set_shader_parameter("flash_amount", 0.52)
	elif _state == State.WINDUP:
		var pulse := 0.55 if (int(Time.get_ticks_msec() / 70) % 2) == 0 else 0.15
		var warn_col := Color(1.0, 0.55, 0.15, 1.0) if enemy_kind == "bomber" else Color(1.0, 0.25, 0.22, 1.0)
		_flash_mat.set_shader_parameter("flash_color", warn_col)
		_flash_mat.set_shader_parameter("flash_amount", pulse)
	elif _state == State.STUNNED:
		var pulse_s := 0.55 if (int(Time.get_ticks_msec() / 90) % 2) == 0 else 0.2
		_flash_mat.set_shader_parameter("flash_color", Color(1.0, 0.9, 0.35, 1.0))
		_flash_mat.set_shader_parameter("flash_amount", pulse_s)
	elif elite_affix == "swift":
		_flash_mat.set_shader_parameter("flash_color", Color(0.35, 0.85, 1.0, 1.0))
		_flash_mat.set_shader_parameter("flash_amount", 0.14)
	elif elite_affix == "storm":
		_flash_mat.set_shader_parameter("flash_color", Color(1.0, 0.85, 0.25, 1.0))
		_flash_mat.set_shader_parameter("flash_amount", 0.14)
	elif elite_affix == "armored":
		_flash_mat.set_shader_parameter("flash_color", Color(0.68, 0.42, 1.0, 1.0))
		_flash_mat.set_shader_parameter("flash_amount", 0.18)
	else:
		_flash_mat.set_shader_parameter("flash_amount", 0.0)


func _has_ground_ahead(dir_x: float) -> bool:
	_ledge_ray.position.x = dir_x * 13.0
	_ledge_ray.force_raycast_update()
	return _ledge_ray.is_colliding()


func _process_ai(delta: float) -> void:
	if target_player == null or not is_instance_valid(target_player):
		target_player = get_tree().get_first_node_in_group("player") as Node2D

	var dist := 9999.0
	var dx := 0.0
	var dy := 0.0
	if target_player != null:
		dx = target_player.global_position.x - global_position.x
		dy = target_player.global_position.y - global_position.y
		dist = Vector2(dx, dy).length()

	if dist <= aggro_range and (is_boss or absf(dy) < 110.0):
		_state = State.CHASE
		if absf(dx) > 4.0:
			facing = -1 if dx < 0.0 else 1

		if enemy_kind == "archer":
			if absf(dx) < 62.0 and (not is_on_floor() or _has_ground_ahead(-facing)):
				velocity.x = move_toward(velocity.x, -float(facing) * move_speed, 520.0 * delta)
			elif absf(dx) <= attack_range and absf(dy) < 55.0 and _attack_cd <= 0.0 and is_on_floor():
				_state = State.WINDUP
				_state_t = windup_dur
				velocity.x = 0.0
				_sprite.play("windup")
				return
			elif absf(dx) > attack_range * 0.9 and (not is_on_floor() or _has_ground_ahead(facing)):
				velocity.x = move_toward(velocity.x, float(facing) * move_speed, 480.0 * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
			return

		if absf(dx) <= attack_range and absf(dy) < 40.0 and _attack_cd <= 0.0 and is_on_floor():
			_state = State.WINDUP
			_state_t = windup_dur
			velocity.x = 0.0
			_sprite.play("windup")
			return
		var step_dir := -1.0 if dx < 0.0 else 1.0
		if absf(dx) > attack_range * 0.72 and (not is_on_floor() or _has_ground_ahead(step_dir)):
			velocity.x = move_toward(velocity.x, step_dir * move_speed, 560.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 620.0 * delta)
	else:
		_state = State.PATROL
		_patrol_t -= delta
		if _patrol_t <= 0.0 or is_on_wall() or (is_on_floor() and not _has_ground_ahead(_patrol_dir)):
			_patrol_dir *= -1.0
			_patrol_t = randf_range(1.2, 2.4)
		facing = -1 if _patrol_dir < 0.0 else 1
		velocity.x = move_toward(velocity.x, _patrol_dir * move_speed * 0.55, 420.0 * delta)


func _begin_attack() -> void:
	if enemy_kind == "bomber":
		_detonate_bomber()
		return
	if enemy_kind == "archer":
		_state = State.ATTACK
		_state_t = 0.24
		_attack_cd = 1.55
		_sprite.play("attack")
		var parent_a := fx_layer if fx_layer != null else get_parent()
		EnemyProjectile.spawn(parent_a, global_position + Vector2(float(facing) * 14.0, -20.0), Vector2(float(facing) * 210.0, 0.0), attack_damage, parent_a)
		return

	_state = State.ATTACK
	_state_t = 0.36 if is_boss else 0.28
	_attack_cd = 1.15 if is_boss else (1.05 if enemy_kind == "brute" else 0.78)
	_attack_hit_done = false
	_sprite.play("attack")

	var parent := fx_layer if fx_layer != null else get_parent()
	if is_boss:
		_boss_pattern = (_boss_pattern + 1) % 2
		if _boss_pattern == 0:
			velocity = Vector2(float(facing) * 160.0, -195.0)
			FxBurst.spawn(parent, "melee/hammer-smash", global_position + Vector2(float(facing) * 32.0, 0.0), {
				"flip": facing < 0,
				"speed": 1.15,
				"scale": 1.12,
				"max_life": 1.2,
				"z_index": 18,
			})
		else:
			velocity.x = float(facing) * 250.0
			FxBurst.spawn(parent, "melee/sword-slash", global_position + Vector2(float(facing) * 12.0, 0.0), {
				"flip": facing < 0,
				"palette": "blood",
				"angle_deg": 8.0,
				"speed": 1.2,
				"scale": 1.25,
				"max_life": 0.9,
				"z_index": 18,
			})
		return

	velocity.x = float(facing) * (95.0 if enemy_kind == "brute" else 120.0)
	FxBurst.spawn(parent, "melee/sword-slash", global_position + Vector2(float(facing) * 6.0, 0.0), {
		"flip": facing < 0,
		"palette": "blood",
		"angle_deg": 8.0,
		"speed": 1.3,
		"scale": 0.92 if enemy_kind == "brute" else 0.72,
		"max_life": 0.8,
		"z_index": 16,
	})


func _process_attack(delta: float) -> void:
	_state_t -= delta
	if enemy_kind == "archer":
		velocity.x = move_toward(velocity.x, 0.0, 650.0 * delta)
		if _state_t <= 0.0:
			_state = State.CHASE
		return
	velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta if is_boss else 650.0 * delta)
	var active := _state_t <= (_state_t * 0.0 + (0.28 if is_boss else 0.22)) and _state_t >= 0.08
	_hitbox.monitoring = active
	if active and not _attack_hit_done:
		var reach := 36.0 if is_boss else (24.0 if enemy_kind == "brute" else 18.0)
		_hitbox.position = Vector2(float(facing) * reach, -18.0)
		for area in _hitbox.get_overlapping_areas():
			var owner_node: Node = area.get_meta("owner_actor", null) as Node
			if owner_node != null and owner_node.is_in_group("player") and owner_node.has_method("take_damage"):
				_attack_hit_done = true
				owner_node.call("take_damage", attack_damage, Vector2(float(facing) * (190.0 if is_boss else 145.0), -135.0), self, "enemy")
				break
	if _state_t <= 0.0:
		_hitbox.monitoring = false
		_state = State.CHASE


func _cast_boss_lightning() -> void:
	if target_player == null or not is_instance_valid(target_player):
		return
	var parent := fx_layer if fx_layer != null else get_parent()
	for off_x in [-48.0, 0.0, 48.0]:
		var strike_pos := Vector2(clampf(target_player.global_position.x + off_x, 36.0, 924.0), 272.0)
		_spawn_lightning_at(parent, strike_pos, 18)


func _spawn_lightning_at(parent: Node, strike_pos: Vector2, dmg: int) -> void:
	FxBurst.spawn(parent, "lightning/lightning-strike", strike_pos, {
		"speed": 1.35,
		"scale": 0.72,
		"max_life": 1.2,
		"z_index": 24,
	})
	var tree := get_tree()
	if tree != null:
		tree.create_timer(0.32).timeout.connect(func() -> void:
			if not is_instance_valid(target_player) or not is_instance_valid(self) or _state == State.DEAD:
				return
			if absf(target_player.global_position.x - strike_pos.x) <= 28.0 and target_player.global_position.y >= strike_pos.y - 68.0:
				target_player.call("take_damage", dmg, Vector2(0.0, -140.0), self, "lightning")
		)


func _detonate_bomber() -> void:
	if _state == State.DEAD:
		return
	_state = State.DEAD
	_state_t = 0.05
	_hitbox.monitoring = false
	_hurtbox.set_deferred("monitorable", false)
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "explosions/small-explosion", global_position, {
		"speed": 1.25,
		"scale": 0.88,
		"max_life": 1.3,
		"z_index": 26,
	})
	for node in get_tree().get_nodes_in_group("damageable"):
		if not is_instance_valid(node) or node == self:
			continue
		if (node as Node2D).global_position.distance_to(global_position) <= 78.0 and node.has_method("take_damage"):
			var dir_x := -1.0 if (node as Node2D).global_position.x < global_position.x else 1.0
			node.call("take_damage", 42, Vector2(dir_x * 185.0, -165.0), self, "explosion")
	if target_player != null and is_instance_valid(target_player):
		if target_player.global_position.distance_to(global_position) <= 72.0:
			var dir_p := -1.0 if target_player.global_position.x < global_position.x else 1.0
			target_player.call("take_damage", attack_damage, Vector2(dir_p * 175.0, -145.0), self, "explosion")
	defeated.emit(self)


func on_parried(by_player: Node2D) -> void:
	if _state == State.DEAD:
		return
	_hitbox.monitoring = false
	_attack_hit_done = true
	_state = State.STUNNED
	_state_t = 1.4 if is_boss else 1.25
	_attack_cd = 1.3
	var push_dir := -1.0 if (by_player != null and by_player.global_position.x > global_position.x) else 1.0
	velocity = Vector2(push_dir * (95.0 if is_boss else 130.0), -55.0)
	_sprite.play("hurt")
	var parent := fx_layer if fx_layer != null else get_parent()
	DamageNumber.spawn(parent, global_position + Vector2(0, -48), "STUN!", Color("#ffe866"), true)


func take_damage(amount: int, knockback: Vector2, _attacker: Node = null, kind: String = "") -> void:
	if _state == State.DEAD:
		return
	var was_stunned := _state == State.STUNNED
	var is_hammer := kind.begins_with("hammer")
	var is_shatter := is_hammer and _freeze_t > 0.0
	var mult := 1.0
	if was_stunned:
		mult *= 1.5
	if is_shatter:
		mult *= 2.0
		_freeze_t = 0.0
	if elite_affix == "armored" and not is_hammer and not was_stunned and kind != "ice" and kind != "explosion":
		mult *= 0.6

	var final_dmg := maxi(1, roundi(float(amount) * mult))
	hp = maxi(0, hp - final_dmg)
	_flash_t = 0.10
	_last_hit_kind = kind
	_hp_bg.visible = not is_boss
	_hp_fill.size.x = maxf(1.0, 20.0 * (float(hp) / float(max_hp)))
	if is_boss:
		boss_hp_changed.emit(hp, max_hp, "暗影重锤领主")

	if kind == "ice":
		_freeze_t = 1.0 if is_boss else 1.6

	var parent := fx_layer if fx_layer != null else get_parent()
	var is_big := was_stunned or is_shatter or is_hammer or kind == "slash_3" or kind == "ice" or kind == "explosion"
	var text_col := Color(0.55, 0.96, 1.0) if (kind == "ice" or is_shatter) else (Color(1.0, 0.85, 0.3) if is_big else Color(1.0, 0.95, 0.85))
	var label_txt := "SHATTER %d!" % final_dmg if is_shatter else ("%d!" % final_dmg if was_stunned else "%d" % final_dmg)
	DamageNumber.spawn(parent, global_position + Vector2(0, -44), label_txt, text_col, is_big)
	if is_shatter:
		FxBurst.spawn(parent, "impacts/hit-spark", global_position, {
			"palette": "arcane",
			"speed": 1.35,
			"scale": 1.05,
			"max_life": 0.7,
			"z_index": 26,
		})

	if hp <= 0:
		_die()
		return

	var has_hyper_armor := (enemy_kind == "brute" or is_boss) and _state == State.WINDUP and not is_big
	if is_boss and not is_big and _state != State.STUNNED:
		has_hyper_armor = true
	if not has_hyper_armor and not (was_stunned and kind != "slash_3"):
		_hitbox.monitoring = false
		_state = State.HURT
		_state_t = 0.24
		velocity = knockback * (0.45 if is_boss else (0.72 if enemy_kind == "brute" else 1.0))
		_sprite.play("hurt")
	elif was_stunned:
		velocity = knockback * 0.45


func _die() -> void:
	if enemy_kind == "bomber":
		_detonate_bomber()
		return
	_state = State.DEAD
	_state_t = 0.42
	_hitbox.monitoring = false
	_hurtbox.set_deferred("monitorable", false)
	_hp_bg.visible = false
	velocity = Vector2(velocity.x * 0.4, -120.0)
	_sprite.play("dead")
	if is_boss:
		boss_hp_changed.emit(0, max_hp, "")

	var parent := fx_layer if fx_layer != null else get_parent()
	if elite_affix == "storm":
		FxBurst.spawn(parent, "lightning/lightning-strike", global_position, {
			"speed": 1.35,
			"scale": 0.65,
			"max_life": 1.1,
			"z_index": 24,
		})
	var death_fx := "explosions/cartoon-pow" if _last_hit_kind == "slash_3" else "explosions/small-explosion"
	FxBurst.spawn(parent, death_fx, global_position + Vector2(0, -6), {
		"speed": 1.2,
		"scale": 1.05 if is_boss else 0.72,
		"max_life": 1.2,
		"z_index": 22,
	})
	defeated.emit(self)


func _update_anim() -> void:
	_sprite.flip_h = facing < 0
	if _state == State.DEAD or _state == State.HURT or _state == State.STUNNED or _state == State.WINDUP or _state == State.ATTACK:
		return
	if absf(velocity.x) > 8.0:
		if _sprite.animation != "walk":
			_sprite.play("walk")
	else:
		if _sprite.animation != "idle":
			_sprite.play("idle")
