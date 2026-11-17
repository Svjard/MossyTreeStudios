extends Control

const CARD = preload("res://scripts/board_card.gd")
const CARD_PILE_PREVIEW = preload("res://scripts/card_pile_preview.gd")
const TURN = preload("res://scripts/mission_turn.gd")
const TURN_CONTROLS = preload("res://scripts/turn_controls.gd")
const SETUP = preload("res://scripts/mission_setup.gd")
const MENU_BUTTON = preload("res://scripts/menu_button.gd")
const STARFIELD = preload("res://scenes/Starfield.tscn")
const MAIN_MENU = "res://scenes/MainMenu.tscn"
const GOLD = Color("#edbd70")
const INK = Color("#e3eef5")

var _board: Dictionary
var _crew: Array
var _hand: Array
var _page: ScrollContainer
var _hand_card: Control
var _hand_position: Label
var _hand_index := 0
var _layout_size := Vector2.ZERO
var _swipe_start := Vector2.ZERO
var _hand_press := -1
var _hand_dragged := false
var _hand_views: Array[Control] = []
var _hand_clip: Control
var _hand_selection: Array[int] = []
var _lineup: Label
var _turn_controls: VBoxContainer

func _ready() -> void:
    _board = GameState.active_board
    if _board.is_empty():
        get_tree().change_scene_to_file.call_deferred(MAIN_MENU)
        return
    if not _board.has("viewer_seat"):
        TURN.initialize(_board)
    _crew = _board["crew"]
    _hand = _crew[int(_board.get("viewer_seat", 0))]["hand"]
    add_child(STARFIELD.instantiate())
    resized.connect(_layout)
    _layout()

func _layout() -> void:
    if _layout_size == size or size.x < 1.0 or size.y < 1.0:
        return
    _layout_size = size
    var scroll_y := 0
    if _page != null:
        scroll_y = _page.scroll_vertical
        remove_child(_page)
        _page.queue_free()
    _hand_card = null
    _hand_press = -1
    _hand_views.clear()
    _hand_clip = null
    _lineup = null
    _turn_controls = null

    var portrait := size.y > size.x
    var phone_portrait := portrait and size.x < 600.0
    var margin := 10.0 if size.y < 450.0 else (12.0 if size.x < 950.0 else 20.0)
    _page = ScrollContainer.new()
    _page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    add_child(_page)
    _page.position = Vector2(margin, margin)
    _page.size = size - Vector2.ONE * margin * 2.0
    var content := _stack(_page, 10)
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL

    var header := _row(content, 8)
    var title := _label(header, "LAST HEGEMON", 20, GOLD)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var menu := MENU_BUTTON.create("Main Menu", false)
    menu.add_theme_font_size_override("font_size", 14)
    menu.custom_minimum_size.y = 38
    menu.pressed.connect(_return_to_menu)
    header.add_child(menu)

    if phone_portrait:
        _build_target(content, minf(228.0, (size.x - 56.0) * 0.6))
        _build_decks(content, 0.0, true)
        _build_swipe_hand(content)
        _build_turn(content)
        _build_crew(content, 0.0)
    else:
        var table := _row(content, 10)
        var rail_width := clampf(size.x * 0.17, 122.0, 220.0)
        if not portrait:
            _build_decks(table, rail_width)
        var target_height := clampf(size.y * 0.49, 100.0, 435.0) if size.y >= 650.0 else size.y * 0.36
        _build_target(table, target_height)
        if portrait:
            var sidebar := _stack(table, 10)
            _build_decks(sidebar, rail_width)
            _build_crew(sidebar, rail_width)
        else:
            _build_crew(table, rail_width)
        _build_hand_rail(content, clampf(size.y * 0.14, 56.0, 112.0))
        _build_turn(content)
    _page.set_deferred("scroll_vertical", scroll_y)

func _build_turn(parent: Control) -> void:
    if not _board.has("turn"):
        return
    var panel := _panel(parent)
    var controls := TURN_CONTROLS.new()
    controls.board = _board
    controls.hand_selection = _hand_selection
    controls.acted.connect(_turn_changed, CONNECT_DEFERRED)
    panel.add_child(controls)
    _turn_controls = controls

