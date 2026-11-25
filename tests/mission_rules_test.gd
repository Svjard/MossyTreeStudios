extends SceneTree

const SETUP = preload("res://scripts/mission_setup.gd")
const TURN = preload("res://scripts/mission_turn.gd")
const TUTORIAL = preload("res://scripts/tutorial.gd")

var _failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    seed(1206)
    _test_deals()
    _test_attacks()
    _test_repair_and_counterstrike()
    _test_perfect_capture()
    _test_tutorial()
    await _test_tutorial_board()
    await _test_menu_music()
    for scene in ["Boot", "MainMenu", "Settings", "NewGame", "MissionBoard"]:
        _expect(load("res://scenes/" + scene + ".tscn") is PackedScene, "Load " + scene)
    if _failures == 0:
        print("Mission setup, turn rules and scene loading passed.")
    quit(0 if _failures == 0 else 1)

func _test_tutorial() -> void:
    for step in [2, 4, 5, 6, 7, 8]:
        var board := TUTORIAL.build(step)
        if step == 7:
            board["tutorial"]["hull_practice"] = true
        _expect(not TUTORIAL.act(board, [99]), "Training rejects invalid selection")
        var hand := TURN.current_hand(board)
        var index := -1
        for i in hand.size():
            if TUTORIAL.selectable(board, hand[i]):
                index = i
        _expect(index >= 0, "Training supplies required card")
        _expect(not TUTORIAL.act(board, [1 if index == 0 else 0]), "Training blocks unrelated card")
        _expect(TUTORIAL.act(board, [index]), "Training action accepted")
        if step == 5:
            _expect(board["turn"]["phase"] == "repair", "Training pauses for mandatory Repair")
            _expect(not TUTORIAL.act(board, [0]), "Training Repair requires both cards")
            _expect(TUTORIAL.act(board, [0, 1]), "Training Repair completes")
            _expect(board["scrap"].is_empty(), "Training recycled Scrap")
        _expect(board["tutorial"]["done"], "Training checkpoint completes")
        if step == 2:
            _expect(board["turn"]["shields"] == 4 and board["turn"]["remaining"] == 6, "Training Shield math")
        if step == 4:
            _expect(board["crew"][0]["hand"].size() == 4, "Training Scan draws three")
        if step == 6:
            _expect(board["turn"]["damage"] == 10, "Training Overcharge doubles")
        if step == 7:
            _expect(board["supply"][0]["rank"] == "J" and board["turn"]["captures"] == 1, "Training Perfect Capture")
        _expect(not TUTORIAL.act(board, []), "Completed checkpoint rejects repeat action")
    _expect(TUTORIAL.build(TUTORIAL.FINISH)["tutorial"]["done"], "Training completion screen")

func _test_deals() -> void:
    var limits := [8, 7, 6, 5]
    var emps := [0, 1, 2, 2]
    for count in range(1, 5):
        var board := SETUP.build("Pilot", "Pilot", count)
        _expect(board["current_ship"]["rank"] == "J" and board["sensor_ship"]["rank"] == "J", "Vanguards reveal first")
        _expect(board["armada"].size() == 10, "Two ships revealed")
        _expect(board["crew"].size() == count, "Crew size")
        _expect(board["starting_seat"] in range(count), "Starting seat in crew")
        var cards: Array = board["supply"].duplicate()
        var roles := {}
        for player in board["crew"]:
            _expect(player["hand"].size() == limits[count - 1], "Hand limit")
            _expect(not roles.has(player["role"]), "Specialist roles are unique")
            cards.append_array(player["hand"])
            roles[player["role"]] = true
        _expect(cards.size() == 40 + emps[count - 1], "Supply and hands conserve cards")
        _expect(cards.filter(func(card): return card["rank"] == "EMP").size() == emps[count - 1], "EMP count")
        _expect(board["reserve"].size() == (2 if count == 1 else 0), "Solo reserve")

func _test_attacks() -> void:
    _expect(TURN.legal_attack([_card("A", "♠"), _card("7", "♥")]), "Drone link allowed")
    _expect(TURN.legal_attack([_card("3", "♦"), _card("3", "♠"), _card("3", "♣")]), "Volley allowed")
    _expect(not TURN.legal_attack([_card("6", "♦"), _card("6", "♠")]), "Volley above 10 blocked")
    _expect(not TURN.legal_attack([_card("EMP", ""), _card("2", "♠")]), "EMP must be alone")
    var board := _fixture(_card("J", "♥"), [_card("3", "♦"), _card("3", "♠"), _card("3", "♣"), _card("4", "♥")])
    _expect(not TURN.deploy(board, [0, 3]), "Invalid deployment blocked")
    _expect(board["crew"][0]["hand"].size() == 4, "Invalid deployment keeps hand")
    _expect(TURN.deploy(board, [0, 1, 2]), "Deploy valid Volley")
    _expect(board["turn"]["damage"] == 6 and board["turn"]["shields"] == 9, "Swarm Screen, Overcharge and Shields")

