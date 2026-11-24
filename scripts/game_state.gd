extends Node
## Shared persistent preferences and starter mission profile.
## 0..100 volume percentages control the native AudioServer buses.

const SETTINGS_FILE = "user://last_hegemon_settings.json"
const SETUP = preload("res://scripts/mission_setup.gd")
const SAVE_FILE = "user://last_hegemon_mission.json"
const DIFFICULTIES = ["Cadet", "Veteran", "Admiral"]

var audio_enabled := true  # Legacy compatibility for the intro audio.
var reduce_motion := false
var hull_finish := "dark"
var menu_volume := 0.8  # Legacy compatibility for previous save files.
var sound_effects_volume := 80
var music_volume := 70
var allow_chat := true
var difficulty := "Veteran"
var active_board: Dictionary = {}
var _menu_music: AudioStreamPlayer

func _ready() -> void:
    load_preferences()
    _ensure_audio_buses()
    apply_audio_settings()

func set_menu_music_enabled(enabled: bool) -> void:
    if _menu_music == null:
        _menu_music = AudioStreamPlayer.new()
        _menu_music.name = "MenuMusic"
        var track := load("res://assets/audio/menu_music.mp3") as AudioStreamMP3
        track.loop = true
        _menu_music.stream = track
        _menu_music.bus = "Music"
        add_child(_menu_music)
    if enabled:
        if not _menu_music.playing:
            _menu_music.play()
    else:
        _menu_music.stop()

func load_preferences() -> void:
    if not FileAccess.file_exists(SETTINGS_FILE):
        return
    var file := FileAccess.open(SETTINGS_FILE, FileAccess.READ)
    if file == null:
        return
    var parsed = JSON.parse_string(file.get_as_text())
    if typeof(parsed) != TYPE_DICTIONARY:
        return
    audio_enabled = bool(parsed.get("audio_enabled", true))
    reduce_motion = bool(parsed.get("reduce_motion", false))
    hull_finish = str(parsed.get("hull_finish", "dark"))
    menu_volume = clampf(float(parsed.get("menu_volume", 0.8)), 0.0, 1.0)
    # Migrate the old lightning-volume setting, but prefer the new 0..100 field.
    sound_effects_volume = clampi(int(parsed.get("sound_effects_volume", roundi(menu_volume * 100.0))), 0, 100)
    if not audio_enabled:
        sound_effects_volume = 0
    music_volume = clampi(int(parsed.get("music_volume", 70)), 0, 100)
    allow_chat = bool(parsed.get("allow_chat", true))
    var selected := str(parsed.get("difficulty", "Veteran"))
    difficulty = selected if selected in DIFFICULTIES else "Veteran"

func _ensure_audio_buses() -> void:
    for bus_name in ["SFX", "Music"]:
        if AudioServer.get_bus_index(bus_name) == -1:
            var index := AudioServer.bus_count
            AudioServer.add_bus(index)
            AudioServer.set_bus_name(index, bus_name)
            AudioServer.set_bus_send(index, "Master")

func apply_audio_settings() -> void:
    _ensure_audio_buses()
    _set_bus_percent("SFX", sound_effects_volume)
    _set_bus_percent("Music", music_volume)

func _set_bus_percent(bus_name: String, percent: int) -> void:
    var index := AudioServer.get_bus_index(bus_name)
    if index == -1:
        return
    AudioServer.set_bus_mute(index, percent <= 0)
    AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(percent) / 100.0, 0.0001)))

func save_preferences() -> bool:
    var file := FileAccess.open(SETTINGS_FILE, FileAccess.WRITE)
    if file == null:
        push_warning("Unable to save settings")
        return false
    audio_enabled = sound_effects_volume > 0
    menu_volume = float(sound_effects_volume) / 100.0
    var data := {
        "audio_enabled": audio_enabled,
        "reduce_motion": reduce_motion,
        "hull_finish": hull_finish,
        "menu_volume": menu_volume,
        "sound_effects_volume": sound_effects_volume,
        "music_volume": music_volume,
        "allow_chat": allow_chat,
        "difficulty": difficulty,
    }
    file.store_string(JSON.stringify(data, "  "))
    file.flush()
    return file.get_error() == OK

func store_mission(
    callsign: String, mission_difficulty: String, crew_size: int,
    specialist_role: String = "", ai_players: int = 0
) -> bool:
    if crew_size < 1 or crew_size > 4 or ai_players < 0 or ai_players >= crew_size:
        return false
    var board := SETUP.build(callsign, specialist_role if specialist_role in SETUP.ROLES else "Pilot", crew_size)
    board["difficulty"] = mission_difficulty
    var data := {
        "callsign": callsign,
        "difficulty": mission_difficulty,
        "crew_size": crew_size,
        "specialist_role": specialist_role,
        "ai_players": ai_players,
        "chapter": "Prelaunch",
        "version": 2,
        "board": board,
    }
    if not _write_mission(data):
        return false
    active_board = board
    return true

func load_mission_board() -> bool:
    var mission := get_mission()
    if mission.is_empty():
        return false
    if not mission.has("board"):
        var role := str(mission.get("specialist_role", "Pilot"))
        mission["board"] = SETUP.build(
            str(mission.get("callsign", "Pilot")),
            role if role in SETUP.ROLES else "Pilot",
            clampi(int(mission.get("crew_size", 1)), 1, 4),
        )
        mission["board"]["difficulty"] = mission.get("difficulty", "Veteran")
        mission["version"] = 2
        if not _write_mission(mission):
            return false
    active_board = mission["board"]
    active_board["difficulty"] = mission.get("difficulty", active_board.get("difficulty", "Veteran"))
    return true

func save_active_board() -> bool:
    if active_board.has("tutorial"):
        return true  # Training never replaces a saved mission.
    var mission := get_mission()
    if mission.is_empty() or active_board.has("viewer_seat"):
        return false
    mission["board"] = active_board
    return _write_mission(mission)

func _write_mission(data: Dictionary) -> bool:
    var file := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(data, "  "))
    file.flush()
    return file.get_error() == OK

func get_mission() -> Dictionary:
    if not FileAccess.file_exists(SAVE_FILE):
        return {}
    var file := FileAccess.open(SAVE_FILE, FileAccess.READ)
    if file == null:
        return {}
    var data = JSON.parse_string(file.get_as_text())
    if typeof(data) == TYPE_DICTIONARY:
        return data
    return {}
