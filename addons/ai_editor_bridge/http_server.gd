@tool
extends RefCounted

const MAX_BODY_BYTES := 4 * 1024 * 1024
const CLIENT_TIMEOUT_MS := 5000

var _server := TCPServer.new()
var _clients: Array[Dictionary] = []
var _port: int = 17707
var _handler: Callable


func start(port: int, handler: Callable) -> Error:
	_port = port
	_handler = handler
	return _server.listen(_port, "127.0.0.1")


func stop() -> void:
	for client in _clients:
		var peer: StreamPeerTCP = client.peer
		peer.disconnect_from_host()
	_clients.clear()
	if _server.is_listening():
		_server.stop()


func is_listening() -> bool:
	return _server.is_listening()


func get_port() -> int:
	return _port


func poll() -> void:
	if not _server.is_listening():
		return

	while _server.is_connection_available():
		var peer := _server.take_connection()
		if peer != null:
			peer.set_no_delay(true)
			_clients.append({
				"peer": peer,
				"buffer": PackedByteArray(),
				"created_ms": Time.get_ticks_msec(),
			})

	var now := Time.get_ticks_msec()
	for i in range(_clients.size() - 1, -1, -1):
		var client := _clients[i]
		var peer: StreamPeerTCP = client.peer
		peer.poll()
		var status := peer.get_status()
		if status == StreamPeerTCP.STATUS_ERROR or status == StreamPeerTCP.STATUS_NONE:
			_clients.remove_at(i)
			continue

		if now - int(client.created_ms) > CLIENT_TIMEOUT_MS:
			_send_json_error(peer, 408, "Request timeout")
			peer.disconnect_from_host()
			_clients.remove_at(i)
			continue

		var available := peer.get_available_bytes()
		if available > 0:
			var res := peer.get_data(available)
			if res[0] == OK:
				var chunk: PackedByteArray = res[1]
				var buf: PackedByteArray = client.buffer
				buf.append_array(chunk)
				client.buffer = buf

		var parsed := _try_parse_request(client.buffer)
		if parsed.get("error", "") != "":
			_send_json_error(peer, 400, str(parsed.error))
			peer.disconnect_from_host()
			_clients.remove_at(i)
		elif parsed.get("complete", false):
			_handle_parsed_request(peer, parsed)
			peer.disconnect_from_host()
			_clients.remove_at(i)


func _try_parse_request(buf: PackedByteArray) -> Dictionary:
	var header_end := _find_header_end(buf)
	if header_end == -1:
		if buf.size() > 65536:
			return {"error": "Headers too large"}
		return {"complete": false}

	var header_text := buf.slice(0, header_end).get_string_from_utf8()
	var lines := header_text.split("\r\n", false)
	if lines.is_empty():
		return {"error": "Empty HTTP request"}

	var request_parts := lines[0].split(" ", false)
	if request_parts.size() < 2:
		return {"error": "Malformed request line"}

	var method := request_parts[0].to_upper()
	var raw_target := request_parts[1]
	var headers := {}
	for idx in range(1, lines.size()):
		var colon := lines[idx].find(":")
		if colon > 0:
			var key := lines[idx].substr(0, colon).strip_edges().to_lower()
			var value := lines[idx].substr(colon + 1).strip_edges()
			headers[key] = value

	var content_length := int(headers.get("content-length", "0"))
	if content_length < 0 or content_length > MAX_BODY_BYTES:
		return {"error": "Invalid content-length"}

	var body_start := header_end + 4
	if buf.size() < body_start + content_length:
		return {"complete": false}

	var body := buf.slice(body_start, body_start + content_length)
	var path := raw_target
	var query := {}
	var q_idx := raw_target.find("?")
	if q_idx >= 0:
		path = raw_target.substr(0, q_idx)
		var q_str := raw_target.substr(q_idx + 1)
		for pair in q_str.split("&", false):
			var eq_idx := pair.find("=")
			if eq_idx >= 0:
				var k := pair.substr(0, eq_idx).uri_decode()
				var v := pair.substr(eq_idx + 1).uri_decode()
				query[k] = v
			else:
				query[pair.uri_decode()] = ""

	return {
		"complete": true,
		"method": method,
		"path": path,
		"query": query,
		"headers": headers,
		"body": body,
	}


func _find_header_end(buf: PackedByteArray) -> int:
	var n := buf.size()
	for i in range(0, n - 3):
		if buf[i] == 13 and buf[i + 1] == 10 and buf[i + 2] == 13 and buf[i + 3] == 10:
			return i
	return -1


func _handle_parsed_request(peer: StreamPeerTCP, req: Dictionary) -> void:
	if not _handler.is_valid():
		_send_json_error(peer, 500, "No request handler registered")
		return

	var response: Dictionary = _handler.call(
		req.method,
		req.path,
		req.query,
		req.body
	)
	var status: int = int(response.get("status", 200))
	var content_type: String = str(response.get("content_type", "application/json; charset=utf-8"))
	var body: PackedByteArray = response.get("body", PackedByteArray())
	_send_response(peer, status, content_type, body)


func _send_json_error(peer: StreamPeerTCP, status: int, message: String) -> void:
	var payload := JSON.stringify({"ok": false, "error": message}).to_utf8_buffer()
	_send_response(peer, status, "application/json; charset=utf-8", payload)


func _send_response(peer: StreamPeerTCP, status: int, content_type: String, body: PackedByteArray) -> void:
	var reason := _status_reason(status)
	var header := (
		"HTTP/1.1 %d %s\r\n" % [status, reason]
		+ "Content-Type: %s\r\n" % content_type
		+ "Content-Length: %d\r\n" % body.size()
		+ "Connection: close\r\n\r\n"
	)
	peer.put_data(header.to_utf8_buffer())
	if body.size() > 0:
		peer.put_data(body)


func _status_reason(status: int) -> String:
	match status:
		200: return "OK"
		400: return "Bad Request"
		404: return "Not Found"
		405: return "Method Not Allowed"
		408: return "Request Timeout"
		500: return "Internal Server Error"
		_: return "OK"
