class_name ArenaLevel
extends Node2D

signal hud_updated(data: Dictionary)
signal blessing_choices_ready(choices: Array)

const BLESSINGS := [
	{"id": "thunder_dash", "name": "雷霆残影", "desc": "冲刺时脚下劈落天雷，造成32范围雷伤"},
	{"id": "frost_finisher", "name": "碎冰余震", "desc": "太刀3段/重锤命中冻结周围敌人"},
	{"id": "chain_blast", "name": "连锁爆破", "desc": "击杀敌人原地爆破，炸伤周围怪物"},
	{"id": "parry_thunder", "name": "天雷反击", "desc": "精准弹反成功时在敌人头顶劈落天雷"},
	{"id": "pogo_master", "name": "空中舞者", "desc": "下劈弹跳伤害1.75倍，命中回复6HP"},
	{"id": "blood_frenzy", "name": "嗜血狂热", "desc": "虚血吸回率提升至80%，重击回血"},
]

const ARENA_W := 960.0
const ARENA_H := 324.0
const FLOOR_Y := 272.0

var player: Player
var camera: GameCamera
var fx_layer: Node2D
var actors_layer: Node2D
var dummy: StrawDummy

var _wave := 1
var _kills := 0
var _combo := 0
var _alive_enemies := 0
var _boss_hp := 0
var _boss_max_hp := 0
var _boss_name := ""
var _wave_clear_t := -1.0
var _waiting_blessing := false
var _heal_tick_t := 0.0
var _portal_pos := Vector2(886.0, FLOOR_Y)
var _campfire_pos := Vector2(86.0, FLOOR_Y)

var _platforms: Array[Rect2] = [
	Rect2(168, 216, 132, 10),
	Rect2(376, 182, 176, 10),
	Rect2(628, 216, 136, 10),
	Rect2(748, 152, 128, 10),
]

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_geometry()
	_build_ambient_fx()
	_build_hazards()
	_build_actors()
	_spawn_wave(1)
	_emit_hud()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _build_geometry() -> void:
	var static_world := StaticBody2D.new()
	static_world.collision_layer = 1
	static_world.collision_mask = 0
	add_child(static_world)

	# Main stone ground
	var floor_col := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(ARENA_W, ARENA_H - FLOOR_Y)
	floor_col.shape = floor_shape
	floor_col.position = Vector2(ARENA_W * 0.5, FLOOR_Y + (ARENA_H - FLOOR_Y) * 0.5)
	static_world.add_child(floor_col)

	# Boundary walls
	for wx in [-8.0, ARENA_W + 8.0]:
		var wall_col := CollisionShape2D.new()
		var wall_shape := RectangleShape2D.new()
		wall_shape.size = Vector2(16.0, ARENA_H)
		wall_col.shape = wall_shape
		wall_col.position = Vector2(wx, ARENA_H * 0.5)
		static_world.add_child(wall_col)

	# One-way elevated platforms
	for rect in _platforms:
		var p_col := CollisionShape2D.new()
		var p_shape := RectangleShape2D.new()
		p_shape.size = rect.size
		p_col.shape = p_shape
		p_col.position = rect.position + rect.size * 0.5
		p_col.one_way_collision = true
		p_col.one_way_collision_margin = 4.0
		static_world.add_child(p_col)


func _spawn_ambient_fx(effect_id: String, pos: Vector2, scale_val: float = 1.0, z_idx: int = -1) -> AnimatedSprite2D:
	var entry := PixelBaker.get_fx_entry(effect_id)
	var anim := AnimatedSprite2D.new()
	anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	anim.centered = false
	if not entry.is_empty():
		var ox := int(entry["ox"])
		var oy := int(entry["oy"])
		var sf := entry["frames"] as SpriteFrames
		anim.offset = Vector2(float(-ox), float(-oy))
		anim.sprite_frames = sf
		anim.position = pos
		anim.scale = Vector2(scale_val, scale_val)
		anim.z_index = z_idx
		add_child(anim)
		anim.play("play")
		var fcount := sf.get_frame_count("play")
		if fcount > 1:
			anim.frame = _rng.randi_range(0, fcount - 1)
	else:
		add_child(anim)
	return anim


