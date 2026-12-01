class_name SpikeTrap
extends Area2D

var fx_layer: Node = null
var _cooldowns: Dictionary = {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 8 | 16

	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(30, 10)
	col.shape = shape
	col.position = Vector2(0, -5)
	add_child(col)


func _physics_process(delta: float) -> void:
	for k in _cooldowns.keys():
		_cooldowns[k] = float(_cooldowns[k]) - delta
		if float(_cooldowns[k]) <= 0.0:
			_cooldowns.erase(k)

	for area in get_overlapping_areas():
		var owner_node := area.get_meta("owner_actor", null) as Node
		if owner_node == null or not is_instance_valid(owner_node):
			continue
		var oid := owner_node.get_instance_id()
		if _cooldowns.has(oid):
			continue
		if owner_node.is_in_group("enemies") and owner_node.has_method("take_damage"):
			_cooldowns[oid] = 0.65
			owner_node.call("take_damage", 36, Vector2(0.0, -145.0), self, "spike")
			var parent := fx_layer if fx_layer != null else get_parent()
			FxBurst.spawn(parent, "impacts/hit-spark", (owner_node as Node2D).global_position, {
				"palette": "blood",
				"scale": 0.65,
				"speed": 1.3,
				"max_life": 0.6,
				"z_index": 22,
			})
		elif owner_node.is_in_group("player") and owner_node.has_method("take_damage"):
			var p := owner_node as Player
			if p._pogo_t > 0.0:
				continue
			_cooldowns[oid] = 0.85
			owner_node.call("take_damage", 6, Vector2(0.0, -165.0), self, "spike")


func _draw() -> void:
	draw_rect(Rect2(-16, -2, 32, 3), Color("#252333"))
	for i in 4:
		var sx := -13.0 + float(i) * 8.0
		var pts := PackedVector2Array([
			Vector2(sx, -2),
			Vector2(sx + 3.0, -9),
			Vector2(sx + 6.0, -2),
		])
		draw_colored_polygon(pts, Color("#8a92a8"))
		draw_line(Vector2(sx + 3.0, -9), Vector2(sx + 4.5, -2), Color("#d6dce8"), 1.0)
