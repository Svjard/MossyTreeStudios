extends RefCounted

const CAPTURED_CARD_VALUES := {"J": 10, "Q": 15, "K": 20}
const ENEMY_STATS := {
    "Cadet": {"J": Vector2i(7, 16), "Q": Vector2i(11, 24), "K": Vector2i(15, 32)},
    "Veteran": {"J": Vector2i(10, 20), "Q": Vector2i(15, 30), "K": Vector2i(20, 40)},
    "Admiral": {"J": Vector2i(12, 22), "Q": Vector2i(17, 33), "K": Vector2i(23, 44)},
}

static func initialize(board: Dictionary) -> void:
    if board.has("turn"):
        return
    var first := int(board["starting_seat"])
    var held: Array = []
    held.resize(board["crew"].size())
    held.fill(false)
    board["turn"] = {
        "phase": "deploy", "seat": first, "first": first, "held": held,
        "damage": 0, "shields": 0, "rounds": 0, "disrupted": false,
        "line": [], "tags": [], "used_roles": [],
        "remaining": 0, "paid": false, "repair_count": 0, "captures": 0,
        "message": "",
    }
    _begin(board, first)

static func value(card: Dictionary) -> int:
    var rank := str(card["rank"])
    return 1 if rank == "A" else int(CAPTURED_CARD_VALUES.get(rank, rank.to_int()))

static func enemy_stats(rank: String, difficulty: String) -> Vector2i:
    var profile: Dictionary = ENEMY_STATS.get(difficulty, ENEMY_STATS["Veteran"])
    return profile.get(rank, Vector2i.ZERO)

static func attack(board: Dictionary) -> int:
    return enemy_stats(board["current_ship"].get("rank", ""), board.get("difficulty", "Veteran")).x

static func hull(board: Dictionary) -> int:
    return enemy_stats(board["current_ship"].get("rank", ""), board.get("difficulty", "Veteran")).y

static func can_hold(board: Dictionary) -> bool:
    var turn: Dictionary = board["turn"]
    var held: Array = turn["held"]
    if held.size() == 1:
        return not held[0]
    for seat in held.size():
        if seat != int(turn["seat"]) and not held[seat]:
            return true
    return false

static func legal_attack(cards: Array) -> bool:
    return attack_error(cards).is_empty()

static func attack_error(cards: Array) -> String:
    if cards.is_empty():
        return "Tap a card in your hand to deploy it."
    if cards.size() == 1:
        return ""
    if cards.any(func(card): return card["rank"] == "EMP"):
        return "Deploy an EMP by itself."
    if cards.any(func(card): return card["rank"] == "A"):
        return "" if cards.size() == 2 else "A Drone can link with only one other card."
    var rank: String = cards[0]["rank"]
    if cards.size() > 4 or not rank.is_valid_int() or not cards.all(func(card): return card["rank"] == rank):
        return "A Volley needs 2–4 number cards of the same rank."
    if value(cards[0]) * cards.size() > 10:
        return "A Volley’s total value cannot exceed 10."
    return ""

static func deploy(board: Dictionary, indices: Array, alpha_strike := false) -> bool:
    var turn: Dictionary = board["turn"]
    var hand := current_hand(board)
    if turn["phase"] != "deploy" or not _valid_indices(hand, indices):
        return false
    var cards: Array = indices.map(func(index): return hand[index])
    if not legal_attack(cards):
        return false
    var is_emp: bool = cards[0]["rank"] == "EMP"
    if alpha_strike and (is_emp or not can_use_role(board, int(turn["seat"]), "Gunner")):
        return false

    _take(hand, indices)
    turn["held"][int(turn["seat"])] = false
    if is_emp:
        board["scrap"].append(cards[0])
        turn["disrupted"] = true
        turn["message"] = "Disruption disabled enemy immunity and traits."
        turn["phase"] = "command"
        turn["new_ship"] = false
        if board["crew"].size() == 1:
            command(board, 0)
        return true

    var suits: Array = []
    var total := 0
    var is_volley: bool = cards.size() > 1 and cards.all(func(card): return card["rank"] != "A")
    for card in cards:
        total += value(card)
        var suit: String = card["suit"]
        if suit != board["current_ship"]["suit"] or turn["disrupted"]:
            if not suits.has(suit):
                suits.append(suit)
    if alpha_strike:
        turn["used_roles"].append("Gunner")
    turn["deployed"] = cards
    turn["systems"] = suits
    turn["attack_value"] = total
    turn["volley"] = is_volley
    turn["bonus"] = 5 if alpha_strike else 0
    var repair_count := mini(total, board["scrap"].size()) if suits.has("♥") else 0
    turn["repair_count"] = repair_count
    if repair_count > 0:
        turn["phase"] = "repair"
    else:
        _resolve_attack(board)
    return true

