extends Node2D
## OverworldRoot (RFC-GAME-0048 + RFC-GAME-0044): loads maps from
## DataRegistry, renders them at handheld scale (160x144 logical x4),
## moves Mia with collision, runs interactions, encounters, exits,
## boss triggers, battery pressure, HUD and the pause menu.
## Map-to-map travel happens in place; SceneRouter owns top-level
## scene changes (battle / interruption / terminal / debug).

const MapCanvas := preload("res://scripts/overworld/MapCanvas.gd")
const DialogueBox := preload("res://scripts/ui/DialogueBox.gd")
const EventService := preload("res://scripts/services/EventService.gd")
const PressureService := preload("res://scripts/services/PressureService.gd")
const AudioService := preload("res://scripts/services/AudioService.gd")
const PAWN_SCENE := preload("res://scenes/overworld/PlayerPawn.tscn")

const WORLD_SCALE := 4.0
const PLAYER_SIZE := Vector2(10, 12)
const SPEED := 52.0
const STEP_PX := 4.0
const ENCOUNTER_CHANCE := 0.10

var map_data: Dictionary = {}
var _world: Node2D
var _canvas: Node2D
var _pawn: Node2D
var _things: Node2D
var _dialogue: DialogueBox
var _events: EventService
var _audio: AudioStreamPlayer

var _solids: Array = []             # Array of Rect2
var _interactables: Array = []      # Array of Dictionary
var _step_acc: float = 0.0
var _exit_cooldown: float = 0.0
var _pending_boss: bool = false

# HUD
var _hud_map: Label
var _hud_batt_fg: ColorRect
var _hud_batt_text: Label
var _hud_objective: Label
var _hud_party: Label
# Pause
var _pause_layer: CanvasLayer
var _pause_panel: PanelContainer
var _pause_content: RichTextLabel
var _pause_items_box: VBoxContainer
var _paused: bool = false

func _ready() -> void:
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_world = Node2D.new()
	_world.scale = Vector2(WORLD_SCALE, WORLD_SCALE)
	add_child(_world)
	_canvas = MapCanvas.new()
	_world.add_child(_canvas)
	_things = Node2D.new()
	_world.add_child(_things)
	_pawn = PAWN_SCENE.instantiate()
	_world.add_child(_pawn)
	_dialogue = DialogueBox.new()
	add_child(_dialogue)
	_events = EventService.new()
	add_child(_events)
	_events.setup(_dialogue)
	_events.event_finished.connect(_on_event_finished)
	_build_hud()
	_build_pause()

	var payload := SceneRouter.payload
	var map_id := str(payload.get("map_id", GameState.current_map_id))
	var pos: Variant = payload.get("pos", null)
	if pos is Array:
		load_map(map_id, Vector2(float(pos[0]), float(pos[1])))
	else:
		load_map(map_id, GameState.player_position if map_id == GameState.current_map_id else Vector2.ZERO)
	_resume_flow.call_deferred(payload)

func _resume_flow(payload: Dictionary) -> void:
	# Returning from a battle that suspended an event?
	if not GameState.pending_event.is_empty():
		var won := str(GameState.last_battle_result.get("battle_result", "")) == "win"
		_events.resume_pending(won)
		return
	# Returning from a boss trigger?
	var boss_trainer := str(GameState.flags.get("pending_boss_trainer", ""))
	if not boss_trainer.is_empty():
		GameState.flags.erase("pending_boss_trainer")
		var relic := str(GameState.flags.get("pending_boss_relic", ""))
		GameState.flags.erase("pending_boss_relic")
		if str(GameState.last_battle_result.get("battle_result", "")) == "win":
			if not relic.is_empty() and not (relic in GameState.relics):
				GameState.relics.append(relic)
			if boss_trainer == "receipt_warden":
				GameState.set_flag("receipt_fang_clear", true)
				GameState.set_objective("Receipt Fang recovered. The first-hour slice is complete.")
				_dialogue.show_lines(DataRegistry.get_dialogue("slice_complete"))
		return
	if bool(payload.get("intro", false)) and not GameState.has_flag("intro_seen"):
		_events.run_event("intro_cutscene", {"completion_flags": ["intro_seen"]})

# --- map loading ---------------------------------------------------------------

