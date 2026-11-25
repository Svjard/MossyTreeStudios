extends RefCounted
## Fixed checkpoints use the real turn engine without saving a mission.
const TURN = preload("res://scripts/mission_turn.gd")
const FINISH = 9
const LESSONS = [
	["Your mission", "Command a carrier and defeat the enemy armada before it destroys your crew.\n\nPlay alone or work together: use cards to attack enemy ships, activate your systems, and survive their return fire. Defeat all twelve ships — Vanguards, Commanders, then Hegemons — to win.\n\nYour cards are both weapons and protection. Spend them wisely. This short training exercise will teach you one step at a time.", ""],
	["Know your command deck", "Hull: damage needed to defeat the current enemy.\nAttack: damage the enemy fires back.\nShields: protection against incoming damage.\nBattle Line: played cards and accumulated damage.\nSensor Range: the next enemy.\nArmada: remaining enemies.\nSupply: the deck you draw from.\nScrap: discarded cards you can recycle with Repair.\nYour Hand: swipe to browse, then tap to select.\n\nExplore the board below. Tap Battle Line or Scrap to inspect them. Next, learn the four steps of a turn.", ""],
	["Step 1 · Deploy or Hold Fire",
		"Deploy cards to attack, or Hold Fire to go straight to Counterstrike.\n\n" +
		"Drones (Aces) are worth 1. Play one alone or link it with one other card to combine their values and activate both suits if available.\n\n" +
		"Swarms (Volleys) use 2–4 number cards of the same rank with a combined value of 10 or less. For example, 4♦ + 4♣ has a value of 8.\n\n" +
		"Play an EMP alone to disrupt the enemy’s suit immunity and faction trait. You can also spend it as an Emergency Pulse to cancel a Counterstrike before you scrap cards.\n\n" +
		"For this exercise, select 4♠ and tap Deploy. It deals 4 damage and activates Shields in Step 2.",
		"4♠"],
	["Step 2 · Systems Online", "Each suit in your attack activates a system using the attack value.\n\n♥ Repair: Choose cards from the Scrap pile equal to the attack value (or all of them, if there are fewer) and place them face-down on the bottom of the Supply deck.\n♦ Scan: Going clockwise, players draw one card at a time from the Supply until a number of cards equal to the attack value has been drawn. Skip anyone at their hand limit; nobody may ever exceed it.\n♣ Overcharge: Damage from the current attack is doubled.\n♠ Shields: During the Counterstrike step, reduce the ship’s attack by the attack value you played. Shields stack across every ♠ played by any player and last until the ship is defeated.\n\nSystems are mandatory. Repair resolves before Scan. An enemy is immune to its own suit system unless disrupted. Next, we will show how each system behaves.", ""],
	["Step 2 · Scan System ♦", "Deploying 3♦ from your hand will allow 3 cards to be drawn from the Supply. With AI teammates, draw one card at a time clockwise, skipping full hands, until 3 cards have been drawn.", "3♦"],
	["Step 2 · Repair System ♥", "Deploying 2♥ from your hand will allow you to select 2 cards from the Scrap pile and place them at the bottom of the Supply pile. Repair does not put them directly in your hand.", "2♥"],
	["Step 2 · Overcharge System ♣", "Deploying 5♣ from your hand doubles the attack value from 5 to 10. Other suits use their original attack value.", "5♣"],
	["Step 3 · Hull Check", "After the systems step, we compare accumulated damage to the enemy's hull.\n\nThe crew has dealt 15 of this Vanguard's 20 Hull. Deploy 5♥ to reach exactly 20 for a Perfect Capture. Exact damage puts the ship on top of Supply; excess damage sends it to Scrap. Either defeats it and skips Counterstrike.", "5♥"],
	["Step 4 · Counterstrike", "If the enemy survives, it fires at the active player.\n\nThe enemy strikes for 10, its attack value. Your 4 Shields reduce that to 6. In order to cover the 6 you must play one or more cards to cover it. Tap 6♥ and scrap it to pay the damage. Systems do not activate when scrapping. If your hand cannot cover the damage, everyone loses. After payment, play passes clockwise.", "6♥"],
	["Training complete", "Every turn: Deploy or Hold Fire → Systems Online → Hull Check → Counterstrike.\n\nDamage already dealt to an enemy carries over to the next player’s turn. Shields also remain active, protecting each player during Counterstrike. Both reset when that enemy is defeated. Defeat all twelve enemy ships to win.\n\nRoles, enemy traits, Drone links, Volleys and EMPs add further tactics in a full mission.", ""],
]

