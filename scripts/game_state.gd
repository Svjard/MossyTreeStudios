extends Node
## Shared persistent preferences and starter mission profile.
## 0..100 volume percentages control the native AudioServer buses.

const SETTINGS_FILE = "user://last_hegemon_settings.json"
const SETUP = preload("res://scripts/mission_setup.gd")
const SAVE_SLOT_COUNT = 3
const LEGACY_SAVE_FILE = "user://last_hegemon_mission.json"
const DIFFICULTIES = ["Cadet", "Veteran", "Admiral"]

var audio_enabled := true  # Legacy compatibility for the intro audio.
var reduce_motion := false
var hull_finish := "dark"
var menu_volume := 0.8  # Legacy compatibility for previous save files.
var sound_effects_volume := 80
var music_volume := 70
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
        "difficulty": difficulty,
    }
    file.store_string(JSON.stringify(data, "  "))
    file.flush()
    return file.get_error() == OK

func start_mission(
    callsign: String, mission_difficulty: String, specialist_role: String, ai_players: int
) -> void:
    var role := specialist_role if specialist_role in SETUP.ROLES else "Pilot"
    active_board = SETUP.build(callsign, role, ai_players + 1)
    active_board["difficulty"] = mission_difficulty

func load_mission_board(slot: int) -> bool:
    var mission := get_mission(slot)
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
        if not _write_mission(slot, mission):
            return false
    active_board = mission["board"]
    active_board["difficulty"] = mission.get("difficulty", active_board.get("difficulty", "Veteran"))
    return true

func save_active_board(slot: int) -> bool:
    if active_board.is_empty() or active_board.has("tutorial") or slot < 1 or slot > SAVE_SLOT_COUNT:
        return false
    var crew: Array = active_board["crew"]
    return _write_mission(slot, {
        "callsign": crew[0]["callsign"],
        "difficulty": active_board.get("difficulty", "Veteran"),
        "crew_size": crew.size(),
        "specialist_role": crew[0]["role"],
        "ai_players": crew.size() - 1,
        "version": 2,
        "board": active_board,
    })

func _write_mission(slot: int, data: Dictionary) -> bool:
    var path := _slot_path(slot)
    var pending := path + ".%d.tmp" % OS.get_process_id()
    var file := FileAccess.open(pending, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(data, "  "))
    file.flush()
    var written := file.get_error() == OK
    file.close()
    # Keep the last good save in place until the replacement is complete.
    if written and DirAccess.rename_absolute(pending, path) == OK:
        return true
    DirAccess.remove_absolute(pending)
    return false

func _slot_path(slot: int) -> String:
    return "user://last_hegemon_mission_%d.json" % slot

func has_save_file(slot: int) -> bool:
    return slot >= 1 and slot <= SAVE_SLOT_COUNT and FileAccess.file_exists(_slot_path(slot))

func get_mission(slot: int) -> Dictionary:
    if has_save_file(slot):
        return _read_mission(_slot_path(slot))
    if slot == 1 and FileAccess.file_exists(LEGACY_SAVE_FILE):
        var legacy := _read_mission(LEGACY_SAVE_FILE)
        # The first three-slot build used this path for manual Slot 1 saves too.
        # Earlier automatic saves always carried the chapter field.
        if not legacy.has("chapter") and legacy.get("board", {}).has("turn"):
            return legacy
    return {}

func _read_mission(path: String) -> Dictionary:
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        return {}
    var data = JSON.parse_string(file.get_as_text())
    if not (data is Dictionary):
        return {}
    if not data.has("board"):
        return data if data.has("callsign") else {}
    var board = data["board"]
    if not (board is Dictionary) or not (board.get("crew") is Array) or board["crew"].is_empty():
        return {}
    for pile in ["armada", "supply", "scrap", "reserve"]:
        if not (board.get(pile) is Array):
            return {}
    if not (board.get("current_ship") is Dictionary and board.get("sensor_ship") is Dictionary):
        return {}
    return data