func load_map(map_id: String, spawn_pos: Vector2 = Vector2.ZERO) -> void:
	map_data = DataRegistry.get_rec("maps", map_id)
	if map_data.is_empty():
		printerr("[Overworld] missing map: ", map_id)
		return
	GameState.current_map_id = map_id
	GameState.current_map_kind = str(map_data.get("kind", "town"))
	_canvas.set_map(map_data)
	for c in _things.get_children():
		c.queue_free()
	_solids.clear()
	_interactables.clear()
	_build_things()
	if spawn_pos == Vector2.ZERO:
		var sp: Array = map_data.get("spawn", [20, 70])
		spawn_pos = Vector2(float(sp[0]), float(sp[1]))
	_pawn.position = spawn_pos
	GameState.player_position = spawn_pos
	_exit_cooldown = 0.6
	_step_acc = 0.0
	AudioService.play_cue("cue_" + map_id, _audio)
	print("[Overworld] map=", map_id, " kind=", GameState.current_map_kind, " pos=", spawn_pos)
	_map_enter_hooks.call_deferred()

func _map_enter_hooks() -> void:
	if str(map_data.get("id", "")).begins_with("bell_spec_archive"):
		GameState.set_flag("bell_spec_archive_entered", true)
	var enter_event := str(map_data.get("enter_event_id", ""))
	if not enter_event.is_empty():
		var once := str(map_data.get("enter_once_flag", ""))
		if once.is_empty() or not GameState.has_flag(once):
			if not once.is_empty():
				GameState.set_flag(once, true)
			_events.run_event(enter_event)
			return
	var warn_dlg := str(map_data.get("forced_warning_dialogue_id", ""))
	if not warn_dlg.is_empty() and not GameState.has_flag("warned_" + str(map_data.get("id", ""))):
		GameState.set_flag("warned_" + str(map_data.get("id", "")), true)
		var lines := DataRegistry.get_dialogue(warn_dlg)
		if not lines.is_empty():
			_dialogue.show_lines(lines)
			var obj := str(map_data.get("objective_after_warning", ""))
			if not obj.is_empty():
				GameState.set_objective(obj)

func _mk_thing(pos: Array, size: Vector2, color: Array, glyph: String) -> Node2D:
	var n := Node2D.new()
	n.position = Vector2(float(pos[0]), float(pos[1]))
	var cr := ColorRect.new()
	cr.size = size
	cr.color = Color(float(color[0]) / 255.0, float(color[1]) / 255.0, float(color[2]) / 255.0) if color.size() >= 3 else Color(0.9, 0.9, 0.5)
	n.add_child(cr)
	if not glyph.is_empty():
		var l := Label.new()
		l.text = glyph
		l.add_theme_font_size_override("font_size", 8)
		l.add_theme_color_override("font_color", Color(0.02, 0.03, 0.02))
		l.position = Vector2(2, -1)
		n.add_child(l)
	_things.add_child(n)
	return n

func _build_things() -> void:
	for npc in map_data.get("npcs", []):
		var pos: Array = npc.get("pos", [0, 0])
		var node := _mk_thing(pos, Vector2(10, 10), npc.get("color", [200, 200, 200]), str(npc.get("id", "?")).left(1).to_upper())
		var rect := Rect2(Vector2(float(pos[0]), float(pos[1])), Vector2(10, 10))
		_solids.append(rect)
		_interactables.append({"kind": "npc", "id": str(npc.get("id", "")), "rect": rect, "data": npc, "node": node})
	for it in map_data.get("items", []):
		var pos2: Array = it.get("pos", [0, 0])
		var rect2 := Rect2(Vector2(float(pos2[0]), float(pos2[1])), Vector2(8, 8))
		var node2 := _mk_thing(pos2, Vector2(8, 8), it.get("color", [255, 240, 120]), "!")
		var picked_flag := "picked:%s:%s" % [str(map_data.get("id", "")), str(it.get("id", ""))]
		if GameState.has_flag(picked_flag):
			node2.visible = false
		else:
			_interactables.append({"kind": "item", "id": str(it.get("id", "")), "rect": rect2, "data": it, "node": node2, "flag": picked_flag})
	for h in map_data.get("heals", []):
		var pos3: Array = h.get("pos", [0, 0])
		var rect3 := Rect2(Vector2(float(pos3[0]), float(pos3[1])), Vector2(10, 10))
		_interactables.append({"kind": "heal", "id": str(h.get("id", "")), "rect": rect3, "data": h, "node": null})
	for ex in map_data.get("exits", []):
		var l := Label.new()
		l.text = str(ex.get("label", ""))
		l.add_theme_font_size_override("font_size", 7)
		l.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
		var r: Array = ex.get("rect", [0, 0, 0, 0])
		l.position = Vector2(float(r[0]), float(r[1]) - 8)
		_things.add_child(l)

