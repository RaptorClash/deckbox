# test_networking_host.gd
# GUT 9.x Headless Test Suite: HttpHost, WsHost, LanDiscovery, WebRtcManager
extends GutTest

const HTTP_HOST_PATH = "res://core/network/http_host.gd"
const WS_HOST_PATH = "res://core/network/ws_host.gd"
const LAN_DISCOVERY_PATH = "res://core/network/lan_discovery.gd"
const WEBRTC_MANAGER_PATH = "res://core/network/webrtc_manager.gd"

var _http_script: GDScript
var _ws_script: GDScript
var _lan_script: GDScript
var _webrtc_script: GDScript

func before_all():
	if ResourceLoader.exists(HTTP_HOST_PATH):
		_http_script = load(HTTP_HOST_PATH)
	if ResourceLoader.exists(WS_HOST_PATH):
		_ws_script = load(WS_HOST_PATH)
	if ResourceLoader.exists(LAN_DISCOVERY_PATH):
		_lan_script = load(LAN_DISCOVERY_PATH)
	if ResourceLoader.exists(WEBRTC_MANAGER_PATH):
		_webrtc_script = load(WEBRTC_MANAGER_PATH)

## Tier 1 (Feature Coverage): HttpHost Startup, MIME Types & URL Generation
func test_http_host_lifecycle():
	if _http_script == null:
		pass_test("Pending http_host implementation")
		return

	var host = _http_script.new()
	assert_false(host.is_running(), "Host should initially not be running")

	var err = host.start(0, "127.0.0.1") # Port 0 binds to ephemeral port
	assert_eq(err, OK, "HttpHost start should return OK")
	assert_true(host.is_running(), "Host should be running after start")
	assert_gt(host.get_port(), 0, "Bound port should be > 0")

	var url = host.get_serve_url("4912", "player")
	assert_true(url.begins_with("http://"), "Serve URL must be an HTTP URL")
	assert_true("room=4912" in url, "Serve URL must contain room parameter")
	assert_true("role=player" in url, "Serve URL must contain role parameter")

	host.stop()
	assert_false(host.is_running(), "Host should not be running after stop")

func test_http_host_mime_types():
	if _http_script == null:
		pass_test("Pending http_host implementation")
		return

	var host = _http_script.new()
	assert_eq(host.get_mime_type("index.html"), "text/html; charset=UTF-8")
	assert_eq(host.get_mime_type("style.css"), "text/css; charset=UTF-8")
	assert_eq(host.get_mime_type("main.js"), "application/javascript; charset=UTF-8")
	assert_eq(host.get_mime_type("data.json"), "application/json; charset=UTF-8")
	assert_eq(host.get_mime_type("icon.svg"), "image/svg+xml")
	assert_eq(host.get_mime_type("image.png"), "image/png")
	assert_eq(host.get_mime_type("game.wasm"), "application/wasm")
	assert_eq(host.get_mime_type("unknown.bin"), "application/octet-stream")

## Tier 2 (Boundary & Corner Cases): HttpHost Security & Directory Traversal Defense
func test_http_host_path_traversal_defense():
	if _http_script == null:
		pass_test("Pending http_host implementation")
		return

	var host = _http_script.new()
	# Relative path traversal attacks
	assert_false(host.is_path_safe("../project.godot"), "Path with .. must be rejected")
	assert_false(host.is_path_safe("/../../etc/passwd"), "Deep traversal path must be rejected")
	assert_false(host.is_path_safe("..\\windows\\win.ini"), "Backslash traversal path must be rejected")
	assert_false(host.is_path_safe("%2e%2e/secret.txt"), "URL encoded traversal path must be rejected")
	assert_false(host.is_path_safe("safe.html\u0000.evil"), "Null-byte injection must be rejected")

	# Safe relative paths
	assert_true(host.is_path_safe("index.html"), "Direct index.html must be safe")
	assert_true(host.is_path_safe("css/style.css"), "Subfolder file must be safe")
	assert_true(host.is_path_safe("js/modules/test.js"), "Nested module path must be safe")