func _test_repair_and_counterstrike() -> void:
    var board := _fixture(_card("J", "♣"), [_card("2", "♥"), _card("A", "♦")])
    board["scrap"] = [_card("4", "♣"), _card("5", "♠"), _card("6", "♠"), _card("7", "♥")]
    _expect(TURN.deploy(board, [0, 1]) and board["turn"]["phase"] == "repair", "Repair pauses before Scan")
    _expect(not TURN.repair(board, [0]), "Repair requires the exact count")
    _expect(TURN.repair(board, [2, 1, 0]), "Repair three cards")
    _expect(board["crew"][0]["hand"].size() == 3, "Scan draws repaired cards from Supply")
    _expect(board["turn"]["remaining"] == 10, "Counterstrike damage")
    var batch := board.duplicate(true)
    _expect(not TURN.pay_cards(batch, [0, 0]), "Duplicate Counterstrike selections are rejected")
    _expect(batch["crew"][0]["hand"].size() == 3 and batch["turn"]["remaining"] == 10, "Invalid selection leaves Counterstrike unchanged")
    _expect(TURN.pay_cards(batch, [2, 1, 0]), "Scrap multiple cards totaling more than the Counterstrike")
    _expect(batch["crew"][0]["hand"].is_empty() and batch["turn"]["phase"] == "deploy", "Batch payment scraps each selected card and advances the turn")
    _expect(TURN.pay(board, 0) and TURN.pay(board, 0), "Pay Counterstrike one card at a time")
    _expect(board["turn"]["phase"] == "deploy", "Paid Counterstrike advances turn")

func _test_perfect_capture() -> void:
    var board := _fixture(_card("J", "♥"), [_card("10", "♣")], 2)
    board["turn"]["used_roles"] = ["Gunner"]
    _expect(TURN.deploy(board, [0]), "Deploy finishing blow")
    _expect(board["supply"].front() == _card("J", "♥") and board["turn"]["captures"] == 1, "Exact defeat captures ship")
    _expect(board["turn"]["phase"] == "command" and board["turn"]["used_roles"].is_empty(), "Capture skips Counterstrike and recharges roles")
    _expect(TURN.command(board, 1) and board["turn"]["seat"] == 1, "Finisher passes command")

func _fixture(enemy: Dictionary, hand: Array, count := 1) -> Dictionary:
    var board := SETUP.build("Pilot", "Gunner", count)
    board["starting_seat"] = 0
    board["current_ship"] = enemy
    board["crew"][0]["hand"] = hand
    board["supply"] = []
    TURN.initialize(board)
    return board

func _card(rank: String, suit: String) -> Dictionary:
    return {"rank": rank, "suit": suit}

func _expect(passed: bool, description: String) -> void:
    if not passed:
        _failures += 1
        push_error(description)

