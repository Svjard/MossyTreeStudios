extends Control

const TUTORIAL = preload("res://scripts/tutorial.gd")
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
var _lineup_cards: HFlowContainer
var _turn_controls: VBoxContainer
var _tutorial_action: Button
var _tour_targets: Dictionary = {}
var _tour_overlay: Control
var _tour_caption: Control
var _tour_revision := 0
const BOARD_TOUR = [
    ["enemy", "enemy", "Enemy Panel", "This is the ship your crew is fighting. This panel shows its identity, remaining Hull, Attack, Shields and the Battle Line."],
    ["enemy", "current_enemy", "Current enemy", "The face-up card identifies your target. Jacks are Vanguards, Queens are Commanders, and Kings are Hegemons. Its suit also determines its immunity and faction trait."],
    ["enemy", "hull", "Hull", "Hull is the enemy's health. Here, 20 / 20 means 20 Hull remains out of 20. Reach that total with accumulated damage to defeat it; match it exactly for a Perfect Capture."],
    ["enemy", "attack", "Attack", "This enemy fires back for 10 damage if it survives your turn. You pay the remaining Counterstrike by scrapping cards from your hand."],
    ["enemy", "shields", "Shields", "Shields reduce the enemy's Counterstrike. Playing spades adds Shields. They stack across crew turns and reset when the enemy is defeated."],
    ["enemy", "battle", "Battle Line", "Cards deployed against this ship stay here. Their accumulated damage helps the whole crew defeat it. Tap this button to inspect the played cards."],
    ["decks", "decks", "Card Decks", "This section previews the next enemy and tracks your shared decks. The numbers in parentheses show how many cards remain."],
    ["decks", "sensor", "Sensor Range", "This face-up card is the next enemy. It becomes the current enemy when your crew defeats the ship above."],
    ["decks", "armada", "Armada", "These are the enemy cards still waiting beyond Sensor Range. The training setup has no additional hidden ships; a full mission begins with twelve enemies."],
    ["decks", "supply", "Supply", "Your shared draw deck. Scan draws from here, while Repair returns cards to its bottom. Keep the crew supplied without exceeding hand limits.\n\nSolo Reserve: in a full single-player mission, two EMPs are held outside Supply in Reserve. Spend one to cancel a Counterstrike with Emergency Pulse, or use Reboot to scrap your hand and draw a replacement up to your hand limit. Each reserved EMP is used once. Reserve is omitted from this training setup."],
    ["decks", "scrap", "Scrap", "Discarded cards go here. Anyone can inspect Scrap by tapping this button. Repair can recycle these cards into Supply."],
    ["hand", "hand", "Your hand", "These are your available cards. You use them both to attack and to survive Counterstrikes. Keeping cards for defense matters."],
    ["hand", "hand_card", "A card in your hand", "The rank gives its value: number cards use their number and Aces are worth 1. The suit activates a system when deployed. This 4♠ can attack for 4 and raise 4 Shields."],
    ["hand", "browse", "Browse your cards", "Swipe the card or use the arrows to browse. The counter shows your position in the hand. In the next lesson, you will tap a card to select it and press Deploy."],
]

func _is_board_tour() -> bool:
    return _board.has("tutorial") and int(_board["tutorial"]["step"]) == 1

func _tour_description(_parent: Control, group: String) -> void:
    var index := clampi(int(_board["tutorial"].get("tour", 0)), 0, BOARD_TOUR.size() - 1)
    var entry: Array = BOARD_TOUR[index]
    if entry[0] != group:
        return
    var panel := _panel(self)
    panel.hide()
    panel.mouse_filter = Control.MOUSE_FILTER_STOP
    _tour_caption = panel
    var style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
    style.bg_color = Color("#071522")
    style.border_color = Color("#38d9ff")
    style.set_border_width_all(2)
    style.shadow_color = Color(0.1, 0.65, 1.0, 0.22)
    style.shadow_size = 6
    panel.add_theme_stylebox_override("panel", style)
    var scroll := ScrollContainer.new()
    # Do not propagate the content's pre-wrap minimum width into the modal.
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.add_child(scroll)
    var stack := _stack(scroll, 12)
    stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var title_row := _row(stack, 8)
    var heading := _label(title_row, "%d/%d · Board Layout: %s" % [index + 1, BOARD_TOUR.size(), str(entry[2]).capitalize()], 17, Color("#70e7ff"))
    heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _restart_icon(title_row, 1)
    var description := _label(stack, str(entry[3]), 15, INK)
    description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var actions := _row(stack, 8)
    _tutorial_button(actions, "Previous", _tour_move.bind(-1))
    _tutorial_button(actions, "Next Step" if index == BOARD_TOUR.size() - 1 else "Next", _tour_move.bind(1))
    _skip_footer(panel)