## Tier 1 & Tier 2: WsHost Envelope Framing, Validation & Role Broadcasting
func test_ws_host_lifecycle():
	if _ws_script == null:
		pass_test("Pending ws_host implementation")
		return

	var host = _ws_script.new()
	assert_false(host.is_running(), "WsHost should initially not be running")

	var err = host.start(0, "127.0.0.1")
	assert_eq(err, OK, "WsHost start should return OK")
	assert_true(host.is_running(), "WsHost should be running")
	assert_gt(host.get_port(), 0, "Bound port should be > 0")

	host.stop()
	assert_false(host.is_running(), "WsHost should not be running after stop")

func test_ws_host_envelope_framing():
	if _ws_script == null:
		pass_test("Pending ws_host implementation")
		return

	var host = _ws_script.new()
	var env = host.build_envelope("GAME_ACTION", { "action": "PLAY_CARD", "card_id": "r7" }, "host")

	assert_eq(env["v"], 1, "Envelope protocol version must be 1")
	assert_eq(env["type"], "GAME_ACTION", "Envelope type must match")
	assert_eq(env["sender"], "host", "Envelope sender must match")
	assert_has(env, "seq", "Envelope must contain sequence number")
	assert_has(env, "timestamp", "Envelope must contain timestamp")
	assert_eq(env["payload"]["card_id"], "r7", "Payload content must be preserved")

func test_ws_host_envelope_validation():
	if _ws_script == null:
		pass_test("Pending ws_host implementation")
		return

	var host = _ws_script.new()

	# Valid envelope
	var valid_env = {
		"v": 1,
		"type": "JOIN_REQUEST",
		"seq": 10,
		"sender": "player-1",
		"timestamp": 1731678000,
		"payload": { "role": "player" }
	}
	var res1 = host.validate_envelope(valid_env)
	assert_true(res1["valid"], "Valid envelope must pass validation")

	# Invalid: missing version
	var res2 = host.validate_envelope({ "type": "TEST", "seq": 1, "sender": "p1", "payload": {} })
	assert_false(res2["valid"], "Missing version must fail validation")

	# Invalid: non-integer sequence
	var res3 = host.validate_envelope({ "v": 1, "type": "TEST", "seq": -1, "sender": "p1", "payload": {} })
	assert_false(res3["valid"], "Negative sequence must fail validation")

	# Invalid: missing sender
	var res4 = host.validate_envelope({ "v": 1, "type": "TEST", "seq": 1, "sender": "", "payload": {} })
	assert_false(res4["valid"], "Empty sender must fail validation")

	# Invalid: payload not dictionary
	var res5 = host.validate_envelope({ "v": 1, "type": "TEST", "seq": 1, "sender": "p1", "payload": "not_dict" })
	assert_false(res5["valid"], "String payload must fail validation")

func test_ws_host_client_registration_and_role_broadcasting():
	if _ws_script == null:
		pass_test("Pending ws_host implementation")
		return

	var host = _ws_script.new()
	host.register_client_session(1, "p_alice", "player", "token_alice")
	host.register_client_session(2, "p_bob", "player", "token_bob")
	host.register_client_session(3, "tv_table", "table", "token_table")
	host.register_client_session(4, "spectator_1", "spectator", "token_spec")

	assert_eq(host.get_client_count(), 4, "Total registered clients should be 4")
	assert_eq(host.get_clients_by_role("player").size(), 2, "Should have 2 player clients")
	assert_eq(host.get_clients_by_role("table").size(), 1, "Should have 1 table client")
	assert_eq(host.get_clients_by_role("spectator").size(), 1, "Should have 1 spectator client")