static func hold(board: Dictionary) -> bool:
    var turn: Dictionary = board["turn"]
    if turn["phase"] != "deploy" or not can_hold(board):
        return false
    turn["held"][int(turn["seat"])] = true
    turn["message"] = "Held fire."
    _counterstrike(board)
    return true

static func repair(board: Dictionary, indices: Array) -> bool:
    var turn: Dictionary = board["turn"]
    if turn["phase"] not in ["repair", "tag_repair"] or indices.size() != int(turn["repair_count"]):
        return false
    if not _valid_indices(board["scrap"], indices):
        return false
    board["supply"].append_array(_take(board["scrap"], indices))
    if turn["phase"] == "repair":
        _resolve_attack(board)
    else:
        _next(board)
    return true

static func can_use_role(board: Dictionary, seat: int, role: String) -> bool:
    return board["crew"][seat]["role"] == role and not board["turn"]["used_roles"].has(role)

static func salvage(board: Dictionary, indices: Array) -> bool:
    var turn: Dictionary = board["turn"]
    var hand := current_hand(board)
    if turn["phase"] != "deploy" or not can_use_role(board, int(turn["seat"]), "Engineer"):
        return false
    if indices.is_empty() or indices.size() > mini(2, int(board["hand_limit"]) - hand.size()):
        return false
    if not _valid_indices(board["scrap"], indices):
        return false
    hand.append_array(_take(board["scrap"], indices))
    turn["used_roles"].append("Engineer")
    return true

static func plot_course(board: Dictionary, order: Array) -> bool:
    var turn: Dictionary = board["turn"]
    var peek: Array = board["supply"].slice(0, 4)
    if turn["phase"] != "deploy" or not can_use_role(board, int(turn["seat"]), "Navigator"):
        return false
    if order.is_empty() or order.size() != peek.size() or not _valid_indices(peek, order):
        return false
    for index in order.size():
        board["supply"][index] = peek[order[index]]
    turn["used_roles"].append("Navigator")
    return true

static func evade(board: Dictionary, seat: int) -> bool:
    var turn: Dictionary = board["turn"]
    if turn["phase"] != "counterstrike" or not can_use_role(board, seat, "Pilot"):
        return false
    turn["used_roles"].append("Pilot")
    turn["remaining"] = maxi(0, int(turn["remaining"]) - 5)
    if turn["remaining"] == 0:
        _after_counterstrike(board)
    return true

static func pay(board: Dictionary, index: int) -> bool:
    return pay_cards(board, [index])

static func pay_cards(board: Dictionary, indices: Array) -> bool:
    var turn: Dictionary = board["turn"]
    var hand := current_hand(board)
    if turn["phase"] != "counterstrike" or indices.is_empty() or not _valid_indices(hand, indices):
        return false
    var cards := _take(hand, indices)
    board["scrap"].append_array(cards)
    turn["paid"] = true
    turn["remaining"] = maxi(0, int(turn["remaining"]) - total_value(cards))
    if turn["remaining"] == 0:
        _after_counterstrike(board)
    return true

