extends RefCounted

const SUITS := ["♥", "♦", "♣", "♠"]
const FACTION_NAMES := ["The Brood", "The Syndicate", "The Iron Dominion", "The Void Corsairs"]
const SYSTEMS := ["Repair", "Scan", "Overcharge", "Shields"]
const ROLES := ["Pilot", "Gunner", "Engineer", "Navigator"]
const HAND_LIMITS := [8, 7, 6, 5]
const EMP_COUNTS := [0, 1, 2, 2]

static func build(callsign: String, specialist: String, player_count: int) -> Dictionary:
    assert(player_count >= 1 and player_count <= 4)
    var armada: Array[Dictionary] = []
    for rank in ["J", "Q", "K"]:
        var tier: Array[Dictionary] = []
        for suit in SUITS:
            tier.append({"rank": rank, "suit": suit})
        tier.shuffle()
        armada.append_array(tier)

    var current_ship: Dictionary = armada.pop_front()
    var sensor_ship: Dictionary = armada.pop_front()
    var supply: Array[Dictionary] = []
    for suit in SUITS:
        for rank in range(2, 11):
            supply.append({"rank": str(rank), "suit": suit})
        supply.append({"rank": "A", "suit": suit})
    for index in EMP_COUNTS[player_count - 1]:
        supply.append(_emp(index))
    supply.shuffle()

    var reserve: Array[Dictionary] = []
    if player_count == 1:
        reserve.append(_emp(0))
        reserve.append(_emp(1))

    var available_roles := ROLES.duplicate()
    available_roles.erase(specialist)
    available_roles.shuffle()
    var crew: Array[Dictionary] = [{"callsign": callsign, "role": specialist, "hand": []}]
    for seat in range(1, player_count):
        crew.append({"callsign": "AI %d" % seat, "role": available_roles.pop_back(), "hand": []})
    var hand_limit: int = HAND_LIMITS[player_count - 1]
    for round_index in hand_limit:
        for player in crew:
            player["hand"].append(supply.pop_front())

    return {
        "armada": armada,
        "current_ship": current_ship,
        "sensor_ship": sensor_ship,
        "supply": supply,
        "scrap": [],
        "reserve": reserve,
        "crew": crew,
        "hand_limit": hand_limit,
        "starting_seat": randi_range(0, player_count - 1),
    }

static func system_name(suit: String) -> String:
    var index := SUITS.find(suit)
    return SYSTEMS[index] if index >= 0 else ""

static func faction_name(suit: String) -> String:
    var index := SUITS.find(suit)
    return FACTION_NAMES[index] if index >= 0 else ""

static func ship_name(rank: String) -> String:
    match rank:
        "J": return "Vanguard"
        "Q": return "Commander"
        "K": return "Hegemon"
    return ""

static func _emp(index: int) -> Dictionary:
    return {"rank": "EMP", "suit": "", "copy": index + 1}
