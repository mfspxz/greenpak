extends Control
## DebugMenu (RFC-GAME-0044 debug capabilities): load scene by id,
## load any recovered debug preset, set battery, raise pressure, force
## encounter, force interruption, add bio_battery, set flags, and
## print the route report. Reachable from title (D) and overworld
## (F1); returns along SceneRouter.return_to.

const PRESSURE_FLAGS := ["started_game", "dll_do_seen", "dll_do_battery_gate_cleared",
	"first_encounter_seen", "first_battle_completed", "first_interruption_seen",
	"first_terminal_seen", "bell_spec_archive_entered", "receipt_fang_clear"]

var _out: RichTextLabel

func _ready() -> void:
	_build_ui()
	print("[DebugMenu] opened")

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.04, 0.06)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var title := Label.new()
	title.text = "DEBUG MENU — RFC-GAME-0044"
	title.position = Vector2(24, 14)
	add_child(title)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(24, 50)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	add_child(grid)
	_btn(grid, "NEW GAME", func() -> void: GameState.new_game(); SceneRouter.go("overworld", {"map_id": "dustcourt", "intro": true}))
	_btn(grid, "BATTERY = 4 (pressure)", func() -> void: GameState.set_battery(4.0); _note("battery set to 4"))
	_btn(grid, "BATTERY = 100", func() -> void: GameState.add_battery(100.0); _note("battery full"))
	_btn(grid, "FORCE INTERRUPTION", func() -> void:
		GameState.set_battery(0.0)
		GameState.interruption_cooldown_steps = 0
		SceneRouter.go("interruption", {"return_map_id": GameState.current_map_id, "return_pos": [GameState.player_position.x, GameState.player_position.y]}))
	_btn(grid, "FORCE ENCOUNTER", func() -> void:
		DebugFlags.force_encounter = true
		SceneRouter.go("overworld", {"map_id": GameState.current_map_id, "pos": [GameState.player_position.x, GameState.player_position.y]}))
	_btn(grid, "ADD BIO BATTERY", func() -> void: GameState.add_item("bio_battery", 1); _note("bio_battery +1"))
	_btn(grid, "HEAL PARTY", func() -> void: GameState.heal_party_full(); _note("party healed"))
	_btn(grid, "LEVEL UP ACTIVE", func() -> void:
		var m := GameState.active_mumon()
		if not m.is_empty():
			m["level"] = int(m["level"]) + 5
			m["max_hp"] = int(m["max_hp"]) + 15
			m["hp"] = int(m["max_hp"])
			m["attack"] = int(m["attack"]) + 5
			m["defense"] = int(m["defense"]) + 5
			_note("active Mumon +5 levels (debug boost)"))
	_btn(grid, "RAISE PRESSURE (slime+10)", func() -> void:
		GameState.maintenance_state["slime"] = int(GameState.maintenance_state.get("slime", 0)) + 10
		_note("slime pressure raised"))
	# Scene loaders by id.
	for sid in ["title", "overworld", "battle", "interruption", "terminal", "hidden"]:
		_btn(grid, "SCENE: " + sid.to_upper(), func() -> void:
			if sid == "battle":
				SceneRouter.go("battle", {"enemy_species_id": "plug_slug", "enemy_level": 2,
					"return_map_id": GameState.current_map_id, "return_pos": [GameState.player_position.x, GameState.player_position.y]})
			else:
				SceneRouter.go(sid, {"map_id": GameState.current_map_id, "pos": [GameState.player_position.x, GameState.player_position.y]}))
	# Presets from the recovered corpus.
	var preset_dir := "res://data/debug/presets"
	var da := DirAccess.open(preset_dir)
	if da != null:
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			if fname.ends_with(".json"):
				var pid := fname.trim_suffix(".json")
				_btn(grid, "PRESET: " + pid, func() -> void: _load_preset(pid))
			fname = da.get_next()
		da.list_dir_end()
	_btn(grid, "PRINT ROUTE REPORT", _print_route_report)
	_btn(grid, "BACK (X)", _back)
	_out = RichTextLabel.new()
	_out.position = Vector2(24, 400)
	_out.size = Vector2(592, 150)
	add_child(_out)
	_print_route_report()

func _btn(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(190, 34)
	b.pressed.connect(cb)
	parent.add_child(b)

func _note(t: String) -> void:
	_out.text = t + "\n" + _out.text

func _load_preset(preset_id: String) -> void:
	var path := "res://data/debug/presets/%s.json" % preset_id
	if not FileAccess.file_exists(path):
		_note("preset missing: " + path)
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		_note("preset parse failed: " + preset_id)
		return
	GameState.from_dict(data)
	_note("preset loaded: " + preset_id)
	SceneRouter.go("overworld", {"map_id": GameState.current_map_id,
		"pos": [GameState.player_position.x, GameState.player_position.y]})

func route_report() -> Dictionary:
	var steps := {}
	for f in PRESSURE_FLAGS:
		steps[f] = GameState.has_flag(f)
	return {
		"map_id": GameState.current_map_id,
		"battery": GameState.battery(),
		"power_mode": str(GameState.device_state.get("power_mode", "")),
		"shame": GameState.shame,
		"relics": GameState.relics,
		"steps": steps,
		"slice_complete": GameState.has_flag("receipt_fang_clear"),
	}

func _print_route_report() -> void:
	_out.text = JSON.stringify(route_report(), "  ")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel") or event.is_action_pressed("debug_menu"):
		_back()

func _back() -> void:
	var back := SceneRouter.return_to if not SceneRouter.return_to.is_empty() else "title"
	SceneRouter.return_to = ""
	if back == "overworld":
		SceneRouter.go("overworld", {"map_id": GameState.current_map_id,
			"pos": [GameState.player_position.x, GameState.player_position.y]})
	else:
		SceneRouter.go(back)
