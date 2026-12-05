extends RefCounted
## BattleService (RFC-GAME-0051 ENG-051-002 + SYS-051-003): the battle
## state machine. States: initializing, intro, player_command,
## enemy_command, resolve_turn, check_end, victory, defeat, flee,
## returning. Commands resolve synchronously (deterministic under the
## DebugFlags RNG); the scene layer only presents state + log.
## Battery: intro drains once, every resolved turn drains again; if
## charge dies mid-battle the battle ends as an interruption with the
## return target preserved (RFC-GAME-0044 battle contract).

const PressureService := preload("res://scripts/services/PressureService.gd")

var state: String = "initializing"
var log_lines: Array = []
var payload: Dictionary = {}
var is_trainer: bool = false
var trainer: Dictionary = {}
var enemy: Dictionary = {}          # active enemy Mumon instance
var enemy_queue: Array = []         # remaining trainer team (instances)
var turn: int = 0
var battery_spent: float = 0.0
var result: Dictionary = {}
var _rng: RandomNumberGenerator

func _init() -> void:
	_rng = DebugFlags.rng

func _log(line: String) -> void:
	log_lines.append(line)
	print("[Battle] ", line)

func setup(p: Dictionary) -> void:
	payload = p
	state = "intro"
	turn = 0
	battery_spent = 0.0
	result = {}
	enemy_queue.clear()
	if p.has("trainer_id"):
		is_trainer = true
		trainer = DataRegistry.get_rec("trainers", str(p["trainer_id"]))
		for sid in trainer.get("team", []):
			var sp := DataRegistry.get_rec("species", str(sid))
			var lr: Array = sp.get("level_range", [3, 5])
			enemy_queue.append(GameState.make_mumon(str(sid), _rng.randi_range(int(lr[0]), int(lr[1]))))
		_log("%s steps into the custody light." % str(trainer.get("name", "Trainer")))
	else:
		is_trainer = false
		enemy_queue.append(GameState.make_mumon(str(p.get("enemy_species_id", "plug_slug")), int(p.get("enemy_level", 2))))
	_charge(PressureService.BATTLE_INTRO_COST, "battle intro")
	_next_enemy()
	state = "player_command"

func _next_enemy() -> void:
	enemy = enemy_queue.pop_front()
	GameState.discovered_species[str(enemy.get("species_id", ""))] = true
	_log("Wild %s appears! (Lv%d)" % [str(enemy.get("display_name", "?")), int(enemy.get("level", 1))] if not is_trainer
		else "%s sends %s! (Lv%d)" % [str(trainer.get("name", "Trainer")), str(enemy.get("display_name", "?")), int(enemy.get("level", 1))])

func _charge(amount: float, why: String) -> void:
	GameState.add_battery(-amount)
	battery_spent += amount
	_log("Battery -%d (%s). Charge %d%%." % [int(amount), why, int(round(GameState.battery()))])

func player_mumon() -> Dictionary:
	return GameState.active_mumon()

func _damage(attacker: Dictionary, defender: Dictionary, move_id: String) -> Dictionary:
	var mv := DataRegistry.get_rec("moves", move_id)
	var acc := int(mv.get("accuracy", 100))
	if _rng.randi_range(1, 100) > acc:
		return {"hit": false, "dmg": 0, "move": mv}
	var power := float(mv.get("power", 20))
	var ratio := float(attacker.get("attack", 10)) / maxf(1.0, float(defender.get("defense", 8)))
	var dmg := maxi(1, int(round((power / 6.0 + float(attacker.get("level", 1)) * 0.8) * ratio * _rng.randf_range(0.85, 1.15))))
	defender["hp"] = maxi(0, int(defender["hp"]) - dmg)
	return {"hit": true, "dmg": dmg, "move": mv}

func _enemy_act() -> void:
	state = "enemy_command"
	var moves: Array = enemy.get("moves", ["slap"])
	if moves.is_empty():
		moves = ["slap"]
	var mv := str(moves[_rng.randi_range(0, moves.size() - 1)])
	var mine := player_mumon()
	var res := _damage(enemy, mine, mv)
	if res["hit"]:
		_log("%s uses %s — %d damage to %s." % [str(enemy.get("display_name", "?")), str(res["move"].get("name", mv)), int(res["dmg"]), str(mine.get("display_name", "Mumon"))])
	else:
		_log("%s uses %s — missed." % [str(enemy.get("display_name", "?")), str(res["move"].get("name", mv))])