func _turn_changed() -> void:
    _hand_selection.clear()
    if not GameState.save_active_board():
        push_warning("Could not save the latest turn.")
    _layout_size = Vector2.ZERO
    _layout()
    if _board["turn"]["phase"] in ["repair", "tag_repair", "command", "won", "lost"]:
        _page.ensure_control_visible.call_deferred(_turn_controls)

func _build_target(parent: Control, height: float) -> void:
    var panel := _panel(parent)
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var stack := _stack(panel, 6)
    var enemy: Dictionary = _board["current_ship"]
    if enemy.is_empty():
        _label(stack, "ARMADA DEFEATED", 15, GOLD)
        return
    _label(stack, "CURRENT ENEMY  ·  " + SETUP.ship_name(str(enemy["rank"])).to_upper(), 13, GOLD)
    _add_card(stack, enemy, Vector2(0, height))
    if _board.has("turn"):
        var turn: Dictionary = _board["turn"]
        _label(stack, "Hull %d / %d  ·  Attack %d  ·  Shields %d" % [
            TURN.hull(_board) - int(turn["damage"]), TURN.hull(_board), TURN.attack(_board), turn["shields"],
        ], 14, INK)
        var line: Array = turn["line"] + turn["tags"]
        var battle := MENU_BUTTON.create("Battle Line · %d damage" % turn["damage"], false)
        battle.add_theme_font_size_override("font_size", 13)
        battle.custom_minimum_size.y = 34
        battle.pressed.connect(_show_battle_line.bind(line, str(enemy["suit"])))
        stack.add_child(battle)
        if not line.is_empty():
            var rail := ScrollContainer.new()
            rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
            rail.custom_minimum_size.y = 43.0
            stack.add_child(rail)
            var played := _row(rail, 5)
            for card in line:
                var face := _add_card(played, card, Vector2(54, 36))
                face.face_down = card["rank"] == "A" and card["suit"] == enemy["suit"]
    else:
        _label(stack, "Starting player  ·  " + _starting_player(), 14, INK)

func _build_decks(parent: Control, rail_width: float, compact := false) -> void:
    var panel := _panel(parent)
    panel.custom_minimum_size.x = rail_width
    var stack := _stack(panel, 6)
    _label(stack, "SENSOR RANGE", 13, GOLD)
    var deck_row: Control = _row(stack, 12) if compact else stack
    if not _board["sensor_ship"].is_empty():
        _add_card(deck_row, _board["sensor_ship"], Vector2(94, 60) if compact else Vector2(0, 56 if size.y < 450.0 else 82))
    else:
        _label(deck_row, "No next ship", 13, INK)
    var counts := GridContainer.new()
    counts.columns = 3
    counts.add_theme_constant_override("h_separation", 6)
    counts.add_theme_constant_override("v_separation", 3)
    deck_row.add_child(counts)
    for key in ["armada", "supply", "reserve"]:
        var count := _pile_count(key)
        if key == "reserve" and count == 0:
            continue
        var back := CARD.new()
        back.face_down = true
        back.modulate.a = 0.0 if count == 0 else 1.0
        back.custom_minimum_size = Vector2(28, 17)
        counts.add_child(back)
        _label(counts, key.capitalize(), 13, INK)
        var amount := _label(counts, "(%d)" % count, 13, INK)
        amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    var scrap := MENU_BUTTON.create("Scrap (%d)" % _board["scrap"].size(), false)
    scrap.add_theme_font_size_override("font_size", 13)
    scrap.custom_minimum_size.y = 38
    scrap.pressed.connect(_show_scrap)
    if compact:
        scrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        deck_row.add_child(scrap)
    else:
        stack.add_child(scrap)

func _pile_count(key: String) -> int:
    return int(_board.get(key + "_count", _board.get(key, []).size()))