func _build_ambient_fx() -> void:
	# Background waterfall alcove
	_spawn_ambient_fx("water/waterfall", Vector2(588.0, FLOOR_Y), 0.9, -2)
	# Campfire near spawn (heals player)
	_spawn_ambient_fx("fire/campfire", _campfire_pos, 0.85, -1)
	# Wall torches across ruins
	_spawn_ambient_fx("fire/torch", Vector2(150.0, 232.0), 0.78, -1)
	_spawn_ambient_fx("fire/torch", Vector2(464.0, 154.0), 0.78, -1)
	_spawn_ambient_fx("fire/torch", Vector2(790.0, 232.0), 0.78, -1)
	# Wave summoning portal on the far right
	_spawn_ambient_fx("arcane/portal", _portal_pos + Vector2(0, -18.0), 0.82, -1)


func _build_actors() -> void:
	actors_layer = Node2D.new()
	actors_layer.z_index = 5
	add_child(actors_layer)

	fx_layer = Node2D.new()
	fx_layer.z_index = 15
	add_child(fx_layer)

	dummy = StrawDummy.new()
	dummy.position = Vector2(204.0, FLOOR_Y)
	dummy.fx_layer = fx_layer
	actors_layer.add_child(dummy)

	player = Player.new()
	player.position = Vector2(118.0, FLOOR_Y)
	player.fx_layer = fx_layer
	player.health_changed.connect(func(_hp: int, _max_hp: int) -> void:
		_emit_hud()
	)
	player.combo_landed.connect(func(hits: int) -> void:
		_combo = hits
		_emit_hud()
	)
	player.died.connect(func() -> void:
		_emit_hud()
	)
	player.request_hitstop.connect(_trigger_hitstop)
	player.request_shake.connect(_trigger_shake)
	actors_layer.add_child(player)

	camera = GameCamera.new()
	camera.arena_bounds = Rect2(0.0, 0.0, ARENA_W, ARENA_H)
	add_child(camera)
	camera.set_target(player)


func _trigger_hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	Engine.time_scale = 0.06
	var timer := get_tree().create_timer(duration, true, false, true)
	timer.timeout.connect(func() -> void:
		if is_inside_tree():
			Engine.time_scale = 1.0
	)


func _trigger_shake(amp: float, duration: float) -> void:
	if camera != null:
		camera.add_shake(amp, duration)


func _build_hazards() -> void:
	for sx in [340.0, 615.0]:
		var trap := SpikeTrap.new()
		trap.position = Vector2(sx, FLOOR_Y)
		trap.z_index = 2
		add_child(trap)


func _spawn_barrels() -> void:
	for b in get_tree().get_nodes_in_group("barrels"):
		if is_instance_valid(b):
			b.queue_free()
	var spots := [Vector2(275.0, FLOOR_Y), Vector2(495.0, 182.0)]
	var count := 1 if _wave == 1 else 2
	for i in count:
		var barrel := ExplosiveBarrel.new()
		barrel.add_to_group("barrels")
		barrel.position = spots[i % spots.size()]
		barrel.fx_layer = fx_layer
		barrel.exploded.connect(func(_p: Vector2) -> void:
			_trigger_shake(4.5, 0.22)
		)
		actors_layer.add_child(barrel)


func _spawn_enemy(kind: String, pos: Vector2, affix: String = "") -> void:
	var e := EnemyFighter.new()
	e.enemy_kind = kind
	e.elite_affix = affix
	e.position = pos
	e.fx_layer = fx_layer
	e.target_player = player
	e.defeated.connect(_on_enemy_defeated)
	if kind == "boss":
		e.boss_hp_changed.connect(func(bhp: int, bmax: int, btitle: String) -> void:
			_boss_hp = bhp
			_boss_max_hp = bmax
			_boss_name = btitle
			_emit_hud()
		)
		_boss_hp = 360
		_boss_max_hp = 360
		_boss_name = "暗影重锤领主"
	actors_layer.add_child(e)
	_alive_enemies += 1

	FxBurst.spawn(fx_layer, "impacts/hit-spark", pos, {
		"palette": "arcane",
		"speed": 1.35,
		"scale": 0.65,
		"max_life": 0.6,
		"z_index": 18,
	})