# --- flow helpers ----------------------------------------------------------------

func is_locked() -> bool:
	return _dialogue.active or _events.running or _paused

func _player_rect() -> Rect2:
	return Rect2(_pawn.position, PLAYER_SIZE)

func _physics_process(delta: float) -> void:
	if _exit_cooldown > 0.0:
		_exit_cooldown -= delta
	if is_locked():
		return
	var dir := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	if dir == Vector2.ZERO:
		return
	dir = dir.normalized()
	_pawn.set_facing(Vector2(signf(dir.x), 0) if absf(dir.x) > absf(dir.y) else Vector2(0, signf(dir.y)))
	var step := dir * SPEED * delta
	# Axis-separated collision against map bounds + solids.
	var bounds: Array = map_data.get("bounds", [8, 14, 144, 106])
	var b := Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3]))
	var new_pos := _pawn.position
	var try_x := Vector2(new_pos.x + step.x, new_pos.y)
	if _fits(try_x, b):
		new_pos = try_x
	var try_y := Vector2(new_pos.x, new_pos.y + step.y)
	if _fits(try_y, b):
		new_pos = try_y
	var moved := (new_pos - _pawn.position).length()
	if moved > 0.0:
		_pawn.position = new_pos
		GameState.player_position = new_pos
		_step_acc += moved
		while _step_acc >= STEP_PX:
			_step_acc -= STEP_PX
			_on_step()
		_check_triggers()

func _fits(pos: Vector2, bounds: Rect2) -> bool:
	var r := Rect2(pos, PLAYER_SIZE)
	if not bounds.encloses(r):
		return false
	for s in _solids:
		if r.intersects(s):
			return false
	return true

func _on_step() -> void:
	PressureService.apply_step_drain(GameState.current_map_kind)
	if GameState.interruption_cooldown_steps > 0:
		GameState.interruption_cooldown_steps -= 1
	if PressureService.interruption_due():
		SceneRouter.go("interruption", {"return_map_id": GameState.current_map_id,
			"return_pos": [GameState.player_position.x, GameState.player_position.y]})
		return
	# Encounter roll inside encounter zones.
	var zones: Array = map_data.get("encounter_zones", [])
	if zones.is_empty():
		return
	var pr := _player_rect()
	for z in zones:
		var zr: Array = z.get("rect", [0, 0, 0, 0])
		if pr.intersects(Rect2(float(zr[0]), float(zr[1]), float(zr[2]), float(zr[3]))):
			if DebugFlags.force_encounter or DebugFlags.rng.randf() < ENCOUNTER_CHANCE:
				DebugFlags.force_encounter = false
				trigger_encounter()
			return

func _check_triggers() -> void:
	if _exit_cooldown > 0.0:
		return
	var pr := _player_rect()
	var boss: Dictionary = map_data.get("boss_trigger", {})
	if not boss.is_empty() and not GameState.has_flag("boss_done_" + str(boss.get("trainer_id", ""))):
		var br: Array = boss.get("rect", [0, 0, 0, 0])
		if pr.intersects(Rect2(float(br[0]), float(br[1]), float(br[2]), float(br[3]))):
			_start_boss(boss)
			return
	for ex in map_data.get("exits", []):
		var r: Array = ex.get("rect", [0, 0, 0, 0])
		if pr.intersects(Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))):
			var sp: Array = ex.get("spawn", [20, 70])
			load_map(str(ex.get("target", "")), Vector2(float(sp[0]), float(sp[1])))
			return

func _start_boss(boss: Dictionary) -> void:
	var trainer_id := str(boss.get("trainer_id", ""))
	GameState.set_flag("boss_done_" + trainer_id, true)
	GameState.flags["pending_boss_trainer"] = trainer_id
	GameState.flags["pending_boss_relic"] = str(boss.get("relic_id", ""))
	var lines := DataRegistry.get_dialogue(str(boss.get("dialogue_id", "")))
	var go_battle := func() -> void:
		SceneRouter.go("battle", {"trainer_id": trainer_id,
			"return_map_id": GameState.current_map_id,
			"return_pos": [GameState.player_position.x, GameState.player_position.y],
			"boss_context": trainer_id})
	if lines.is_empty():
		go_battle.call()
	else:
		_dialogue.show_lines(lines)
		_dialogue.finished.connect(go_battle, CONNECT_ONE_SHOT)