func _tour_move(direction: int) -> void:
    var index := int(_board["tutorial"].get("tour", 0)) + direction
    if index < 0:
        _tutorial_checkpoint(0)
    elif index >= BOARD_TOUR.size():
        _tutorial_checkpoint(2)
    else:
        _board["tutorial"]["tour"] = index
        _layout_size = Vector2.ZERO
        _layout()

func _start_tour_highlight(revision: int) -> void:
    # Containers settle before measuring; the outline then follows scrolling.
    await get_tree().process_frame
    await get_tree().process_frame
    if not is_inside_tree() or not _is_board_tour() or revision != _tour_revision:
        return
    if is_instance_valid(_tour_overlay):
        remove_child(_tour_overlay)
        _tour_overlay.queue_free()
    var index := clampi(int(_board["tutorial"].get("tour", 0)), 0, BOARD_TOUR.size() - 1)
    var entry: Array = BOARD_TOUR[index]
    _tour_overlay = preload("res://scripts/tutorial_highlight.gd").new()
    _tour_overlay.target = _tour_targets[entry[1]]
    # Reserve a fixed bottom sheet and scroll the target into the upper window.
    var target: Control = _tour_targets[entry[1]]
    var modal_min := minf(290.0, size.y * 0.48)
    var focus_height := clampf(target.size.y + 30.0, 95.0, maxf(95.0, size.y - modal_min - 36.0))
    _page.size.y = focus_height
    _page.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    await get_tree().process_frame
    if not is_inside_tree() or revision != _tour_revision:
        return
    var top := target.global_position.y - _page.global_position.y + _page.scroll_vertical
    _page.scroll_vertical = maxi(0, int(top - 14.0))
    _tour_caption.position = Vector2(8, _page.position.y + focus_height + 8)
    _tour_caption.size = Vector2(size.x - 16, size.y - _tour_caption.position.y - 8)
    _tour_caption.show()
    # Draw in screen coordinates, outside the scroll clip, so the red stroke is whole.
    _tour_overlay.position = Vector2.ZERO
    _tour_overlay.size = size
    add_child(_tour_overlay)

func _build_tutorial(parent: Control) -> Label:
    var step := int(_board["tutorial"]["step"])
    if step == 1:
        _label(parent, "KNOW YOUR COMMAND DECK", 17, Color("#70e7ff"))
        return null
    var hull_intro := _is_hull_intro()
    var done := bool(_board["tutorial"]["done"]) or hull_intro
    var tutorial_panel := _panel(parent)
    var neon := StyleBoxFlat.new()
    neon.bg_color = Color("#071e30")
    neon.border_color = Color("#38d9ff")
    neon.set_border_width_all(2)
    neon.set_corner_radius_all(12)
    neon.shadow_color = Color(0.1, 0.7, 1.0, 0.24)
    neon.shadow_size = 8
    for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
        neon.set_content_margin(side, 18)
    tutorial_panel.add_theme_stylebox_override("panel", neon)
    var stack := _stack(tutorial_panel, 12)
    var title_row := _row(stack, 8)
    var heading := _label(title_row, "LEARN TO PLAY · %d / %d · %s" % [step + 1, TUTORIAL.LESSONS.size(), TUTORIAL.LESSONS[step][0]], 17, GOLD)
    heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _restart_icon(title_row, step)
    heading.add_theme_color_override("font_color", Color("#70e7ff"))
    heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var copy := str(TUTORIAL.LESSONS[step][1])
    if step == 7:
        copy = "After the systems step, we compare accumulated damage to the enemy's hull.\n\nThe Battle Line shows 15 damage already dealt. Hull shows 5 / 20: this enemy has 5 Hull left. Next, use a card to finish the attack." if hull_intro else "The crew has dealt 15 of this Vanguard's 20 Hull. Deploy 5♥ to reach exactly 20 for a Perfect Capture. Exact damage puts the ship on top of Supply; excess damage sends it to Scrap. Either defeats it and skips Counterstrike."
    var guide := _label(stack, copy, 15, INK)
    guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    var feedback: Label = null
    if done:
        feedback = _label(stack, "" if hull_intro else TUTORIAL.result(_board), 15, GOLD)
        feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        if step == TUTORIAL.FINISH:
            _tutorial_button(stack, "Start Solo Mission", func(): get_tree().change_scene_to_file("res://scenes/NewGame.tscn"))
            _tutorial_button(stack, "Back to Main Menu", _return_to_menu)
        elif hull_intro:
            _tutorial_button(stack, "Next", _begin_hull_practice)
        else:
            _tutorial_button(stack, "Next Step" if step == 6 else "Next", _tutorial_checkpoint.bind(step + 1))
    elif _board["turn"]["phase"] == "repair":
        _label(stack, "Systems Online · Choose both Scrap cards", 15, GOLD)
        if not _board["tutorial"].get("scrap_open", false):
            _label(stack, "Tap the highlighted Scrap button above to choose your cards.", 15, INK).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        else:
            var picked: Array = []
            var cards_row := _row(stack, 8)
            for index in _board["scrap"].size():
                var choice := _tutorial_button(cards_row, "", func(): pass)
                choice.custom_minimum_size = Vector2(0, 100)
                choice.toggle_mode = true
                var face := _add_card(choice, _board["scrap"][index], Vector2.ZERO)
                face.mouse_filter = Control.MOUSE_FILTER_IGNORE
                face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
                choice.toggled.connect(func(on: bool):
                    if on: picked.append(index)
                    else: picked.erase(index)
                    face.update_selection(on, false)
                    _tutorial_action.disabled = picked.size() != 2
                )
            _tutorial_action = _tutorial_button(stack, "Return to Supply", func(): _tutorial_act(picked))
            _tutorial_action.disabled = true
    else:
        _label(stack, ("Choose %s from your hand above" if step in [2, 4, 5, 6, 7, 8] else "Choose %s from your hand below ↓") % TUTORIAL.expected(_board), 15, GOLD)
    var navigation := _row(stack, 6)
    if step > 0:
        _tutorial_button(navigation, "Previous", _tutorial_checkpoint.bind(7 if step == 7 and not hull_intro else step - 1))
    if _tour_caption == null:
        _skip_footer(tutorial_panel)
    return feedback

