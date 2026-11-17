extends Node

const CONFIG_PATH = "res://supabase.cfg"
const SESSION_PATH = "user://last_hegemon_online_session.cfg"

var mission_to_host: Dictionary = {}
var _project_url := ""
var _publishable_key := ""
var _access_token := ""
var _refresh_token := ""
var _expires_at := 0.0

func _ready() -> void:
    var config := ConfigFile.new()
    if config.load(CONFIG_PATH) != OK:
        return
    _project_url = str(config.get_value("supabase", "project_url", "")).strip_edges().trim_suffix("/")
    _publishable_key = str(config.get_value("supabase", "publishable_key", "")).strip_edges()
    var session := ConfigFile.new()
    if session.load(SESSION_PATH) == OK and session.get_value("auth", "project_url", "") == _project_url:
        _refresh_token = str(session.get_value("auth", "refresh_token", ""))

func is_configured() -> bool:
    return _project_url.begins_with("https://") and _publishable_key.begins_with("sb_publishable_")

func matchmaking(action: String, mission_config: Dictionary = {}) -> Dictionary:
    return await _rpc("mission_matchmaking", {"action": action, "mission_config": mission_config})

func setup_board(role: Variant = null) -> Dictionary:
    return await _rpc("mission_board_setup", {"chosen_role": role})

func _rpc(function_name: String, body: Dictionary) -> Dictionary:
    if not is_configured():
        return {"error": "Online missions need a Supabase project. See the README for setup."}

    if _access_token.is_empty() or Time.get_unix_time_from_system() + 60.0 >= _expires_at:
        var auth_error := await _authenticate()
        if not auth_error.is_empty():
            return {"error": auth_error}

    var response := await _post("/rest/v1/rpc/" + function_name, body, _access_token)
    if response.get("code") == 401:
        _access_token = ""
    return response.get("data", response)

func _authenticate() -> String:
    var response: Dictionary
    if _refresh_token.is_empty():
        response = await _post("/auth/v1/signup", {"data": {}})
    else:
        response = await _post("/auth/v1/token?grant_type=refresh_token", {"refresh_token": _refresh_token})
        if response.get("error_code", "") in ["refresh_token_not_found", "refresh_token_already_used", "session_not_found"]:
            _refresh_token = ""
            response = await _post("/auth/v1/signup", {"data": {}})
    if response.has("error"):
        return str(response["error"])

    var data: Dictionary = response["data"]
    _access_token = str(data.get("access_token", ""))
    _refresh_token = str(data.get("refresh_token", ""))
    _expires_at = Time.get_unix_time_from_system() + float(data.get("expires_in", 0))
    if _access_token.is_empty() or _refresh_token.is_empty():
        return "Supabase did not return a player session."

    var session := ConfigFile.new()
    session.set_value("auth", "project_url", _project_url)
    session.set_value("auth", "refresh_token", _refresh_token)
    if session.save(SESSION_PATH) != OK:
        push_warning("Unable to save the online player session.")
    return ""

func _post(path: String, body: Dictionary, access_token := "") -> Dictionary:
    var headers := PackedStringArray(["apikey: " + _publishable_key, "Content-Type: application/json"])
    if not access_token.is_empty():
        headers.append("Authorization: Bearer " + access_token)

    var request := HTTPRequest.new()
    request.timeout = 10.0
    request.max_redirects = 0
    add_child(request)
    if request.request(_project_url + path, headers, HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
        request.queue_free()
        return {"error": "Could not connect to Supabase. Check your connection and retry."}

    var result: Array = await request.request_completed
    request.queue_free()
    if result[0] != HTTPRequest.RESULT_SUCCESS:
        return {"error": "Could not reach Supabase. Check your connection and retry."}

    var code: int = result[1]
    var bytes: PackedByteArray = result[3]
    var payload = JSON.parse_string(bytes.get_string_from_utf8())
    if code >= 200 and code < 300 and payload is Dictionary:
        return {"data": payload}
    if payload is Dictionary:
        return {
            "code": code,
            "error_code": str(payload.get("error_code", payload.get("code", ""))),
            "error": str(payload.get("message", payload.get("msg", "Online mission request failed."))),
        }
    return {"code": code, "error": "Online mission request failed (HTTP %d)." % code}