static func card(rank: String, suit: String) -> Dictionary:
	return {"rank": rank, "suit": suit}

static func build(step := 0) -> Dictionary:
	step = clampi(step, 0, FINISH)
	var board := {
		"tutorial": {"step": step, "done": step in [0, 1, 3, FINISH]},
		"crew": [{"callsign": "Cadet", "role": "Pilot", "hand": []}],
		"starting_seat": 0, "hand_limit": 8, "reserve": [], "armada": [],
		"current_ship": card("J", "♦"), "sensor_ship": card("J", "♠"),
		"scrap": [], "supply": [card("2", "♠"), card("8", "♥"), card("9", "♣"), card("A", "♦")],
	}
	var hand: Array = board["crew"][0]["hand"]
	match step:
		0, 1, 2, 3, 8:
			hand.append_array([card("4", "♠"), card("6", "♥"), card("2", "♣")])
		4:
			board["current_ship"] = card("J", "♥")
			hand.append_array([card("3", "♦"), card("4", "♥")])
		5:
			hand.append_array([card("2", "♥"), card("4", "♣")])
			board["scrap"] = [card("6", "♦"), card("7", "♠")]
		6:
			hand.append_array([card("5", "♣"), card("2", "♥")])
		7:
			hand.append_array([card("5", "♥"), card("2", "♠")])
		_:
			hand.append_array([card("3", "♥"), card("4", "♣")])
	TURN.initialize(board)
	board["turn"]["used_roles"] = ["Pilot"]
	if step == 8:
		TURN.deploy(board, [0])
	if step in [4, 5, 6]:
		board["turn"]["shields"] = 10
	if step == 7:
		board["armada"] = [card("Q", "♥")]
		board["turn"]["damage"] = 15
		board["turn"]["line"] = [card("8", "♥"), card("7", "♦")]
	return board

static func expected(board: Dictionary) -> String:
	return LESSONS[int(board["tutorial"]["step"])][2]

static func selectable(board: Dictionary, selected_card: Dictionary) -> bool:
	return not board["tutorial"]["done"] and str(selected_card["rank"]) + str(selected_card["suit"]) == expected(board)

static func act(board: Dictionary, selection: Array) -> bool:
	if board["tutorial"]["done"] or (int(board["tutorial"]["step"]) == 7 and not board["tutorial"].get("hull_practice", false)):
		return false
	var step := int(board["tutorial"]["step"])
	var ok := false
	if step == 5 and board["turn"]["phase"] == "repair":
		ok = TURN.repair(board, selection)
	else:
		var hand := TURN.current_hand(board)
		if selection.size() != 1 or selection[0] < 0 or selection[0] >= hand.size():
			return false
		if not selectable(board, hand[selection[0]]):
			return false
		ok = TURN.pay(board, selection[0]) if step == 8 else TURN.deploy(board, selection)
	if ok and board["turn"]["phase"] != "repair":
		board["tutorial"]["done"] = true
	return ok

static func result(board: Dictionary) -> String:
	match int(board["tutorial"]["step"]):
		2: return "The enemy took 4 damage. The hull fell from 20 to 16 in the enemy panel. Your card also activated 4 Shields. In a normal turn, the surviving enemy fire back during the Counter Attack phases 10 - 4 = 6. Next we will learn the systems."
		4: return "Scan drew three cards. Notice your hand and Supply count."
		5: return "Both cards moved from Scrap to the bottom of Supply."
		6: return "5 × 2 = 10 damage. The Battle Line records 10 total damage against this enemy."
		7: return "Perfect Capture! The Vanguard is on top of Supply. Sensor Range became the current enemy, and damage and Shields reset. No Counterstrike on a finishing blow."
		8: return "6♥ paid the remaining 6 damage and went to Scrap. Your next turn can begin."
	return ""