func _skip_footer(panel: PanelContainer) -> void:
    var footer_style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
    footer_style.content_margin_bottom = 12
    footer_style.content_margin_right = 18
    panel.add_theme_stylebox_override("panel", footer_style)
    # Keep the exit outside scrolling text so it stays at the panel's lower edge.
    var body := panel.get_child(0) as Control
    panel.remove_child(body)
    var column := _stack(panel, 10)
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(body)
    var link := LinkButton.new()
    link.text = "Skip"
    link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
    link.size_flags_horizontal = Control.SIZE_SHRINK_END
    link.custom_minimum_size.y = 24
    link.add_theme_font_size_override("font_size", 14)
    link.add_theme_color_override("font_color", INK)
    link.pressed.connect(_return_to_menu)
    column.add_child(link)

func _restart_icon(parent: Control, _step: int) -> void:
    var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="M4 10a8 8 0 1 1 1 7M4 4v6h6" fill="none" stroke="#70e7ff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>'
    var image := Image.new()
    image.load_svg_from_string(svg)
    var button := MENU_BUTTON.create("", false)
    button.icon = ImageTexture.create_from_image(image)
    button.custom_minimum_size = Vector2(44, 44)
    button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    button.accessibility_name = "Restart Tutorial"
    button.pressed.connect(_tutorial_checkpoint.bind(0))
    parent.add_child(button)

func _tutorial_button(parent: Control, caption: String, callback: Callable) -> Button:
    var button := MENU_BUTTON.create(caption, caption in ["Next", "Next Step", "Deploy", "Start Solo Mission"])
    button.add_theme_font_size_override("font_size", 14)
    button.custom_minimum_size.y = 44
    button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    button.pressed.connect(callback)
    parent.add_child(button)
    return button

func _tutorial_checkpoint(step: int) -> void:
    _board = TUTORIAL.build(step)
    GameState.active_board = _board
    _crew = _board["crew"]
    _hand = _crew[0]["hand"]
    _hand_index = 0
    _hand_selection.clear()
    _layout_size = Vector2.ZERO
    _layout()
    if step != 1:
        _page.set_deferred("scroll_vertical", 0)

func _tutorial_act(selection: Array) -> void:
    if TUTORIAL.act(_board, selection):
        _turn_changed()
        _page.set_deferred("scroll_vertical", 0)

func _is_hull_intro() -> bool:
    return _board.has("tutorial") and int(_board["tutorial"]["step"]) == 7 and not _board["tutorial"].get("hull_practice", false)

func _begin_hull_practice() -> void:
    _board["tutorial"]["hull_practice"] = true
    _layout_size = Vector2.ZERO
    _layout()

func _is_hand_lesson() -> bool:
    return _board.has("tutorial") and int(_board["tutorial"]["step"]) in [2, 4, 5] and not _board["tutorial"]["done"]