func trigger_encounter() -> void:
	var table_id := str(map_data.get("encounter_table", ""))
	var table := DataRegistry.get_encounter_table(table_id)
	if table.is_empty():
		return
	var total := 0
	for e in table:
		total += int(e.get("weight", 1))
	var roll := DebugFlags.rng.randi_range(1, maxi(total, 1))
	var entry: Dictionary = table[0]
	var acc := 0
	for e in table:
		acc += int(e.get("weight", 1))
		if roll <= acc:
			entry = e
			break
	var sp := DataRegistry.get_rec("species", str(entry.get("species_id", "")))
	var lr: Array = sp.get("level_range", [2, 3])
	var level := DebugFlags.rng.randi_range(int(lr[0]), int(lr[1]))
	GameState.set_flag("first_encounter_seen", true)
	GameState.discovered_species[str(entry.get("species_id", ""))] = true
	SceneRouter.go("battle", {
		"return_scene_id": "overworld",
		"return_map_id": GameState.current_map_id,
		"return_pos": [GameState.player_position.x, GameState.player_position.y],
		"enemy_species_id": str(entry.get("species_id", "")),
		"enemy_level": level,
		"battle_context": {"map_id": GameState.current_map_id, "encounter_zone_id": table_id, "fidelity_class": "cartridge_rough"},
		"encounter_entry": entry,
	})

# --- interaction -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_menu"):
		SceneRouter.return_to = "overworld"
		SceneRouter.go("debug")
		return
	if _paused:
		if event.is_action_pressed("cancel") or event.is_action_pressed("pause_menu"):
			_close_pause()
		return
	if event.is_action_pressed("pause_menu"):
		_open_pause()
		return
	if is_locked():
		return
	if event.is_action_pressed("interact"):
		_try_interact()

func _try_interact() -> void:
	var pr := _player_rect().grow(5.0)
	for it in _interactables:
		if pr.intersects(it["rect"]):
			match str(it["kind"]):
				"npc":
					_interact_npc(it["data"])
				"item":
					_interact_item(it)
				"heal":
					_interact_heal(it["data"])
			return

func _interact_npc(npc: Dictionary) -> void:
	var dlg_id := str(npc.get("dialogue_id", ""))
	var event_id := str(npc.get("event_id", ""))
	var once_flag := str(npc.get("once_flag", ""))
	if event_id == "dll_do_battery_gate":
		GameState.set_flag("dll_do_seen", true)
	var lines := DataRegistry.get_dialogue(dlg_id)
	var start_event := func() -> void:
		if not event_id.is_empty() and (once_flag.is_empty() or not GameState.has_flag(once_flag)):
			var completion: Array = []
			if event_id == "dll_do_battery_gate":
				completion = ["dll_do_battery_gate_cleared"]
			_events.run_event(event_id, {"npc_once_flag": once_flag, "completion_flags": completion})
	if lines.is_empty():
		start_event.call()
	else:
		_dialogue.show_lines(lines)
		_dialogue.finished.connect(start_event, CONNECT_ONE_SHOT)

func _interact_item(it: Dictionary) -> void:
	var data: Dictionary = it["data"]
	var item_id := str(data.get("item_id", ""))
	var lines := DataRegistry.get_dialogue(str(data.get("dialogue_id", "")))
	if not lines.is_empty():
		_dialogue.show_lines(lines)
	if item_id.is_empty():
		# Switch / terminal interactable (corpus pattern): flag it.
		GameState.set_flag("switch_" + str(data.get("id", "")), true)
		if str(data.get("id", "")) == "archive_switch":
			GameState.set_objective("Archive switch thrown. The relic wing is open.")
		return
	GameState.add_item(item_id, int(data.get("count", 1)))
	GameState.set_flag(str(it["flag"]), true)
	if it["node"] != null:
		it["node"].visible = false
	_interactables.erase(it)

func _interact_heal(data: Dictionary) -> void:
	var lines := DataRegistry.get_dialogue(str(data.get("dialogue_id", "")))
	if not lines.is_empty():
		_dialogue.show_lines(lines)
	if bool(data.get("full_heal", false)):
		GameState.heal_party_full()
	GameState.add_battery(float(data.get("battery_gain", 0)))

