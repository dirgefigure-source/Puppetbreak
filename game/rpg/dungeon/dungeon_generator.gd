class_name DungeonGenerator
extends RefCounted

## Isaac-style constrained BFS room topology generator + 13x9 tile templates.

const Data := preload("res://game/rpg/data/dungeon_map_data.gd")


static func generate(floor_num: int = 1, seed_val: int = 0) -> Data:
	var rng := RandomNumberGenerator.new()
	if seed_val == 0:
		rng.randomize()
		seed_val = int(rng.randi() & 0x7fffffff)
	else:
		rng.seed = seed_val

	var target_count := clampi(8 + floor_num * 2, 8, 16)
	var best_map: Data = null

	for _attempt in 16:
		var candidate := _try_build_topology(floor_num, seed_val + _attempt * 97, target_count, rng)
		if candidate != null:
			best_map = candidate
			break

	if best_map == null:
		best_map = _build_fallback_topology(floor_num, seed_val)

	_assign_room_types_and_doors(best_map, rng)
	_populate_all_room_tiles(best_map, rng)

	var start_room := best_map.get_room(best_map.start_coord)
	if start_room != null:
		start_room.visited = true
		start_room.cleared = true
		start_room.revealed_on_map = true
		for d_name in Data.DIRS.keys():
			var n_coord: Vector2i = best_map.start_coord + Data.DIRS[d_name]
			var nr := best_map.get_room(n_coord)
			if nr != null:
				nr.revealed_on_map = true

	return best_map


static func _try_build_topology(floor_num: int, seed_val: int, target_count: int, rng: RandomNumberGenerator) -> Data:
	var map := Data.new()
	map.floor_num = floor_num
	map.seed_value = seed_val
	map.start_coord = Vector2i(Data.GRID_W / 2, Data.GRID_H / 2)

	var start_room := Data.RoomData.new(map.start_coord, Data.RoomType.START)
	map.rooms[map.start_coord] = start_room

	var queue: Array[Vector2i] = [map.start_coord]
	var guard := 0

	while map.rooms.size() < target_count and guard < 120:
		guard += 1
		if queue.is_empty():
			for k in map.rooms.keys():
				queue.append(k)
		var idx := rng.randi_range(0, queue.size() - 1)
		var curr: Vector2i = queue[idx]

		var dirs: Array = Data.DIRS.keys()
		_shuffle_array(dirs, rng)
		var added := false
		for d_name in dirs:
			var next_c: Vector2i = curr + Data.DIRS[d_name]
			if not _in_bounds(next_c) or map.rooms.has(next_c):
				continue
			# Isaac constraint: avoid loops by rejecting cells with >= 2 existing neighbors
			if _count_occupied_neighbors(map, next_c) >= 2:
				continue
			# Keep start room from immediately having > 3 branches on attempt
			if curr == map.start_coord and _count_occupied_neighbors(map, map.start_coord) >= 3:
				continue
			map.rooms[next_c] = Data.RoomData.new(next_c, Data.RoomType.COMBAT)
			queue.append(next_c)
			added = true
			if map.rooms.size() >= target_count or rng.randf() < 0.65:
				break
		if not added:
			queue.remove_at(idx)

	if map.rooms.size() < target_count:
		return null

	var dead_ends := _get_dead_ends(map)
	if dead_ends.size() < 2:
		return null
	return map


static func _build_fallback_topology(floor_num: int, seed_val: int) -> Data:
	var map := Data.new()
	map.floor_num = floor_num
	map.seed_value = seed_val
	map.start_coord = Vector2i(3, 3)
	var coords := [
		Vector2i(3, 3), Vector2i(3, 2), Vector2i(3, 1), Vector2i(4, 1),
		Vector2i(2, 3), Vector2i(1, 3), Vector2i(4, 3), Vector2i(3, 4), Vector2i(3, 5),
	]
	for c in coords:
		map.rooms[c] = Data.RoomData.new(c, Data.RoomType.START if c == map.start_coord else Data.RoomType.COMBAT)
	return map