func _position_deploy_lesson(revision: int, lesson_scroll: ScrollContainer, feedback: Label) -> void:
    await get_tree().process_frame
    await get_tree().process_frame
    if not is_inside_tree() or revision != _tour_revision or not _board.has("tutorial") or int(_board["tutorial"]["step"]) not in [2, 4, 5, 6, 7, 8, 9]:
        return
    var completed := bool(_board["tutorial"]["done"])
    var scan := int(_board["tutorial"]["step"]) == 4
    var repair := int(_board["tutorial"]["step"]) == 5
    var overcharge := int(_board["tutorial"]["step"]) == 6
    var hull_intro := _is_hull_intro()
    var capture := int(_board["tutorial"]["step"]) == 7 and completed
    var paid := int(_board["tutorial"]["step"]) == 8 and completed
    var focus_key := ("scan_area" if scan else "enemy") if completed else "hand"
    if int(_board["tutorial"]["step"]) not in [2, 4, 6]:
        focus_key = "decks" if repair and (completed or _board["turn"]["phase"] == "repair") else "hand"
    if hull_intro:
        focus_key = "enemy"
    elif capture:
        focus_key = "capture_area"
    elif paid:
        focus_key = "scan_area"
    var focus_panel: Control = _tour_targets[focus_key]
    var focus_height := minf(focus_panel.size.y + 30.0, size.y * (0.60 if scan or capture or paid else 0.52))
    _page.size.y = focus_height
    _page.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    await get_tree().process_frame
    if not is_inside_tree() or revision != _tour_revision:
        return
    _page.scroll_vertical = maxi(0, int(focus_panel.global_position.y - _page.global_position.y + _page.scroll_vertical - 14))
    _tour_caption.position = Vector2(8, _page.position.y + focus_height + 8)
    _tour_caption.size = Vector2(size.x - 16, size.y - _tour_caption.position.y - 8)
    _tour_caption.show()
    if int(_board["tutorial"]["step"]) not in [2, 4, 5, 6, 7, 8] and (completed or TUTORIAL.expected(_board).is_empty()):
        return
    if repair and _board["turn"]["phase"] == "repair" and _board["tutorial"].get("scrap_open", false):
        return
    _tour_overlay = preload("res://scripts/tutorial_highlight.gd").new()
    if paid:
        _tour_overlay.target = _tour_targets["scrap_count"]
    elif capture:
        _tour_overlay.target = _tour_targets["current_enemy"]
    elif hull_intro:
        _tour_overlay.target = _tour_targets["battle"]
    elif repair:
        _tour_overlay.target = _tour_targets["supply_count" if completed else ("scrap" if _board["turn"]["phase"] == "repair" else "hand_card")]
    elif scan:
        _tour_overlay.target = _tour_targets["supply_count" if completed else "hand_card"]
    else:
        _tour_overlay.target = _tour_targets["hand_card"] if int(_board["tutorial"]["step"]) == 7 else (_tour_targets["hull"] if completed else focus_panel)
    _tour_overlay.size = size
    add_child(_tour_overlay)
    if int(_board["tutorial"]["step"]) == 2 and feedback != null:
        await get_tree().process_frame
        if not is_inside_tree() or revision != _tour_revision:
            return
        var feedback_top := feedback.global_position.y - lesson_scroll.global_position.y
        lesson_scroll.scroll_vertical = int(lesson_scroll.scroll_vertical + feedback_top - 12.0)
    if repair and _board["turn"]["phase"] == "repair":
        return
    if completed and not scan and not overcharge and not capture:
        return  # Keep Hull circled while the player reads the result.
    # Brief orientation cue, then leave the actual hand clear for interaction.
    await get_tree().create_timer(2.8).timeout
    if not is_inside_tree() or revision != _tour_revision or not is_instance_valid(_tour_overlay):
        return
    if capture:
        for target_key in ["sensor", "supply_count"]:
            _tour_overlay.target = _tour_targets[target_key]
            _tour_overlay.elapsed = 0.0
            await get_tree().create_timer(2.8).timeout
            if not is_inside_tree() or revision != _tour_revision or not is_instance_valid(_tour_overlay):
                return
    if hull_intro or ((scan or overcharge) and completed):
        _tour_overlay.target = _tour_targets["hull" if hull_intro else ("battle" if overcharge else "hand_count")]
        _tour_overlay.elapsed = 0.0
        await get_tree().create_timer(2.8).timeout
        if not is_inside_tree() or revision != _tour_revision or not is_instance_valid(_tour_overlay):
            return
    _tour_overlay.queue_free()

