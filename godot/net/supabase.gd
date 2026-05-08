## supabase.gd — Supabase client wrapper autoload singleton
##
## Wraps: anonymous sign-in, JWT refresh, REST calls, Realtime websocket.
## Uses Godot's built-in HTTPRequest + WebSocketPeer — no third-party plugin.
## Store JWT in user://session.json (low-trust anon token, fine for mobile).
##
## Usage (from any scene):
##   var data := await Supabase.select("game_types", "is_active=eq.true")
##   var user_id := Supabase.current_user_id()
##   await Supabase.sign_in_anonymously()

extends Node

## ── Configuration (set via ProjectSettings or env substitution at build time) ──
const SUPABASE_URL    := "https://lljdcgjwrhwxlhrmizij.supabase.co"
const SUPABASE_ANON_KEY := "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxsamRjZ2p3cmh3eGxocm1pemlqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzgxMjM2NjQsImV4cCI6MjA5MzY5OTY2NH0.gou89jEHtjJJlEVKPX_b1T8b9lzaKvq6lA9sscvZeAY"

## ── State ─────────────────────────────────────────────────────────────────
var _jwt: String = ""
var _refresh_token: String = ""
var _user_id: String = ""
var _session_file := "user://session.json"

## ── Lifecycle ─────────────────────────────────────────────────────────────

func _ready() -> void:
	_load_session()
	if _jwt == "" or _is_token_expired():
		if _refresh_token != "":
			await _refresh_jwt()
		else:
			await sign_in_anonymously()

## ── Auth ──────────────────────────────────────────────────────────────────

func sign_in_anonymously() -> Dictionary:
	var body := JSON.stringify({})
	var result: Variant = await _rest_post("/auth/v1/signup", body, false)
	if result is Dictionary and result.has("access_token"):
		_store_session(result)
		return result
	return {}

func sign_in_with_token(provider_token: String, provider: String) -> Dictionary:
	## Called after Apple/Google OAuth flow returns a token.
	var body := JSON.stringify({"provider_token": provider_token, "provider": provider})
	var result: Variant = await _rest_post("/auth/v1/token?grant_type=id_token", body, false)
	if result is Dictionary and result.has("access_token"):
		_store_session(result)
		return result
	return {}

func current_user_id() -> String:
	return _user_id

func is_signed_in() -> bool:
	return _jwt != "" and not _is_token_expired()

## ── REST helpers ──────────────────────────────────────────────────────────

## SELECT — returns Array[Dictionary] (the rows).
func select(table: String, query: String = "") -> Array:
	var path := "/rest/v1/%s%s" % [table, "?" + query if query != "" else ""]
	var result: Variant = await _rest_get(path)
	if result is Array:
		return result
	return []

## SELECT first row — returns Dictionary (empty if not found).
func select_one(table: String, query: String) -> Dictionary:
	var rows := await select(table, query + "&limit=1")
	return rows[0] if not rows.is_empty() else {}

## INSERT — returns the inserted row (with prefer=return=representation).
func insert(table: String, data: Dictionary) -> Dictionary:
	var path := "/rest/v1/%s" % table
	var body := JSON.stringify(data)
	var result: Variant = await _rest_post(path, body, true, {"Prefer": "return=representation"})
	return result if result is Dictionary else {}

## UPSERT (insert or update on conflict).
func upsert(table: String, data: Dictionary) -> Dictionary:
	var path := "/rest/v1/%s" % table
	var body := JSON.stringify(data)
	var result: Variant = await _rest_post(path, body, true, {"Prefer": "resolution=merge-duplicates,return=representation"})
	return result if result is Dictionary else {}

## UPDATE rows matching query.
func update(table: String, query: String, data: Dictionary) -> void:
	var path := "/rest/v1/%s?%s" % [table, query]
	var body := JSON.stringify(data)
	await _rest_patch(path, body)

## CALL Edge Function.
func call_function(function_name: String, payload: Dictionary) -> Dictionary:
	var path := "/functions/v1/%s" % function_name
	var body := JSON.stringify(payload)
	var result: Variant = await _rest_post(path, body, true)
	return result if result is Dictionary else {}

## ── Internal HTTP ─────────────────────────────────────────────────────────

func _rest_get(path: String) -> Variant:
	return await _request("GET", path, "")

func _rest_post(path: String, body: String, use_jwt: bool, extra_headers: Dictionary = {}) -> Variant:
	return await _request("POST", path, body, use_jwt, extra_headers)

func _rest_patch(path: String, body: String) -> Variant:
	return await _request("PATCH", path, body, true)

func _request(method: String, path: String, body: String, use_jwt: bool = true, extra_headers: Dictionary = {}) -> Variant:
	var http := HTTPRequest.new()
	add_child(http)
	var url := SUPABASE_URL + path
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"apikey: " + SUPABASE_ANON_KEY,
	])
	if use_jwt and _jwt != "":
		headers.append("Authorization: Bearer " + _jwt)
	for key in extra_headers:
		headers.append("%s: %s" % [key, extra_headers[key]])

	var err := http.request(url, headers,
		HTTPClient.METHOD_GET if method == "GET" else
		HTTPClient.METHOD_POST if method == "POST" else
		HTTPClient.METHOD_PATCH,
		body
	)
	if err != OK:
		http.queue_free()
		return {}

	var response: Array = await http.request_completed
	http.queue_free()

	# response = [result, response_code, headers, body]
	var response_code: int = response[1]
	var body_bytes: PackedByteArray = response[3]
	var body_str := body_bytes.get_string_from_utf8()

	if response_code >= 400:
		push_error("Supabase %s %s → %d: %s" % [method, path, response_code, body_str])
		return {}

	if body_str.is_empty():
		return {}

	var parsed: Variant = JSON.parse_string(body_str)
	return parsed if parsed != null else {}

## ── Session persistence ───────────────────────────────────────────────────

func _store_session(data: Dictionary) -> void:
	_jwt = data.get("access_token", "")
	_refresh_token = data.get("refresh_token", "")
	_user_id = data.get("user", {}).get("id", "")
	var f := FileAccess.open(_session_file, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({
			"access_token": _jwt,
			"refresh_token": _refresh_token,
			"user_id": _user_id,
			"expires_at": Time.get_unix_time_from_system() + 3600
		}))
		f.close()

func _load_session() -> void:
	if not FileAccess.file_exists(_session_file):
		return
	var f := FileAccess.open(_session_file, FileAccess.READ)
	if f == null:
		return
	var content := f.get_as_text()
	f.close()
	var parsed: Dictionary = JSON.parse_string(content) if content else {}
	_jwt = parsed.get("access_token", "")
	_refresh_token = parsed.get("refresh_token", "")
	_user_id = parsed.get("user_id", "")
	_session_expires_at = parsed.get("expires_at", 0)

var _session_expires_at: int = 0

func _is_token_expired() -> bool:
	return Time.get_unix_time_from_system() >= _session_expires_at - 60

func _refresh_jwt() -> void:
	var body := JSON.stringify({"refresh_token": _refresh_token})
	var result: Variant = await _rest_post("/auth/v1/token?grant_type=refresh_token", body, false)
	if result is Dictionary and result.has("access_token"):
		_store_session(result)