func _spawn_wave(wave_num: int) -> void:
	_wave = wave_num
	_wave_clear_t = -1.0
	_alive_enemies = 0
	_boss_hp = 0
	_boss_max_hp = 0
	_boss_name = ""
	_spawn_barrels()

	var floor_pts: Array[Vector2] = [
		Vector2(410.0, FLOOR_Y),
		Vector2(540.0, FLOOR_Y),
		Vector2(700.0, FLOOR_Y),
		Vector2(835.0, FLOOR_Y),
	]
	var perch_pts: Array[Vector2] = [
		Vector2(465.0, 182.0),
		Vector2(695.0, 216.0),
		Vector2(812.0, 152.0),
	]

	if wave_num % 3 == 0:
		_spawn_enemy("boss", Vector2(720.0, FLOOR_Y))
		_spawn_enemy("archer", perch_pts[2])
		_emit_hud()
		return

	var affixes := ["swift", "storm", "armored"]
	if wave_num == 1:
		_spawn_enemy("raider", floor_pts[0])
		_spawn_enemy("raider", floor_pts[2])
		_spawn_enemy("archer", perch_pts[0])
	elif wave_num == 2:
		_spawn_enemy("raider", floor_pts[0])
		_spawn_enemy("archer", perch_pts[1])
		_spawn_enemy("bomber", floor_pts[2])
		_spawn_enemy("brute", floor_pts[3], "armored")
	else:
		var total := mini(6, 3 + int(wave_num / 2))
		var kinds := ["raider", "archer", "bomber", "brute"]
		for i in total:
			var k: String = kinds[i % kinds.size()]
			var pos: Vector2 = perch_pts[i % perch_pts.size()] if k == "archer" else floor_pts[i % floor_pts.size()]
			var aff: String = affixes[(wave_num + i) % affixes.size()] if (i % 3 == 1) else ""
			_spawn_enemy(k, pos + Vector2(_rng.randf_range(-14.0, 14.0), 0.0), aff)

	_emit_hud()


func _on_enemy_defeated(enemy: Node) -> void:
	_kills += 1
	_alive_enemies = maxi(0, _alive_enemies - 1)
	if player != null and player.has_blessing("chain_blast") and is_instance_valid(enemy) and enemy is Node2D:
		var epos := (enemy as Node2D).global_position
		FxBurst.spawn(fx_layer, "explosions/small-explosion", epos, {
			"speed": 1.35,
			"scale": 0.78,
			"max_life": 1.1,
			"z_index": 24,
		})
		for node in get_tree().get_nodes_in_group("damageable"):
			if not is_instance_valid(node) or node == enemy or node == player:
				continue
			if (node as Node2D).global_position.distance_to(epos) <= 76.0 and node.has_method("take_damage"):
				var dir_x := -1.0 if (node as Node2D).global_position.x < epos.x else 1.0
				node.call("take_damage", 38, Vector2(dir_x * 160.0, -140.0), player, "chain_blast")
	if _alive_enemies == 0:
		_wave_clear_t = 0.9
	_emit_hud()


func _offer_blessings() -> void:
	var pool: Array[Dictionary] = []
	for b in BLESSINGS:
		if not player.has_blessing(str(b["id"])):
			pool.append(b)
	if pool.is_empty():
		player.heal(20)
		_spawn_wave(_wave + 1)
		return
	pool.shuffle()
	var picks: Array = []
	for i in mini(3, pool.size()):
		picks.append(pool[i])
	_waiting_blessing = true
	blessing_choices_ready.emit(picks)
	_emit_hud()


func select_blessing(blessing_id: String) -> void:
	if not _waiting_blessing:
		return
	_waiting_blessing = false
	player.grant_blessing(blessing_id)
	player.heal(15)
	_spawn_wave(_wave + 1)


func reset_run() -> void:
	Engine.time_scale = 1.0
	_waiting_blessing = false
	blessing_choices_ready.emit([])
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.queue_free()
	_kills = 0
	_combo = 0
	player.reset_at(Vector2(118.0, FLOOR_Y))
	_spawn_wave(1)