func _ready() -> void:
    _board = GameState.active_board
    GameState.set_menu_music_enabled(_board.has("tutorial"))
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
    _tour_revision += 1
    _tour_targets.clear()
    if is_instance_valid(_tour_overlay):
        _tour_overlay.queue_free()
    if is_instance_valid(_tour_caption):
        remove_child(_tour_caption)
        _tour_caption.queue_free()
    _tour_caption = null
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
    _lineup_cards = null
    _turn_controls = null

    var portrait := size.y > size.x
    var phone_portrait := portrait and size.x < 600.0
    var margin := 10.0 if size.y < 450.0 else (12.0 if size.x < 950.0 else 20.0)
    _page = ScrollContainer.new()
    _page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    if _board.has("tutorial") and int(_board["tutorial"]["step"]) not in [0, 3]:
        # The board is positioned by the lesson, never by wheel/touch dragging.
        # Child buttons and hand swipe handling remain interactive.
        _page.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _page.mouse_force_pass_scroll_events = false
        _page.scroll_deadzone = 1000000
        _page.get_v_scroll_bar().mouse_filter = Control.MOUSE_FILTER_IGNORE
        _page.get_v_scroll_bar().focus_mode = Control.FOCUS_NONE
        _page.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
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

    if _board.has("tutorial") and int(_board["tutorial"]["step"]) in [2, 4, 5, 6, 7, 8, 9]:
        if int(_board["tutorial"]["step"]) == 7 and _board["tutorial"]["done"]:
            var capture_area: Control = _row(content, 8) if size.y < 500.0 else _stack(content, 8)
            _tour_targets["capture_area"] = capture_area
            _build_target(capture_area, minf(120.0, size.y * 0.14))
            _build_decks(capture_area, 0.0, true)
        elif _is_hull_intro():
            _build_target(content, 40.0 if size.y < 500.0 else minf(200.0, size.y * 0.23))
        elif int(_board["tutorial"]["step"]) in [4, 8] and _board["tutorial"]["done"]:
            var scan_area := _stack(content, 8)
            _tour_targets["scan_area"] = scan_area
            _build_decks(scan_area, 0.0, true)
            _build_swipe_hand(scan_area)
        elif int(_board["tutorial"]["step"]) == 5 and (_board["tutorial"]["done"] or _board["turn"]["phase"] == "repair"):
            _build_decks(content, 0.0, true)
        elif _board["tutorial"]["done"] and int(_board["tutorial"]["step"]) in [2, 6]:
            _build_target(content, 40.0 if size.y < 500.0 else minf(200.0, size.y * 0.23))
        else:
            _build_swipe_hand(content)
        var spacer := Control.new()
        spacer.custom_minimum_size.y = size.y
        content.add_child(spacer)
        _tour_caption = _panel(self)
        _tour_caption.hide()
        var scroll := ScrollContainer.new()
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
        _tour_caption.add_child(scroll)
        var lesson := _stack(scroll, 8)
        lesson.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var feedback := _build_tutorial(lesson)
        _build_turn(lesson)
        _skip_footer(_tour_caption)
        _position_deploy_lesson(_tour_revision, scroll, feedback)
        return
    if _board.has("tutorial"):
        _build_tutorial(content)
        if int(_board["tutorial"]["step"]) in [0, 3]:
            return  # Objective and Systems Online introductions are panel-only.

    if _is_board_tour():
        var enemy_height := 40.0 if size.y < 500.0 else minf(200.0, size.y * 0.23)
        _build_target(content, enemy_height)
        _tour_description(content, "enemy")
        _build_decks(content, 0.0, true)
        _tour_description(content, "decks")
        _build_swipe_hand(content)
        _tour_description(content, "hand")
        var tour_space := Control.new()
        tour_space.custom_minimum_size.y = size.y
        tour_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
        content.add_child(tour_space)
        _start_tour_highlight.call_deferred(_tour_revision)
    elif phone_portrait:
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
    if not _is_board_tour():
        _page.set_deferred("scroll_vertical", scroll_y)

func _build_turn(parent: Control) -> void:
    if _board.has("tutorial"):
        if _can_select_hand():
            var stack := _stack(_panel(parent), 6)
            var caption := "Scrap Card(s)" if int(_board["tutorial"]["step"]) == 8 else "Deploy"
            _tutorial_action = _tutorial_button(stack, caption, func(): _tutorial_act(_hand_selection))
            _tutorial_action.disabled = _hand_selection.is_empty()
        return
    if not _board.has("turn"):
        return
    var panel := _panel(parent)
    var controls := TURN_CONTROLS.new()
    controls.board = _board
    controls.hand_selection = _hand_selection
    controls.acted.connect(_turn_changed, CONNECT_DEFERRED)
    controls.help_requested.connect(_show_quick_reference)
    panel.add_child(controls)
    _turn_controls = controls