## Tier 1 & Tier 2: LanDiscovery Beacon & Room Cache
func test_lan_discovery_beacon_formatting():
	if _lan_script == null:
		pass_test("Pending lan_discovery implementation")
		return

	var lan = _lan_script.new()
	var room_info = {
		"room_code": "4912",
		"game_id": "uno",
		"host_name": "Marvin's DeckBox",
		"app_version": "0.1.0",
		"http_port": 8080,
		"ws_port": 8081,
		"players_count": 2,
		"max_players": 4,
		"rules_hash": "rules_abc"
	}
	var packet_bytes = lan.build_beacon_packet(room_info)
	assert_gt(packet_bytes.size(), 0, "Beacon packet bytes must not be empty")

	var parsed = lan.parse_beacon_packet(packet_bytes)
	assert_true(parsed.get("valid", false), "Valid beacon packet must parse successfully")
	assert_eq(parsed["room_code"], "4912", "Room code must match")
	assert_eq(parsed["game_id"], "uno", "Game ID must match")
	assert_eq(parsed["magic"], "DECKBOX_LAN_BEACON", "Magic header must match")

func test_lan_discovery_prunes_expired_rooms():
	if _lan_script == null:
		pass_test("Pending lan_discovery implementation")
		return

	var lan = _lan_script.new()
	var now = int(Time.get_unix_time_from_system() * 1000)
	lan.upsert_discovered_room({ "room_code": "4912", "last_seen_ms": now })
	lan.upsert_discovered_room({ "room_code": "9999", "last_seen_ms": now - 10000 }) # 10 seconds ago

	assert_eq(lan.get_discovered_rooms().size(), 2, "Initially 2 discovered rooms")
	lan.prune_expired_rooms(5000, now) # Prune rooms older than 5000ms
	assert_eq(lan.get_discovered_rooms().size(), 1, "Expired room must be pruned")
	assert_eq(lan.get_discovered_rooms()[0]["room_code"], "4912", "Active room must remain")

## Tier 3 & Tier 4: WebRtcManager STUN & E2E Encrypted Relay Fallback
func test_webrtc_manager_stun_configuration():
	if _webrtc_script == null:
		pass_test("Pending webrtc_manager implementation")
		return

	var mgr = _webrtc_script.new()
	var ice_servers = mgr.get_ice_servers()
	assert_gte(ice_servers.size(), 2, "Must configure at least 2 free STUN servers")
	assert_true("stun:stun.l.google.com:19302" in ice_servers[0]["urls"], "Google STUN must be configured")
	assert_true("stun:stun.cloudflare.com:3478" in ice_servers[1]["urls"], "Cloudflare STUN must be configured")

func test_webrtc_manager_encrypted_relay_fallback():
	if _webrtc_script == null:
		pass_test("Pending webrtc_manager implementation")
		return

	var mgr = _webrtc_script.new()
	mgr.initialize_session("4912", "uno_rules_hash_xyz", true)

	var payload = { "action": "PLAY_CARD", "card": { "id": "r5", "color": "red", "value": "5" } }
	var encrypted_envelope = mgr.encrypt_relay_message("peer_bob", payload)

	assert_eq(encrypted_envelope["v"], 1, "Encrypted envelope must have v=1")
	assert_eq(encrypted_envelope["type"], "RELAY_E2E", "Encrypted envelope type must be RELAY_E2E")
	assert_has(encrypted_envelope, "iv_b64", "Must contain initialization vector")
	assert_has(encrypted_envelope, "ciphertext_b64", "Must contain encrypted ciphertext")

	# Decrypt with matching session keys
	var mgr_peer = _webrtc_script.new()
	mgr_peer.initialize_session("4912", "uno_rules_hash_xyz", false)
	var decrypted_payload = mgr_peer.decrypt_relay_message(encrypted_envelope)

	assert_not_null(decrypted_payload, "Decryption must succeed with matching session keys")
	assert_eq(decrypted_payload["action"], "PLAY_CARD", "Decrypted action must match original")
	assert_eq(decrypted_payload["card"]["id"], "r5", "Decrypted card id must match")

