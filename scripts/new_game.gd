extends Control

const MAIN_MENU = "res://scenes/MainMenu.tscn"
const STARFIELD = preload("res://scenes/Starfield.tscn")
const BADGES = preload("res://assets/ui/role_badges.png")
const MENU_BUTTON = preload("res://scripts/menu_button.gd")
const INK = Color("#e1f5ff")
const MUTED = Color("#a7c4d5")
const CYAN = Color("#65e4ff")
const ACTION_GAP = 12
const NO_ROLE_POINTER = -2
const MOUSE_ROLE_POINTER = -1
const ROLE_TAP_SLOP = 12.0
const ROLE_SWIPE_DISTANCE = 32.0
const ROLES = [
    ["Pilot", "Evasive Maneuvers", "Take 5 less damage during any Counterstrike."],
    ["Gunner", "Alpha Strike", "Deploy at least one card on your turn to add 5 attack damage. Traits and doubling do not affect the bonus."],
    ["Engineer", "Salvage Run", "At the start of your turn, add up to two Scrap cards of your choice to your hand, within its limit."],
    ["Navigator", "Plot Course", "At the start of your turn, look at the top four Supply cards and return them in any order."],
]

var _scroll: ScrollContainer
var _form: VBoxContainer
var _grid: GridContainer
var _configuration: GridContainer
var _callsign: LineEdit
var _players: OptionButton
var _ai: OptionButton
var _difficulty: OptionButton
var _error: Label
var _launch_button: Button
var _role_group := ButtonGroup.new()
var _badge_views: Array[Control] = []
var _role_nameplates: Array[Label] = []
var _role_cards: Array[Button] = []
var _role_pages: Control
var _role_pointer := NO_ROLE_POINTER
var _role_press_position := Vector2.ZERO
var _role_dragged := false
var _role_transition: Tween
var _compact_roles := false
var _browsed_role := 0
var _selected_role: int = -1
var _font_sizes: Dictionary[Control, int] = {}
var _back_button: Button

func _ready() -> void:
    GameState.set_menu_music_enabled(true)
    add_child(STARFIELD.instantiate())
    var shade := ColorRect.new()
    shade.color = Color(0.008, 0.021, 0.041, 0.58)
    shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(shade)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    _scroll = ScrollContainer.new()
    _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _scroll.follow_focus = true
    add_child(_scroll)

    var content := _stack(_scroll, 14)
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.add_child(_label("New Game", 38, INK))

    _form = _stack(content, 12)
    var identity := HBoxContainer.new()
    identity.add_theme_constant_override("separation", 14)
    _form.add_child(identity)
    identity.add_child(_label("Call Sign", 23, CYAN))
    _callsign = LineEdit.new()
    _callsign.placeholder_text = "Enter your name"
    _callsign.max_length = 32
    _callsign.clear_button_enabled = true
    _callsign.custom_minimum_size.y = 48.0
    _callsign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _font_sizes[_callsign] = 22
    _callsign.add_theme_stylebox_override("normal", _surface(Color("#0a2033"), Color("#33738a"), 1))
    _callsign.add_theme_stylebox_override("focus", _surface(Color.TRANSPARENT, CYAN, 2))
    identity.add_child(_callsign)
    _callsign.text_changed.connect(func(_value: String): _refresh_launch())

    var specialists := _stack(_form, 8)
    specialists.add_child(_label("Specialist Role", 23, CYAN))
    _grid = GridContainer.new()
    _grid.add_theme_constant_override("h_separation", 12)
    _grid.add_theme_constant_override("v_separation", 12)
    specialists.add_child(_grid)
    for index in ROLES.size():
        _add_role(index)
    _role_pages = Control.new()
    _role_pages.custom_minimum_size.y = 14.0
    _role_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _role_pages.draw.connect(_draw_role_pages)
    _role_pages.resized.connect(_role_pages.queue_redraw)
    specialists.add_child(_role_pages)

    _configuration = GridContainer.new()
    _configuration.add_theme_constant_override("h_separation", 12)
    _configuration.add_theme_constant_override("v_separation", 10)
    _form.add_child(_configuration)
    _players = _option("Total Players")
    _players.tooltip_text = "Includes you. Choose 1 for solo play."
    _players.add_item("1 (Solo)")
    for count in range(2, 5):
        _players.add_item(str(count))
    _ai = _option("AI Players")
    _ai.tooltip_text = "AI fills only the seats other than yours."
    _difficulty = _option("Difficulty")
    for difficulty in GameState.DIFFICULTIES:
        _difficulty.add_item(difficulty)
    _difficulty.select(maxi(0, GameState.DIFFICULTIES.find(GameState.difficulty)))
    _players.item_selected.connect(func(_index: int): _update_ai_choices())
    _update_ai_choices()

    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", ACTION_GAP)
    content.add_child(actions)

    _back_button = MENU_BUTTON.create("Back to Main Menu", false)
    _font_sizes[_back_button] = 19
    _back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _back_button.pressed.connect(_go_back)
    actions.add_child(_back_button)

    _launch_button = _button("Launch Mission", true)
    _launch_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _launch_button.pressed.connect(_launch)
    actions.add_child(_launch_button)

    _error = _label("Unable to save the mission on this device. Try again.", 20, Color("#ffb3a7"))
    _error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _error.hide()
    content.add_child(_error)
    _refresh_launch()

    resized.connect(_layout)
    _layout()

