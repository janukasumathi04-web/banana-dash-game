class_name BackendClient
extends Node
## HTTP client for the C# authentication, player and admin APIs.
## Godot sends JSON over HTTP(S); the API owns authorization and database access.
## Reference: https://docs.godotengine.org/en/4.7/classes/class_httprequest.html
## AI assistance: OpenAI ChatGPT helped review API configuration and request helper structure.

const DEFAULT_BASE_URL := "http://127.0.0.1:5080"
const API_CONFIG_PATH := "res://config/api_config.cfg"
const SESSION_PATH := "user://banana_dash_session.cfg"
var base_url := DEFAULT_BASE_URL


func _ready() -> void:
	# Production builds generate this config with the public HTTPS API URL.
	# Local development falls back to the local ASP.NET Core server.
	var config := ConfigFile.new()
	if config.load(API_CONFIG_PATH) == OK:
		var configured := str(config.get_value("api", "base_url", DEFAULT_BASE_URL)).strip_edges()
		if configured.begins_with("https://") or configured.begins_with("http://127.0.0.1") or configured.begins_with("http://localhost"):
			base_url = configured


func _api_url(path: String) -> String:
	return base_url.trim_suffix("/") + path


func _request(path: String, method: int, payload: Dictionary = {}, token: String = "") -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json", "Accept: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	var body := JSON.stringify(payload) if not payload.is_empty() else ""
	var start_error := http.request(_api_url(path), headers, method, body)
	if start_error != OK:
		http.queue_free()
		return {"ok": false, "status": 0, "message": "Could not connect to the game server. Start the backend and try again."}
	var response: Array = await http.request_completed
	http.queue_free()
	var status := int(response[1])
	var raw: PackedByteArray = response[3]
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	var data: Dictionary = parsed if typeof(parsed) == TYPE_DICTIONARY else {}
	data["ok"] = status >= 200 and status < 300
	data["status"] = status
	if not data["ok"] and not data.has("message"):
		data["message"] = String(data.get("detail", data.get("title", "The server could not complete that request. Please try again.")))
	return data


func request_registration(username: String, email: String, password: String) -> Dictionary:
	return await _request("/api/auth/register", HTTPClient.METHOD_POST, {
		"username": username,
		"email": email,
		"password": password,
	})


func resend_verification(email: String, password: String) -> Dictionary:
	return await _request("/api/auth/resend-verification", HTTPClient.METHOD_POST, {
		"email": email,
		"password": password,
	})


func verify_email(email: String, password: String) -> Dictionary:
	return await _request("/api/auth/verify-email", HTTPClient.METHOD_POST, {
		"email": email,
		"password": password,
	})


func login(identifier: String, password: String) -> Dictionary:
	return await _request("/api/auth/login", HTTPClient.METHOD_POST, {
		"identifier": identifier,
		"password": password,
	})


func me() -> Dictionary:
	return await _request("/api/me", HTTPClient.METHOD_GET, {}, saved_token())


func leaderboard(limit: int = 50) -> Dictionary:
	return await _request("/api/leaderboard?limit=%d" % clampi(limit, 1, 100), HTTPClient.METHOD_GET, {}, saved_token())


func submit_score(score: int, phase: int, puzzles_solved: int) -> Dictionary:
	return await _request("/api/scores", HTTPClient.METHOD_POST, {
		"score": score,
		"phase": phase,
		"puzzlesSolved": puzzles_solved,
	}, saved_token())


func logout() -> void:
	var token := saved_token()
	if token != "":
		await _request("/api/auth/logout", HTTPClient.METHOD_POST, {}, token)
	clear_session()


func save_session(token: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "token", token)
	cfg.save(SESSION_PATH)


func saved_token() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SESSION_PATH) != OK:
		return ""
	return str(cfg.get_value("auth", "token", ""))


func clear_session() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("auth", "token", "")
	cfg.save(SESSION_PATH)


func admin_users(limit: int = 50) -> Dictionary:
	return await _request("/api/admin/users?limit=%d" % clampi(limit, 1, 100), HTTPClient.METHOD_GET, {}, saved_token())


func admin_runs(limit: int = 50) -> Dictionary:
	return await _request("/api/admin/runs?limit=%d" % clampi(limit, 1, 100), HTTPClient.METHOD_GET, {}, saved_token())
