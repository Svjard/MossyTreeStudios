extends VBoxContainer

signal acted
signal help_requested

const TURN = preload("res://scripts/mission_turn.gd")
const MENU_BUTTON = preload("res://scripts/menu_button.gd")

var board: Dictionary
var hand_selection: Array[int]
var _selected: ItemList
var _choices: Array[Button] = []
var _warning: Label
var _guide: Label
var _deploy_action: Button
var _alpha_action: Button
var _scrap_action: Button
var _confirm_pile: Button
var _move_up: Button
var _pick_min := 0
var _pick_max := 0
var _resolved := false
var _navigator_order: Array = []

func _ready() -> void:
    add_theme_constant_override("separation", 6)
    var turn: Dictionary = board["turn"]
    var seat := int(turn["seat"])
    var phase: String = turn["phase"]
    var hand: Array = board["crew"][0]["hand"]
    _build_player_header()
    if not str(turn["message"]).is_empty():
        _text(turn["message"])
    match phase:
        "won":
            _text("Victory · %d Perfect Captures" % turn["captures"])
            return
        "lost":
            _text("Mission lost")
            return
    if seat != 0:
        _build_reactions(hand)
        if has_reaction():
            _text("%s is taking a Counterstrike. You can help now or let them resolve it." % board["crew"][seat]["callsign"])
            _button("Continue AI turn", _run_ai)
        else:
            get_tree().create_timer(0.55).timeout.connect(_run_ai)
        return
    match phase:
        "deploy":
            _text("Step 1 of 4 · Deploy or Hold Fire")
            _guide = _text("")
            _build_deploy_actions(hand)
            refresh_hand_actions()
            _build_start_abilities()
        "repair", "tag_repair":
            var count := int(turn["repair_count"])
            _text("Step 2 of 4 · Systems Online" if phase == "repair" else "Repair Tags")
            _text("Choose %d from Scrap to put on the bottom of Supply." % count)
            _items(board["scrap"])
            _confirm_pile = _button("Return to Supply", func(): _finish(TURN.repair(board, _indices())))
            _set_pile_limit(count, count)
        "counterstrike":
            _text("Step 4 of 4 · Counterstrike")
            _scrap_action = _button("Scrap Card(s)", _pay)
            refresh_hand_actions()
            _build_reactions(hand)
            if TURN.total_value(hand) < int(turn["remaining"]):
                _text("Your hand can't cover the remaining damage. Use an available ability or accept defeat.")
                _button("Accept defeat", _act.bind(TURN.fail_counterstrike))
        "command":
            _text("Pass the Command")
            _text("Choose who takes the next turn. You can choose yourself.")
            for index in board["crew"].size():
                _button(board["crew"][index]["callsign"], _command.bind(index))


func _build_player_header() -> void:
    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 8)
    header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    add_child(header)
    var current := Label.new()
    current.text = "Current Player: %s" % board["crew"][int(board["turn"]["seat"])]["callsign"]
    current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    current.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    current.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    header.add_child(current)
    var help := MENU_BUTTON.create("?", false)
    help.custom_minimum_size = Vector2(42, 38)
    help.add_theme_font_size_override("font_size", 22)
    help.tooltip_text = "Open the game rules cheat sheet"
    help.accessibility_name = "Open game rules cheat sheet"
    help.pressed.connect(func(): help_requested.emit())
    header.add_child(help)