static func _assign_room_types_and_doors(map: Data, rng: RandomNumberGenerator) -> void:
	var dead_ends := _get_dead_ends(map)
	# Sort dead ends descending by distance from start
	dead_ends.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := absi(a.x - map.start_coord.x) + absi(a.y - map.start_coord.y)
		var db := absi(b.x - map.start_coord.x) + absi(b.y - map.start_coord.y)
		if da != db:
			return da > db
		return a.distance_squared_to(map.start_coord) > b.distance_squared_to(map.start_coord)
	)

	if not dead_ends.is_empty():
		map.boss_coord = dead_ends[0]
		map.get_room(map.boss_coord).type = Data.RoomType.BOSS
		dead_ends.remove_at(0)

	if not dead_ends.is_empty():
		var t_idx := dead_ends.size() - 1 if dead_ends.size() > 1 else 0
		var t_coord: Vector2i = dead_ends[t_idx]
		map.get_room(t_coord).type = Data.RoomType.TREASURE
		dead_ends.remove_at(t_idx)

	if not dead_ends.is_empty():
		var e_coord: Vector2i = dead_ends[0]
		map.get_room(e_coord).type = Data.RoomType.EVENT
		dead_ends.remove_at(0)

	if not dead_ends.is_empty() and rng.randf() < 0.75:
		var s_coord: Vector2i = dead_ends[0]
		map.get_room(s_coord).type = Data.RoomType.SHOP
		dead_ends.remove_at(0)

	# Assign 1-2 puzzle rooms among combat rooms
	var combat_coords: Array[Vector2i] = []
	for c in map.rooms.keys():
		var r := map.get_room(c)
		if r.type == Data.RoomType.COMBAT:
			combat_coords.append(c)
	_shuffle_array(combat_coords, rng)
	var puzzle_target := mini(2, maxi(1, combat_coords.size() / 3))
	for i in puzzle_target:
		map.get_room(combat_coords[i]).type = Data.RoomType.PUZZLE

	# Connect adjacent rooms with doors (color-coded for Treasure / Boss)
	for c in map.rooms.keys():
		var room := map.get_room(c)
		for d_name in Data.DIRS.keys():
			var n_coord: Vector2i = c + Data.DIRS[d_name]
			var neighbor := map.get_room(n_coord)
			if neighbor == null:
				continue
			var door_t := Data.DoorType.NORMAL
			if room.type == Data.RoomType.BOSS or neighbor.type == Data.RoomType.BOSS:
				door_t = Data.DoorType.BOSS
			elif room.type == Data.RoomType.TREASURE or neighbor.type == Data.RoomType.TREASURE:
				door_t = Data.DoorType.TREASURE
			room.doors[d_name] = door_t


static func _populate_all_room_tiles(map: Data, rng: RandomNumberGenerator) -> void:
	var combat_templates := [
		"pillars_4",
		"water_bridge",
		"center_cross",
		"side_alcoves",
		"spike_corridor",
		"barrel_arena",
		"moat_island",
		"open",
	]
	var puzzle_templates := ["puzzle_plates", "puzzle_moat_island", "puzzle_spike_boxes"]
	for c in map.rooms.keys():
		var room := map.get_room(c)
		room.spawns.clear()
		match room.type:
			Data.RoomType.START:
				room.template_id = "start_shrine"
				room.cleared = true
				for gx in [2, 10]:
					for gy in [1, 7]:
						room.set_tile(gx, gy, Data.TileType.PILLAR)
			Data.RoomType.TREASURE:
				room.template_id = "treasure_pedestal"
				room.cleared = true
				for gx in [3, 9]:
					for gy in [2, 6]:
						room.set_tile(gx, gy, Data.TileType.PILLAR)
				room.spawns.append({"kind": "chest", "grid": Vector2i(6, 4), "opened": false, "reward_type": "relic"})
			Data.RoomType.EVENT:
				room.template_id = "event_camp"
				room.cleared = true
				room.set_tile(3, 2, Data.TileType.PILLAR)
				room.set_tile(9, 2, Data.TileType.PILLAR)
				if rng.randf() < 0.5:
					room.spawns.append({"kind": "shrine", "grid": Vector2i(6, 4), "used": false})
				else:
					var npcs := ["铁匠学徒", "炼金术士", "石匠大师"]
					room.spawns.append({"kind": "cage", "grid": Vector2i(6, 4), "opened": false, "npc_name": npcs[rng.randi_range(0, npcs.size() - 1)]})
			Data.RoomType.SHOP:
				room.template_id = "shop_stall"
				room.cleared = true
				room.set_tile(2, 1, Data.TileType.PILLAR)
				room.set_tile(10, 1, Data.TileType.PILLAR)
				room.spawns.append({"kind": "shop", "grid": Vector2i(6, 3), "used": false})
			Data.RoomType.BOSS:
				room.template_id = "boss_throne"
				for gx in [2, 10]:
					for gy in [2, 6]:
						room.set_tile(gx, gy, Data.TileType.PILLAR)
				room.spawns.append({"kind": "barrel", "grid": Vector2i(4, 4)})
				room.spawns.append({"kind": "barrel", "grid": Vector2i(8, 4)})
			Data.RoomType.PUZZLE:
				var ptpl: String = puzzle_templates[rng.randi_range(0, puzzle_templates.size() - 1)]
				room.template_id = ptpl
				_apply_puzzle_template(room, ptpl)
			_:
				var tpl: String = combat_templates[rng.randi_range(0, combat_templates.size() - 1)]
				room.template_id = tpl
				_apply_combat_template(room, tpl)

		# Safety guarantee: doorways and immediate entry cells are always walkable
		_clear_door_approaches(room)
		_populate_room_spawns(room, map.floor_num, rng)
		room.snapshot_initial_state()