static func pulse(board: Dictionary, seat: int, index: int, reserve := false) -> bool:
    var turn: Dictionary = board["turn"]
    var pile: Array = board["reserve"] if reserve else board["crew"][seat]["hand"]
    if turn["phase"] != "counterstrike" or turn["paid"] or not _valid_indices(pile, [index]):
        return false
    if pile[index]["rank"] != "EMP":
        return false
    board["scrap"].append(pile.pop_at(index))
    turn["message"] = "Emergency Pulse cancelled the Counterstrike."
    _next(board)
    return true

static func reboot(board: Dictionary) -> bool:
    var turn: Dictionary = board["turn"]
    if board["reserve"].is_empty() or turn["phase"] not in ["deploy", "counterstrike"]:
        return false
    if turn["phase"] == "counterstrike" and turn["paid"]:
        return false
    var hand := current_hand(board)
    board["scrap"].append(board["reserve"].pop_front())
    board["scrap"].append_array(hand)
    hand.clear()
    _draw_cards(board, int(turn["seat"]), int(board["hand_limit"]))
    turn["message"] = "Reboot replaced your hand."
    if turn["phase"] == "deploy":
        _begin(board, int(turn["seat"]))
    return true

static func fail_counterstrike(board: Dictionary) -> bool:
    var turn: Dictionary = board["turn"]
    if turn["phase"] != "counterstrike":
        return false
    if total_value(current_hand(board)) >= int(turn["remaining"]):
        return false
    turn["phase"] = "lost"
    turn["message"] = "The carrier could not pay for the Counterstrike."
    return true

static func command(board: Dictionary, seat: int) -> bool:
    var turn: Dictionary = board["turn"]
    if turn["phase"] != "command" or seat < 0 or seat >= board["crew"].size():
        return false
    if turn["new_ship"]:
        turn["first"] = seat
    _begin(board, seat)
    return true

static func current_hand(board: Dictionary) -> Array:
    return board["crew"][int(board["turn"]["seat"])]["hand"]

static func total_value(cards: Array) -> int:
    var total := 0
    for card in cards:
        total += value(card)
    return total

static func _resolve_attack(board: Dictionary) -> void:
    var turn: Dictionary = board["turn"]
    var suits: Array = turn["systems"]
    var total := int(turn["attack_value"])
    var systems := PackedStringArray()
    if suits.has("♥"):
        systems.append("Repair returned %d" % turn["repair_count"])
    if suits.has("♦"):
        var stock: int = board["supply"].size()
        _draw_cards(board, int(turn["seat"]), total)
        systems.append("Scan drew %d" % (stock - board["supply"].size()))
    if suits.has("♠"):
        turn["shields"] += total
        systems.append("Shields +%d" % total)
    if suits.has("♣"):
        systems.append("Overcharge doubled attack value")

    var multiplier := 2 if suits.has("♣") else 1
    var damage := total * multiplier
    if not turn["disrupted"]:
        match board["current_ship"]["suit"]:
            "♥":
                if turn["volley"]:
                    damage = value(turn["deployed"][0]) * multiplier
            "♣":
                if not turn["volley"]:
                    damage = maxi(0, damage - 3)
    damage += _tag_count(board, "♣") + int(turn["bonus"])
    turn["damage"] += damage
    var systems_result := "Enemy immunity blocked the suit system." if systems.is_empty() else ", ".join(systems)
    turn["message"] = "Step 2 · %s\nStep 3 · %d damage dealt (%d of %d hull)." % [
        systems_result, damage, turn["damage"], hull(board),
    ]
    for card in turn["deployed"]:
        var pile: Array = turn["tags"] if card["rank"] == "A" else turn["line"]
        pile.append(card)
    turn.erase("deployed")
    if int(turn["damage"]) >= hull(board):
        _defeat_ship(board)
    else:
        _counterstrike(board)

