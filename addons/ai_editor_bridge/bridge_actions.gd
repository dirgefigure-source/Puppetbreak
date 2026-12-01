@tool
extends RefCounted

var _logger: RefCounted


func _init(logger: RefCounted) -> void:
	_logger = logger


func handle_request(method: String, path: String, query: Dictionary, body: PackedByteArray) -> Dictionary:
	var payload := {}
	if body.size() > 0:
		var text := body.get_string_from_utf8()
		var parsed: Variant = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			return _json_err(400, "Request body must be a JSON object")
		payload = parsed

	match [method, path]:
		["GET", "/health"], ["GET", "/status"]:
			return _handle_status()
		["GET", "/files"]:
			return _handle_files(query)
		["GET", "/scene/tree"]:
			return _handle_scene_tree(query)
		["GET", "/node/get"]:
			return _handle_node_get(query)
		["GET", "/logs"]:
			return _handle_logs(query)
		["GET", "/screenshot"]:
			return _handle_screenshot(query)
		["POST", "/scene/new"]:
			return _handle_scene_new(payload)
		["POST", "/scene/open"]:
			return _handle_scene_open(payload)
		["POST", "/scene/reload"]:
			return _handle_scene_reload(payload)
		["POST", "/scene/save"]:
			return _handle_scene_save(payload)
		["POST", "/scene/close"]:
			return _handle_scene_close()
		["POST", "/node/add"]:
			return _handle_node_add(payload)
		["POST", "/node/update"]:
			return _handle_node_update(payload)
		["POST", "/node/delete"]:
			return _handle_node_delete(payload)
		["POST", "/node/select"]:
			return _handle_node_select(payload)
		["POST", "/play"]:
			return _handle_play(payload)
		["POST", "/stop"]:
			return _handle_stop()
		["POST", "/filesystem/scan"]:
			return _handle_filesystem_scan()
		["POST", "/editor/screen"]:
			return _handle_editor_screen(payload)
		_:
			return _json_err(404, "Unknown route: %s %s" % [method, path])


func _handle_status() -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	var selected_paths: Array[String] = []
	if root != null:
		for node in EditorInterface.get_selection().get_selected_nodes():
			if root == node:
				selected_paths.append(".")
			elif root.is_ancestor_of(node):
				selected_paths.append(str(root.get_path_to(node)))

	return _json_ok({
		"godot_version": Engine.get_version_info().get("string", ""),
		"project_name": str(ProjectSettings.get_setting("application/config/name", "")),
		"project_path": ProjectSettings.globalize_path("res://"),
		"open_scenes": Array(EditorInterface.get_open_scenes()),
		"unsaved_scenes": Array(EditorInterface.get_unsaved_scenes()),
		"edited_scene_path": root.scene_file_path if root != null else "",
		"edited_scene_root": root.name if root != null else "",
		"edited_scene_root_class": root.get_class() if root != null else "",
		"is_playing": EditorInterface.is_playing_scene(),
		"playing_scene": EditorInterface.get_playing_scene(),
		"selection": selected_paths,
	})


func _handle_files(query: Dictionary) -> Dictionary:
	var start_dir := str(query.get("dir", "res://"))
	var ext_filter := str(query.get("ext", "")).to_lower()
	if not start_dir.begins_with("res://"):
		return _json_err(400, "dir must start with res://")

	var files: Array[String] = []
	_scan_dir_recursive(start_dir, ext_filter, files)
	files.sort()
	return _json_ok({"dir": start_dir, "files": files})


