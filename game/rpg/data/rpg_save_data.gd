class_name RPGSaveData
extends RefCounted

## Persistent village & meta-progression save data (user://rpg_save.json).

const Catalog := preload("res://game/rpg/data/rpg_catalog.gd")
const DEFAULT_SAVE_PATH := "user://rpg_save.json"

var save_path: String = DEFAULT_SAVE_PATH
var resources: Dictionary = {
	"gold": 60,
	"wood": 14,
	"stone": 12,
	"mithril": 2,
	"soul_crystal": 2,
}
var buildings: Dictionary = {
	"plaza": 1,
	"smith": 1,
	"alchemy": 0,
	"shrine": 0,
	"portal": 1,
}
var weapon_levels: Dictionary = {
	"sword": 0,
	"hammer": 0,
	"bow": 0,
}
var potion_level: int = 0
var shrine_talents: Dictionary = {
	"keep_rate": false,
	"start_sp": false,
	"lucky_chest": false,
}
var rescued_npcs: Array[String] = []
var bounty_progress: Dictionary = {
	"kill_enemies": 0,
	"solve_puzzle": 0,
	"slay_boss": 0,
}
var bounty_claimed: Dictionary = {
	"kill_enemies": false,
	"solve_puzzle": false,
	"slay_boss": false,
}
var stats: Dictionary = {
	"runs": 0,
	"clears": 0,
	"kills": 0,
	"max_floor": 1,
}
var selected_start_floor: int = 1


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"resources": resources.duplicate(true),
		"buildings": buildings.duplicate(true),
		"weapon_levels": weapon_levels.duplicate(true),
		"potion_level": potion_level,
		"shrine_talents": shrine_talents.duplicate(true),
		"rescued_npcs": rescued_npcs.duplicate(),
		"bounty_progress": bounty_progress.duplicate(true),
		"bounty_claimed": bounty_claimed.duplicate(true),
		"stats": stats.duplicate(true),
		"selected_start_floor": selected_start_floor,
	}


func from_dict(d: Dictionary) -> void:
	if d.has("resources") and d["resources"] is Dictionary:
		for k in resources.keys():
			resources[k] = int(d["resources"].get(k, resources[k]))
	if d.has("buildings") and d["buildings"] is Dictionary:
		for k in buildings.keys():
			buildings[k] = clampi(int(d["buildings"].get(k, buildings[k])), 0, 3)
	if d.has("weapon_levels") and d["weapon_levels"] is Dictionary:
		for k in weapon_levels.keys():
			weapon_levels[k] = clampi(int(d["weapon_levels"].get(k, weapon_levels[k])), 0, 3)
	potion_level = clampi(int(d.get("potion_level", 0)), 0, 3)
	if d.has("shrine_talents") and d["shrine_talents"] is Dictionary:
		for k in shrine_talents.keys():
			shrine_talents[k] = bool(d["shrine_talents"].get(k, false))
	rescued_npcs.clear()
	if d.has("rescued_npcs") and d["rescued_npcs"] is Array:
		for item in d["rescued_npcs"]:
			var s := str(item)
			if not s.is_empty() and not rescued_npcs.has(s):
				rescued_npcs.append(s)
	if d.has("bounty_progress") and d["bounty_progress"] is Dictionary:
		for k in bounty_progress.keys():
			bounty_progress[k] = int(d["bounty_progress"].get(k, 0))
	if d.has("bounty_claimed") and d["bounty_claimed"] is Dictionary:
		for k in bounty_claimed.keys():
			bounty_claimed[k] = bool(d["bounty_claimed"].get(k, false))
	if d.has("stats") and d["stats"] is Dictionary:
		for k in stats.keys():
			stats[k] = int(d["stats"].get(k, stats[k]))
	selected_start_floor = clampi(int(d.get("selected_start_floor", 1)), 1, maxi(1, get_building_level("portal")))


func save_to_disk(path: String = "") -> bool:
	var target := save_path if path.is_empty() else path
	var fa := FileAccess.open(target, FileAccess.WRITE)
	if fa == null:
		return false
	fa.store_string(JSON.stringify(to_dict(), "\t"))
	fa.close()
	return true