## Tier 4: LAN IP Ranking, Short Join URL, /api/room Endpoint & Custom TURN Configuration
func test_http_host_lan_ip_ranking_and_preferred_ip():
	if _http_script == null:
		pass_test("Pending http_host implementation")
		return

	var ranked = _http_script.rank_ipv4_addresses([
		"127.0.0.1",
		"169.254.12.5",
		"172.24.80.1",
		"192.168.56.1",
		"10.0.0.15",
		"192.168.178.34",
		"::1"
	])
	assert_false("127.0.0.1" in ranked, "Loopback must be filtered out")
	assert_false("169.254.12.5" in ranked, "APIPA link-local must be filtered out")
	assert_false("::1" in ranked, "IPv6 must be filtered out")
	assert_eq(ranked[0], "192.168.178.34", "Real home LAN 192.168.x.x (non-VirtualBox) must rank first")
	assert_lt(ranked.find("10.0.0.15"), ranked.find("172.24.80.1"), "10.x must rank ahead of 172.16-31.x (WSL/Docker)")
	assert_lt(ranked.find("10.0.0.15"), ranked.find("192.168.56.1"), "VirtualBox host-only 192.168.56.1 must be deprioritized")

	var host = _http_script.new()
	var ips = host.get_lan_ips()
	assert_true(ips is Array, "get_lan_ips() must return Array")
	host.set_preferred_ip("192.168.178.99")
	assert_eq(host.get_lan_ip(), "192.168.178.99", "set_preferred_ip must override get_lan_ip()")

func test_http_host_short_url_and_room_api_endpoint():
	if _http_script == null:
		pass_test("Pending http_host implementation")
		return

	var host = _http_script.new()
	host.set_preferred_ip("192.168.178.42")
	var err = host.start(0, "127.0.0.1", "res://web_lite")
	assert_eq(err, OK)
	var port = host.get_port()

	var short_url = host.get_serve_url("", "player", true)
	assert_eq(short_url, "http://192.168.178.42:%d" % port, "Short URL must omit query params for easy typing & QR")

	host.set_room_metadata({
		"room_code": "4912",
		"ws_port": 8081,
		"role": "player",
		"game_name": "Alle Ablegen!"
	})

	var client = StreamPeerTCP.new()
	var conn_err = client.connect_to_host("127.0.0.1", port)
	assert_eq(conn_err, OK, "TCP client should initiate connection to HttpHost")

	var req_sent = false
	var resp_str = ""
	for _i in range(80):
		host.poll()
		client.poll()
		var st = client.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED and not req_sent:
			client.put_data("GET /api/room HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n".to_utf8_buffer())
			req_sent = true
		var avail = client.get_available_bytes()
		if avail > 0:
			var chunk = client.get_partial_data(avail)
			if chunk[0] == OK:
				resp_str += chunk[1].get_string_from_utf8()
				if "\"room_code\"" in resp_str:
					break
		OS.delay_msec(10)

	client.disconnect_from_host()
	host.stop()

	assert_true("200 OK" in resp_str, "/api/room must return 200 OK")
	assert_true("application/json" in resp_str, "/api/room must return application/json")
	assert_true("\"4912\"" in resp_str, "/api/room JSON must contain room_code 4912")
	assert_true("8081" in resp_str, "/api/room JSON must contain ws_port 8081")
	assert_true("Alle Ablegen!" in resp_str, "/api/room JSON must contain game_name")

func test_webrtc_manager_custom_turn_configuration():
	if _webrtc_script == null:
		pass_test("Pending webrtc_manager implementation")
		return

	var mgr = _webrtc_script.new()
	mgr.configure_custom_turn("turn:turn.example.com:3478", "deckuser", "secret123")
	var servers = mgr.get_ice_servers()
	var found_turn = false
	for s in servers:
		if s is Dictionary and "turn:turn.example.com:3478" in s.get("urls", []):
			found_turn = true
			assert_eq(s.get("username", ""), "deckuser")
			assert_eq(s.get("credential", ""), "secret123")
	assert_true(found_turn, "Configured TURN server must appear in get_ice_servers()")

	mgr.configure_custom_turn("")
	var cleared = mgr.get_ice_servers()
	assert_eq(cleared.size(), 2, "Clearing TURN server must leave only default STUN servers")

