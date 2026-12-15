# ws_host.gd
# Embedded WebSocket host supporting standalone WebSocketPeer and HTTP-upgraded RFC 6455 streams
class_name WsHost
extends RefCounted

signal client_connected(peer_id: int)
signal client_disconnected(peer_id: int, player_id: String, code: int, reason: String)
signal packet_received(peer_id: int, envelope: Dictionary)

const DEFAULT_PORT: int = 8081
const WS_MAGIC_GUID: String = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
const MAX_RX_BUFFER_BYTES: int = 262144

var _tcp_server: TCPServer = TCPServer.new()
var _is_running: bool = false
var _port: int = 0
var _bind_address: String = "*"
var _peer_counter: int = 1
var _seq_counter: int = 1

# peer_id -> Dictionary {
#   "peer_id": int, "ws": WebSocketPeer, "stream": StreamPeerTCP,
#   "upgraded": bool, "rx_buf": PackedByteArray, "frag_buf": PackedByteArray,
#   "player_id": String, "role": String, "reconnect_token": String
# }
var _sessions: Dictionary = {}

func start(port: int = DEFAULT_PORT, bind_address: String = "*") -> Error:
	if _is_running:
		stop()

	_bind_address = bind_address
	var err = _tcp_server.listen(port, bind_address)
	if err != OK:
		return err

	_port = _tcp_server.get_local_port()
	_is_running = true
	return OK

func stop() -> void:
	for peer_id in _sessions.keys():
		disconnect_peer(peer_id, 1001, "Server shutdown")
	_sessions.clear()
	if _is_running:
		_tcp_server.stop()
		_is_running = false

func is_running() -> bool:
	return _is_running

func get_port() -> int:
	return _port

func get_client_count() -> int:
	return _sessions.size()

func get_clients_by_role(role: String) -> Array[int]:
	var result: Array[int] = []
	for peer_id in _sessions.keys():
		if _sessions[peer_id].get("role", "") == role:
			result.append(peer_id)
	return result

func validate_rematch_ready_from_peer(peer_id: int, payload: Dictionary) -> Dictionary:
	if not _sessions.has(peer_id):
		return { "valid": false, "error": "UNKNOWN_PEER" }
	var sess: Dictionary = _sessions[peer_id]
	var pid := str(sess.get("player_id", "")).strip_edges()
	if pid.is_empty():
		return { "valid": false, "error": "UNREGISTERED_PLAYER" }
	return {
		"valid": true,
		"peer_id": peer_id,
		"player_id": pid,
		"ready": bool(payload.get("ready", true))
	}

func register_client_session(peer_id: int, player_id: String, role: String, reconnect_token: String) -> void:
	if _sessions.has(peer_id):
		_sessions[peer_id]["player_id"] = player_id
		_sessions[peer_id]["role"] = role
		_sessions[peer_id]["reconnect_token"] = reconnect_token
	else:
		_sessions[peer_id] = {
			"peer_id": peer_id,
			"ws": null,
			"stream": null,
			"upgraded": false,
			"rx_buf": PackedByteArray(),
			"frag_buf": PackedByteArray(),
			"player_id": player_id,
			"role": role,
			"reconnect_token": reconnect_token
		}

func accept_upgraded_stream(tcp_conn: StreamPeerTCP, header_text: String, initial_trailing: PackedByteArray = PackedByteArray()) -> int:
	if tcp_conn == null:
		return -1
	var ws_key := _extract_header_value(header_text, "sec-websocket-key")
	if ws_key.is_empty():
		tcp_conn.disconnect_from_host()
		return -1

	var sha1 := HashingContext.new()
	sha1.start(HashingContext.HASH_SHA1)
	sha1.update((ws_key + WS_MAGIC_GUID).to_utf8_buffer())
	var accept_val := Marshalls.raw_to_base64(sha1.finish())

	var handshake_resp := (
		"HTTP/1.1 101 Switching Protocols\r\n" +
		"Upgrade: websocket\r\n" +
		"Connection: Upgrade\r\n" +
		"Sec-WebSocket-Accept: %s\r\n\r\n" % accept_val
	)
	var put_err := tcp_conn.put_data(handshake_resp.to_utf8_buffer())
	if put_err != OK:
		tcp_conn.disconnect_from_host()
		return -1

	var peer_id := _peer_counter
	_peer_counter += 1
	_sessions[peer_id] = {
		"peer_id": peer_id,
		"ws": null,
		"stream": tcp_conn,
		"upgraded": true,
		"rx_buf": initial_trailing.duplicate(),
		"frag_buf": PackedByteArray(),
		"player_id": "",
		"role": "spectator",
		"reconnect_token": ""
	}
	client_connected.emit(peer_id)
	return peer_id