func _layout() -> void:
    var narrow := size.x < size.y or size.x < 930.0
    var inset := maxf(18.0, (size.x - 1100.0) * 0.5)
    _scroll.position = Vector2(inset, 16.0)
    _scroll.size = Vector2(maxf(1.0, size.x - inset * 2.0), maxf(1.0, size.y - 32.0))
    var compact_roles := size.x < 600.0 or size.y < 500.0
    if compact_roles and not _compact_roles and _selected_role >= 0:
        _browsed_role = _selected_role
    if not compact_roles:
        _role_pointer = NO_ROLE_POINTER
        if _role_transition != null:
            _role_transition.kill()
        _grid.modulate.a = 1.0
    _compact_roles = compact_roles
    _grid.columns = 1 if _compact_roles else (2 if narrow else 4)
    _update_role_picker()
    _configuration.columns = 1 if size.x < 530.0 else 3
    var portrait_scale := 1.65 if size.y > size.x and size.x >= 930.0 else 1.0
    var actions_width := _scroll.size.x - _scroll.get_v_scroll_bar().get_combined_minimum_size().x
    var action_width := (actions_width - ACTION_GAP) * 0.5 if _launch_button.visible else actions_width
    for control in _font_sizes:
        var font_size := roundi(_font_sizes[control] * portrait_scale)
        if control == _back_button or control == _launch_button:
            var font := control.get_theme_font("font")
            var style := control.get_theme_stylebox("normal")
            var text_width := maxf(1.0, action_width - style.get_minimum_size().x - 1.0)
            var caption := (control as Button).text
            while font_size > 12 and font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > text_width:
                font_size -= 1
        control.add_theme_font_size_override("font_size", font_size)
        if control is OptionButton:
            control.get_popup().add_theme_font_size_override("font_size", font_size)
            control.get_popup().add_theme_constant_override("v_separation", 22 if portrait_scale > 1.0 else 6)
        if control is LineEdit or control is OptionButton or (control is Button and not control.toggle_mode):
            control.custom_minimum_size.y = 104.0 if portrait_scale > 1.0 else 46.0
    var badge_width := 112.0 if _compact_roles else (260.0 if narrow else 134.0)
    var cell_width := (_scroll.size.x - 24.0) / float(_grid.columns)
    badge_width = minf(badge_width, maxf(48.0, cell_width - 36.0))
    for badge in _badge_views:
        badge.custom_minimum_size = Vector2(badge_width, badge_width * 590.0 / 518.0)
    for nameplate in _role_nameplates:
        var font := nameplate.get_theme_font("font")
        var font_size := roundi(16 * portrait_scale)
        var plaque_width := badge_width * 0.70
        while font_size > 1 and font.get_string_size(nameplate.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > plaque_width:
            font_size -= 1
        nameplate.add_theme_font_size_override("font_size", font_size)

func _browse_role(step: int) -> void:
    _role_pointer = NO_ROLE_POINTER
    _browsed_role = posmod(_browsed_role + step, _role_cards.size())
    _update_role_picker()
    if _role_transition != null:
        _role_transition.kill()
    _grid.modulate.a = 1.0
    if not GameState.reduce_motion:
        _role_transition = create_tween()
        _role_transition.tween_property(_grid, "modulate:a", 1.0, 0.15).from(0.6)

func _update_role_picker() -> void:
    _role_pages.visible = _compact_roles
    for index in _role_cards.size():
        var card := _role_cards[index]
        card.visible = not _compact_roles or index == _browsed_role
        # The scene handles taps on compact cards so releasing a swipe cannot select one.
        card.mouse_filter = Control.MOUSE_FILTER_IGNORE if _compact_roles else Control.MOUSE_FILTER_STOP
    _role_pages.queue_redraw()

func _draw_role_pages() -> void:
    var spacing := 16.0
    var start_x := (_role_pages.size.x - (ROLES.size() - 1) * spacing) * 0.5
    for index in ROLES.size():
        var center := Vector2(start_x + index * spacing, _role_pages.size.y * 0.5)
        var active := index == _browsed_role
        _role_pages.draw_circle(center, 4.0, CYAN if active else Color("#58788c"), active, 1.5, true)

func _input(event: InputEvent) -> void:
    if not _compact_roles or not _form.is_visible_in_tree():
        return
    # Native touch events also generate mouse events in Godot's default input setup.
    if event.device == InputEvent.DEVICE_ID_EMULATION:
        return
    if event is InputEventScreenTouch:
        if event.canceled and event.index == _role_pointer:
            _role_pointer = NO_ROLE_POINTER
        elif not event.canceled:
            _handle_role_press(event.index, event.pressed, event.position)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        _handle_role_press(MOUSE_ROLE_POINTER, event.pressed, event.position)
    elif event is InputEventScreenDrag and event.index == _role_pointer:
        _track_role_drag(event.position)
    elif event is InputEventMouseMotion and _role_pointer == MOUSE_ROLE_POINTER:
        _track_role_drag(event.position)

func _handle_role_press(pointer: int, pressed: bool, position: Vector2) -> void:
    var card := _role_cards[_browsed_role]
    var hit_area := card.get_global_rect().intersection(_scroll.get_global_rect())
    if pressed:
        if _role_pointer == NO_ROLE_POINTER and hit_area.has_point(position):
            _role_pointer = pointer
            _role_press_position = position
            _role_dragged = false
        return
    if pointer != _role_pointer:
        return
    _role_pointer = NO_ROLE_POINTER
    _track_role_drag(position)
    var motion := position - _role_press_position
    if absf(motion.x) >= ROLE_SWIPE_DISTANCE and absf(motion.x) > absf(motion.y) * 1.25:
        _browse_role(-1 if motion.x > 0.0 else 1)
    elif not _role_dragged and hit_area.has_point(position):
        _select_role(_browsed_role)

func _track_role_drag(position: Vector2) -> void:
    if position.distance_to(_role_press_position) >= ROLE_TAP_SLOP:
        _role_dragged = true

func _select_role(index: int) -> void:
    _selected_role = index
    _role_cards[index].button_pressed = true
    _refresh_launch()

func _add_role(index: int) -> void:
    var role: Array = ROLES[index]
    var card := _button("", false)
    card.name = role[0]
    card.tooltip_text = "%s — %s" % [role[0], role[1]]
    card.toggle_mode = true
    card.button_group = _role_group
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.size_flags_vertical = Control.SIZE_EXPAND_FILL
    card.add_theme_stylebox_override("pressed", _surface(Color("#11405a"), CYAN, 2))
    card.add_theme_stylebox_override("hover_pressed", _surface(Color("#174e68"), CYAN, 2))
    card.pressed.connect(_select_role.bind(index))
    _role_cards.append(card)
    _grid.add_child(card)

    var margin := MarginContainer.new()
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 10)
    card.add_child(margin)
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.minimum_size_changed.connect(func(): card.custom_minimum_size = margin.get_combined_minimum_size())

    var body := _stack(margin, 4)
    body.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var badge := Control.new()
    badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
    badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    body.add_child(badge)
    _badge_views.append(badge)

    var icon := TextureRect.new()
    var texture := AtlasTexture.new()
    texture.atlas = BADGES
    texture.region = Rect2(48 + 518 * index, 95, 518, 590)
    texture.filter_clip = true
    icon.texture = texture
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    badge.add_child(icon)
    icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var nameplate := Label.new()
    nameplate.text = str(role[0]).to_upper()
    nameplate.mouse_filter = Control.MOUSE_FILTER_IGNORE
    nameplate.add_theme_color_override("font_color", INK)
    _role_nameplates.append(nameplate)
    nameplate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    nameplate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    badge.add_child(nameplate)
    nameplate.anchor_right = 1.0
    nameplate.anchor_top = 0.745
    nameplate.anchor_bottom = 0.845

    var skill := _label(role[1], 20, CYAN)
    skill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    body.add_child(skill)
    var details := _label(role[2], 14, MUTED)
    details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    body.add_child(details)