func _build_deploy_actions(hand: Array) -> void:
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    add_child(actions)
    var deploy := _button("Deploy", _deploy.bind(false), actions)
    _deploy_action = deploy
    deploy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var parchment := StyleBoxFlat.new()
    parchment.bg_color = Color("#efd5a0")
    parchment.border_color = Color("#bd8c49")
    parchment.set_border_width_all(2)
    parchment.set_corner_radius_all(8)
    deploy.add_theme_stylebox_override("normal", parchment)
    var hover := parchment.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#ffe8b6")
    deploy.add_theme_stylebox_override("hover", hover)
    var pressed := parchment.duplicate() as StyleBoxFlat
    pressed.bg_color = Color("#d5ac6f")
    deploy.add_theme_stylebox_override("pressed", pressed)
    for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
        deploy.add_theme_color_override(state, Color("#251b12"))

    var hold := _button("Hold Fire", _act.bind(TURN.hold), actions)
    hold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    hold.disabled = not TURN.can_hold(board)
    if hold.disabled:
        _text("You can't Hold Fire twice in a row." if board["crew"].size() == 1 else "Every other crew member held fire on their last turn. Deploy a card.")
    else:
        _text("Hold Fire skips your attack. The enemy still fires back.")
    if not hand.is_empty() and TURN.can_use_role(board, 0, "Gunner"):
        _alpha_action = _button("Deploy with Alpha Strike +5", _deploy.bind(true))

func refresh_hand_actions(reason := "") -> void:
    if not is_instance_valid(_guide) and not is_instance_valid(_scrap_action):
        return
    clear_warning()
    var hand := TURN.current_hand(board)
    var cards: Array = hand_selection.map(func(index): return hand[index])
    if is_instance_valid(_deploy_action):
        var legal := TURN.legal_attack(cards)
        _deploy_action.disabled = not legal
        if is_instance_valid(_alpha_action):
            _alpha_action.disabled = not legal or cards[0]["rank"] == "EMP"
        if not reason.is_empty():
            _guide.text = reason
        elif hand.is_empty():
            _guide.text = "Your hand is empty. Hold Fire or use an available ability."
        elif cards.is_empty():
            _guide.text = "Tap a card in your hand. Play one card, link a Drone with one other card, or play matching numbers totaling 10 or less. Play an EMP alone."
        else:
            _guide.text = _deployment_preview(cards)
    elif is_instance_valid(_scrap_action):
        var remaining := int(board["turn"]["remaining"])
        _scrap_action.disabled = cards.is_empty() or TURN.total_value(cards) < remaining

func _deployment_preview(cards: Array) -> String:
    if not TURN.legal_attack(cards):
        return TURN.attack_error(cards)
    if cards[0]["rank"] == "EMP":
        return "Ready to deploy. This EMP disables the enemy's immunity and trait."
    var systems := PackedStringArray()
    for card in cards:
        var suit: String = card["suit"]
        var system := str({"♥": "Repair", "♦": "Scan", "♣": "Overcharge", "♠": "Shields"}.get(suit, ""))
        if (board["turn"]["disrupted"] or suit != board["current_ship"]["suit"]) and system not in systems:
            systems.append(system)
    var value := TURN.total_value(cards)
    if systems.is_empty():
        return "Ready to deploy · %d attack value. Enemy immunity blocks the suit system." % value
    return "Ready to deploy · %d attack value. Systems: %s." % [value, ", ".join(systems)]

func _build_start_abilities() -> void:
    if not board["reserve"].is_empty():
        _button("Reserve EMP · Reboot", _act.bind(TURN.reboot))
    if TURN.can_use_role(board, 0, "Engineer") and not board["scrap"].is_empty() and TURN.current_hand(board).size() < int(board["hand_limit"]):
        _button("Salvage Run", _choose_salvage)
    if TURN.can_use_role(board, 0, "Navigator") and not board["supply"].is_empty():
        _button("Plot Course", _choose_supply_order)

func _build_reactions(hand: Array) -> void:
    var turn: Dictionary = board["turn"]
    if turn["phase"] != "counterstrike":
        return
    if TURN.can_use_role(board, 0, "Pilot"):
        _button("Evasive Maneuvers −5", func(): _finish(TURN.evade(board, 0)))
    if turn["paid"]:
        return
    for index in hand.size():
        if hand[index]["rank"] == "EMP":
            _button("Emergency Pulse", _pulse.bind(index, false))
            break
    if not board["reserve"].is_empty():
        _button("Reserve EMP · Emergency Pulse", _pulse.bind(0, true))
        _button("Reserve EMP · Reboot", _act.bind(TURN.reboot))