func _process(delta: float) -> void:
	if player == null:
		return

	# Campfire proximity gentle healing
	if player.global_position.distance_to(_campfire_pos) <= 34.0 and player.hp < player.max_hp and player.hp > 0:
		_heal_tick_t += delta
		if _heal_tick_t >= 0.85:
			_heal_tick_t = 0.0
			player.heal(8)
	else:
		_heal_tick_t = 0.0

	if _wave_clear_t > 0.0 and not _waiting_blessing:
		_wave_clear_t -= delta
		if _wave_clear_t <= 0.0:
			_offer_blessings()

	_emit_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_R:
			reset_run()
		elif kc == KEY_E and _alive_enemies == 0 and not _waiting_blessing:
			_wave_clear_t = -1.0
			_offer_blessings()


func _emit_hud() -> void:
	if player == null:
		return
	var b_names: Array[String] = []
	for b in BLESSINGS:
		if player.has_blessing(str(b["id"])):
			b_names.append(str(b["name"]))
	hud_updated.emit({
		"hp": player.hp,
		"rally_hp": player.get_rally_hp(),
		"max_hp": player.max_hp,
		"dash": player.get_dash_ratio(),
		"parry": player.get_parry_ratio(),
		"nova": player.get_nova_ratio(),
		"weapon": player.get_weapon_name(),
		"switch_ratio": player.get_switch_ratio(),
		"blessings": b_names,
		"wave": _wave,
		"kills": _kills,
		"combo": _combo,
		"alive": _alive_enemies,
		"boss_hp": _boss_hp,
		"boss_max_hp": _boss_max_hp,
		"boss_name": _boss_name,
		"dead": player.hp <= 0,
		"wave_clearing": _wave_clear_t > 0.0 or _waiting_blessing,
	})


func _draw() -> void:
	# Twilight pixel sky + distant mountain/ruin silhouettes
	draw_rect(Rect2(0, 0, ARENA_W, FLOOR_Y), Color("#0b0a16"))
	draw_rect(Rect2(0, 0, ARENA_W, 118), Color("#110f24"))
	draw_rect(Rect2(0, 118, ARENA_W, 86), Color("#17142e"))

	# Pixel moon
	draw_circle(Vector2(760, 56), 22.0, Color("#ffe9a6", 0.14))
	draw_circle(Vector2(760, 56), 14.0, Color("#fff3c8"))
	draw_circle(Vector2(765, 53), 12.0, Color("#110f24"))

	# Distant pillars / arches
	for x in range(40, int(ARENA_W), 140):
		draw_rect(Rect2(x, 82, 24, FLOOR_Y - 82), Color("#1d1936"))
		draw_rect(Rect2(x + 2, 82, 4, FLOOR_Y - 82), Color("#262144"))
		draw_rect(Rect2(x - 4, 78, 32, 6), Color("#2c274e"))

	# Background waterfall recess arch
	draw_rect(Rect2(560, 116, 56, FLOOR_Y - 116), Color("#080710"))
	draw_rect(Rect2(556, 112, 64, 6), Color("#2b2646"))

	# Stone floor with pixel bricks & moss trim
	draw_rect(Rect2(0, FLOOR_Y, ARENA_W, ARENA_H - FLOOR_Y), Color("#181624"))
	draw_rect(Rect2(0, FLOOR_Y, ARENA_W, 3), Color("#46425e"))
	draw_rect(Rect2(0, FLOOR_Y, ARENA_W, 1), Color("#6f6a8e"))

	for row in range(0, 4):
		var by := int(FLOOR_Y) + 4 + row * 12
		var offset_x := (row % 2) * 14
		for bx in range(-offset_x, int(ARENA_W), 28):
			draw_rect(Rect2(bx + 1, by, 26, 10), Color("#221f32"))
			draw_rect(Rect2(bx + 1, by, 26, 1), Color("#302c46"))

	# Elevated timber/stone platforms
	for rect in _platforms:
		draw_rect(rect, Color("#4e331f"))
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 3), Color("#8a5a32"))
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 1), Color("#b47c40"))
		draw_rect(Rect2(rect.position.x + 6, rect.position.y + rect.size.y, 4, 8), Color("#2b1c12"))
		draw_rect(Rect2(rect.end.x - 10, rect.position.y + rect.size.y, 4, 8), Color("#2b1c12"))

	# Side boundary ruin walls
	draw_rect(Rect2(0, 0, 10, ARENA_H), Color("#242038"))
	draw_rect(Rect2(ARENA_W - 10, 0, 10, ARENA_H), Color("#242038"))