static func _defeat_ship(board: Dictionary) -> void:
    var turn: Dictionary = board["turn"]
    var exact := int(turn["damage"]) == hull(board)
    if exact:
        board["supply"].push_front(board["current_ship"])
        turn["captures"] += 1
    else:
        board["scrap"].append(board["current_ship"])
    board["scrap"].append_array(turn["line"])
    board["scrap"].append_array(turn["tags"])
    turn["line"].clear()
    turn["tags"].clear()
    turn["used_roles"].clear()
    turn["damage"] = 0
    turn["shields"] = 0
    turn["rounds"] = 0
    turn["disrupted"] = false
    turn["message"] += "\nPerfect Capture. The ship goes on top of Supply." if exact else "\nEnemy ship defeated. The ship goes to Scrap."
    if board["sensor_ship"].is_empty():
        turn["phase"] = "won"
        board["current_ship"] = {}
        turn["message"] += "\nThe last Hegemon has fallen."
        return
    board["current_ship"] = board["sensor_ship"]
    board["sensor_ship"] = board["armada"].pop_front() if not board["armada"].is_empty() else {}
    turn["phase"] = "command"
    turn["new_ship"] = true
    if board["crew"].size() == 1:
        command(board, 0)

static func _counterstrike(board: Dictionary) -> void:
    var turn: Dictionary = board["turn"]
    var seat := int(turn["seat"])
    var hand := current_hand(board)
    for index in _tag_count(board, "♦"):
        if hand.size() >= int(board["hand_limit"]) or board["supply"].is_empty():
            break
        hand.append(board["supply"].pop_front())
    var escalation := 0
    if board["current_ship"]["suit"] == "♠" and not turn["disrupted"]:
        escalation = mini(10, int(turn["rounds"]) * 2)
    turn["remaining"] = maxi(0, attack(board) - int(turn["shields"]) - 2 * _tag_count(board, "♠") + escalation)
    turn["paid"] = false
    turn["phase"] = "counterstrike"
    if turn["remaining"] == 0:
        turn["message"] += "\nStep 4 · No Counterstrike damage to pay."
        _after_counterstrike(board)

static func _after_counterstrike(board: Dictionary) -> void:
    var turn: Dictionary = board["turn"]
    turn["repair_count"] = mini(_tag_count(board, "♥"), board["scrap"].size())
    if turn["repair_count"] > 0:
        turn["phase"] = "tag_repair"
    else:
        _next(board)

static func _next(board: Dictionary) -> void:
    var turn: Dictionary = board["turn"]
    var next_seat: int = (int(turn["seat"]) + 1) % board["crew"].size()
    if next_seat == int(turn["first"]):
        turn["rounds"] += 1
    _begin(board, next_seat)

static func _begin(board: Dictionary, seat: int) -> void:
    var turn: Dictionary = board["turn"]
    turn["seat"] = seat
    turn["phase"] = "deploy"
    if current_hand(board).is_empty() and not can_hold(board) and board["reserve"].is_empty():
        if not (can_use_role(board, seat, "Engineer") and not board["scrap"].is_empty()):
            turn["phase"] = "lost"
            turn["message"] = "No cards to deploy and Hold Fire is unavailable."

static func _draw_cards(board: Dictionary, seat: int, count: int) -> void:
    var crew: Array = board["crew"]
    var supply: Array = board["supply"]
    var skipped := 0
    while count > 0 and not supply.is_empty() and skipped < crew.size():
        var hand: Array = crew[seat]["hand"]
        if hand.size() < int(board["hand_limit"]):
            hand.append(supply.pop_front())
            count -= 1
            skipped = 0
        else:
            skipped += 1
        seat = (seat + 1) % crew.size()

static func _tag_count(board: Dictionary, suit: String) -> int:
    if board["current_ship"]["suit"] == suit:
        return 0
    return board["turn"]["tags"].filter(func(card): return card["suit"] == suit).size()

static func _valid_indices(pile: Array, indices: Array) -> bool:
    var seen := {}
    for index in indices:
        if not (index is int) or index < 0 or index >= pile.size() or seen.has(index):
            return false
        seen[index] = true
    return true

static func _take(pile: Array, indices: Array) -> Array:
    var cards: Array = indices.map(func(index): return pile[index])
    var descending := indices.duplicate()
    descending.sort()
    descending.reverse()
    for index in descending:
        pile.remove_at(index)
    return cards