func _on_event_finished(_event_id: String, _completed: bool) -> void:
	pass

# --- debug / harness API -------------------------------------------------------------

func debug_goto_exit(exit_id: String) -> bool:
	for ex in map_data.get("exits", []):
		if str(ex.get("id", "")) == exit_id:
			var sp: Array = ex.get("spawn", [20, 70])
			load_map(str(ex.get("target", "")), Vector2(float(sp[0]), float(sp[1])))
			return true
	return false

func debug_interact_first_npc_with_event() -> bool:
	for it in _interactables:
		if str(it["kind"]) == "npc" and not str(it["data"].get("event_id", "")).is_empty():
			_interact_npc(it["data"])
			return true
	return false

func debug_walk_steps(n: int) -> void:
	for i in n:
		if not is_inside_tree():
			return
		_on_step()
		if not is_inside_tree():
			return

func debug_check_interruption() -> bool:
	if PressureService.interruption_due():
		SceneRouter.go("interruption", {"return_map_id": GameState.current_map_id,
			"return_pos": [GameState.player_position.x, GameState.player_position.y]})
		return true
	return false

func debug_touch_boss() -> bool:
	var boss: Dictionary = map_data.get("boss_trigger", {})
	if boss.is_empty():
		return false
	_start_boss(boss)
	return true

func debug_place_in_first_zone() -> bool:
	var zones: Array = map_data.get("encounter_zones", [])
	if zones.is_empty():
		return false
	var zr: Array = zones[0].get("rect", [0, 0, 0, 0])
	_pawn.position = Vector2(float(zr[0]) + 2.0, float(zr[1]) + 2.0)
	GameState.player_position = _pawn.position
	return true

func debug_advance_dialogue() -> void:
	if _dialogue.active:
		_dialogue.advance()

func debug_dialogue_active() -> bool:
	return _dialogue.active

# --- HUD -----------------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 34
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.04, 0.03, 0.92)
	top.add_theme_stylebox_override("panel", sb)
	layer.add_child(top)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	top.add_child(h)
	_hud_map = Label.new()
	_hud_map.text = "DUSTCOURT"
	h.add_child(_hud_map)
	var batt_box := HBoxContainer.new()
	var bl := Label.new()
	bl.text = "BATT"
	batt_box.add_child(bl)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.25, 0.1, 0.1)
	bar_bg.custom_minimum_size = Vector2(120, 12)
	bar_bg.clip_contents = true
	_hud_batt_fg = ColorRect.new()
	_hud_batt_fg.color = Color(0.45, 0.95, 0.4)
	_hud_batt_fg.size = Vector2(120, 12)
	bar_bg.add_child(_hud_batt_fg)
	batt_box.add_child(bar_bg)
	_hud_batt_text = Label.new()
	batt_box.add_child(_hud_batt_text)
	h.add_child(batt_box)
	_hud_party = Label.new()
	h.add_child(_hud_party)
	_hud_objective = Label.new()
	_hud_objective.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hud_objective.offset_left = 10
	_hud_objective.offset_top = -30
	_hud_objective.offset_right = 470
	_hud_objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_objective.add_theme_color_override("font_color", Color(0.85, 0.95, 0.8))
	layer.add_child(_hud_objective)

func _process(_delta: float) -> void:
	if map_data.is_empty():
		return
	_hud_map.text = str(map_data.get("display_name", GameState.current_map_id)).to_upper()
	var b := GameState.battery()
	_hud_batt_fg.size.x = 120.0 * b / 100.0
	_hud_batt_fg.color = Color(0.95, 0.35, 0.25) if b <= 15.0 else Color(0.45, 0.95, 0.4)
	_hud_batt_text.text = "%d%% %s" % [int(round(b)), str(GameState.device_state.get("power_mode", "stable")).to_upper()]
	_hud_objective.text = "▸ " + GameState.objective_text
	var m := GameState.active_mumon()
	_hud_party.text = ("%s Lv%d HP %d/%d" % [str(m.get("display_name", "?")), int(m.get("level", 0)),
		int(m.get("hp", 0)), int(m.get("max_hp", 0))]) if not m.is_empty() else "NO MUMON"

# --- pause menu ------------------------------------------------------------------------

