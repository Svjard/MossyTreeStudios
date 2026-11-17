extends SceneTree

const SETUP = preload("res://scripts/mission_setup.gd")
const TURN = preload("res://scripts/mission_turn.gd")

var _failures := 0

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    seed(1206)
    _test_deals()
    _test_attacks()
    _test_repair_and_counterstrike()
    _test_perfect_capture()
    for scene in ["Boot", "MainMenu", "Settings", "NewGame", "MissionLobby", "MissionBoard"]:
        _expect(load("res://scenes/" + scene + ".tscn") is PackedScene, "Load " + scene)
    if _failures == 0:
        print("Mission setup, turn rules and scene loading passed.")
    quit(0 if _failures == 0 else 1)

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
