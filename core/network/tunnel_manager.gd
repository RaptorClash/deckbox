# core/network/tunnel_manager.gd
# Optional Cloudflare Quick Tunnel (cloudflared) launcher and URL extractor for zero-key Internet hosting.
class_name TunnelManager
extends RefCounted

signal tunnel_ready(url: String)
signal tunnel_stopped()
signal tunnel_error(msg: String)

const CLOUDFLARED_DOWNLOAD_URL: String = "https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/"

var _pid: int = -1
var _stdio: FileAccess = null
var _stderr: FileAccess = null
var _public_url: String = ""
var _buffer: String = ""

static func extract_trycloudflare_url(output_text: String) -> String:
	var regex := RegEx.new()
	regex.compile("https://[a-zA-Z0-9-]+\\.trycloudflare\\.com")
	var m := regex.search(output_text)
	if m != null:
		return m.get_string()
	return ""

static func normalize_public_url(raw_url: String) -> String:
	var clean := raw_url.strip_edges().replace("\r", "").replace("\n", "")
	if clean.is_empty():
		return ""
	if not clean.begins_with("https://") and not clean.begins_with("http://"):
		clean = "https://" + clean
	while clean.ends_with("/"):
		clean = clean.substr(0, clean.length() - 1)
	return clean

static func find_cloudflared_binary() -> String:
	var exe_name := "cloudflared.exe" if OS.get_name().to_lower() == "windows" else "cloudflared"
	var candidates: Array[String] = [
		ProjectSettings.globalize_path("user://bin/%s" % exe_name),
		OS.get_executable_path().get_base_dir().path_join(exe_name),
		ProjectSettings.globalize_path("res://bin/%s" % exe_name)
	]
	for cand in candidates:
		if not cand.is_empty() and FileAccess.file_exists(cand):
			return cand

	var probe_cmd := "where" if OS.get_name().to_lower() == "windows" else "which"
	var out: Array = []
	if OS.execute(probe_cmd, ["cloudflared"], out, false) == OK and not out.is_empty():
		var first_line := str(out[0]).split("\n")[0].strip_edges()
		if not first_line.is_empty() and FileAccess.file_exists(first_line):
			return first_line
	return ""

func is_running() -> bool:
	return _pid > 0 and OS.is_process_running(_pid)

func get_public_url() -> String:
	return _public_url

func start_tunnel(local_port: int = 8080) -> Dictionary:
	stop_tunnel()
	var bin := find_cloudflared_binary()
	if bin.is_empty():
		var err_msg := "cloudflared nicht gefunden. Installiere cloudflared oder füge unten eine Tunnel-URL ein."
		tunnel_error.emit(err_msg)
		return { "success": false, "error": "CLOUDFLARED_NOT_FOUND", "message": err_msg }

	var pipe_res: Dictionary = OS.execute_with_pipe(
		bin,
		["tunnel", "--url", "http://127.0.0.1:%d" % local_port, "--no-autoupdate"],
		false
	)
	var pid := int(pipe_res.get("pid", -1))
	if pid <= 0:
		var spawn_err := "cloudflared konnte nicht gestartet werden."
		tunnel_error.emit(spawn_err)
		return { "success": false, "error": "SPAWN_FAILED", "message": spawn_err }

	_pid = pid
	_stdio = pipe_res.get("stdio", null)
	_stderr = pipe_res.get("stderr", null)
	_public_url = ""
	_buffer = ""
	return { "success": true, "pid": _pid }

func poll() -> void:
	if _pid <= 0:
		return

	var chunk := ""
	for pipe in [_stderr, _stdio]:
		if pipe is FileAccess and pipe.is_open():
			while pipe.get_position() < pipe.get_length():
				var line: String = (pipe as FileAccess).get_line()
				chunk += line + "\n"
				if _buffer.length() < 8192:
					_buffer += line + "\n"

	if not chunk.is_empty() and _public_url.is_empty():
		var found := extract_trycloudflare_url(_buffer)
		if not found.is_empty():
			_public_url = found
			tunnel_ready.emit(_public_url)

	if not OS.is_process_running(_pid):
		stop_tunnel()

func stop_tunnel() -> void:
	var was_active := (_pid > 0)
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	if _stdio is FileAccess and _stdio.is_open():
		_stdio.close()
	if _stderr is FileAccess and _stderr.is_open():
		_stderr.close()
	_stdio = null
	_stderr = null
	_public_url = ""
	_buffer = ""
	if was_active:
		tunnel_stopped.emit()