func _show_quick_reference() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "MISSION CHEAT SHEET"
    dialog.ok_button_text = "Close"
    dialog.confirmed.connect(dialog.queue_free)
    dialog.canceled.connect(dialog.queue_free)

    var popup_width := int(clampf(size.x - 28.0, 220.0, 580.0))
    var popup_height := int(clampf(size.y - 72.0, 150.0, 760.0))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(popup_width - 52.0, popup_height - 100.0)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
    var body := _stack(scroll, 12)
    body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    dialog.add_child(scroll)

    _reference_bullets(body, "TURN AT A GLANCE", [
        "Deploy, resolve systems, then check Hull. Pay Counterstrike if the enemy survives.",
        "Hold Fire skips straight to Counterstrike. Scrap cards to cover the remaining damage. Scrapped cards grant no systems.",
        "Damage and Shields carry over until the ship is defeated. Exact Hull damage puts the ship on top of Supply. Excess damage sends it to Scrap.",
    ])

    var systems := [
        "Choose cards from Scrap equal to attack value, or as many as available. Put them on the bottom of Supply.",
        "Draw up to the attack value from Supply, clockwise, skipping full hands.",
        "Double the base attack damage.",
        "Add the attack value to Shields. Shields stack and reduce Counterstrike damage.",
    ]
    # Effects follow the same suit order as SETUP.SUITS.
    var traits := [
        "Volleys use one card's base value for damage.",
        "Blocks Scan unless disrupted.",
        "Non-Volley attacks lose 3 damage.",
        "Counterstrike gains 2 damage per round, up to +10.",
    ]
    var system_rows: Array = []
    var faction_rows: Array = []
    for index in SETUP.SUITS.size():
        var suit: String = SETUP.SUITS[index]
        system_rows.append([SETUP.system_name(suit), systems[index], index])
        faction_rows.append([SETUP.faction_name(suit), traits[index], index])
    _reference_table(body, "SYSTEMS", ["Suit / system", "Effect when deployed"], system_rows)
    _reference_table(body, "ENEMY FACTIONS", ["Suit / faction", "Defense"], faction_rows)
    _reference_bullets(body, "", [
        "Every faction blocks its own suit system unless disrupted by EMP.",
    ])

    _reference_table(body, "SPECIAL PLAYS", ["Play", "Rule"], [
        ["Drone link", "Link an Ace with one other card. Add their values and activate each eligible suit."],
        ["Volley", "Play 2 to 4 number cards of the same rank, totaling 10 or less."],
        ["EMP", "Deploy alone to disable the enemy's suit immunity and faction trait."],
        ["Emergency Pulse", "Spend an EMP from hand or Solo Reserve to cancel a Counterstrike before scrapping cards to pay."],
        ["Reboot", "Spend a Solo Reserve EMP to replace your hand during Deploy or before paying a Counterstrike."],
    ])

    _reference_bullets(body, "CARD VALUES & DRONE TAGS", [
        "Number cards use face value. Aces are worth 1. Captured J, Q, and K cards are worth 10, 15, and 20.",
        "Deployed Aces stay in the Battle Line as Tags. Tags matching the enemy suit are jammed.",
    ])
    _reference_table(body, "DRONE TAG EFFECTS", ["Suit / tag", "Effect"], [
        ["Repair", "Return 1 card from Scrap to Supply after a Counterstrike.", 0],
        ["Scan", "Draw 1 card before a Counterstrike if you have room.", 1],
        ["Overcharge", "Add 1 damage to later attacks.", 2],
        ["Shields", "Reduce Counterstrike damage by 2.", 3],
    ])

    _reference_table(body, "SPECIALISTS", ["Role / ability", "Effect"], [
        ["Pilot / Evasive Maneuvers", "Reduce a Counterstrike by 5."],
        ["Gunner / Alpha Strike", "Add 5 damage when deploying cards other than EMP."],
        ["Engineer / Salvage Run", "Take up to 2 cards from Scrap without passing your hand limit."],
        ["Navigator / Plot Course", "Reorder up to 4 cards at the top of Supply."],
    ])
    _reference_bullets(body, "", ["Each specialist ability can be used once per enemy."])
    var difficulty := str(_board.get("difficulty", "Veteran"))
    var enemy_rows: Array = []
    for rank in ["J", "Q", "K"]:
        var stats := TURN.enemy_stats(rank, difficulty)
        enemy_rows.append(["%s / %s" % [rank, SETUP.ship_name(rank)], "%d / %d" % [stats.x, stats.y]])
    _reference_table(body, "ENEMY RANKS (%s)" % difficulty.to_upper(), ["Rank / ship", "Attack / Hull"], enemy_rows)

    add_child(dialog)
    dialog.popup_centered(Vector2i(popup_width, popup_height))

func _reference_table(parent: VBoxContainer, heading: String, headers: Array, rows: Array) -> void:
    var section := _stack(parent, 4)
    _label(section, heading, 15, GOLD)
    var table := _stack(_panel(section), 5)
    for row_index in rows.size() + 1:
        if row_index > 0:
            table.add_child(HSeparator.new())
        var cells: Array = headers if row_index == 0 else rows[row_index - 1]
        var row := _row(table, 10)
        var name_column := _row(row, 4)
        name_column.custom_minimum_size.x = 96.0
        if cells.size() > 2:
            _add_suit_icon(name_column, int(cells[2]))
        var name_cell := _label(name_column, cells[0], 14, GOLD)
        name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        name_cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        var detail_cell := _label(row, cells[1], 14, GOLD if row_index == 0 else INK)
        detail_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        detail_cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _add_suit_icon(parent: Control, suit_index: int) -> void:
    var icon := Control.new()
    icon.custom_minimum_size = Vector2(14, 16)
    icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    icon.draw.connect(_draw_suit_icon.bind(icon, suit_index))
    parent.add_child(icon)