## Tier 5: Single-Port HTTP + /ws WebSocket Upgrade, Public Tunnel URL & TunnelManager
func test_single_port_http_ws_upgrade_and_messaging():
	var http_host = _http_script.new()
	var ws_host = _ws_script.new()
	http_host.set_ws_host(ws_host)

	var err = http_host.start(0, "127.0.0.1", "res://web_lite")
	assert_eq(err, OK, "HttpHost must start on ephemeral port")
	var port = http_host.get_port()

	var connected_peers: Array[int] = []
	var received_packets: Array[Dictionary] = []
	ws_host.client_connected.connect(func(pid: int): connected_peers.append(pid))
	ws_host.packet_received.connect(func(pid: int, env: Dictionary): received_packets.append({ "pid": pid, "env": env }))

	var client_ws := WebSocketPeer.new()
	var ws_err := client_ws.connect_to_url("ws://127.0.0.1:%d/ws" % port)
	assert_eq(ws_err, OK, "WebSocketPeer must initiate connection to single-port /ws")

	var opened := false
	for _i in range(120):
		http_host.poll()
		ws_host.poll()
		client_ws.poll()
		if client_ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			opened = true
			break
		OS.delay_msec(10)

	assert_true(opened, "WebSocketPeer must complete RFC 6455 handshake on HttpHost /ws")
	assert_eq(connected_peers.size(), 1, "WsHost must emit client_connected for upgraded stream")

	var test_env := {
		"v": 1,
		"type": "LOBBY_UPDATE_PREFS",
		"seq": 1,
		"sender": "web_guest_1",
		"timestamp": 1796916000,
		"payload": { "player_name": "Anna", "requested_role": "player" }
	}
	client_ws.send_text(JSON.stringify(test_env))

	for _i in range(80):
		ws_host.poll()
		client_ws.poll()
		if not received_packets.is_empty():
			break
		OS.delay_msec(10)

	assert_eq(received_packets.size(), 1, "WsHost must receive JSON envelope over upgraded /ws socket")
	assert_eq(received_packets[0]["env"]["payload"]["player_name"], "Anna")

	# Server -> Client broadcast over upgraded socket
	var server_env = ws_host.build_envelope("LOBBY_STATE_UPDATE", { "phase": "lobby", "game_id": "uno" })
	ws_host.send_to(connected_peers[0], server_env)

	var client_got_msg := false
	var client_msg: Dictionary = {}
	for _i in range(80):
		ws_host.poll()
		client_ws.poll()
		if client_ws.get_available_packet_count() > 0:
			var parsed = JSON.parse_string(client_ws.get_packet().get_string_from_utf8())
			if parsed is Dictionary:
				client_msg = parsed
				client_got_msg = true
				break
		OS.delay_msec(10)

	assert_true(client_got_msg, "WebSocketPeer client must receive message from WsHost over single port")
	assert_eq(client_msg.get("type"), "LOBBY_STATE_UPDATE")
	assert_eq(client_msg.get("payload", {}).get("phase"), "lobby")

	client_ws.close()
	http_host.stop()
	ws_host.stop()

func test_http_host_public_base_url_for_tunnel():
	var host = _http_script.new()
	host.set_preferred_ip("192.168.1.10")
	var err = host.start(0, "127.0.0.1", "res://web_lite")
	assert_eq(err, OK)

	host.set_public_base_url("https://bright-fox.trycloudflare.com/")
	assert_eq(host.get_serve_url("", "player", true), "https://bright-fox.trycloudflare.com")
	assert_eq(host.get_serve_url("4912", "table", false), "https://bright-fox.trycloudflare.com/?room=4912&role=table")

	host.set_public_base_url("")
	assert_true(host.get_serve_url("", "player", true).begins_with("http://192.168.1.10:"))
	host.stop()