func _option(caption: String) -> OptionButton:
    var field := _stack(_configuration, 5)
    field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    field.add_child(_label(caption, 21, CYAN))
    var option := OptionButton.new()
    _style_button(option, false)
    field.add_child(option)
    return option

func _update_ai_choices() -> void:
    var previous := maxi(0, _ai.selected)
    var total := _players.selected + 1
    _ai.clear()
    for count in total:
        _ai.add_item(str(count))
    _ai.select(mini(previous, total - 1))
    _ai.disabled = total == 1

func _refresh_launch() -> void:
    _launch_button.disabled = _callsign.text.strip_edges().is_empty() or _selected_role < 0
    _launch_button.tooltip_text = "Enter a call sign and choose a specialist role." if _launch_button.disabled else ""

func _launch() -> void:
    if _launch_button.disabled:
        return
    var callsign := _callsign.text.strip_edges()
    var role: String = ROLES[_selected_role][0]
    var total := _players.selected + 1
    var ai := _ai.selected
    var difficulty := _difficulty.get_item_text(_difficulty.selected)
    if total - ai > 1:
        LobbyClient.mission_to_host = {
            "callsign": callsign,
            "specialist": role,
            "difficulty": difficulty,
            "total_players": total,
            "ai_players": ai,
        }
        get_tree().change_scene_to_file("res://scenes/MissionLobby.tscn")
        return
    if not GameState.store_mission(callsign, difficulty, total, role, ai):
        _error.show()
        _scroll.ensure_control_visible.call_deferred(_error)
        return

    get_tree().change_scene_to_file("res://scenes/MissionBoard.tscn")

