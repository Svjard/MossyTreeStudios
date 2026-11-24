extends Control

const MISSION_SELECT = "res://scenes/MissionSelect.tscn"
const STARFIELD = preload("res://scenes/Starfield.tscn")
const MENU_BUTTON = preload("res://scripts/menu_button.gd")
const POLL_SECONDS = 4.0

var _config: Dictionary
var _mission_id := ""
var _mission_difficulty := "Veteran"
var _poll: Timer
var _title: Label
var _details: Label
var _retry: Button
var _role_choices: OptionButton
var _claim_role: Button
var _crew_ready := false
var _back: Button
var _busy := false

func _ready() -> void:
    GameState.set_menu_music_enabled(true)
    _config = LobbyClient.mission_to_host
    LobbyClient.mission_to_host = {}
    add_child(STARFIELD.instantiate())

    var center := CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var panel := VBoxContainer.new()
    panel.add_theme_constant_override("separation", 14)
    center.add_child(panel)
    _title = _label(panel, 28)
    _title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _details = _label(panel, 17)
    _details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

    _role_choices = OptionButton.new()
    _role_choices.custom_minimum_size.y = 44
    panel.add_child(_role_choices)
    _role_choices.hide()
    _claim_role = MENU_BUTTON.create("Claim Specialist Role", true)
    _claim_role.custom_minimum_size.y = 44
    _claim_role.pressed.connect(_choose_specialist)
    panel.add_child(_claim_role)
    _claim_role.hide()

    _retry = MENU_BUTTON.create("Retry", true)
    _retry.custom_minimum_size.y = 44
    _retry.pressed.connect(_check_lobby)
    panel.add_child(_retry)
    _retry.hide()
    _back = MENU_BUTTON.create("Cancel", false)
    _back.custom_minimum_size.y = 44
    _back.pressed.connect(_leave)
    panel.add_child(_back)

    _poll = Timer.new()
    _poll.wait_time = POLL_SECONDS
    _poll.one_shot = true
    _poll.timeout.connect(_check_lobby)
    add_child(_poll)
    resized.connect(_fit.bind(panel))
    _fit(panel)

    _title.text = "Searching for a mission" if _config.is_empty() else "Creating mission"
    _check_lobby()

func _label(parent: Control, font_size: int) -> Label:
    var label := Label.new()
    label.add_theme_font_size_override("font_size", font_size)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    parent.add_child(label)
    return label

func _fit(panel: Control) -> void:
    panel.custom_minimum_size.x = minf(450.0, maxf(1.0, size.x - 40.0))

func _check_lobby() -> void:
    if _busy:
        return
    if _crew_ready:
        _prepare_board()
        return
    _busy = true
    _retry.hide()
    _back.disabled = true
    var action := "search"
    if not _config.is_empty():
        action = "create" if _mission_id.is_empty() else "status"
    var result := await LobbyClient.matchmaking(action, _config)
    _busy = false
    _back.disabled = false
    if result.has("error"):
        _details.text = str(result["error"])
        _retry.show()
        return

    var status := str(result.get("status", ""))
    if status == "searching":
        if not _config.is_empty() and not _mission_id.is_empty():
            _title.text = "Mission expired"
            _details.text = "Return to the mission menu to create another mission."
            _back.text = "Back to Mission Menu"
            return
        _title.text = "Searching for a mission"
        _back.text = "Cancel"
        _details.text = "Looking for the oldest mission with an open crew seat."
        _poll.start()
        return

    _mission_id = str(result.get("id", ""))
    _mission_difficulty = str(result["difficulty"])
    var ready := status == "ready"
    _title.text = "Crew ready" if ready else "Waiting for players"
    _back.text = "Cancel Mission" if not ready and result.get("is_host", false) else "Leave Mission"
    var details := "%d / %d human crew · %d AI\n%s" % [
        result["human_joined"], result["human_target"], result["ai_players"], result["difficulty"],
    ]
    for member in result["crew"]:
        var entry := str(member["callsign"])
        if member["specialist"] != null:
            entry += " · " + str(member["specialist"])
        details += "\n" + entry
    _details.text = details
    if ready:
        _crew_ready = true
        _prepare_board()
    else:
        _poll.start()

func _choose_specialist() -> void:
    if _role_choices.selected >= 0:
        _prepare_board(_role_choices.get_item_text(_role_choices.selected))

func _prepare_board(role := "") -> void:
    if _busy:
        return
    _busy = true
    _back.disabled = true
    _retry.hide()
    _role_choices.hide()
    _claim_role.hide()
    var result := await LobbyClient.setup_board(null if role.is_empty() else role)
    _busy = false
    _back.disabled = false
    if result.has("error"):
        _details.text = str(result["error"])
        _retry.show()
        return
    match str(result.get("status", "")):
        "board_ready":
            GameState.active_board = result["board"]
            GameState.active_board["difficulty"] = _mission_difficulty
            get_tree().change_scene_to_file("res://scenes/MissionBoard.tscn")
        "choosing_roles":
            _title.text = "Specialist Roles"
            var own_role = result["own_role"]
            if own_role == null:
                _details.text = "Choose an available specialist." if role.is_empty() else "That role was claimed. Choose another specialist."
                _role_choices.clear()
                for available_role in result["available_roles"]:
                    _role_choices.add_item(str(available_role))
                _role_choices.show()
                _claim_role.show()
            else:
                _details.text = "%s · Waiting for the crew to choose roles." % str(own_role)
                _poll.start()
        "crew_left":
            _details.text = "A crew member left before the deal. Return to the mission menu."
        _:
            _details.text = "The mission is no longer available."

func _leave() -> void:
    if _busy:
        return
    _poll.stop()
    _retry.hide()
    if LobbyClient.is_configured():
        _busy = true
        _back.disabled = true
        var result := await LobbyClient.matchmaking("leave")
        _busy = false
        _back.disabled = false
        if result.has("error"):
            _details.text = "Could not leave the lobby. " + str(result["error"])
            _back.text = "Retry Leaving"
            return
    get_tree().change_scene_to_file(MISSION_SELECT)

func _unhandled_key_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _leave()