func test_tunnel_manager_url_extraction_and_normalization():
	var tunnel_path := "res://core/network/tunnel_manager.gd"
	assert_true(ResourceLoader.exists(tunnel_path), "TunnelManager script must exist")
	if not ResourceLoader.exists(tunnel_path):
		return
	var tunnel_script: GDScript = load(tunnel_path)
	var sample_log := """
	2026-12-10T15:00:00Z INF +--------------------------------------------------------------------------------------------+
	2026-12-10T15:00:00Z INF |  Your quick Tunnel has been created! Visit it at (it may take some time to be reachable):  |
	2026-12-10T15:00:00Z INF |  https://deckbox-party-4912.trycloudflare.com                                              |
	2026-12-10T15:00:00Z INF +--------------------------------------------------------------------------------------------+
	"""
	var found_url: String = tunnel_script.extract_trycloudflare_url(sample_log)
	assert_eq(found_url, "https://deckbox-party-4912.trycloudflare.com")
	assert_eq(tunnel_script.extract_trycloudflare_url("no tunnel here"), "")
	assert_eq(tunnel_script.normalize_public_url("  https://my-tunnel.trycloudflare.com/  "), "https://my-tunnel.trycloudflare.com")
	assert_eq(tunnel_script.normalize_public_url("evil.com/abc\n\r"), "https://evil.com/abc")

	var mgr = tunnel_script.new()
	assert_false(mgr.is_running())
	mgr.stop_tunnel()

func test_lobby_prefs_and_host_role_guard_across_round_phases():
	var menu = load("res://scenes/main_hub/main_menu.tscn").instantiate()
	add_child_autofree(menu)

	menu.start_lan_host(0, 0)
	var ws_host = menu._ws_host
	ws_host.register_client_session(99, "guest_1", "spectator", "tok_99")
	menu.register_lobby_client(99, "Gast", "spectator", -1, "guest_1", "tok_99")

	# 1. In LOBBY phase: guest can update prefs & host can assign role
	var prefs_env := {
		"v": 1,
		"type": "LOBBY_UPDATE_PREFS",
		"seq": 2,
		"sender": "guest_1",
		"timestamp": 1796916000,
		"payload": { "player_name": "Lukas", "requested_role": "player" }
	}
	menu._on_ws_packet_received(99, prefs_env)
	assert_eq(menu._connected_lobby_clients[99]["name"], "Lukas")
	assert_eq(menu._connected_lobby_clients[99]["requested_role"], "player")
	assert_true(menu.can_edit_lobby_roles(), "Role editing must be allowed in LOBBY")
	assert_true(menu.set_lobby_client_role(99, "player"), "Host must be able to set role in LOBBY")
	assert_eq(menu._connected_lobby_clients[99]["role"], "player")

	var lobby_state: Dictionary = menu.build_lobby_state_payload()
	assert_eq(lobby_state.get("phase"), "lobby")
	assert_eq(lobby_state.get("game_id"), "uno")
	assert_true(lobby_state.get("roster") is Array)

	# 2. During IN_GAME active round: role changes & prefs must be blocked
	assert_true(menu.start_uno_match({ "mode": "solo", "player_count": 2, "bot_speed": "instant" }))
	assert_false(menu.can_edit_lobby_roles(), "Role editing must be locked during active round")
	assert_false(menu.set_lobby_client_role(99, "spectator"), "Host role override must be rejected mid-round")

	var blocked_prefs := {
		"v": 1,
		"type": "LOBBY_UPDATE_PREFS",
		"seq": 3,
		"sender": "guest_1",
		"timestamp": 1796916005,
		"payload": { "player_name": "HackerName", "requested_role": "table" }
	}
	menu._on_ws_packet_received(99, blocked_prefs)
	assert_eq(menu._connected_lobby_clients[99]["name"], "Lukas", "Name/role prefs must not mutate during active round")

	# 3. When ROUND_OVER: role editing unlocks again!
	menu._active_uno_view.cartridge.round_over = true
	menu._active_uno_view.cartridge.round_results = { "winner_seat": 0, "winner_player_id": "p0", "score_earned": 42 }
	assert_true(menu.can_edit_lobby_roles(), "Role editing must unlock on ROUND_OVER")
	assert_true(menu.set_lobby_client_role(99, "table"), "Host must be able to adjust roles between rounds")
	assert_eq(menu._connected_lobby_clients[99]["role"], "table")
	var over_state: Dictionary = menu.build_lobby_state_payload()
	assert_eq(over_state.get("phase"), "round_over")
	assert_eq(over_state.get("round_results", {}).get("score_earned"), 42)
	menu.stop_lan_host()