func _build_pause() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 30
	add_child(_pause_layer)
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.position = Vector2(-230, -190)
	_pause_panel.size = Vector2(460, 380)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.06, 0.045, 0.98)
	sb.border_color = Color(0.6, 0.9, 0.6)
	sb.set_border_width_all(2)
	_pause_panel.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	_pause_panel.add_child(v)
	var title := Label.new()
	title.text = "GREEN PAK — PAUSE"
	v.add_child(title)
	var row := HBoxContainer.new()
	v.add_child(row)
	for label in ["GOALS", "ITEMS", "PARTY", "SAVE", "RESUME"]:
		var b := Button.new()
		b.text = label
		b.pressed.connect(_pause_action.bind(label))
		row.add_child(b)
	_pause_content = RichTextLabel.new()
	_pause_content.custom_minimum_size = Vector2(430, 210)
	_pause_content.fit_content = false
	v.add_child(_pause_content)
	_pause_items_box = VBoxContainer.new()
	v.add_child(_pause_items_box)
	_pause_layer.add_child(_pause_panel)
	_pause_panel.visible = false

func _open_pause() -> void:
	_paused = true
	_pause_panel.visible = true
	_pause_action("GOALS")

func _close_pause() -> void:
	_paused = false
	_pause_panel.visible = false

func _pause_action(action: String) -> void:
	for c in _pause_items_box.get_children():
		c.queue_free()
	match action:
		"GOALS":
			var txt := "[b]OBJECTIVE[/b]\n%s\n\n[b]HISTORY[/b]\n" % GameState.objective_text
			for h in GameState.objective_history:
				txt += "· %s\n" % str(h)
			txt += "\n[b]RELICS[/b]: %s\n[b]SHAME[/b]: %d" % [", ".join(GameState.relics) if not GameState.relics.is_empty() else "none", GameState.shame]
			_pause_content.text = txt
		"ITEMS":
			_pause_content.text = "[b]ITEMS[/b] — pick one to use it in the field."
			if GameState.inventory.is_empty():
				_pause_content.text += "\n(empty)"
			for item_id in GameState.inventory:
				var rec := DataRegistry.get_rec("items", item_id)
				var b := Button.new()
				b.text = "%s x%d — %s" % [str(rec.get("name", item_id)), GameState.item_count(item_id), str(rec.get("effect", "field use"))]
				b.pressed.connect(_use_field_item.bind(item_id))
				_pause_items_box.add_child(b)
		"PARTY":
			var txt := "[b]PARTY[/b]\n"
			for m in GameState.party:
				txt += "%s Lv%d — HP %d/%d — moves: %s\n" % [str(m.get("display_name", "?")), int(m.get("level", 0)),
					int(m.get("hp", 0)), int(m.get("max_hp", 0)), ", ".join(m.get("moves", []))]
			txt += "\n[b]RESERVE[/b]: %d Mumon" % GameState.reserve.size()
			_pause_content.text = txt
		"SAVE":
			if GameState.battery() >= PressureService.FIELD_SAVE_COST:
				GameState.add_battery(-PressureService.FIELD_SAVE_COST)
				if GameState.save_game():
					_pause_content.text = "[b]SAVED[/b] — field save burned %d battery." % int(PressureService.FIELD_SAVE_COST)
				else:
					_pause_content.text = "[b]SAVE FAILED[/b]"
			else:
				_pause_content.text = "Not enough battery to burn a field save."
		"RESUME":
			_close_pause()

func _use_field_item(item_id: String) -> void:
	var rec := DataRegistry.get_rec("items", item_id)
	match str(rec.get("effect", "")):
		"restore_charge_small":
			if GameState.remove_item(item_id):
				GameState.add_battery(15.0)
		"restore_charge_medium":
			if GameState.remove_item(item_id):
				GameState.add_battery(30.0)
		"heal_small":
			if GameState.remove_item(item_id):
				var m := GameState.active_mumon()
				if not m.is_empty():
					m["hp"] = mini(int(m["max_hp"]), int(m["hp"]) + 10)
		"lower_slime_pressure":
			if GameState.remove_item(item_id):
				GameState.maintenance_state["slime"] = maxi(0, int(GameState.maintenance_state.get("slime", 0)) - 4)
		"lower_bug_pressure":
			if GameState.remove_item(item_id):
				GameState.maintenance_state["bugs"] = maxi(0, int(GameState.maintenance_state.get("bugs", 0)) - 4)
		_:
			_pause_content.text = "%s can't be used from the field menu." % str(rec.get("name", item_id))
			return
	_pause_action("ITEMS")