func _build_crew(parent: Control, width: float) -> void:
    if _crew.size() == 1:
        return
    var panel := _panel(parent)
    panel.custom_minimum_size.x = width
    var stack := _stack(panel, 5)
    _label(stack, "CREW  ·  CLOCKWISE", 13, GOLD)
    for seat in _crew.size():
        var member: Dictionary = _crew[seat]
        var label := _label(stack, "%s · %s · %d cards" % [
            member["callsign"], member["role"], member.get("hand_count", member.get("hand", []).size()),
        ], 13, INK)
        label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    if _board.has("viewer_seat"):
        var leave := MENU_BUTTON.create("Leave Mission", false)
        leave.add_theme_font_size_override("font_size", 13)
        leave.custom_minimum_size.y = 38
        stack.add_child(leave)
        var error_label := _label(stack, "", 13, INK)
        error_label.hide()
        error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        leave.pressed.connect(_leave_online_mission.bind(leave, error_label))

func _leave_online_mission(button: Button, error_label: Label) -> void:
    button.disabled = true
    var response := await LobbyClient.matchmaking("leave")
    if response.has("error"):
        if is_instance_valid(button):
            button.disabled = false
            error_label.text = str(response["error"])
            error_label.show()
        return
    _return_to_menu()

func _build_swipe_hand(parent: Control) -> void:
    var panel := _panel(parent)
    var stack := _stack(panel, 5)
    if _hand.is_empty():
        _label(stack, "YOUR HAND  ·  EMPTY", 13, GOLD)
        return
    _hand_index = mini(_hand_index, _hand.size() - 1)
    _label(stack, "YOUR HAND  ·  SWIPE TO BROWSE", 13, GOLD)
    _hand_card = _add_card(stack, _hand[_hand_index], Vector2(0, minf(140.0, (size.x - 56.0) * 0.6)))
    _hand_card.hand_card = true
    _hand_views.append(_hand_card)
    var navigation := _row(stack, 8)
    var previous := MENU_BUTTON.create("‹", false)
    previous.tooltip_text = "Previous card"
    previous.custom_minimum_size = Vector2(44, 38)
    previous.pressed.connect(_browse_hand.bind(-1))
    navigation.add_child(previous)
    _hand_position = _label(navigation, "", 14, INK)
    _hand_position.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hand_position.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _hand_position.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var next := MENU_BUTTON.create("›", false)
    next.tooltip_text = "Next card"
    next.custom_minimum_size = Vector2(44, 38)
    next.pressed.connect(_browse_hand.bind(1))
    navigation.add_child(next)
    _build_lineup(stack)
    _browse_hand(0)

func _build_hand_rail(parent: Control, height: float) -> void:
    var panel := _panel(parent)
    var stack := _stack(panel, 5)
    _label(stack, "YOUR HAND  ·  %d CARDS" % _hand.size(), 13, GOLD)
    if _hand.is_empty():
        return
    var rail := ScrollContainer.new()
    var available_width := maxf(1.0, _page.size.x - 32.0 - 8.0 * (_hand.size() - 1))
    var aspect := CARD.CARD_SIZE.aspect()
    var card_width := minf(height * aspect, maxf(92.0, floorf(available_width / _hand.size())))
    var card_height := card_width / aspect
    rail.custom_minimum_size.y = card_height + 8.0
    rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    stack.add_child(rail)
    var row := _row(rail, 8)
    _hand_clip = rail
    for card in _hand:
        var view := _add_card(row, card, Vector2(card_width, card_height))
        view.hand_card = true
        _hand_views.append(view)
    _build_lineup(stack)
    _refresh_selection()

func _browse_hand(step: int) -> void:
    _hand_index = posmod(_hand_index + step, _hand.size())
    _hand_card.card = _hand[_hand_index]
    _hand_position.text = "%d / %d" % [_hand_index + 1, _hand.size()]
    _refresh_selection()

func _build_lineup(parent: Control) -> void:
    if not _can_select_hand():
        return
    _lineup = _label(parent, "", 16, GOLD)
    _lineup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _lineup.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _refresh_selection(animate := false) -> void:
    for index in _hand_views.size():
        var hand_index := _hand_index if _hand_card != null else index
        _hand_views[index].update_selection(_hand_selection.has(hand_index), animate)
    if _lineup != null:
        var ranks := PackedStringArray()
        for index in _hand_selection:
            var card: Dictionary = _hand[index]
            ranks.append("%s%s" % [card["rank"], card["suit"]])
        _lineup.text = "Tap cards to select" if ranks.is_empty() else " × ".join(ranks)

