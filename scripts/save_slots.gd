extends AcceptDialog

signal completed(slot: int)

const MENU_BUTTON = preload("res://scripts/menu_button.gd")

var saving := false
var _selected_slot := 0
var _message: Label
var _save_button: Button

func open(view_width: float) -> void:
    min_size.x = clampi(int(view_width) - 32, 220, 440)
    popup_centered()

func _ready() -> void:
    title = "Save Game" if saving else "Load Game"
    borderless = true
    theme = Theme.new()
    var frame := MENU_BUTTON.button_style(false, false)
    frame.bg_color = Color("#071b2c")
    frame.border_color = MENU_BUTTON.CYAN
    frame.set_border_width_all(2)
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        frame.set_content_margin(side, 14)
    theme.set_stylebox("panel", "AcceptDialog", frame)
    var disabled := MENU_BUTTON.button_style(false, false)
    disabled.bg_color = Color("#0a2336")
    disabled.border_color = Color("#295164")
    theme.set_stylebox("disabled", "Button", disabled)
    theme.set_color("font_disabled_color", "Button", Color("#8caebf"))

    dialog_hide_on_ok = false
    canceled.connect(queue_free)
    get_ok_button().hide()

    var slots := VBoxContainer.new()
    slots.add_theme_constant_override("separation", 8)
    add_child(slots)
    var heading := Label.new()
    heading.text = title
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_color_override("font_color", MENU_BUTTON.CYAN)
    heading.add_theme_font_size_override("font_size", 24)
    slots.add_child(heading)
    var group := ButtonGroup.new()
    for slot in range(1, GameState.SAVE_SLOT_COUNT + 1):
        var mission := GameState.get_mission(slot)
        var occupied := not mission.is_empty() or GameState.has_save_file(slot)
        var summary := "Unreadable save" if occupied else "Empty"
        if not mission.is_empty():
            summary = "%s · %s · %d AI" % [
                mission.get("callsign", "Mission"), mission.get("difficulty", "Veteran"),
                mission.get("ai_players", int(mission.get("crew_size", 1)) - 1),
            ]
        var button := MENU_BUTTON.create("Slot %d\n%s" % [slot, summary], false)
        button.name = "Slot%d" % slot
        button.custom_minimum_size.y = 54
        button.add_theme_font_size_override("font_size", 15)
        button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        button.disabled = not saving and mission.is_empty()
        if saving:
            button.toggle_mode = true
            button.button_group = group
        button.pressed.connect(_choose_slot.bind(slot, occupied))
        slots.add_child(button)

    _message = Label.new()
    _message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _message.add_theme_color_override("font_color", MENU_BUTTON.OFFWHITE)
    _message.hide()
    slots.add_child(_message)

    if saving:
        var actions := HBoxContainer.new()
        actions.add_theme_constant_override("separation", 8)
        slots.add_child(actions)
        _save_button = _add_footer_button(actions, "Save", _apply_slot)
        _save_button.disabled = true
        _add_footer_button(actions, "Cancel", queue_free)
    else:
        _add_footer_button(slots, "Close", queue_free)

func _add_footer_button(parent: Container, caption: String, callback: Callable) -> Button:
    var button := MENU_BUTTON.create(caption, false)
    button.name = caption + "Button"
    button.custom_minimum_size.y = 44
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _choose_slot(slot: int, occupied: bool) -> void:
    _selected_slot = slot
    if saving:
        _message.text = "This will replace the saved mission in Slot %d." % slot
        _message.visible = occupied
        _save_button.text = "Overwrite" if occupied else "Save"
        _save_button.disabled = false
    else:
        _apply_slot()

func _apply_slot() -> void:
    if _selected_slot == 0:
        return
    var ok := GameState.save_active_board(_selected_slot) if saving else GameState.load_mission_board(_selected_slot)
    if not ok:
        _message.text = "Could not %s Slot %d. Try again." % ["save to" if saving else "load", _selected_slot]
        _message.show()
        return
    hide()
    completed.emit(_selected_slot)
    queue_free()