func _check_end() -> bool:
	# Returns true when the battle reached a terminal state.
	if GameState.battery() <= 0.0:
		_finish("interruption", "")
		return true
	if int(enemy.get("hp", 0)) <= 0:
		_log("%s is down." % str(enemy.get("display_name", "?")))
		if not enemy_queue.is_empty():
			_next_enemy()
			return false
		_finish("win", "")
		return true
	if int(player_mumon().get("hp", 0)) <= 0:
		# Genre rule + corpus party/reserve structure: a fainted active
		# Mumon is replaced by the next healthy one Mia holds. Defeat is
		# only when nothing healthy remains.
		if _rotate_party():
			return false
		_finish("lose", "")
		return true
	return false

func _rotate_party() -> bool:
	var fainted: Dictionary = GameState.party[0]
	for i in range(1, GameState.party.size()):
		if int(GameState.party[i].get("hp", 0)) > 0:
			GameState.party[0] = GameState.party[i]
			GameState.party[i] = fainted
			_log("%s is down. Mia sends %s!" % [str(fainted.get("display_name", "?")), str(GameState.party[0].get("display_name", "?"))])
			return true
	for i in GameState.reserve.size():
		if int(GameState.reserve[i].get("hp", 0)) > 0:
			GameState.party[0] = GameState.reserve[i]
			GameState.reserve[i] = fainted
			_log("%s is down. Mia sends %s from the reserve!" % [str(fainted.get("display_name", "?")), str(GameState.party[0].get("display_name", "?"))])
			return true
	return false

func _after_player_action() -> void:
	if _check_end():
		return
	_enemy_act()
	turn += 1
	_charge(PressureService.BATTLE_TURN_COST, "turn %d" % turn)
	_boss_phase_check()
	if _check_end():
		return
	state = "player_command"

func _boss_phase_check() -> void:
	var mech: Dictionary = trainer.get("boss_mechanics", {})
	if mech.is_empty():
		return
	if turn == int(mech.get("phase_turn", -1)):
		_log(str(mech.get("phase_line", "The boss shifts phase.")))
		GameState.maintenance_state["slime"] = int(GameState.maintenance_state.get("slime", 0)) + int(mech.get("phase_slime", 0))
		_charge(float(mech.get("phase_battery", 0)), "boss phase")

# --- commands (legal only in player_command; anything else is rejected)

func cmd_attack(move_id: String) -> String:
	if state != "player_command":
		return "illegal command outside player_command (state=%s)" % state
	state = "resolve_turn"
	var mine := player_mumon()
	var res := _damage(mine, enemy, move_id)
	if res["hit"]:
		_log("%s uses %s — %d damage." % [str(mine.get("display_name", "Mumon")), str(res["move"].get("name", move_id)), int(res["dmg"])])
	else:
		_log("%s uses %s — missed." % [str(mine.get("display_name", "Mumon")), str(res["move"].get("name", move_id))])
	_after_player_action()
	return ""

func cmd_cup() -> String:
	if state != "player_command":
		return "illegal command outside player_command (state=%s)" % state
	if is_trainer:
		_log("Custody battle — the Cup can't take a Mumon that's already held.")
		return ""
	var ball := ""
	for cand in ["bell_ball", "pak_ball", "scrap_ball"]:
		if GameState.item_count(cand) > 0:
			ball = cand
			break
	if ball.is_empty():
		_log("No balls. The Cup stays empty.")
		return ""
	GameState.remove_item(ball, 1)
	state = "resolve_turn"
	var hp_frac := float(enemy.get("hp", 1)) / maxf(1.0, float(enemy.get("max_hp", 1)))
	var ball_mult: float = {"bell_ball": 1.3, "pak_ball": 1.0, "scrap_ball": 0.8}.get(ball, 1.0)
	var prob: float = float(enemy.get("catch_rate", 0.5)) * (1.25 - hp_frac * 0.6) * ball_mult
	if _rng.randf() < clampf(prob, 0.05, 0.95):
		var caught := enemy.duplicate(true)
		caught["hp"] = int(caught["max_hp"])
		GameState.reserve.append(caught)
		GameState.caught_species[str(caught.get("species_id", ""))] = true
		GameState.slime_cup_state["fill"] = int(GameState.slime_cup_state.get("fill", 0)) + 10
		_log("Caught %s in the Slime Cup! (custody transferred)" % str(caught.get("display_name", "?")))
		_finish("win", str(caught.get("species_id", "")))
		return ""
	_log("The Cup sloshes — %s breaks free." % str(enemy.get("display_name", "?")))
	_after_player_action()
	return ""