func _draw_suit_icon(icon: Control, suit_index: int) -> void:
    # Suit order matches SETUP.SUITS: hearts, diamonds, clubs, spades.
    match suit_index:
        0:
            icon.draw_circle(Vector2(4, 5), 3.3, GOLD, true, -1.0, true)
            icon.draw_circle(Vector2(10, 5), 3.3, GOLD, true, -1.0, true)
            icon.draw_colored_polygon(PackedVector2Array([Vector2(1, 6), Vector2(13, 6), Vector2(7, 14)]), GOLD)
        1:
            icon.draw_colored_polygon(PackedVector2Array([Vector2(7, 1), Vector2(13, 8), Vector2(7, 15), Vector2(1, 8)]), GOLD)
        2:
            icon.draw_circle(Vector2(7, 4), 3.3, GOLD, true, -1.0, true)
            icon.draw_circle(Vector2(4, 9), 3.3, GOLD, true, -1.0, true)
            icon.draw_circle(Vector2(10, 9), 3.3, GOLD, true, -1.0, true)
        3:
            icon.draw_colored_polygon(PackedVector2Array([Vector2(7, 1), Vector2(13, 9), Vector2(1, 9)]), GOLD)
            icon.draw_circle(Vector2(4, 9), 3.3, GOLD, true, -1.0, true)
            icon.draw_circle(Vector2(10, 9), 3.3, GOLD, true, -1.0, true)
    if suit_index in [2, 3]:
        icon.draw_colored_polygon(PackedVector2Array([Vector2(7, 9), Vector2(10, 15), Vector2(4, 15)]), GOLD)

func _reference_bullets(parent: VBoxContainer, heading: String, items: Array[String]) -> void:
    var section := _stack(parent, 5)
    if not heading.is_empty():
        _label(section, heading, 15, GOLD)
    for item in items:
        var row := _row(section, 8)
        _label(row, "\u2022", 14, GOLD)
        var description := _label(row, item, 14, INK)
        description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        description.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _turn_changed() -> void:
    _hand_selection.clear()
    _hand = _board["crew"][0]["hand"]
    if not GameState.save_active_board():
        push_warning("Could not save the latest turn.")
    _layout_size = Vector2.ZERO
    _layout()
    if _turn_controls != null and _board["turn"]["phase"] in ["repair", "tag_repair", "command", "won", "lost"]:
        _page.ensure_control_visible.call_deferred(_turn_controls)

func _build_target(parent: Control, height: float) -> void:
    var panel := _panel(parent)
    _tour_targets["enemy"] = panel
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var stack := _stack(panel, 6)
    var enemy: Dictionary = _board["current_ship"]
    if enemy.is_empty():
        _label(stack, "ARMADA DEFEATED", 15, GOLD)
        return
    var ship_name := SETUP.ship_name(str(enemy["rank"]))
    var faction_name := SETUP.faction_name(str(enemy["suit"]))
    var heading := "CURRENT ENEMY  ·  %s (%s)" % [ship_name.to_upper(), faction_name.to_upper()]
    _label(stack, heading, 13, GOLD).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _tour_targets["current_enemy"] = _add_card(stack, enemy, Vector2(0, height))
    if _board.has("turn"):
        var turn: Dictionary = _board["turn"]
        var stats := _row(stack, 10)
        _tour_targets["hull"] = _label(stats, "Hull %d / %d" % [maxi(0, TURN.hull(_board) - int(turn["damage"])), TURN.hull(_board)], 14, INK)
        _tour_targets["attack"] = _label(stats, "Attack %d" % TURN.attack(_board), 14, INK)
        _tour_targets["shields"] = _label(stats, "Shields %d" % turn["shields"], 14, INK)
        var line: Array = turn["line"] + turn["tags"]
        var battle := MENU_BUTTON.create("Battle Line · %d damage" % turn["damage"], false)
        battle.add_theme_font_size_override("font_size", 13)
        battle.custom_minimum_size.y = 34
        battle.pressed.connect(_show_battle_line.bind(line, str(enemy["suit"])))
        stack.add_child(battle)
        _tour_targets["battle"] = battle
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
        _label(stack, "Hull %d   Attack %d" % [TURN.hull(_board), TURN.attack(_board)], 14, INK)
        _label(stack, "Starting player  ·  " + _starting_player(), 14, INK)