func _go_back() -> void:
    get_tree().change_scene_to_file(MAIN_MENU)

func _unhandled_key_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        _go_back()
        get_viewport().set_input_as_handled()

func _stack(parent: Node, spacing: int) -> VBoxContainer:
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation", spacing)
    parent.add_child(stack)
    return stack

func _label(value: String, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _font_sizes[label] = font_size
    label.add_theme_color_override("font_color", color)
    return label

func _button(caption: String, primary: bool) -> Button:
    var button := Button.new()
    button.text = caption
    _style_button(button, primary)
    return button

func _style_button(button: Button, primary: bool) -> void:
    button.custom_minimum_size.y = 46.0
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
    _font_sizes[button] = 21
    button.add_theme_color_override("font_color", INK)
    button.add_theme_color_override("font_disabled_color", MUTED)
    button.add_theme_stylebox_override("normal", _surface(Color("#115476") if primary else Color("#0a2135"), CYAN if primary else Color("#33738a"), 1))
    button.add_theme_stylebox_override("hover", _surface(Color("#18506b"), CYAN, 2))
    button.add_theme_stylebox_override("pressed", _surface(Color("#216383"), CYAN, 2))
    button.add_theme_stylebox_override("disabled", _surface(Color("#142838"), Color("#385466"), 1))
    button.add_theme_stylebox_override("focus", _surface(Color.TRANSPARENT, Color.WHITE, 2))

func _surface(fill: Color, border: Color, width: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(width)
    style.set_corner_radius_all(8)
    style.content_margin_left = 12.0
    style.content_margin_right = 12.0
    return style