static func _apply_combat_template(room: Data.RoomData, tpl: String) -> void:
	match tpl:
		"pillars_4":
			for gx in [3, 9]:
				for gy in [2, 6]:
					room.set_tile(gx, gy, Data.TileType.PILLAR)
			room.spawns.append({"kind": "barrel", "grid": Vector2i(6, 2)})
			room.spawns.append({"kind": "barrel", "grid": Vector2i(6, 6)})
			room.spawns.append({"kind": "cracked_rock", "grid": Vector2i(3, 4)})
		"water_bridge":
			for gy in range(2, 7):
				room.set_tile(5, gy, Data.TileType.WATER)
				room.set_tile(7, gy, Data.TileType.WATER)
			room.set_tile(5, 4, Data.TileType.BRIDGE)
			room.set_tile(7, 4, Data.TileType.BRIDGE)
			room.spawns.append({"kind": "barrel", "grid": Vector2i(6, 4)})
		"center_cross":
			for gx in [5, 7]:
				for gy in [3, 5]:
					room.set_tile(gx, gy, Data.TileType.PILLAR)
			room.spawns.append({"kind": "barrel", "grid": Vector2i(6, 4)})
		"side_alcoves":
			for gy in [2, 3, 5, 6]:
				room.set_tile(2, gy, Data.TileType.PILLAR)
				room.set_tile(10, gy, Data.TileType.PILLAR)
			room.set_tile(6, 3, Data.TileType.SPIKE)
			room.set_tile(6, 5, Data.TileType.SPIKE)
		"spike_corridor":
			for gx in [3, 9]:
				for gy in [2, 6]:
					room.set_tile(gx, gy, Data.TileType.PILLAR)
			for p in [Vector2i(5, 3), Vector2i(7, 3), Vector2i(6, 4), Vector2i(5, 5), Vector2i(7, 5)]:
				room.set_tile(p.x, p.y, Data.TileType.SPIKE)
			room.spawns.append({"kind": "barrel", "grid": Vector2i(6, 2)})
		"barrel_arena":
			for gx in [4, 8]:
				for gy in [2, 6]:
					room.set_tile(gx, gy, Data.TileType.PILLAR)
			for bp in [Vector2i(6, 2), Vector2i(4, 4), Vector2i(8, 4), Vector2i(6, 6)]:
				room.spawns.append({"kind": "barrel", "grid": bp})
			room.spawns.append({"kind": "cracked_rock", "grid": Vector2i(9, 4)})
		"moat_island":
			for gy in range(2, 7):
				room.set_tile(4, gy, Data.TileType.WATER)
				room.set_tile(8, gy, Data.TileType.WATER)
			room.set_tile(4, 4, Data.TileType.BRIDGE)
			room.spawns.append({"kind": "wood_crate", "grid": Vector2i(10, 4)})
			room.spawns.append({"kind": "barrel", "grid": Vector2i(6, 4)})


