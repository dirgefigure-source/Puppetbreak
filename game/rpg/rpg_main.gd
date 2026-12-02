class_name RPGMain
extends Node3D

## Main RPG entry managing VILLAGE <-> DUNGEON transitions, screen fade, and RPGSaveData.

const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")
const SaveDataScript := preload("res://game/rpg/data/rpg_save_data.gd")
const VillageScript := preload("res://game/rpg/village/village_controller.gd")
const DungeonScript := preload("res://game/rpg/dungeon/dungeon_controller.gd")

enum Mode { VILLAGE, DUNGEON }

var save_data: SaveDataScript
var current_mode: int = Mode.VILLAGE
var active_scene: Node3D = null

var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _switching: bool = false


func _ready() -> void:
	save_data = SaveDataScript.load_from_disk()
	_build_fade_overlay()
	_enter_village("")


func _build_fade_overlay() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 10
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.03, 0.04, 0.08, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)


func _enter_village(welcome_toast: String) -> void:
	_clear_active()
	current_mode = Mode.VILLAGE
	var v := VillageScript.new()
	v.setup_with_save(save_data)
	v.enter_dungeon_requested.connect(_on_enter_dungeon)
	add_child(v)
	active_scene = v
	if not welcome_toast.is_empty():
		v._hud.show_toast(welcome_toast)


func _enter_dungeon(start_floor: int) -> void:
	_clear_active()
	current_mode = Mode.DUNGEON
	save_data.stats["runs"] = int(save_data.stats.get("runs", 0)) + 1
	save_data.save_to_disk()
	var d := DungeonScript.new()
	d.setup_from_save(save_data, start_floor)
	d.return_to_village_requested.connect(_on_return_to_village)
	add_child(d)
	active_scene = d


func _clear_active() -> void:
	if active_scene != null and is_instance_valid(active_scene):
		active_scene.queue_free()
		active_scene = null


func _on_enter_dungeon(start_floor: int) -> void:
	if _switching:
		return
	_switching = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.22)
	await tw.finished
	_enter_dungeon(start_floor)
	var tw2 := create_tween()
	tw2.tween_property(_fade_rect, "color:a", 0.0, 0.25)
	await tw2.finished
	_switching = false


func _on_return_to_village(summary: Dictionary) -> void:
	if _switching:
		return
	_switching = true
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.22)
	await tw.finished

	var extracted := bool(summary.get("extracted", true))
	var delta := {
		"gold": int(summary.get("gold", 0)),
		"wood": int(summary.get("wood", 0)),
		"stone": int(summary.get("stone", 0)),
		"mithril": int(summary.get("mithril", 0)),
		"soul_crystal": int(summary.get("soul_crystal", 0)),
	}
	save_data.add_resources(delta)
	if extracted:
		save_data.stats["clears"] = int(save_data.stats.get("clears", 0)) + 1
	var run_kills := int(summary.get("kills", 0))
	var run_puzzles := int(summary.get("puzzles_solved", 0))
	var run_bosses := int(summary.get("bosses_slain", 0))
	save_data.stats["kills"] = int(save_data.stats.get("kills", 0)) + run_kills
	save_data.stats["max_floor"] = maxi(int(save_data.stats.get("max_floor", 1)), int(summary.get("floor", 1)))

	save_data.bounty_progress["kill_enemies"] = int(save_data.bounty_progress.get("kill_enemies", 0)) + run_kills
	save_data.bounty_progress["solve_puzzle"] = int(save_data.bounty_progress.get("solve_puzzle", 0)) + run_puzzles
	save_data.bounty_progress["slay_boss"] = int(save_data.bounty_progress.get("slay_boss", 0)) + run_bosses

	var extra_hint := ""
	for npc in summary.get("rescued_npcs", []):
		var s := str(npc)
		if not s.is_empty() and not save_data.rescued_npcs.has(s):
			save_data.rescued_npcs.append(s)
		if s == "炼金术士" and save_data.get_building_level("alchemy") == 0:
			save_data.buildings["alchemy"] = 1
			extra_hint = " · 炼金工坊已自动修复开启！"
	save_data.save_to_disk()

	var status_word := "安全撤离回村！" if extracted else "重伤撤回村庄！"
	var has_actionable := _has_available_village_action()
	var build_hint := "（★有可升级建筑或可领悬赏）" if has_actionable else ""
	var toast := "%s带回 金币+%d / 原木+%d / 石砖+%d / 秘银+%d%s%s" % [
		status_word, delta["gold"], delta["wood"], delta["stone"], delta["mithril"], extra_hint, build_hint
	]
	_enter_village(toast)
	var tw2 := create_tween()
	tw2.tween_property(_fade_rect, "color:a", 0.0, 0.25)
	await tw2.finished
	_switching = false


func _has_available_village_action() -> bool:
	for bid in Catalog.BUILDING_ORDER:
		var lv := save_data.get_building_level(bid)
		var meta: Dictionary = Catalog.BUILDINGS[bid]
		if lv < int(meta["max_level"]):
			var cost: Dictionary = (meta["costs"] as Dictionary).get(lv + 1, {})
			if save_data.can_afford(cost):
				return true
	var slots := save_data.get_building_level("plaza")
	for i in mini(slots, Catalog.BOUNTIES.size()):
		var b: Dictionary = Catalog.BOUNTIES[i]
		var b_id := str(b["id"])
		if not bool(save_data.bounty_claimed.get(b_id, false)) and int(save_data.bounty_progress.get(b_id, 0)) >= int(b["target"]):
			return true
	return false
