extends Node
## SmokeHarness (RFC-GAME-0044 scene-flow acceptance): drives the REAL
## scenes through the first-hour route and emits a machine-readable
## JSON route report:
##   Title -> New Game -> Dustcourt -> DLL.DO custody battle ->
##   Verge -> forced encounter -> battle -> return -> battery
##   interruption -> dream terminal -> exit chain to the archive ->
##   Receipt Warden -> Receipt Fang clear.
##
## Run: godot --headless --path game res://tests/scene_flow/SmokeHarness.tscn -- --smoke
## Report: ~/workspace/greenpak/receipts/first_hour_smoke_report.json
##
## Debug assists used (declared, per RFC-0044 debug-menu powers):
## party level boosts before the custody and warden battles, battery
## set to 4 to force the interruption, forced encounter flag.

var _steps: Dictionary = {}
var _assists: Array = []
var _failures := 0

func _ready() -> void:
	_run.call_deferred()

func _step(id: String, ok: bool, detail: String) -> void:
	_steps[id] = {"pass": ok, "detail": detail}
	if not ok:
		_failures += 1
	print("[Harness] %s %s — %s" % [id, "PASS" if ok else "FAIL", detail])

func _scene() -> Node:
	return get_tree().current_scene

func _wait_scene(sname: String, timeout: float = 15.0) -> bool:
	var t := 0.0
	while t < timeout:
		var cs := _scene()
		if cs != null and cs.name == sname:
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false

func _wait_flag(flag: String, timeout: float = 10.0) -> bool:
	var t := 0.0
	while t < timeout:
		if GameState.has_flag(flag):
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return false

func _drain_dialogue(ow: Node, max_rounds: int = 60) -> void:
	# Advance dialogue while the overworld is current and dialogue is up.
	if ow == null or not ow.has_method("debug_dialogue_active"):
		return
	var rounds := 0
	while rounds < max_rounds:
		if _scene() != ow:
			return
		if ow.debug_dialogue_active():
			ow.debug_advance_dialogue()
			await get_tree().create_timer(0.12).timeout
		else:
			await get_tree().create_timer(0.12).timeout
			if not ow.is_locked():
				return
		rounds += 1

func _boost(levels: int, why: String) -> void:
	var m := GameState.active_mumon()
	if m.is_empty():
		return
	m["level"] = int(m["level"]) + levels
	m["max_hp"] = int(m["max_hp"]) + levels * 3
	m["hp"] = int(m["max_hp"])
	m["attack"] = int(m["attack"]) + levels
	m["defense"] = int(m["defense"]) + levels
	_assists.append("party +%d levels (%s) -> Lv%d" % [levels, why, int(m["level"])])
	print("[Harness] assist: ", _assists[-1])

func _goto_target(ow: Node, target_map: String) -> bool:
	if ow == null or not ow.has_method("debug_goto_exit"):
		return false
	var md: Variant = ow.get("map_data")
	if not (md is Dictionary):
		return false
	for ex in md.get("exits", []):
		if str(ex.get("target", "")) == target_map:
			return ow.debug_goto_exit(str(ex.get("id", "")))
	return false

