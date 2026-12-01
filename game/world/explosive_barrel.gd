class_name ExplosiveBarrel
extends CharacterBody2D

signal exploded(pos: Vector2)

const GRAVITY := 880.0

var fx_layer: Node = null
var _launched := false
var _exploded := false
var _flash_t := 0.0
var _hurtbox: Area2D
var _blast_area: Area2D


func _ready() -> void:
	add_to_group("damageable")
	collision_layer = 0
	collision_mask = 1

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(16, 22)
	col.shape = shape
	col.position = Vector2(0, -11)
	add_child(col)

	_hurtbox = Area2D.new()
	_hurtbox.collision_layer = 16
	_hurtbox.collision_mask = 0
	_hurtbox.set_meta("owner_actor", self)
	var hcol := CollisionShape2D.new()
	var hshape := RectangleShape2D.new()
	hshape.size = Vector2(18, 24)
	hcol.shape = hshape
	hcol.position = Vector2(0, -12)
	_hurtbox.add_child(hcol)
	add_child(_hurtbox)

	_blast_area = Area2D.new()
	_blast_area.collision_layer = 0
	_blast_area.collision_mask = 16
	var bcol := CollisionShape2D.new()
	var bshape := CircleShape2D.new()
	bshape.radius = 16.0
	bcol.shape = bshape
	bcol.position = Vector2(0, -11)
	_blast_area.add_child(bcol)
	add_child(_blast_area)


func take_damage(_amount: int, knockback: Vector2, _attacker: Node = null, kind: String = "") -> void:
	if _exploded:
		return
	if kind == "explosion" or kind == "pogo":
		_detonate()
		return
	if not _launched:
		_launched = true
		_flash_t = 0.12
		var dir_x := 1.0 if knockback.x >= 0.0 else -1.0
		velocity = Vector2(dir_x * 260.0, -170.0)
	else:
		_detonate()


func _physics_process(delta: float) -> void:
	if _exploded:
		return
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
	velocity.y += GRAVITY * delta
	move_and_slide()

	if _launched:
		for area in _blast_area.get_overlapping_areas():
			var owner_node := area.get_meta("owner_actor", null) as Node
			if owner_node != null and owner_node != self and owner_node.is_in_group("enemies"):
				_detonate()
				return
		if is_on_wall() or (is_on_floor() and absf(velocity.x) > 30.0):
			_detonate()
			return
	queue_redraw()


func _detonate() -> void:
	if _exploded:
		return
	_exploded = true
	var parent := fx_layer if fx_layer != null else get_parent()
	FxBurst.spawn(parent, "explosions/small-explosion", global_position, {
		"speed": 1.25,
		"scale": 0.9,
		"max_life": 1.4,
		"z_index": 26,
	})
	for node in get_tree().get_nodes_in_group("damageable"):
		if not is_instance_valid(node) or node == self:
			continue
		var d := (node as Node2D).global_position.distance_to(global_position)
		if d <= 86.0 and node.has_method("take_damage"):
			var dir_x := -1.0 if (node as Node2D).global_position.x < global_position.x else 1.0
			var dmg := 18 if node.is_in_group("player") else 55
			node.call("take_damage", dmg, Vector2(dir_x * 210.0, -180.0), self, "explosion")
	exploded.emit(global_position)
	queue_free()


func _draw() -> void:
	if _flash_t > 0.0:
		draw_rect(Rect2(-8, -22, 16, 22), Color.WHITE)
		return
	draw_rect(Rect2(-8, -22, 16, 22), Color("#20120c"))
	draw_rect(Rect2(-7, -21, 14, 20), Color("#7a4626"))
	draw_rect(Rect2(-7, -21, 5, 20), Color("#9c5e34"))
	draw_rect(Rect2(-7, -18, 14, 3), Color("#424656"))
	draw_rect(Rect2(-7, -7, 14, 3), Color("#424656"))
	draw_rect(Rect2(-7, -13, 14, 4), Color("#c92a2a"))
	draw_rect(Rect2(-2, -12, 4, 2), Color("#ffd84a"))