static func _extract_header_value(header_text: String, lower_name: String) -> String:
	for line in header_text.split("\r\n"):
		var colon := line.find(":")
		if colon > 0:
			var k := line.substr(0, colon).strip_edges().to_lower()
			if k == lower_name:
				return line.substr(colon + 1).strip_edges()
	return ""

func build_envelope(type: String, payload: Dictionary, sender: String = "host") -> Dictionary:
	var seq = _seq_counter
	_seq_counter += 1
	return {
		"v": 1,
		"type": type,
		"seq": seq,
		"sender": sender,
		"timestamp": int(Time.get_unix_time_from_system()),
		"payload": payload
	}

func validate_envelope(dict: Variant) -> Dictionary:
	if not (dict is Dictionary):
		return { "valid": false, "error": "Not a dictionary" }

	if dict.get("v") != 1:
		return { "valid": false, "error": "Invalid or missing version 'v' (expected 1)" }

	var type = str(dict.get("type", "")).strip_edges()
	if type.is_empty():
		return { "valid": false, "error": "Missing or empty 'type'" }

	var seq = dict.get("seq")
	if not (seq is int or (seq is float and seq == floor(seq))) or seq < 0:
		return { "valid": false, "error": "Sequence 'seq' must be a non-negative integer" }

	var sender = str(dict.get("sender", "")).strip_edges()
	if sender.is_empty():
		return { "valid": false, "error": "Missing or empty 'sender'" }

	var payload = dict.get("payload")
	if not (payload is Dictionary):
		return { "valid": false, "error": "'payload' must be a Dictionary" }

	return { "valid": true }

func _send_session_text(sess: Dictionary, json_str: String) -> Error:
	if bool(sess.get("upgraded", false)):
		var stream: StreamPeerTCP = sess.get("stream")
		if stream == null:
			return ERR_UNAVAILABLE
		stream.poll()
		if stream.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			return ERR_CONNECTION_ERROR
		var frame := _encode_ws_frame(0x1, json_str.to_utf8_buffer())
		return stream.put_data(frame)

	var ws: WebSocketPeer = sess.get("ws")
	if ws == null:
		return ERR_UNAVAILABLE
	if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ERR_CONNECTION_ERROR
	return ws.send_text(json_str)

func send_to(peer_id: int, envelope: Dictionary) -> Error:
	if not _sessions.has(peer_id):
		return ERR_DOES_NOT_EXIST
	return _send_session_text(_sessions[peer_id], JSON.stringify(envelope))

func broadcast(envelope: Dictionary, exclude_peer_id: int = -1) -> void:
	var json_str = JSON.stringify(envelope)
	for peer_id in _sessions.keys():
		if peer_id == exclude_peer_id:
			continue
		_send_session_text(_sessions[peer_id], json_str)

func broadcast_to_role(role: String, envelope: Dictionary, exclude_peer_id: int = -1) -> void:
	var json_str = JSON.stringify(envelope)
	for peer_id in _sessions.keys():
		if peer_id == exclude_peer_id:
			continue
		if _sessions[peer_id].get("role", "") != role:
			continue
		_send_session_text(_sessions[peer_id], json_str)