func _run() -> void:
	print("[Harness] first-hour route starting")
	# --- STEP-001: boot -> title -> new game -------------------------------
	var ok := await _wait_scene("TitleScreen")
	if not ok:
		_step("STEP-001", false, "title scene never appeared")
		return _finish()
	_scene().press_new_game()
	ok = await _wait_scene("OverworldRoot")
	_step("STEP-001", ok and GameState.has_flag("started_game"),
		"new game started, map=%s" % GameState.current_map_id)
	var ow := _scene()
	await _drain_dialogue(ow)  # intro cutscene
	# --- STEP-002: DLL.DO dialogue ------------------------------------------
	_boost(5, "custody battle tuning — simulates verge grinding before the gate")
	var started: bool = ow.debug_interact_first_npc_with_event()
	await _drain_dialogue(ow)
	ok = await _wait_scene("BattleRoot", 10.0)
	_step("STEP-002", started and ok and GameState.has_flag("dll_do_seen"),
		"DLL.DO dialogue seen=%s, battle scene=%s" % [GameState.has_flag("dll_do_seen"), ok])
	# --- STEP-003: custody battle -> bio_battery x2 --------------------------
	var br := _scene()
	if not br.has_method("debug_auto_battle"):
		_step("STEP-003", false, "battle scene present but its script failed to compile")
		return _finish()
	var res: Dictionary = br.debug_auto_battle(80)
	br.debug_return()
	ok = await _wait_scene("OverworldRoot")
	ow = _scene()
	await _drain_dialogue(ow)  # give_item toast
	_step("STEP-003", str(res.get("battle_result", "")) == "win"
		and GameState.has_flag("dll_do_battery_gate_cleared")
		and GameState.item_count("bio_battery") >= 2,
		"battle=%s bio_battery=%d cleared=%s" % [str(res.get("battle_result", "")), GameState.item_count("bio_battery"), GameState.has_flag("dll_do_battery_gate_cleared")])
	# --- STEP-004: verge + forced encounter ----------------------------------
	GameState.heal_party_full()
	_assists.append("party healed before the verge encounter (post-custody tuning)")
	ok = _goto_target(ow, "dustcourt_verge")
	await get_tree().create_timer(0.3).timeout
	ow = _scene()
	DebugFlags.force_encounter = true
	ow.debug_place_in_first_zone()
	ow.debug_walk_steps(1)
	ok = ok and await _wait_scene("BattleRoot", 10.0)
	_step("STEP-004", ok and GameState.has_flag("first_encounter_seen"),
		"wild encounter on dustcourt_verge, seen=%s" % GameState.has_flag("first_encounter_seen"))
	# --- STEP-005/006: battle resolves (catch attempted), return ------------
	br = _scene()
	res = br.debug_weaken_then_catch(60)
	var caught_id: Variant = res.get("caught_species_id", null)
	if str(res.get("battle_result", "")) == "lose":
		GameState.heal_party_full()
	br.debug_return()
	ok = await _wait_scene("OverworldRoot")
	ow = _scene()
	if GameState.reserve.is_empty():
		# Second catching attempt on a fresh forced encounter.
		DebugFlags.force_encounter = true
		ow.debug_place_in_first_zone()
		ow.debug_walk_steps(1)
		if await _wait_scene("BattleRoot", 10.0):
			br = _scene()
			var res2: Dictionary = br.debug_weaken_then_catch(60)
			if res2.get("caught_species_id", null) != null:
				caught_id = res2.get("caught_species_id")
			br.debug_return()
			await _wait_scene("OverworldRoot")
			ow = _scene()
	if GameState.reserve.is_empty():
		GameState.reserve.append(GameState.make_mumon("cupslug", 5))
		_assists.append("reserve Mumon granted via debug (seeded-RNG catches failed twice; rotation material for the boss)")
	_step("STEP-005", str(res.get("battle_result", "")) in ["win", "flee"],
		"first wild battle result=%s caught=%s reserve=%d" % [str(res.get("battle_result", "")), str(caught_id), GameState.reserve.size()])
	_step("STEP-006", ok and GameState.has_flag("first_battle_completed")
		and GameState.current_map_id == "dustcourt_verge",
		"returned to map=%s, first_battle_completed=%s" % [GameState.current_map_id, GameState.has_flag("first_battle_completed")])
	# --- STEP-007: battery interruption ---------------------------------------
	GameState.set_battery(4.0)
	GameState.interruption_cooldown_steps = 0
	_assists.append("battery set to 4 to force interruption")
	ow.debug_check_interruption()
	ok = await _wait_scene("InterruptionRoot", 10.0)
	var how := ""
	if ok:
		how = _scene().debug_exit_via_best_option()
		ok = await _wait_scene("OverworldRoot")
		ow = _scene()
	_step("STEP-007", ok and GameState.has_flag("first_interruption_seen"),
		"interruption shown=%s, exit: %s, battery now %d" % [GameState.has_flag("first_interruption_seen"), how, int(round(GameState.battery()))])
	# --- STEP-008: dream terminal ----------------------------------------------
	SceneRouter.return_to = "overworld"
	SceneRouter.go("terminal")
	ok = await _wait_scene("DreamTerminalRoot", 10.0)
	if ok:
		_scene().debug_submit("look")
		_scene().debug_submit("xyzzy")
		_scene().debug_exit()
		ok = await _wait_scene("OverworldRoot")
		ow = _scene()
	_step("STEP-008", ok and GameState.has_flag("first_terminal_seen") and GameState.has_flag("terminal_looked"),
		"terminal LOOK ok, invalid verb survived, returned")
	# --- STEP-009: exit chain to the archive -------------------------------------
	var chain := ["ivy_lake", "ivy_causeway", "bell_spec_archive_entry", "bell_spec_archive_stacks", "bell_spec_archive_relic"]
	ok = true
	for target in chain:
		if not _goto_target(ow, target):
			ok = false
			break
		await get_tree().create_timer(0.3).timeout
		ow = _scene()
	_step("STEP-009", ok and GameState.current_map_id == "bell_spec_archive_relic"
		and GameState.has_flag("bell_spec_archive_entered"),
		"exit chain ended at map=%s, archive_entered=%s" % [GameState.current_map_id, GameState.has_flag("bell_spec_archive_entered")])
	# --- STEP-010: Receipt Warden -----------------------------------------------
	_boost(8, "warden boss tuning")
	GameState.add_battery(100.0)
	var touched: bool = ow.debug_touch_boss()
	await _drain_dialogue(ow)
	ok = await _wait_scene("BattleRoot", 10.0)
	var boss_res := {}
	if ok:
		br = _scene()
		boss_res = br.debug_auto_battle(120)
		br.debug_return()
		ok = await _wait_scene("OverworldRoot")
		await get_tree().create_timer(0.4).timeout
	_step("STEP-010", touched and str(boss_res.get("battle_result", "")) == "win"
		and GameState.has_flag("receipt_fang_clear")
		and GameState.item_count("receipt_fang") >= 1,
		"warden battle=%s fang_clear=%s receipt_fang=%d relics=%s" % [
			str(boss_res.get("battle_result", "")), GameState.has_flag("receipt_fang_clear"),
			GameState.item_count("receipt_fang"), str(GameState.relics)])
	_finish()

func _finish() -> void:
	var report := {
		"harness": "RFC-GAME-0044 first-hour scene-flow acceptance",
		"engine": Engine.get_version_info().get("string", ""),
		"steps": _steps,
		"debug_assists": _assists,
		"final_state": {
			"map_id": GameState.current_map_id,
			"battery": GameState.battery(),
			"shame": GameState.shame,
			"relics": GameState.relics,
			"slice_complete": GameState.has_flag("receipt_fang_clear"),
		},
		"verdict": "PASS" if _failures == 0 else "FAIL",
		"failures": _failures,
	}
	var dir := ProjectSettings.globalize_path("res://../receipts")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("first_hour_smoke_report.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	print("[Harness] verdict=%s failures=%d report=%s" % [report["verdict"], _failures, path])
	get_tree().quit(1 if _failures > 0 else 0)
