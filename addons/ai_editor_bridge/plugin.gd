@tool
extends EditorPlugin

const DEFAULT_PORT := 17707
const SETTING_PORT := "ai_editor_bridge/port"

const BridgeLogger := preload("res://addons/ai_editor_bridge/bridge_logger.gd")
const HttpServer := preload("res://addons/ai_editor_bridge/http_server.gd")
const BridgeActions := preload("res://addons/ai_editor_bridge/bridge_actions.gd")

var _logger: BridgeLogger
var _server: HttpServer
var _actions: BridgeActions


func _enter_tree() -> void:
	if not ProjectSettings.has_setting(SETTING_PORT):
		ProjectSettings.set_setting(SETTING_PORT, DEFAULT_PORT)
		ProjectSettings.set_initial_value(SETTING_PORT, DEFAULT_PORT)
		ProjectSettings.add_property_info({
			"name": SETTING_PORT,
			"type": TYPE_INT,
			"hint": PROPERTY_HINT_RANGE,
			"hint_string": "1024,65535,1",
		})

	var port := int(ProjectSettings.get_setting(SETTING_PORT, DEFAULT_PORT))
	_logger = BridgeLogger.new()
	OS.add_logger(_logger)

	_actions = BridgeActions.new(_logger)
	_server = HttpServer.new()
	var err := _server.start(port, _actions.handle_request)
	if err == OK:
		set_process(true)
		print("[AIEditorBridge] Listening on http://127.0.0.1:%d" % port)
	else:
		set_process(false)
		push_error("[AIEditorBridge] Failed to bind 127.0.0.1:%d (error %d)" % [port, err])


func _process(_delta: float) -> void:
	if _server != null:
		_server.poll()


func _exit_tree() -> void:
	set_process(false)
	if _server != null:
		_server.stop()
		_server = null
	if _logger != null:
		OS.remove_logger(_logger)
		_logger = null
	_actions = null
	print("[AIEditorBridge] Stopped")