func _build_decks(parent: Control, rail_width: float, compact := false) -> void:
    var panel := _panel(parent)
    _tour_targets["decks"] = panel
    panel.custom_minimum_size.x = rail_width
    var stack := _stack(panel, 6)
    _label(stack, "SENSOR RANGE", 13, GOLD)
    var deck_row: Control = _row(stack, 12) if compact else stack
    if not _board["sensor_ship"].is_empty():
        _tour_targets["sensor"] = _add_card(deck_row, _board["sensor_ship"], Vector2(94, 60) if compact else Vector2(0, 56 if size.y < 450.0 else 82))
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
        _tour_targets[key] = _label(counts, key.capitalize(), 13, INK)
        var amount := _label(counts, "(%d)" % count, 13, INK)
        _tour_targets[key + "_count"] = amount
        amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    var scrap := MENU_BUTTON.create("Scrap (%d)" % _board["scrap"].size(), false)
    scrap.add_theme_font_size_override("font_size", 13)
    scrap.custom_minimum_size.y = 38
    scrap.accessibility_name = "Scrap (%d)" % _board["scrap"].size()
    scrap.text = ""
    scrap.custom_minimum_size.x = 94
    var scrap_text := HBoxContainer.new()
    scrap_text.alignment = BoxContainer.ALIGNMENT_CENTER
    scrap_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
    scrap.add_child(scrap_text)
    scrap_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var scrap_label := _label(scrap_text, "Scrap", 13, INK)
    scrap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    var scrap_count := _label(scrap_text, "(%d)" % _board["scrap"].size(), 13, INK)
    scrap_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    _tour_targets["scrap_count"] = scrap_count
    _tour_targets["scrap"] = scrap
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
    _tour_targets["hand"] = panel
    var stack := _stack(panel, 5)
    if _hand.is_empty():
        _label(stack, "YOUR HAND  ·  EMPTY", 13, GOLD)
        return
    _hand_index = mini(_hand_index, _hand.size() - 1)
    var hand_heading := _row(stack, 6)
    _label(hand_heading, "YOUR HAND", 13, GOLD)
    _tour_targets["hand_count"] = _label(hand_heading, "(%d)" % _hand.size(), 13, GOLD)
    _label(hand_heading, "· SWIPE TO BROWSE", 13, GOLD)
    _hand_card = _add_card(stack, _hand[_hand_index], Vector2(0, 50.0 if (_is_board_tour() or _is_hand_lesson()) and size.y < 500.0 else minf(140.0, (size.x - 56.0) * 0.6)))
    _tour_targets["hand_card"] = _hand_card
    _hand_card.hand_card = true
    _hand_views.append(_hand_card)
    var navigation := _row(stack, 8)
    _tour_targets["browse"] = navigation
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
    _lineup_cards = HFlowContainer.new()
    _lineup_cards.alignment = FlowContainer.ALIGNMENT_CENTER
    _lineup_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(_lineup_cards)
    _lineup = _label(parent, "", 16, GOLD)
    _lineup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _lineup.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _refresh_selection(animate := false) -> void:
    for index in _hand_views.size():
        var hand_index := _hand_index if _hand_card != null else index
        _hand_views[index].update_selection(_hand_selection.has(hand_index), animate)
        if _board.has("tutorial") and _can_select_hand():
            var available := TUTORIAL.selectable(_board, _hand[hand_index])
            _hand_views[index].modulate = Color.WHITE if available else Color(0.48, 0.48, 0.48)
            _hand_views[index].tooltip_text = "Tap to select %s" % TUTORIAL.expected(_board) if available else "This lesson uses %s. Keep browsing." % TUTORIAL.expected(_board)
    if _lineup != null:
        for child in _lineup_cards.get_children():
            _lineup_cards.remove_child(child)
            child.queue_free()
        var counterstrike: bool = _board["turn"]["phase"] == "counterstrike"
        var total := 0
        for position in _hand_selection.size():
            var card: Dictionary = _hand[_hand_selection[position]]
            var entry := _row(_lineup_cards, 2)
            entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
            if position > 0:
                _label(entry, "+ " if counterstrike else "x ", 16, GOLD)
            _label(entry, str(card["rank"]), 16, GOLD)
            var suit_index := SETUP.SUITS.find(card["suit"])
            if suit_index >= 0:
                _add_suit_icon(entry, suit_index)
            total += TURN.value(card)
        _lineup_cards.visible = not _hand_selection.is_empty()
        _lineup.text = "Tap cards to select" if _hand_selection.is_empty() else ""
        if counterstrike:
            var remaining := int(_board["turn"]["remaining"])
            var progress := "%d / %d (%d required)" % [total, remaining, remaining]
            _lineup.text = progress if _lineup.text.is_empty() else _lineup.text + "\n" + progress
        _lineup.visible = not _lineup.text.is_empty()

func _can_select_hand() -> bool:
    var turn: Dictionary = _board.get("turn", {})
    if _board.has("tutorial"):
        return not _is_hull_intro() and not _board["tutorial"]["done"] and not TUTORIAL.expected(_board).is_empty() and turn.get("phase") in ["deploy", "counterstrike"]
    return turn.get("seat") == 0 and turn.get("phase") in ["deploy", "counterstrike"]

func _toggle_hand_card(index: int) -> void:
    if not _can_select_hand():
        return
    if _board.has("tutorial"):
        if not TUTORIAL.selectable(_board, _hand[index]):
            return
        if _hand_selection.has(index):
            _hand_selection.clear()
        else:
            _hand_selection.assign([index])
        _refresh_selection(true)
        _tutorial_action.disabled = _hand_selection.is_empty()
        return
    if _hand_selection.has(index):
        _hand_selection.erase(index)
    else:
        if _board["turn"]["phase"] == "deploy":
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
    if _board.has("tutorial") and int(_board["tutorial"]["step"]) == 5 and _board["turn"]["phase"] == "repair":
        _board["tutorial"]["scrap_open"] = true
        _layout_size = Vector2.ZERO
        _layout()
        return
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