static func load_from_disk(path: String = DEFAULT_SAVE_PATH) -> RPGSaveData:
	var data := RPGSaveData.new()
	data.save_path = path
	if FileAccess.file_exists(path):
		var fa := FileAccess.open(path, FileAccess.READ)
		if fa != null:
			var parsed: Variant = JSON.parse_string(fa.get_as_text())
			fa.close()
			if parsed is Dictionary:
				data.from_dict(parsed as Dictionary)
				return data
	data.save_to_disk(path)
	return data


func get_building_level(bid: String) -> int:
	return int(buildings.get(bid, 0))


func get_total_development() -> int:
	var total := 0
	for k in buildings.keys():
		total += int(buildings[k])
	return total


func can_afford(cost: Dictionary) -> bool:
	for k in cost.keys():
		if int(resources.get(k, 0)) < int(cost[k]):
			return false
	return true


func spend(cost: Dictionary) -> bool:
	if not can_afford(cost):
		return false
	for k in cost.keys():
		resources[k] = maxi(0, int(resources.get(k, 0)) - int(cost[k]))
	return true


func add_resources(delta: Dictionary) -> void:
	for k in delta.keys():
		resources[k] = int(resources.get(k, 0)) + int(delta[k])
	save_to_disk()


func upgrade_building(bid: String) -> bool:
	if not Catalog.BUILDINGS.has(bid):
		return false
	var meta: Dictionary = Catalog.BUILDINGS[bid]
	var lv := get_building_level(bid)
	var max_lv := int(meta["max_level"])
	if lv >= max_lv:
		return false
	var next_lv := lv + 1
	var costs: Dictionary = meta["costs"]
	var cost: Dictionary = costs.get(next_lv, {})
	if not spend(cost):
		return false
	buildings[bid] = next_lv
	save_to_disk()
	return true


func upgrade_weapon(wid: String) -> bool:
	if not weapon_levels.has(wid):
		return false
	var smith_lv := get_building_level("smith")
	var curr := int(weapon_levels[wid])
	if curr >= smith_lv or curr >= 3:
		return false
	var cost := {"gold": 20 + curr * 15, "mithril": 1 + curr}
	if not spend(cost):
		return false
	weapon_levels[wid] = curr + 1
	save_to_disk()
	return true


func upgrade_alchemy_potion() -> bool:
	var alch_lv := get_building_level("alchemy")
	if potion_level >= alch_lv or potion_level >= 3:
		return false
	var cost := {"gold": 15 + potion_level * 15, "wood": 3}
	if not spend(cost):
		return false
	potion_level += 1
	save_to_disk()
	return true


func unlock_shrine_talent(tid: String) -> bool:
	if not shrine_talents.has(tid) or bool(shrine_talents[tid]):
		return false
	var shrine_lv := get_building_level("shrine")
	for t in Catalog.SHRINE_TALENTS:
		if str(t["id"]) == tid:
			if shrine_lv < int(t["req_lv"]):
				return false
			if not spend(t["cost"]):
				return false
			shrine_talents[tid] = true
			save_to_disk()
			return true
	return false


func claim_bounty(bid: String) -> bool:
	if bool(bounty_claimed.get(bid, false)):
		return false
	for b in Catalog.BOUNTIES:
		if str(b["id"]) == bid:
			if int(bounty_progress.get(bid, 0)) < int(b["target"]):
				return false
			bounty_claimed[bid] = true
			add_resources(b["reward"])
			return true
	return false


func get_bonus_max_hp() -> int:
	var lv := get_building_level("plaza")
	if lv >= 3:
		return 30
	if lv == 2:
		return 15
	return 0


func get_weapon_bonus(wid: String) -> int:
	return int(weapon_levels.get(wid, 0)) * 3


func get_death_keep_ratio() -> float:
	return 0.65 if bool(shrine_talents.get("keep_rate", false)) else 0.40


func get_bonus_start_sp() -> int:
	return 2 if bool(shrine_talents.get("start_sp", false)) else 0
