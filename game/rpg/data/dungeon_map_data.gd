class_name DungeonMapData
extends RefCounted

## Data structures for the Isaac-style macro room graph and 13x9 micro grid.

const GRID_W := 7
const GRID_H := 7
const ROOM_W := 13
const ROOM_H := 9
const TILE_SIZE := 1.25
const ROOM_SPACING_X := 22.0
const ROOM_SPACING_Z := 16.5

enum RoomType {
	START,
	COMBAT,
	PUZZLE,
	TREASURE,
	EVENT,
	SHOP,
	BOSS,
}

enum DoorType {
	NONE,
	NORMAL,
	TREASURE,
	BOSS,
}

enum TileType {
	FLOOR,
	WALL,
	PILLAR,
	WATER,
	PIT,
	BRIDGE,
	SPIKE,
	PLATE,
}

const DIRS := {
	"N": Vector2i(0, -1),
	"S": Vector2i(0, 1),
	"E": Vector2i(1, 0),
	"W": Vector2i(-1, 0),
}

const OPPOSITE_DIR := {
	"N": "S",
	"S": "N",
	"E": "W",
	"W": "E",
}

const DOOR_GRID_POS := {
	"N": Vector2i(6, 0),
	"S": Vector2i(6, 8),
	"W": Vector2i(0, 4),
	"E": Vector2i(12, 4),
}


class RoomData:
	extends RefCounted

	var coord: Vector2i = Vector2i.ZERO
	var type: int = RoomType.COMBAT
	var template_id: String = "open"
	var doors: Dictionary = {"N": DoorType.NONE, "S": DoorType.NONE, "E": DoorType.NONE, "W": DoorType.NONE}
	var tiles: Array = [] # Array[Array[int]] indexed [y][x]
	var initial_tiles: Array = []
	var spawns: Array[Dictionary] = []
	var initial_spawns: Array[Dictionary] = []
	var cleared: bool = false
	var visited: bool = false
	var revealed_on_map: bool = false
	var locked: bool = false
	var puzzle_solved: bool = false

	func _init(p_coord: Vector2i = Vector2i.ZERO, p_type: int = RoomType.COMBAT) -> void:
		coord = p_coord
		type = p_type
		tiles = []
		for y in ROOM_H:
			var row: Array[int] = []
			row.resize(ROOM_W)
			row.fill(TileType.FLOOR)
			tiles.append(row)

	func snapshot_initial_state() -> void:
		initial_tiles.clear()
		for row in tiles:
			initial_tiles.append((row as Array).duplicate())
		initial_spawns.clear()
		for sp in spawns:
			initial_spawns.append((sp as Dictionary).duplicate(true))

	func restore_initial_state() -> void:
		if not initial_tiles.is_empty():
			tiles.clear()
			for row in initial_tiles:
				tiles.append((row as Array).duplicate())
		if not initial_spawns.is_empty():
			spawns.clear()
			for sp in initial_spawns:
				spawns.append((sp as Dictionary).duplicate(true))

	func get_tile(gx: int, gy: int) -> int:
		if gx < 0 or gy < 0 or gx >= ROOM_W or gy >= ROOM_H:
			return TileType.WALL
		return int(tiles[gy][gx])

	func set_tile(gx: int, gy: int, t: int) -> void:
		if gx < 0 or gy < 0 or gx >= ROOM_W or gy >= ROOM_H:
			return
		tiles[gy][gx] = t

	func is_walkable(gx: int, gy: int) -> bool:
		var t := get_tile(gx, gy)
		return t == TileType.FLOOR or t == TileType.BRIDGE or t == TileType.SPIKE or t == TileType.PLATE

	func world_origin() -> Vector3:
		return Vector3(float(coord.x) * ROOM_SPACING_X, 0.0, float(coord.y) * ROOM_SPACING_Z)

	func tile_to_local(gx: int, gy: int) -> Vector3:
		var ox := (float(gx) - float(ROOM_W - 1) * 0.5) * TILE_SIZE
		var oz := (float(gy) - float(ROOM_H - 1) * 0.5) * TILE_SIZE
		return Vector3(ox, 0.0, oz)

	func tile_to_world(gx: int, gy: int) -> Vector3:
		return world_origin() + tile_to_local(gx, gy)

	func get_door_direction_at_step(from_pos: Vector2i, dir_vec: Vector2i) -> String:
		for d_name in DIRS.keys():
			if int(doors.get(d_name, DoorType.NONE)) == DoorType.NONE:
				continue
			if from_pos == DOOR_GRID_POS[d_name] and dir_vec == DIRS[d_name]:
				return d_name
		return ""


var floor_num: int = 1
var seed_value: int = 0
var start_coord: Vector2i = Vector2i(3, 3)
var boss_coord: Vector2i = Vector2i(3, 3)
var rooms: Dictionary = {} # Vector2i -> RoomData


func get_room(coord: Vector2i) -> RoomData:
	return rooms.get(coord, null) as RoomData


static func room_type_label(t: int) -> String:
	match t:
		RoomType.START:
			return "起始圣殿"
		RoomType.COMBAT:
			return "试炼大厅"
		RoomType.PUZZLE:
			return "机关密室"
		RoomType.TREASURE:
			return "黄金宝库"
		RoomType.EVENT:
			return "遗迹营地"
		RoomType.SHOP:
			return "秘境商摊"
		RoomType.BOSS:
			return "深渊王座"
	return "未知房间"