func disconnect_peer(peer_id: int, code: int = 1000, reason: String = "") -> void:
	if not _sessions.has(peer_id):
		return
	var sess = _sessions[peer_id]
	if bool(sess.get("upgraded", false)):
		var stream: StreamPeerTCP = sess.get("stream")
		if stream != null and stream.get_status() == StreamPeerTCP.STATUS_CONNECTED:
			var close_payload := PackedByteArray([ (code >> 8) & 0xFF, code & 0xFF ])
			close_payload.append_array(reason.to_utf8_buffer())
			stream.put_data(_encode_ws_frame(0x8, close_payload))
			stream.disconnect_from_host()
	else:
		var ws: WebSocketPeer = sess.get("ws")
		if ws != null:
			if ws.get_ready_state() == WebSocketPeer.STATE_OPEN or ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING:
				ws.close(code, reason)
		var stream: StreamPeerTCP = sess.get("stream")
		if stream != null:
			stream.disconnect_from_host()
	var player_id = sess.get("player_id", "")
	_sessions.erase(peer_id)
	client_disconnected.emit(peer_id, player_id, code, reason)

func poll() -> void:
	# Accept new standalone TCP connections when running on dedicated WS port
	if _is_running:
		while _tcp_server.is_connection_available():
			var tcp_conn: StreamPeerTCP = _tcp_server.take_connection()
			if tcp_conn != null:
				tcp_conn.set_no_delay(true)
				var ws = WebSocketPeer.new()
				ws.set_heartbeat_interval(10.0)
				var err = ws.accept_stream(tcp_conn)
				if err == OK:
					var peer_id = _peer_counter
					_peer_counter += 1
					_sessions[peer_id] = {
						"peer_id": peer_id,
						"ws": ws,
						"stream": tcp_conn,
						"upgraded": false,
						"rx_buf": PackedByteArray(),
						"frag_buf": PackedByteArray(),
						"player_id": "",
						"role": "spectator",
						"reconnect_token": ""
					}
					client_connected.emit(peer_id)
				else:
					tcp_conn.disconnect_from_host()

	# Poll active sessions (both standalone WebSocketPeer and HTTP-upgraded streams)
	var dead_peers: Array[Dictionary] = []
	for peer_id in _sessions.keys():
		var sess = _sessions[peer_id]
		if bool(sess.get("upgraded", false)):
			_poll_upgraded_session(peer_id, sess, dead_peers)
			continue

		var ws: WebSocketPeer = sess.get("ws")
		if ws == null:
			continue

		ws.poll()
		var state = ws.get_ready_state()
		match state:
			WebSocketPeer.STATE_OPEN:
				while ws.get_available_packet_count() > 0:
					var packet_bytes = ws.get_packet()
					_emit_if_valid_json_packet(peer_id, packet_bytes.get_string_from_utf8())
			WebSocketPeer.STATE_CLOSED:
				dead_peers.append({
					"peer_id": peer_id,
					"player_id": sess.get("player_id", ""),
					"code": ws.get_close_code(),
					"reason": ws.get_close_reason()
				})

	for d in dead_peers:
		var pid: int = int(d["peer_id"])
		var s = _sessions.get(pid, null)
		if s is Dictionary and bool(s.get("upgraded", false)) and s.get("stream") is StreamPeerTCP:
			s["stream"].disconnect_from_host()
		_sessions.erase(pid)
		client_disconnected.emit(pid, str(d["player_id"]), int(d["code"]), str(d["reason"]))

func _emit_if_valid_json_packet(peer_id: int, packet_str: String) -> void:
	var json = JSON.new()
	if json.parse(packet_str) == OK and (json.data is Dictionary):
		var validation = validate_envelope(json.data)
		if validation.get("valid", false):
			packet_received.emit(peer_id, json.data)