func cmd_item(item_id: String) -> String:
	if state != "player_command":
		return "illegal command outside player_command (state=%s)" % state
	var rec := DataRegistry.get_rec("items", item_id)
	if GameState.item_count(item_id) <= 0:
		return "no %s in inventory" % item_id
	state = "resolve_turn"
	match str(rec.get("effect", "")):
		"restore_charge_small":
			GameState.remove_item(item_id)
			GameState.add_battery(15.0)
			battery_spent = maxf(0.0, battery_spent - 15.0)
			_log("Battery Cell burned. Charge %d%%." % int(round(GameState.battery())))
		"restore_charge_medium":
			GameState.remove_item(item_id)
			GameState.add_battery(30.0)
			battery_spent = maxf(0.0, battery_spent - 30.0)
			_log("Bio Battery burned. Charge %d%%." % int(round(GameState.battery())))
		"heal_small":
			GameState.remove_item(item_id)
			var mine := player_mumon()
			mine["hp"] = mini(int(mine["max_hp"]), int(mine["hp"]) + 10)
			_log("%s patched up. HP %d/%d." % [str(mine.get("display_name", "Mumon")), int(mine["hp"]), int(mine["max_hp"])])
		_:
			state = "player_command"
			return "%s can't be used in battle" % item_id
	_after_player_action()
	return ""

func cmd_flee() -> String:
	if state != "player_command":
		return "illegal command outside player_command (state=%s)" % state
	if is_trainer:
		_log("Custody battle — no fleeing.")
		return ""
	state = "resolve_turn"
	if _rng.randf() < 0.8:
		_finish("flee", "")
	else:
		_log("Couldn't get away.")
		_after_player_action()
	return ""

func _finish(outcome: String, caught_id: String) -> void:
	state = {"win": "victory", "lose": "defeat", "flee": "flee", "interruption": "returning"}[outcome]
	var rewards: Array = []
	if outcome == "win":
		var exp_gain := 0
		if is_trainer:
			exp_gain = int(trainer.get("exp_reward", 10))
			rewards = trainer.get("reward_items", [])
		else:
			var entry: Dictionary = payload.get("encounter_entry", {})
			exp_gain = int(entry.get("exp_reward", 7))
			rewards = entry.get("reward_items", [])
		for ri in rewards:
			GameState.add_item(str(ri.get("item_id", "")), int(ri.get("count", 1)))
			_log("Got %s x%d." % [str(DataRegistry.get_rec("items", str(ri.get("item_id", ""))).get("name", ri.get("item_id", ""))), int(ri.get("count", 1))])
		_gain_exp(exp_gain)
	result = {
		"battle_result": outcome,
		"battery_delta": -int(round(battery_spent)),
		"caught_species_id": caught_id if not caught_id.is_empty() else null,
		"pressure_delta": {"slime": int(GameState.maintenance_state.get("slime", 0))},
		"trainer_id": str(payload.get("trainer_id", "")),
	}
	GameState.last_battle_result = result
	GameState.set_flag("first_battle_completed", true)
	_log("Battle over: %s." % outcome.to_upper())

func _gain_exp(amount: int) -> void:
	if amount <= 0:
		return
	var mine := player_mumon()
	if mine.is_empty():
		return
	mine["exp"] = int(mine.get("exp", 0)) + amount
	_log("%s gains %d EXP." % [str(mine.get("display_name", "Mumon")), amount])
	while int(mine["exp"]) >= int(mine["level"]) * 10:
		mine["exp"] = int(mine["exp"]) - int(mine["level"]) * 10
		mine["level"] = int(mine["level"]) + 1
		mine["max_hp"] = int(mine["max_hp"]) + 3
		mine["hp"] = int(mine["max_hp"])
		mine["attack"] = int(mine["attack"]) + 1
		mine["defense"] = int(mine["defense"]) + 1
		mine["speed"] = int(mine.get("speed", 8)) + 1
		_log("%s grows to Lv%d." % [str(mine.get("display_name", "Mumon")), int(mine["level"])])

func is_finished() -> bool:
	return state in ["victory", "defeat", "flee", "returning"]