func _scan_dir_recursive(dir_path: String, ext_filter: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	while true:
		var entry := dir.get_next()
		if entry.is_empty():
			break
		if entry == "." or entry == ".." or entry == ".godot":
			continue
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			_scan_dir_recursive(full, ext_filter, out_files)
		else:
			if ext_filter.is_empty() or entry.get_extension().to_lower() == ext_filter:
				out_files.append(full)
	dir.list_dir_end()


func _handle_scene_tree(query: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return _json_ok({"scene_path": "", "tree": null})
	var max_depth := int(query.get("max_depth", "-1"))
	var include_props := str(query.get("include_props", "false")).to_lower() == "true"
	return _json_ok({
		"scene_path": root.scene_file_path,
		"tree": _serialize_node_tree(root, root, 0, max_depth, include_props),
	})


func _serialize_node_tree(
	node: Node,
	root: Node,
	depth: int,
	max_depth: int,
	include_props: bool
) -> Dictionary:
	var rel_path := "." if node == root else str(root.get_path_to(node))
	var script_res: Variant = node.get_script()
	var script_path := ""
	if script_res is Script:
		script_path = (script_res as Script).resource_path

	var groups: Array[String] = []
	for g in node.get_groups():
		var gs := str(g)
		if not gs.begins_with("_"):
			groups.append(gs)

	var item := {
		"name": str(node.name),
		"class": node.get_class(),
		"path": rel_path,
		"scene_file_path": node.scene_file_path,
		"script": script_path,
		"groups": groups,
		"children": [],
	}
	if include_props:
		item["properties"] = _extract_node_properties(node)

	if max_depth < 0 or depth < max_depth:
		var children: Array[Dictionary] = []
		for child in node.get_children():
			children.append(_serialize_node_tree(child, root, depth + 1, max_depth, include_props))
		item["children"] = children
	return item


func _handle_node_get(query: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return _json_err(400, "No edited scene is open")
	var path := str(query.get("path", "."))
	var node := _resolve_node(root, path)
	if node == null:
		return _json_err(404, "Node not found: " + path)

	var script_res: Variant = node.get_script()
	var script_path := (script_res as Script).resource_path if script_res is Script else ""
	var connections: Array[Dictionary] = []
	for conn in node.get_incoming_connections():
		var sig: Signal = conn.get("signal")
		var callable: Callable = conn.get("callable")
		connections.append({
			"signal": sig.get_name(),
			"source": str(root.get_path_to(sig.get_object() as Node)) if sig.get_object() is Node else "",
			"method": str(callable.get_method()),
		})

	return _json_ok({
		"name": str(node.name),
		"class": node.get_class(),
		"path": "." if node == root else str(root.get_path_to(node)),
		"script": script_path,
		"scene_file_path": node.scene_file_path,
		"properties": _extract_node_properties(node),
		"incoming_connections": connections,
	})


func _handle_scene_new(payload: Dictionary) -> Dictionary:
	var root_type := str(payload.get("root_type", "Node2D"))
	var root_name := str(payload.get("root_name", "Main"))
	var save_path := str(payload.get("save_path", ""))

	var root := _instantiate_node_by_type(root_type)
	if root == null:
		return _json_err(400, "Cannot instantiate root_type: " + root_type)
	root.name = root_name
	EditorInterface.add_root_node(root)

	if not save_path.is_empty():
		EditorInterface.save_scene_as(save_path, false)

	return _json_ok({
		"root_name": str(root.name),
		"root_class": root.get_class(),
		"scene_path": root.scene_file_path,
	})


func _handle_scene_open(payload: Dictionary) -> Dictionary:
	var path := str(payload.get("path", ""))
	if path.is_empty():
		return _json_err(400, "Missing 'path'")
	if not ResourceLoader.exists(path):
		return _json_err(404, "Scene not found: " + path)
	var set_inherited := bool(payload.get("set_inherited", false))
	EditorInterface.open_scene_from_path(path, set_inherited)
	var root := EditorInterface.get_edited_scene_root()
	return _json_ok({
		"scene_path": root.scene_file_path if root != null else path,
		"root_name": str(root.name) if root != null else "",
	})


func _handle_scene_reload(payload: Dictionary) -> Dictionary:
	var path := str(payload.get("path", ""))
	if path.is_empty():
		var root := EditorInterface.get_edited_scene_root()
		if root == null or root.scene_file_path.is_empty():
			return _json_err(400, "No saved edited scene to reload")
		path = root.scene_file_path
	EditorInterface.reload_scene_from_path(path)
	return _json_ok({"reloaded": path})


func _handle_scene_save(payload: Dictionary) -> Dictionary:
	var save_all := bool(payload.get("all", false))
	var path := str(payload.get("path", ""))
	if save_all:
		EditorInterface.save_all_scenes()
		return _json_ok({"saved_all": true})
	var err := OK
	if not path.is_empty():
		EditorInterface.save_scene_as(path, false)
	else:
		err = EditorInterface.save_scene()
	if err != OK:
		return _json_err(500, "Failed to save scene, error code: " + str(err))
	var root := EditorInterface.get_edited_scene_root()
	return _json_ok({"scene_path": root.scene_file_path if root != null else path})


func _handle_scene_close() -> Dictionary:
	var err := EditorInterface.close_scene()
	if err != OK:
		return _json_err(500, "Failed to close scene, error code: " + str(err))
	return _json_ok({"closed": true})


func _handle_node_add(payload: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return _json_err(400, "No edited scene is open. Create or open a scene first.")

	var parent_path := str(payload.get("parent", "."))
	var parent := _resolve_node(root, parent_path)
	if parent == null:
		return _json_err(404, "Parent node not found: " + parent_path)

	var scene_path := str(payload.get("scene_path", ""))
	var node_type := str(payload.get("type", "Node"))
	var node: Node = null

	if not scene_path.is_empty():
		var packed := ResourceLoader.load(scene_path)
		if not (packed is PackedScene):
			return _json_err(400, "Not a PackedScene: " + scene_path)
		node = (packed as PackedScene).instantiate()
	else:
		node = _instantiate_node_by_type(node_type)

	if node == null:
		return _json_err(400, "Failed to instantiate node type: " + node_type)

	var desired_name := str(payload.get("name", ""))
	if not desired_name.is_empty():
		node.name = desired_name

	var script_path := str(payload.get("script", ""))
	if not script_path.is_empty():
		var scr := ResourceLoader.load(script_path)
		if not (scr is Script):
			node.free()
			return _json_err(400, "Invalid script path: " + script_path)
		node.set_script(scr)

	var props: Variant = payload.get("properties", {})
	if typeof(props) == TYPE_DICTIONARY:
		var apply_err := _apply_properties_direct(node, props as Dictionary)
		if not apply_err.is_empty():
			node.free()
			return _json_err(400, apply_err)

	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("AI Bridge: Add " + str(node.name))
	ur.add_do_method(parent, "add_child", node, true)
	ur.add_do_method(node, "set_owner", root)
	ur.add_do_reference(node)
	ur.add_undo_method(parent, "remove_child", node)
	ur.commit_action()

	if bool(payload.get("select", true)):
		EditorInterface.edit_node(node)

	return _json_ok({
		"name": str(node.name),
		"class": node.get_class(),
		"path": str(root.get_path_to(node)),
	})


func _handle_node_update(payload: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return _json_err(400, "No edited scene is open")

	var path := str(payload.get("path", ""))
	if path.is_empty():
		return _json_err(400, "Missing 'path'")
	var node := _resolve_node(root, path)
	if node == null:
		return _json_err(404, "Node not found: " + path)

	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("AI Bridge: Update " + str(node.name))
	var has_ops := false

	if payload.has("name"):
		var new_name := str(payload.get("name", ""))
		if not new_name.is_empty() and new_name != str(node.name):
			ur.add_do_property(node, "name", new_name)
			ur.add_undo_property(node, "name", node.name)
			has_ops = true

	if payload.has("script"):
		var script_path := str(payload.get("script", ""))
		var old_script: Variant = node.get_script()
		if script_path.is_empty():
			ur.add_do_method(node, "set_script", null)
			ur.add_undo_method(node, "set_script", old_script)
			has_ops = true
		else:
			var scr := ResourceLoader.load(script_path)
			if not (scr is Script):
				return _json_err(400, "Invalid script path: " + script_path)
			ur.add_do_method(node, "set_script", scr)
			ur.add_undo_method(node, "set_script", old_script)
			has_ops = true

	var props: Variant = payload.get("properties", {})
	if typeof(props) == TYPE_DICTIONARY and not (props as Dictionary).is_empty():
		var prop_meta := _build_property_meta_map(node)
		for key in (props as Dictionary).keys():
			var prop_name := str(key)
			if not prop_meta.has(prop_name):
				return _json_err(400, "Unknown property '%s' on %s" % [prop_name, node.get_class()])
			var old_val: Variant = node.get(prop_name)
			var conv := _convert_json_to_variant((props as Dictionary)[key], prop_meta[prop_name], old_val)
			if not conv.ok:
				return _json_err(400, "Property '%s': %s" % [prop_name, conv.error])
			ur.add_do_property(node, prop_name, conv.value)
			ur.add_undo_property(node, prop_name, old_val)
			has_ops = true

	if not has_ops:
		return _json_ok({"path": "." if node == root else str(root.get_path_to(node)), "changed": false})

	ur.commit_action()
	return _json_ok({
		"name": str(node.name),
		"path": "." if node == root else str(root.get_path_to(node)),
		"changed": true,
	})


func _handle_node_delete(payload: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return _json_err(400, "No edited scene is open")

	var path := str(payload.get("path", ""))
	if path.is_empty() or path == ".":
		return _json_err(400, "Cannot delete scene root via /node/delete; use /scene/close instead")

	var node := _resolve_node(root, path)
	if node == null:
		return _json_err(404, "Node not found: " + path)
	var parent := node.get_parent()
	if parent == null:
		return _json_err(400, "Target node has no parent")

	var owned_nodes: Array[Node] = []
	_collect_owned_nodes(node, root, owned_nodes)

	var ur := EditorInterface.get_editor_undo_redo()
	ur.create_action("AI Bridge: Delete " + str(node.name))
	ur.add_do_method(parent, "remove_child", node)
	ur.add_undo_method(parent, "add_child", node, true)
	for owned in owned_nodes:
		ur.add_undo_method(owned, "set_owner", root)
	ur.add_undo_reference(node)
	ur.commit_action()

	return _json_ok({"deleted": path})


func _collect_owned_nodes(node: Node, root: Node, out: Array[Node]) -> void:
	if node.owner == root:
		out.append(node)
	for child in node.get_children():
		_collect_owned_nodes(child, root, out)


func _handle_node_select(payload: Dictionary) -> Dictionary:
	var root := EditorInterface.get_edited_scene_root()
	if root == null:
		return _json_err(400, "No edited scene is open")

	var paths: Variant = payload.get("paths", [])
	if typeof(paths) != TYPE_ARRAY:
		return _json_err(400, "'paths' must be an array of node paths")

	var selection := EditorInterface.get_selection()
	selection.clear()
	var selected: Array[String] = []
	var last_node: Node = null
	for p in (paths as Array):
		var ps := str(p)
		var node := _resolve_node(root, ps)
		if node == null:
			return _json_err(404, "Node not found: " + ps)
		selection.add_node(node)
		selected.append("." if node == root else str(root.get_path_to(node)))
		last_node = node

	if last_node != null:
		EditorInterface.inspect_object(last_node)

	return _json_ok({"selected": selected})


func _handle_play(payload: Dictionary) -> Dictionary:
	var mode := str(payload.get("mode", "current"))
	match mode:
		"main":
			EditorInterface.play_main_scene()
		"current":
			var root := EditorInterface.get_edited_scene_root()
			if root == null:
				return _json_err(400, "No edited scene open to play")
			if root.scene_file_path.is_empty():
				return _json_err(400, "Current scene must be saved before playing (call POST /scene/save first)")
			EditorInterface.play_current_scene()
		"custom":
			var scene_path := str(payload.get("scene", ""))
			if scene_path.is_empty():
				return _json_err(400, "Missing 'scene' for mode='custom'")
			EditorInterface.play_custom_scene(scene_path)
		_:
			return _json_err(400, "Invalid mode: " + mode)

	return _json_ok({
		"is_playing": EditorInterface.is_playing_scene(),
		"playing_scene": EditorInterface.get_playing_scene(),
	})


func _handle_stop() -> Dictionary:
	EditorInterface.stop_playing_scene()
	return _json_ok({"is_playing": EditorInterface.is_playing_scene()})


func _handle_filesystem_scan() -> Dictionary:
	EditorInterface.get_resource_filesystem().scan()
	return _json_ok({"scanning": true})


func _handle_editor_screen(payload: Dictionary) -> Dictionary:
	if payload.has("screen"):
		EditorInterface.set_main_screen_editor(str(payload.get("screen", "2D")))
	if payload.has("script"):
		var script_path := str(payload.get("script", ""))
		var scr := ResourceLoader.load(script_path)
		if not (scr is Script):
			return _json_err(400, "Invalid script path: " + script_path)
		var line := int(payload.get("line", 1))
		var col := int(payload.get("column", 1))
		EditorInterface.edit_script(scr as Script, line, col, true)
	return _json_ok({"ok": true})


func _handle_logs(query: Dictionary) -> Dictionary:
	var limit := int(query.get("limit", "100"))
	var errors_only := str(query.get("errors_only", "false")).to_lower() == "true"
	var clear := str(query.get("clear", "false")).to_lower() == "true"
	var entries: Array[Dictionary] = []
	if _logger != null and _logger.has_method("get_entries"):
		entries = _logger.get_entries(limit, errors_only, clear)
	return _json_ok({
		"entries": entries,
		"log_file": ProjectSettings.globalize_path("user://logs/godot.log"),
	})


func _handle_screenshot(query: Dictionary) -> Dictionary:
	var target := str(query.get("target", "editor"))
	var vp: Viewport = null
	match target:
		"editor":
			vp = EditorInterface.get_base_control().get_viewport()
		"viewport2d":
			vp = EditorInterface.get_editor_viewport_2d()
		"viewport3d":
			vp = EditorInterface.get_editor_viewport_3d(0)
		_:
			return _json_err(400, "Invalid target (expected editor|viewport2d|viewport3d)")

	if vp == null or vp.get_texture() == null:
		return _json_err(500, "Target viewport texture unavailable")

	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return _json_err(500, "Captured image is empty")

	var save_path := str(query.get("save_path", ""))
	if not save_path.is_empty():
		var abs_path := ProjectSettings.globalize_path(save_path) if save_path.begins_with("res://") or save_path.begins_with("user://") else save_path
		var err := img.save_png(abs_path)
		if err != OK:
			return _json_err(500, "Failed to save PNG, error code: " + str(err))
		return _json_ok({
			"saved_to": abs_path,
			"width": img.get_width(),
			"height": img.get_height(),
		})

	var png_bytes := img.save_png_to_buffer()
	return {
		"status": 200,
		"content_type": "image/png",
		"body": png_bytes,
	}


func _resolve_node(root: Node, path: String) -> Node:
	if path.is_empty() or path == ".":
		return root
	return root.get_node_or_null(NodePath(path))


func _instantiate_node_by_type(type_name: String) -> Node:
	if ClassDB.class_exists(type_name) and ClassDB.can_instantiate(type_name):
		var obj: Variant = ClassDB.instantiate(type_name)
		if obj is Node:
			return obj as Node
		if obj is Object:
			(obj as Object).free()
		return null

	for cls in ProjectSettings.get_global_class_list():
		if str(cls.get("class", "")) == type_name:
			var scr := ResourceLoader.load(str(cls.get("path", "")))
			if scr is Script:
				var inst: Variant = (scr as Script).new()
				if inst is Node:
					return inst as Node
				if inst is Object:
					(inst as Object).free()
	return null


func _apply_properties_direct(node: Node, props: Dictionary) -> String:
	var prop_meta := _build_property_meta_map(node)
	for key in props.keys():
		var prop_name := str(key)
		if not prop_meta.has(prop_name):
			return "Unknown property '%s' on %s" % [prop_name, node.get_class()]
		var old_val: Variant = node.get(prop_name)
		var conv := _convert_json_to_variant(props[key], prop_meta[prop_name], old_val)
		if not conv.ok:
			return "Property '%s': %s" % [prop_name, conv.error]
		node.set(prop_name, conv.value)
	return ""


func _build_property_meta_map(obj: Object) -> Dictionary:
	var map := {}
	for p in obj.get_property_list():
		var name := str(p.get("name", ""))
		if not name.is_empty():
			map[name] = p
	return map


func _extract_node_properties(node: Node) -> Dictionary:
	var result := {}
	for p in node.get_property_list():
		var usage := int(p.get("usage", 0))
		if (usage & PROPERTY_USAGE_EDITOR) == 0:
			continue
		var prop_name := str(p.get("name", ""))
		if prop_name.is_empty() or prop_name == "script" or prop_name == "owner":
			continue
		var val: Variant = node.get(prop_name)
		result[prop_name] = _serialize_variant(val)
	return result


func _serialize_variant(val: Variant) -> Variant:
	match typeof(val):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return val
		TYPE_STRING_NAME, TYPE_NODE_PATH:
			return str(val)
		TYPE_VECTOR2:
			var v := val as Vector2
			return [v.x, v.y]
		TYPE_VECTOR2I:
			var v := val as Vector2i
			return [v.x, v.y]
		TYPE_VECTOR3:
			var v := val as Vector3
			return [v.x, v.y, v.z]
		TYPE_VECTOR3I:
			var v := val as Vector3i
			return [v.x, v.y, v.z]
		TYPE_RECT2:
			var r := val as Rect2
			return [r.position.x, r.position.y, r.size.x, r.size.y]
		TYPE_COLOR:
			var c := val as Color
			return c.to_html(true)
		TYPE_OBJECT:
			if val == null:
				return null
			if val is Resource:
				return (val as Resource).resource_path
			return str(val)
		TYPE_ARRAY:
			var arr := []
			for item in (val as Array):
				arr.append(_serialize_variant(item))
			return arr
		TYPE_DICTIONARY:
			var d := {}
			for k in (val as Dictionary).keys():
				d[str(k)] = _serialize_variant((val as Dictionary)[k])
			return d
		_:
			return str(val)


func _convert_json_to_variant(raw: Variant, meta: Dictionary, current_val: Variant) -> Dictionary:
	var target_type := int(meta.get("type", TYPE_NIL))
	if target_type == TYPE_NIL:
		target_type = typeof(current_val)

	match target_type:
		TYPE_BOOL:
			return {"ok": true, "value": bool(raw)}
		TYPE_INT:
			return {"ok": true, "value": int(raw)}
		TYPE_FLOAT:
			return {"ok": true, "value": float(raw)}
		TYPE_STRING:
			return {"ok": true, "value": str(raw)}
		TYPE_STRING_NAME:
			return {"ok": true, "value": StringName(str(raw))}
		TYPE_NODE_PATH:
			return {"ok": true, "value": NodePath(str(raw))}
		TYPE_VECTOR2:
			if typeof(raw) == TYPE_ARRAY and (raw as Array).size() == 2:
				return {"ok": true, "value": Vector2(float(raw[0]), float(raw[1]))}
			if typeof(raw) == TYPE_DICTIONARY:
				return {"ok": true, "value": Vector2(float(raw.get("x", 0)), float(raw.get("y", 0)))}
			return {"ok": false, "error": "Expected [x, y] or {x, y} for Vector2"}
		TYPE_VECTOR2I:
			if typeof(raw) == TYPE_ARRAY and (raw as Array).size() == 2:
				return {"ok": true, "value": Vector2i(int(raw[0]), int(raw[1]))}
			if typeof(raw) == TYPE_DICTIONARY:
				return {"ok": true, "value": Vector2i(int(raw.get("x", 0)), int(raw.get("y", 0)))}
			return {"ok": false, "error": "Expected [x, y] or {x, y} for Vector2i"}
		TYPE_VECTOR3:
			if typeof(raw) == TYPE_ARRAY and (raw as Array).size() == 3:
				return {"ok": true, "value": Vector3(float(raw[0]), float(raw[1]), float(raw[2]))}
			if typeof(raw) == TYPE_DICTIONARY:
				return {"ok": true, "value": Vector3(float(raw.get("x", 0)), float(raw.get("y", 0)), float(raw.get("z", 0)))}
			return {"ok": false, "error": "Expected [x, y, z] or {x, y, z} for Vector3"}
		TYPE_VECTOR3I:
			if typeof(raw) == TYPE_ARRAY and (raw as Array).size() == 3:
				return {"ok": true, "value": Vector3i(int(raw[0]), int(raw[1]), int(raw[2]))}
			if typeof(raw) == TYPE_DICTIONARY:
				return {"ok": true, "value": Vector3i(int(raw.get("x", 0)), int(raw.get("y", 0)), int(raw.get("z", 0)))}
			return {"ok": false, "error": "Expected [x, y, z] or {x, y, z} for Vector3i"}
		TYPE_RECT2:
			if typeof(raw) == TYPE_ARRAY and (raw as Array).size() == 4:
				return {"ok": true, "value": Rect2(float(raw[0]), float(raw[1]), float(raw[2]), float(raw[3]))}
			return {"ok": false, "error": "Expected [x, y, w, h] for Rect2"}
		TYPE_COLOR:
			if typeof(raw) == TYPE_STRING:
				return {"ok": true, "value": Color.from_string(str(raw), Color.WHITE)}
			if typeof(raw) == TYPE_ARRAY and ((raw as Array).size() == 3 or (raw as Array).size() == 4):
				var a := 1.0 if (raw as Array).size() == 3 else float(raw[3])
				return {"ok": true, "value": Color(float(raw[0]), float(raw[1]), float(raw[2]), a)}
			return {"ok": false, "error": "Expected hex string or [r, g, b(, a)] for Color"}
		TYPE_OBJECT:
			if raw == null or str(raw).is_empty():
				return {"ok": true, "value": null}
			var res_path := str(raw)
			if not ResourceLoader.exists(res_path):
				return {"ok": false, "error": "Resource not found: " + res_path}
			return {"ok": true, "value": ResourceLoader.load(res_path)}
		_:
			return {"ok": true, "value": raw}


func _json_ok(data: Dictionary) -> Dictionary:
	var payload := {"ok": true}
	for k in data.keys():
		payload[k] = data[k]
	return {
		"status": 200,
		"content_type": "application/json; charset=utf-8",
		"body": JSON.stringify(payload).to_utf8_buffer(),
	}


func _json_err(status: int, message: String) -> Dictionary:
	return {
		"status": status,
		"content_type": "application/json; charset=utf-8",
		"body": JSON.stringify({"ok": false, "error": message}).to_utf8_buffer(),
	}