static func _apply_puzzle_template(room: Data.RoomData, tpl: String) -> void:
	match tpl:
		"puzzle_plates":
			for gx in [2, 10]:
				for gy in [2, 6]:
					room.set_tile(gx, gy, Data.TileType.PILLAR)
			room.set_tile(4, 4, Data.TileType.PLATE)
			room.set_tile(8, 4, Data.TileType.PLATE)
			room.spawns.append({"kind": "stone_crate", "grid": Vector2i(3, 3)})
			room.spawns.append({"kind": "stone_crate", "grid": Vector2i(9, 5)})
			room.spawns.append({"kind": "chest", "grid": Vector2i(6, 4), "opened": false, "reward_type": "puzzle", "locked_by_puzzle": true})
		"puzzle_moat_island":
			for gy in range(2, 7):
				room.set_tile(5, gy, Data.TileType.WATER)
				room.set_tile(7, gy, Data.TileType.WATER)
			room.set_tile(6, 2, Data.TileType.WATER)
			room.set_tile(6, 6, Data.TileType.WATER)
			room.set_tile(6, 3, Data.TileType.PLATE)
			room.spawns.append({"kind": "stone_crate", "grid": Vector2i(6, 4)})
			room.spawns.append({"kind": "wood_crate", "grid": Vector2i(3, 5)})
			room.spawns.append({"kind": "wood_crate", "grid": Vector2i(9, 5)})
			room.spawns.append({"kind": "chest", "grid": Vector2i(3, 2), "opened": false, "reward_type": "puzzle", "locked_by_puzzle": true})
		"puzzle_spike_boxes":
			for p in [Vector2i(4, 3), Vector2i(4, 5), Vector2i(8, 3), Vector2i(8, 5), Vector2i(6, 2), Vector2i(6, 6)]:
				room.set_tile(p.x, p.y, Data.TileType.SPIKE)
			room.set_tile(5, 4, Data.TileType.PLATE)
			room.set_tile(7, 4, Data.TileType.PLATE)
			room.spawns.append({"kind": "stone_crate", "grid": Vector2i(3, 4)})
			room.spawns.append({"kind": "stone_crate", "grid": Vector2i(9, 4)})
			room.spawns.append({"kind": "chest", "grid": Vector2i(6, 4), "opened": false, "reward_type": "puzzle", "locked_by_puzzle": true})
			room.spawns.append({"kind": "barrel", "grid": Vector2i(6, 3)})


static func _clear_door_approaches(room: Data.RoomData) -> void:
	for d_name in Data.DIRS.keys():
		if int(room.doors.get(d_name, Data.DoorType.NONE)) == Data.DoorType.NONE:
			continue
		var dp: Vector2i = Data.DOOR_GRID_POS[d_name]
		room.set_tile(dp.x, dp.y, Data.TileType.FLOOR)
		var inward: Vector2i = dp - Data.DIRS[d_name]
		if inward.x >= 0 and inward.y >= 0 and inward.x < Data.ROOM_W and inward.y < Data.ROOM_H:
			if room.get_tile(inward.x, inward.y) == Data.TileType.PILLAR or room.get_tile(inward.x, inward.y) == Data.TileType.WATER:
				room.set_tile(inward.x, inward.y, Data.TileType.FLOOR)


static func _populate_room_spawns(room: Data.RoomData, floor_num: int, rng: RandomNumberGenerator) -> void:
	if room.type != Data.RoomType.COMBAT and room.type != Data.RoomType.BOSS:
		return

	var reserved: Dictionary = {}
	for sp in room.spawns:
		if sp.has("grid"):
			reserved[sp["grid"]] = true

	var valid_cells: Array[Vector2i] = []
	for gy in range(1, Data.ROOM_H - 1):
		for gx in range(1, Data.ROOM_W - 1):
			var pos := Vector2i(gx, gy)
			if room.get_tile(gx, gy) != Data.TileType.FLOOR or reserved.has(pos):
				continue
			var too_close_to_door := false
			for d_name in Data.DIRS.keys():
				if int(room.doors.get(d_name, Data.DoorType.NONE)) == Data.DoorType.NONE:
					continue
				var dp: Vector2i = Data.DOOR_GRID_POS[d_name]
				if absi(pos.x - dp.x) + absi(pos.y - dp.y) <= 2:
					too_close_to_door = true
					break
			if not too_close_to_door:
				valid_cells.append(pos)

	_shuffle_array(valid_cells, rng)
	if valid_cells.is_empty():
		return

	if room.type == Data.RoomType.BOSS:
		room.spawns.append({"kind": "enemy", "enemy_type": "boss", "grid": Vector2i(Data.ROOM_W / 2, Data.ROOM_H / 2)})
		return

	var count := clampi(2 + floor_num / 2 + rng.randi_range(0, 1), 2, mini(4, valid_cells.size()))
	var pool := ["raider", "archer", "brute", "bomber"]
	for i in count:
		var etype: String = pool[rng.randi_range(0, pool.size() - 1)]
		room.spawns.append({
			"kind": "enemy",
			"enemy_type": etype,
			"grid": valid_cells[i],
		})


static func _get_dead_ends(map: Data) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in map.rooms.keys():
		if c == map.start_coord:
			continue
		if _count_occupied_neighbors(map, c) == 1:
			out.append(c)
	return out


static func _count_occupied_neighbors(map: Data, coord: Vector2i) -> int:
	var cnt := 0
	for d_name in Data.DIRS.keys():
		if map.rooms.has(coord + Data.DIRS[d_name]):
			cnt += 1
	return cnt


static func _in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.y >= 0 and coord.x < Data.GRID_W and coord.y < Data.GRID_H


static func _shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