func has_reaction() -> bool:
    var turn: Dictionary = board["turn"]
    if turn["phase"] != "counterstrike":
        return false
    return TURN.can_use_role(board, 0, "Pilot") or (not turn["paid"] and board["crew"][0]["hand"].any(
        func(card): return card["rank"] == "EMP"
    ))

func _choose_salvage() -> void:
    _clear()
    var limit := mini(2, int(board["hand_limit"]) - TURN.current_hand(board).size())
    _text("Salvage Run · Choose up to %d cards to take from Scrap." % mini(limit, board["scrap"].size()))
    _items(board["scrap"])
    _confirm_pile = _button("Take selected cards", func(): _finish(TURN.salvage(board, _indices())))
    _set_pile_limit(1, limit)
    _button("Back", acted.emit)

func _choose_supply_order() -> void:
    _navigator_order = range(mini(4, board["supply"].size()))
    _show_supply_order()

func _show_supply_order() -> void:
    _clear()
    _text("Plot Course · Top of Supply first")
    var cards: Array = _navigator_order.map(func(index): return board["supply"][index])
    _items(cards, false)
    _move_up = _button("Move selected card up", _move_supply_card)
    _move_up.disabled = true
    _selected.item_selected.connect(func(index: int): _move_up.disabled = index == 0)
    _button("Confirm order", func(): _finish(TURN.plot_course(board, _navigator_order)))
    _button("Back", acted.emit)

func _move_supply_card() -> void:
    var chosen := _indices()
    if not chosen.is_empty() and chosen[0] > 0:
        var index: int = chosen[0]
        var moved = _navigator_order.pop_at(index)
        _navigator_order.insert(index - 1, moved)
        _show_supply_order()
        _selected.select(index - 1)
        _move_up.disabled = index == 1

func _clear() -> void:
    _warning = null
    _guide = null
    _deploy_action = null
    _alpha_action = null
    _scrap_action = null
    _confirm_pile = null
    _move_up = null
    for child in get_children():
        remove_child(child)
        child.queue_free()
    _build_player_header()

func _items(cards: Array, multiple := true) -> void:
    _selected = null
    _choices.clear()
    if cards.is_empty():
        _text("No cards available.")
        return
    if multiple:
        var scroll := ScrollContainer.new()
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.custom_minimum_size.y = minf(140.0, ceilf(cards.size() / 3.0) * 40.0)
        add_child(scroll)
        var list := GridContainer.new()
        list.columns = 3
        list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        scroll.add_child(list)
        for card in cards:
            var choice := MENU_BUTTON.create(_card_name(card), false)
            choice.toggle_mode = true
            choice.add_theme_font_size_override("font_size", 14)
            choice.custom_minimum_size.y = 36.0
            choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            list.add_child(choice)
            _choices.append(choice)
            choice.toggled.connect(_refresh_pile_choices.unbind(1))
    else:
        _selected = ItemList.new()
        _selected.custom_minimum_size.y = clampf(cards.size() * 24.0 + 10.0, 42.0, 122.0)
        for card in cards:
            _selected.add_item(_card_name(card))
        add_child(_selected)
        _selected.select(0)

func _set_pile_limit(minimum: int, maximum: int) -> void:
    _pick_min = minimum
    _pick_max = maximum
    _refresh_pile_choices()

func _refresh_pile_choices() -> void:
    var count := _indices().size()
    _confirm_pile.disabled = count < _pick_min or count > _pick_max
    for choice in _choices:
        choice.disabled = not choice.button_pressed and count >= _pick_max

func _card_name(card: Dictionary) -> String:
    return "%s%s · %d" % [card["rank"], card["suit"], TURN.value(card)]

func _indices() -> Array:
    if _selected != null:
        return Array(_selected.get_selected_items())
    var indices: Array = []
    for index in _choices.size():
        if _choices[index].button_pressed:
            indices.append(index)
    return indices

func _pay() -> void:
    if not _scrap_action.disabled:
        _finish(TURN.pay_cards(board, hand_selection))

func _pulse(index: int, reserve: bool) -> void:
    _finish(TURN.pulse(board, 0, index, reserve))