func _test_tutorial_board() -> void:
    var state := root.get_node("GameState")
    var original: Dictionary = state.active_board
    var saved_before := FileAccess.get_file_as_string("user://last_hegemon_mission.json") if FileAccess.file_exists("user://last_hegemon_mission.json") else ""
    state.active_board = TUTORIAL.build()
    var scene = load("res://scenes/MissionBoard.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    for extent in [Vector2(402, 874), Vector2(874, 402), Vector2(1024, 768)]:
        scene.size = extent
        for step in range(TUTORIAL.LESSONS.size()):
            scene._tutorial_checkpoint(step)
            await process_frame
            _expect(scene._board["tutorial"]["step"] == step, "Training board renders checkpoint")
            if step in [0, 3]:
                _expect(scene._hand_views.is_empty(), "Introduction screen hides game board")
            if step == 1:
                _expect(not scene._hand_views.is_empty(), "Layout screen introduces board")
            if step == 7:
                scene._begin_hull_practice()
            if step in [2, 4, 5, 6, 7, 8]:
                scene._toggle_hand_card(0)
                _expect(not scene._tutorial_action.disabled, "Training selection enables action")
                scene._tutorial_act(scene._hand_selection)
                await process_frame
                if step == 5:
                    scene._tutorial_act([0, 1])
                    await process_frame
                _expect(scene._board["tutorial"]["done"], "Training UI reaches feedback")
    for extent in [Vector2(402, 874), Vector2(874, 402), Vector2(1024, 768)]:
        scene.size = extent
        scene._tutorial_checkpoint(1)
        for item in scene.BOARD_TOUR.size():
            for frame in 4:
                await process_frame
            _expect(is_instance_valid(scene._tour_overlay), "Tour creates highlight")
            _expect(is_instance_valid(scene._tour_overlay.target), "Tour target exists")
            _expect(scene._tour_overlay.target.size.x > 0 and scene._tour_overlay.target.size.y > 0, "Tour target has bounds")
            _expect(is_instance_valid(scene._tour_caption), "Tour modal is present")
            _expect(scene._tour_overlay.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Tour allows board interaction")
            var focus: Rect2 = scene._tour_overlay.target.get_global_rect()
            var sheet: Rect2 = scene._tour_caption.get_global_rect()
            _expect(sheet.end.x <= scene.global_position.x + scene.size.x, "Tour modal fits screen width")
            _expect(sheet.position.x >= scene.global_position.x, "Tour modal left edge fits")
            var sheet_scroll = scene._tour_caption.get_child(0).get_child(0)
            var sheet_stack = sheet_scroll.get_child(0)
            _expect(sheet_stack.size.x <= sheet_scroll.size.x, "Tour text wraps within modal")
            for row in sheet_stack.get_children():
                if row is HBoxContainer:
                    for action in row.get_children():
                        _expect(action.get_global_rect().end.x <= sheet.end.x - 8, "Tour action remains visible")
            _expect(focus.position.y >= scene._page.global_position.y, "Circle top remains visible %s step %d (%.1f vs %.1f)" % [extent, item, focus.position.y, scene._page.global_position.y])
            _expect(focus.end.y + 6 <= sheet.position.y, "Modal stays below entire circled target")
            _expect(absf(sheet.end.y - (scene.global_position.y + scene.size.y - 8)) < 2, "Modal covers lower screen")
            _expect(scene._tour_caption.get_parent() == scene, "Modal is fixed outside board scroll")
            scene._tour_move(1)
        _expect(scene._board["tutorial"]["step"] == 2, "Tour ends at Step 1")
        scene._tutorial_checkpoint(1)
        scene._tour_move(1)
        scene._tour_move(-1)
        _expect(scene._board["tutorial"]["tour"] == 0, "Tour can go back")
        scene._tutorial_checkpoint(1)
        _expect(scene._board["tutorial"].get("tour", 0) == 0, "Restart resets tour")
    scene.size = Vector2(402, 874)
    scene._tutorial_checkpoint(2)
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["hand"], "Deploy lesson circles hand")
    _expect(scene._tour_caption.position.y >= scene._tour_targets["hand"].get_global_rect().end.y, "Deploy instructions below hand")
    _expect(scene._tour_caption.get_global_rect().end.x <= scene.size.x, "Deploy modal fits width")
    await create_timer(3.0).timeout
    _expect(not is_instance_valid(scene._tour_overlay), "Hand circle disappears after orientation")
    scene._toggle_hand_card(0)
    _expect(not scene._tutorial_action.disabled, "Hand remains interactive after circle disappears")
    for extent in [Vector2(402, 874), Vector2(874, 402), Vector2(1024, 768)]:
        scene.size = extent
        scene._tutorial_checkpoint(2)
        scene._toggle_hand_card(0)
        scene._tutorial_act(scene._hand_selection)
        for frame in 5:
            await process_frame
        _expect(scene._tour_overlay.target == scene._tour_targets["hull"], "Deployment result circles Hull")
        _expect(scene._tour_targets["hull"].text == "Hull 16 / 20", "Deployment shows reduced Hull")
        _expect(scene._tour_caption.position.y >= scene._tour_targets["enemy"].get_global_rect().end.y, "Result modal is below enemy panel")
        _expect(scene._tour_caption.get_global_rect().end.x <= scene.size.x, "Result modal fits screen")
    scene.size = Vector2(402, 874)
    scene._tutorial_checkpoint(4)
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["hand_card"], "Scan circles deploy card")
    _expect(scene._tour_caption.position.y >= scene._tour_targets["hand"].get_global_rect().end.y, "Scan instructions below hand")
    await create_timer(3.0).timeout
    _expect(not is_instance_valid(scene._tour_overlay), "Scan card highlight clears before selection")
    scene._toggle_hand_card(0)
    scene._tutorial_act(scene._hand_selection)
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["supply_count"], "Scan result first circles Supply count")
    _expect(scene._tour_targets["supply_count"].text == "(1)", "Scan leaves one Supply card")
    _expect(scene._tour_caption.position.y >= scene._tour_targets["hand"].get_global_rect().end.y, "Scan feedback below hand")
    await create_timer(3.0).timeout
    _expect(scene._tour_overlay.target == scene._tour_targets["hand_count"], "Scan result next circles hand count")
    _expect(scene._tour_targets["hand_count"].text == "(4)", "Scan leaves four hand cards")
    await create_timer(3.0).timeout
    _expect(not is_instance_valid(scene._tour_overlay), "Scan result highlights finish")
    scene._tutorial_checkpoint(5)
    scene._toggle_hand_card(0)
    scene._tutorial_act(scene._hand_selection)
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["scrap"], "Repair highlights Scrap button")
    _expect(not scene._tour_targets.has("hand"), "Repair selection shows decks instead of hand")
    scene._show_scrap()
    for frame in 5:
        await process_frame
    _expect(scene._board["tutorial"]["scrap_open"], "Scrap opens repair selection")
    var repair_cards: Array = []
    var return_button: Button
    for button in scene.find_children("*", "Button", true, false):
        if button.text == "Return to Supply":
            return_button = button
        if button.toggle_mode and button.text.is_empty() and button.get_child_count() > 0:
            repair_cards.append(button)
    _expect(repair_cards.size() == 2, "Repair presents two actual Scrap cards")
    _expect(return_button.disabled, "Repair requires card selection")
    repair_cards[0].button_pressed = true
    _expect(return_button.disabled, "One Scrap card is insufficient")
    repair_cards[1].button_pressed = true
    _expect(not return_button.disabled, "Both Scrap cards enable return")
    return_button.pressed.emit()
    _expect(scene._board["tutorial"]["done"] and scene._board["scrap"].is_empty(), "Return completes Repair")
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["supply_count"], "Repair result highlights Supply count")
    scene._tutorial_checkpoint(6)
    scene._toggle_hand_card(0)
    scene._tutorial_act(scene._hand_selection)
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["hull"], "Overcharge circles Hull first")
    _expect(scene._tour_targets["hull"].text == "Hull 10 / 20", "Overcharge leaves 10 Hull")
    await create_timer(3.0).timeout
    _expect(scene._tour_overlay.target == scene._tour_targets["battle"], "Overcharge circles Battle Line next")
    _expect(scene._tour_targets["battle"].text == "Battle Line · 10 damage", "Overcharge Battle Line shows 10 damage")
    scene._tutorial_checkpoint(7)
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["battle"], "Hull introduction highlights Battle Line")
    _expect(not scene._can_select_hand(), "Hull introduction waits before deployment")
    await create_timer(3.0).timeout
    _expect(scene._tour_overlay.target == scene._tour_targets["hull"], "Hull introduction next highlights Hull")
    scene._begin_hull_practice()
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["hand_card"], "Second Hull screen highlights deployment card")
    _expect(scene._can_select_hand(), "Second Hull screen enables card selection")
    scene._tutorial_checkpoint(8)
    scene._toggle_hand_card(0)
    scene._tutorial_act(scene._hand_selection)
    for frame in 5:
        await process_frame
    _expect(scene._tour_overlay.target == scene._tour_targets["scrap_count"], "Counterstrike result highlights Scrap count")
    _expect(scene._tour_targets["scrap_count"].text == "(1)", "Counterstrike adds one card to Scrap")
    _expect(scene._tour_targets.has("decks") and scene._tour_targets.has("hand"), "Counterstrike shows decks and remaining hand")
    _expect(not state.save_active_board(1), "Training cannot overwrite a saved mission")
    var saved_after := FileAccess.get_file_as_string("user://last_hegemon_mission.json") if FileAccess.file_exists("user://last_hegemon_mission.json") else ""
    _expect(saved_before == saved_after, "Training preserves existing save")
    scene.queue_free()
    await process_frame
    state.active_board = original

