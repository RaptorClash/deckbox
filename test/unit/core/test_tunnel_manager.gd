# test_tunnel_manager.gd
# GUT 9.x Headless Test Suite: TunnelManager Uni-WLAN HTTP/2 Protocol & Diagnostics
extends GutTest

const TUNNEL_MANAGER_PATH = "res://core/network/tunnel_manager.gd"

var _tunnel_script: GDScript

func before_all() -> void:
	if ResourceLoader.exists(TUNNEL_MANAGER_PATH):
		_tunnel_script = load(TUNNEL_MANAGER_PATH)

func test_build_tunnel_args_defaults_to_http2_for_uni_wifi() -> void:
	assert_not_null(_tunnel_script, "TunnelManager script must exist")
	var default_args: PackedStringArray = _tunnel_script.build_tunnel_args(8080)
	assert_true("--protocol" in default_args, "Default tunnel args must specify --protocol for Uni-WLAN")
	assert_true("http2" in default_args, "Default protocol must be http2 (TCP 443)")
	assert_true("http://127.0.0.1:8080" in default_args)

	var quic_args: PackedStringArray = _tunnel_script.build_tunnel_args(9090, "quic")
	assert_true("quic" in quic_args)
	assert_true("http://127.0.0.1:9090" in quic_args)

	var auto_args: PackedStringArray = _tunnel_script.build_tunnel_args(8080, "auto")
	assert_false("--protocol" in auto_args, "Auto protocol must omit --protocol flag")

func test_extract_error_hint_from_cloudflared_logs() -> void:
	assert_not_null(_tunnel_script)
	var sample_log := """2026-12-15T12:00:00Z INF Starting tunnel
2026-12-15T12:00:02Z ERR Failed to dial a quic connection error="timeout: no recent network activity"
2026-12-15T12:00:03Z ERR Unable to establish connection with Cloudflare edge"""
	var hint: String = _tunnel_script.extract_error_hint(sample_log)
	assert_false(hint.is_empty(), "Must extract meaningful error line from logs")
	assert_true("Unable to establish connection" in hint or "ERR" in hint)
	assert_eq(_tunnel_script.extract_error_hint(""), "")