func _command(seat: int) -> void:
    _finish(TURN.command(board, seat))

func _deploy(alpha: bool) -> void:
    var hand := TURN.current_hand(board)
    var cards: Array = hand_selection.map(func(index): return hand[index])
    var reason := TURN.attack_error(cards)
    if reason.is_empty() and alpha and cards[0]["rank"] == "EMP":
        reason = "Alpha Strike requires an attack card. Use Deploy for an EMP."
    if not reason.is_empty():
        _show_warning(reason)
        return
    _finish(TURN.deploy(board, hand_selection, alpha))

func _act(action: Callable) -> void:
    _finish(action.call(board))

func _finish(ok: bool) -> void:
    if ok:
        _resolved = true
        process_mode = Node.PROCESS_MODE_DISABLED
        acted.emit()
    else:
        _show_warning("That action is no longer available.")

func clear_warning() -> void:
    if _warning != null:
        _warning.hide()

func _show_warning(message: String) -> void:
    if _warning == null:
        _warning = _text(message)
    _warning.text = message
    _warning.hide()

func _text(value: String) -> Label:
    var label := Label.new()
    label.text = value
    label.visible = value.begins_with("Current Player:")
    label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    add_child(label)
    return label

func _button(caption: String, callback: Callable, parent: Control = null) -> Button:
    var button := MENU_BUTTON.create(caption, false)
    button.custom_minimum_size.y = 42.0
    button.add_theme_font_size_override("font_size", 15)
    button.pressed.connect(callback)
    var container := self if parent == null else parent
    container.add_child(button)
    return button

func _run_ai() -> void:
    if _resolved:
        return
    var turn: Dictionary = board["turn"]
    var hand := TURN.current_hand(board)
    var seat := int(turn["seat"])
    var phase: String = turn["phase"]
    match phase:
        "deploy":
            var room := mini(2, int(board["hand_limit"]) - hand.size())
            if room > 0 and not board["scrap"].is_empty() and TURN.can_use_role(board, seat, "Engineer"):
                TURN.salvage(board, range(mini(room, board["scrap"].size())))
            if hand.is_empty():
                _finish(TURN.hold(board))
                return
            var index := _ai_card(board, hand)
            var alpha: bool = hand[index]["rank"] != "EMP" and TURN.can_use_role(board, seat, "Gunner")
            _finish(TURN.deploy(board, [index], alpha))
        "repair", "tag_repair":
            _finish(TURN.repair(board, range(int(turn["repair_count"]))))
        "counterstrike":
            if TURN.total_value(hand) < int(turn["remaining"]):
                for pilot in board["crew"].size():
                    if pilot != 0 and TURN.can_use_role(board, pilot, "Pilot"):
                        _finish(TURN.evade(board, pilot))
                        return
                if not turn["paid"]:
                    for ally in range(1, board["crew"].size()):
                        var ally_hand: Array = board["crew"][ally]["hand"]
                        for index in ally_hand.size():
                            if ally_hand[index]["rank"] == "EMP":
                                _finish(TURN.pulse(board, ally, index))
                                return
                _finish(TURN.fail_counterstrike(board))
            else:
                var best := 0
                for index in range(1, hand.size()):
                    var current := TURN.value(hand[index])
                    var previous := TURN.value(hand[best])
                    var target := int(turn["remaining"])
                    if (previous < target and current > previous) or (current >= target and current < previous):
                        best = index
                _finish(TURN.pay(board, best))
        "command":
            _finish(TURN.command(board, 0))

func _ai_card(state: Dictionary, hand: Array) -> int:
    var best := 0
    var score := -1
    for index in hand.size():
        var card: Dictionary = hand[index]
        var candidate := TURN.value(card)
        if card["suit"] != state["current_ship"]["suit"] or state["turn"]["disrupted"]:
            if card["suit"] in ["♦", "♠"]:
                candidate *= 3
            elif card["suit"] == "♣":
                candidate *= 2
        if candidate > score:
            best = index
            score = candidate
    return best