func _test_menu_music() -> void:
    var state := root.get_node("GameState")
    var original: Dictionary = state.active_board
    state.set_menu_music_enabled(true)
    var player: AudioStreamPlayer = state._menu_music
    _expect(player.playing and player.bus == "Music", "Menu track uses Music bus")
    _expect(player.stream is AudioStreamMP3 and player.stream.loop, "Menu track loops")
    state.set_menu_music_enabled(true)
    _expect(player == state._menu_music and player.playing, "Menu transitions reuse playing track")
    var previous_volume: int = state.music_volume
    state.music_volume = 0
    state.apply_audio_settings()
    _expect(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "Music slider mutes track")
    state.music_volume = previous_volume
    state.apply_audio_settings()
    var real_board := TUTORIAL.build(2)
    real_board.erase("tutorial")
    state.active_board = real_board
    var scene = load("res://scenes/MissionBoard.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    _expect(not player.playing, "Actual gameplay stops menu music")
    scene.queue_free()
    await process_frame
    state.active_board = TUTORIAL.build()
    scene = load("res://scenes/MissionBoard.tscn").instantiate()
    root.add_child(scene)
    await process_frame
    _expect(player.playing, "Tutorial resumes menu music")
    scene.queue_free()
    await process_frame
    state.set_menu_music_enabled(false)
    state.active_board = original