func _poll_upgraded_session(peer_id: int, sess: Dictionary, dead_peers: Array[Dictionary]) -> void:
	var stream: StreamPeerTCP = sess.get("stream")
	if stream == null:
		dead_peers.append({ "peer_id": peer_id, "player_id": sess.get("player_id", ""), "code": 1006, "reason": "No stream" })
		return
	stream.poll()
	if stream.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		dead_peers.append({ "peer_id": peer_id, "player_id": sess.get("player_id", ""), "code": 1006, "reason": "Disconnected" })
		return

	var avail := stream.get_available_bytes()
	if avail > 0:
		var res := stream.get_partial_data(avail)
		if res[0] == OK:
			var rx_buf: PackedByteArray = sess["rx_buf"]
			rx_buf.append_array(res[1])
			if rx_buf.size() > MAX_RX_BUFFER_BYTES:
				dead_peers.append({ "peer_id": peer_id, "player_id": sess.get("player_id", ""), "code": 1009, "reason": "Frame too large" })
				return
			sess["rx_buf"] = rx_buf

	var buf: PackedByteArray = sess["rx_buf"]
	while buf.size() >= 2:
		var b0 := buf[0]
		var b1 := buf[1]
		var fin := (b0 & 0x80) != 0
		var opcode := b0 & 0x0F
		var masked := (b1 & 0x80) != 0
		var payload_len: int = b1 & 0x7F
		var offset := 2

		if payload_len == 126:
			if buf.size() < offset + 2:
				break
			payload_len = (buf[offset] << 8) | buf[offset + 1]
			offset += 2
		elif payload_len == 127:
			if buf.size() < offset + 8:
				break
			payload_len = 0
			for i in range(8):
				payload_len = (payload_len << 8) | buf[offset + i]
			offset += 8

		var mask_len := 4 if masked else 0
		if payload_len < 0 or payload_len > MAX_RX_BUFFER_BYTES:
			dead_peers.append({ "peer_id": peer_id, "player_id": sess.get("player_id", ""), "code": 1009, "reason": "Payload too large" })
			return
		if buf.size() < offset + mask_len + payload_len:
			break

		var payload := PackedByteArray()
		if payload_len > 0:
			payload.resize(payload_len)
			if masked:
				var m0 := buf[offset]
				var m1 := buf[offset + 1]
				var m2 := buf[offset + 2]
				var m3 := buf[offset + 3]
				var data_start := offset + 4
				for i in range(payload_len):
					var mk := m0 if (i % 4 == 0) else (m1 if (i % 4 == 1) else (m2 if (i % 4 == 2) else m3))
					payload[i] = buf[data_start + i] ^ mk
			else:
				payload = buf.slice(offset, offset + payload_len)

		buf = buf.slice(offset + mask_len + payload_len)
		sess["rx_buf"] = buf

		match opcode:
			0x8: # Close
				var code := 1000
				var reason := ""
				if payload.size() >= 2:
					code = (payload[0] << 8) | payload[1]
					if payload.size() > 2:
						reason = payload.slice(2).get_string_from_utf8()
				stream.put_data(_encode_ws_frame(0x8, payload.slice(0, mini(2, payload.size()))))
				dead_peers.append({ "peer_id": peer_id, "player_id": sess.get("player_id", ""), "code": code, "reason": reason })
				return
			0x9: # Ping -> Pong
				stream.put_data(_encode_ws_frame(0xA, payload))
			0xA: # Pong
				pass
			0x1, 0x0: # Text / Continuation
				var frag: PackedByteArray = sess["frag_buf"]
				frag.append_array(payload)
				if fin:
					sess["frag_buf"] = PackedByteArray()
					_emit_if_valid_json_packet(peer_id, frag.get_string_from_utf8())
				else:
					sess["frag_buf"] = frag

static func _encode_ws_frame(opcode: int, payload: PackedByteArray) -> PackedByteArray:
	var frame := PackedByteArray()
	frame.append(0x80 | (opcode & 0x0F))
	var length := payload.size()
	if length <= 125:
		frame.append(length)
	elif length <= 65535:
		frame.append(126)
		frame.append((length >> 8) & 0xFF)
		frame.append(length & 0xFF)
	else:
		frame.append(127)
		for shift in [56, 48, 40, 32, 24, 16, 8, 0]:
			frame.append((length >> shift) & 0xFF)
	if length > 0:
		frame.append_array(payload)
	return frame