func _can_select_hand() -> bool:
    var turn: Dictionary = _board.get("turn", {})
    return turn.get("seat") == 0 and turn.get("phase") in ["deploy", "counterstrike"]

func _toggle_hand_card(index: int) -> void:
    if not _can_select_hand():
        return
    if _hand_selection.has(index):
        _hand_selection.erase(index)
    else:
        if _board["turn"]["phase"] == "counterstrike":
            _hand_selection.clear()
        else:
            var cards: Array = _hand_selection.map(func(selected): return _hand[selected])
            cards.append(_hand[index])
            var reason := TURN.attack_error(cards)
            if not reason.is_empty():
                _turn_controls.refresh_hand_actions(reason)
                return
        _hand_selection.append(index)
    _refresh_selection(true)
    if _turn_controls != null:
        _turn_controls.refresh_hand_actions()

func _hand_view_at(position: Vector2) -> int:
    if _page == null or not _page.get_global_rect().has_point(position):
        return -1
    if _hand_clip != null and not _hand_clip.get_global_rect().has_point(position):
        return -1
    for index in _hand_views.size():
        if _hand_views[index].get_global_rect().has_point(position):
            return index
    return -1

func _input(event: InputEvent) -> void:
    if _hand_views.is_empty():
        return
    if event is InputEventMouseMotion and _hand_press >= 0:
        if event.position.distance_to(_swipe_start) >= 12.0:
            _hand_dragged = true
    if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
        return
    if event.pressed:
        _hand_press = _hand_view_at(event.position)
        _swipe_start = event.position
        _hand_dragged = false
    elif _hand_press >= 0:
        var pressed_view := _hand_press
        _hand_press = -1
        var motion: Vector2 = event.position - _swipe_start
        if _hand_card != null and absf(motion.x) >= 28.0 and absf(motion.x) > absf(motion.y) * 1.25:
            _browse_hand(-1 if motion.x > 0.0 else 1)
        elif not _hand_dragged and motion.length() < 12.0 and _hand_view_at(event.position) == pressed_view:
            _toggle_hand_card(_hand_index if _hand_card != null else pressed_view)

func _add_card(parent: Control, data: Dictionary, extent: Vector2) -> Control:
    var card := CARD.new()
    card.card = data
    card.custom_minimum_size = extent
    parent.add_child(card)
    return card

func _show_battle_line(cards: Array, enemy_suit: String) -> void:
    _show_pile("Battle Line", cards, "No cards played against this ship yet.", enemy_suit)

func _show_scrap() -> void:
    _show_pile("Scrap", _board["scrap"], "The Scrap pile is empty.")

func _show_pile(title: String, cards: Array, empty_message: String, enemy_suit := "") -> void:
    var dialog := CARD_PILE_PREVIEW.new()
    dialog.title = title
    dialog.cards = cards
    dialog.empty_message = empty_message
    dialog.enemy_suit = enemy_suit
    dialog.preview_width = clampf(size.x - 64.0, 160.0, 440.0)
    add_child(dialog)
    dialog.popup_centered()

func _starting_player() -> String:
    return str(_crew[int(_board["starting_seat"])]["callsign"])

func _return_to_menu() -> void:
    get_tree().change_scene_to_file(MAIN_MENU)

func _unhandled_key_input(event: InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):
        get_viewport().set_input_as_handled()
        _return_to_menu()

func _panel(parent: Control) -> PanelContainer:
    var panel := PanelContainer.new()
    var style := StyleBoxFlat.new()
    style.bg_color = Color("#10293b")
    style.border_color = Color("#406478")
    style.set_border_width_all(1)
    style.set_corner_radius_all(8)
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        style.set_content_margin(side, 10)
    panel.add_theme_stylebox_override("panel", style)
    parent.add_child(panel)
    return panel

func _label(parent: Control, value: String, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(label)
    return label

func _stack(parent: Control, separation: int) -> VBoxContainer:
    var stack := VBoxContainer.new()
    stack.add_theme_constant_override("separation", separation)
    parent.add_child(stack)
    return stack

func _row(parent: Control, separation: int) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", separation)
    parent.add_child(row)
    return row