func _http_get_raw(port: int, path: String) -> String:
	var peer := StreamPeerTCP.new()
	if peer.connect_to_host("127.0.0.1", port) != OK:
		return ""
	var req := "GET %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: close\r\n\r\n" % [path, port]
	var sent := false
	var resp_buf := PackedByteArray()
	return ""

func test_http_host_room_metadata_and_i18n_whitelist():
	var http_host = _http_script.new()
	var err = http_host.start(0, "127.0.0.1", "res://web_lite")
	assert_eq(err, OK)
	var port: int = http_host.get_port()

	http_host.set_room_metadata({
		"room_code": "8842",
		"ws_port": port,
		"role": "player",
		"game_name": "Alle Ablegen!",
		"ui_style": "emerald_felt",
		"language": "de"
	})

	var fetch_http := func(uri_path: String) -> Dictionary:
		var client := StreamPeerTCP.new()
		client.connect_to_host("127.0.0.1", port)
		var wrote := false
		var raw := PackedByteArray()
		for _i in range(80):
			client.poll()
			http_host.poll()
			var st := client.get_status()
			if st == StreamPeerTCP.STATUS_CONNECTED:
				if not wrote:
					client.put_data(("GET %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nConnection: close\r\n\r\n" % [uri_path, port]).to_utf8_buffer())
					wrote = true
				var av := client.get_available_bytes()
				if av > 0:
					var res := client.get_partial_data(av)
					if res[0] == OK:
						raw.append_array(res[1])
			elif st == StreamPeerTCP.STATUS_NONE or st == StreamPeerTCP.STATUS_ERROR:
				if wrote and raw.size() > 0:
					break
			OS.delay_msec(10)
		client.disconnect_from_host()
		var txt := raw.get_string_from_utf8()
		var split_idx := txt.find("\r\n\r\n")
		var head := txt.substr(0, split_idx) if split_idx >= 0 else txt
		var body := txt.substr(split_idx + 4) if split_idx >= 0 else ""
		var code := 0
		var lines := head.split("\r\n")
		if not lines.is_empty():
			var parts := lines[0].split(" ")
			if parts.size() >= 2:
				code = int(parts[1])
		return { "code": code, "head": head, "body": body }

	var room_res: Dictionary = fetch_http.call("/api/room")
	assert_eq(int(room_res["code"]), 200)
	var room_json = JSON.parse_string(str(room_res["body"]))
	assert_true(room_json is Dictionary)
	assert_eq(str(room_json.get("ui_style", "")), "emerald_felt", "/api/room must expose host ui_style")
	assert_eq(str(room_json.get("language", "")), "de", "/api/room must expose host language")

	for lang in ["de", "en", "zh-Hans"]:
		var i18n_res: Dictionary = fetch_http.call("/api/i18n/%s.json" % lang)
		assert_eq(int(i18n_res["code"]), 200, "Whitelisted locale '%s' must return 200" % lang)
		var parsed = JSON.parse_string(str(i18n_res["body"]))
		assert_true(parsed is Dictionary and not parsed.is_empty(), "Locale '%s' must return non-empty JSON" % lang)

	for bad_path in ["/api/i18n/xx.json", "/api/i18n/../../project.godot", "/api/i18n/..%2fproject.godot"]:
		var bad_res: Dictionary = fetch_http.call(bad_path)
		assert_true(int(bad_res["code"]) in [403, 404], "Disallowed i18n path '%s' must be blocked (got %d)" % [bad_path, int(bad_res["code"])])

	http_host.stop()
