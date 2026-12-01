class_name EnemyProjectile
extends Area2D

var vel := Vector2.ZERO
var damage := 14
var life := 2.6
var reflected := false
var fx_layer: Node = null
var _hit_done := false


static func spawn(parent: Node, pos: Vector2, velocity_vec: Vector2, dmg: int = 14, fx_node: Node = null) -> EnemyProjectile:
	if parent == null:
		return null
	var proj := EnemyProjectile.new()
	proj.position = pos
	proj.vel = velocity_vec
	proj.damage = dmg
	proj.fx_layer = fx_node
	parent.add_child(proj)
	return proj


func _ready() -> void:
	collision_layer = 32
	collision_mask = 1 | 8
	set_meta("owner_actor", self)

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(10, 6)
	col.shape = shape
	add_child(col)

	area_entered.connect(_on_area_entered)
	body_entered.connect(_on_body_entered)


func deflect(by_player: Node2D, is_parry: bool) -> void:
	if _hit_done:
		return
	var parent := fx_layer if fx_layer != null else get_parent()
	if not is_parry:
		_hit_done = true
		DamageNumber.spawn(parent, global_position + Vector2(0, -10), "CUT!", Color("#96e8ff"), false)
		queue_free()
		return
	if reflected:
		return
	reflected = true
	vel = -vel * 1.45
	damage = roundi(float(damage) * 2.5)
	life = 2.0
	collision_mask = 1 | 16
	if by_player != null:
		set_meta("reflected_by", by_player)
	queue_redraw()


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	position += vel * delta
	queue_redraw()


func _on_body_entered(_body: Node) -> void:
	if _hit_done:
		return
	_hit_done = true
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "impacts/hit-spark", global_position + Vector2(0, 16), {
		"palette": "arcane" if reflected else "blood",
		"scale": 0.45,
		"speed": 1.4,
		"max_life": 0.5,
		"z_index": 20,
	})
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if _hit_done:
		return
	var owner_node := area.get_meta("owner_actor", null) as Node
	if owner_node == null or not is_instance_valid(owner_node) or owner_node == self:
		return
	if not reflected and owner_node.is_in_group("player") and owner_node.has_method("take_damage"):
		var prev_parry := false
		if owner_node.has_method("is_parrying"):
			prev_parry = bool(owner_node.call("is_parrying"))
		owner_node.call("take_damage", damage, Vector2(signf(vel.x) * 105.0, -70.0), self, "projectile")
		if not prev_parry:
			_hit_done = true
			queue_free()
	elif reflected and owner_node.is_in_group("damageable") and not owner_node.is_in_group("player"):
		if owner_node.has_method("take_damage"):
			_hit_done = true
			var parent := fx_layer if fx_layer != null else get_parent()
			FxBurst.spawn(parent, "impacts/hit-spark", global_position + Vector2(0, 16), {
				"palette": "arcane",
				"scale": 0.85,
				"speed": 1.3,
				"max_life": 0.6,
				"z_index": 24,
			})
			owner_node.call("take_damage", damage, Vector2(signf(vel.x) * 170.0, -110.0), self, "slash_3")
			queue_free()


func _draw() -> void:
	var core := Color("#78f0ff") if reflected else Color("#fff0a8")
	var rim := Color("#2a8cff") if reflected else Color("#ff3d4d")
	var dir_x := 1.0 if vel.x >= 0.0 else -1.0
	draw_rect(Rect2(-6 * dir_x, -2, 12 * dir_x, 4), rim)
	draw_rect(Rect2(-3 * dir_x, -1, 8 * dir_x, 2), core)
