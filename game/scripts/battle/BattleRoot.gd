extends Control
## BattleRoot (RFC-GAME-0051 scene shell): presents BattleService
## state — enemy plate with the species' own visual_color/visual_token
## (corpus data carries the look; no per-species art files needed),
## party plate, message log, and the FIGHT / CUP / ITEM / FLEE band.
## On a terminal state, Z returns along the RFC-0044 payload contract.

const BattleService := preload("res://scripts/battle/BattleService.gd")
const AudioService := preload("res://scripts/services/AudioService.gd")

var svc: BattleService
var _log_label: RichTextLabel
var _enemy_name: Label
var _enemy_hp_fg: ColorRect
var _enemy_sprite: ColorRect
var _enemy_token: Label
var _party_label: Label
var _band: HBoxContainer
var _audio: AudioStreamPlayer
var _payload: Dictionary

func _ready() -> void:
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_payload = SceneRouter.payload
	svc = BattleService.new()
	_build_ui()
	svc.setup(_payload)
	AudioService.play_cue("cue_battle_start", _audio)
	_refresh()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.045)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Enemy plate (top-left).
	var plate := PanelContainer.new()
	plate.position = Vector2(24, 20)
	plate.size = Vector2(300, 92)
	add_child(plate)
	var ev := VBoxContainer.new()
	plate.add_child(ev)
	_enemy_name = Label.new()
	ev.add_child(_enemy_name)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.3, 0.1, 0.1)
	bar_bg.custom_minimum_size = Vector2(270, 10)
	bar_bg.clip_contents = true
	_enemy_hp_fg = ColorRect.new()
	_enemy_hp_fg.color = Color(0.5, 0.95, 0.4)
	_enemy_hp_fg.size = Vector2(270, 10)
	bar_bg.add_child(_enemy_hp_fg)
	ev.add_child(bar_bg)
	# Enemy sprite (top-right): species color block + visual token.
	_enemy_sprite = ColorRect.new()
	_enemy_sprite.position = Vector2(420, 24)
	_enemy_sprite.size = Vector2(150, 110)
	add_child(_enemy_sprite)
	_enemy_token = Label.new()
	_enemy_token.add_theme_font_size_override("font_size", 28)
	_enemy_token.add_theme_color_override("font_color", Color(0.02, 0.03, 0.02))
	_enemy_token.position = Vector2(8, 36)
	_enemy_sprite.add_child(_enemy_token)
	# Mia chibi (bottom-left, recovered art) + party plate.
	# Mia plate art: the corpus file named mia_chibi.png is actually the
	# concept board (title/battle/cutscene mockups), not a sprite — the
	# battle screen uses the drawn silhouette placeholder instead.
	var mia := TextureRect.new()
	var tex := load("res://assets/placeholders/mia/mia_silhouette.png")
	if tex != null:
		mia.texture = tex
	mia.position = Vector2(36, 300)
	mia.custom_minimum_size = Vector2(90, 90)
	mia.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mia.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(mia)
	_party_label = Label.new()
	_party_label.position = Vector2(150, 300)
	_party_label.size = Vector2(440, 90)
	add_child(_party_label)
	# Log.
	_log_label = RichTextLabel.new()
	_log_label.position = Vector2(24, 400)
	_log_label.size = Vector2(592, 96)
	_log_label.scroll_following = true
	add_child(_log_label)
	# Command band.
	_band = HBoxContainer.new()
	_band.position = Vector2(24, 506)
	_band.size = Vector2(592, 56)
	_band.add_theme_constant_override("separation", 10)
	add_child(_band)
	_show_main_commands()

func _clear_band() -> void:
	for c in _band.get_children():
		c.queue_free()

func _band_button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 48)
	b.pressed.connect(cb)
	_band.add_child(b)

func _show_main_commands() -> void:
	_clear_band()
	if svc.is_finished():
		_band_button("▸ RETURN (Z)", _return)
		return
	_band_button("FIGHT", _show_moves)
	_band_button("CUP", func() -> void: svc.cmd_cup(); _refresh())
	_band_button("ITEM", _show_items)
	_band_button("FLEE", func() -> void: svc.cmd_flee(); _refresh())

func _show_moves() -> void:
	_clear_band()
	var mine := svc.player_mumon()
	for mv in mine.get("moves", []):
		var rec := DataRegistry.get_rec("moves", str(mv))
		_band_button(str(rec.get("name", mv)), func() -> void: svc.cmd_attack(str(mv)); _refresh())
	_band_button("BACK", _show_main_commands)

func _show_items() -> void:
	_clear_band()
	var any := false
	for item_id in ["battery_cell", "bio_battery", "snack_heal", "slime_patch"]:
		if GameState.item_count(item_id) > 0:
			any = true
			var rec := DataRegistry.get_rec("items", item_id)
			_band_button("%s x%d" % [str(rec.get("name", item_id)), GameState.item_count(item_id)],
				func() -> void: svc.cmd_item(item_id); _refresh())
	if not any:
		var l := Label.new()
		l.text = "No usable items."
		_band.add_child(l)
	_band_button("BACK", _show_main_commands)

func _refresh() -> void:
	var e := svc.enemy
	if not e.is_empty():
		_enemy_name.text = "%s  Lv%d   HP %d/%d" % [str(e.get("display_name", "?")), int(e.get("level", 1)), int(e.get("hp", 0)), int(e.get("max_hp", 1))]
		_enemy_hp_fg.size.x = 270.0 * float(e.get("hp", 0)) / maxf(1.0, float(e.get("max_hp", 1)))
		var sp := DataRegistry.get_rec("species", str(e.get("species_id", "")))
		var vc: Array = sp.get("visual_color", [150, 150, 150])
		_enemy_sprite.color = Color(float(vc[0]) / 255.0, float(vc[1]) / 255.0, float(vc[2]) / 255.0)
		_enemy_token.text = str(sp.get("visual_token", "?"))
	var mine := svc.player_mumon()
	_party_label.text = "MIA + %s  Lv%d\nHP %d/%d   BATT %d%%\nstate: %s   turn: %d" % [
		str(mine.get("display_name", "—")), int(mine.get("level", 0)),
		int(mine.get("hp", 0)), int(mine.get("max_hp", 1)),
		int(round(GameState.battery())), svc.state, svc.turn]
	_log_label.text = "\n".join(svc.log_lines.slice(maxi(0, svc.log_lines.size() - 7)))
	_show_main_commands()

func _unhandled_input(event: InputEvent) -> void:
	if svc != null and svc.is_finished() and (event.is_action_pressed("interact") or event.is_action_pressed("cancel")):
		_return()

func _return() -> void:
	var outcome := str(svc.result.get("battle_result", ""))
	if outcome == "interruption":
		SceneRouter.go("interruption", {"return_map_id": str(_payload.get("return_map_id", "dustcourt")),
			"return_pos": _payload.get("return_pos", [20, 72])})
	else:
		SceneRouter.go("overworld", {"map_id": str(_payload.get("return_map_id", "dustcourt")),
			"pos": _payload.get("return_pos", [20, 72])})

# --- debug / harness API -------------------------------------------------------------

func _best_move(mine: Dictionary) -> String:
	var moves: Array = mine.get("moves", ["slap"])
	var best := str(moves[0])
	var best_power := -1
	for mv in moves:
		var p := int(DataRegistry.get_rec("moves", str(mv)).get("power", 0))
		if p > best_power:
			best_power = p
			best = str(mv)
	return best

func debug_auto_battle(max_turns: int = 40) -> Dictionary:
	var turns := 0
	while not svc.is_finished() and turns < max_turns:
		var mine := svc.player_mumon()
		# Player-like sustain: patch up when badly hurt and a heal is held.
		if int(mine.get("hp", 0)) < int(mine.get("max_hp", 1)) * 0.35:
			if GameState.item_count("snack_heal") > 0:
				svc.cmd_item("snack_heal")
				turns += 1
				continue
			if GameState.item_count("slime_patch") > 0:
				svc.cmd_item("slime_patch")
				turns += 1
				continue
		svc.cmd_attack(_best_move(mine))
		turns += 1
	_refresh()
	return svc.result

func debug_weaken_then_catch(max_turns: int = 60) -> Dictionary:
	var turns := 0
	while not svc.is_finished() and turns < max_turns:
		var e := svc.enemy
		var frac := float(e.get("hp", 0)) / maxf(1.0, float(e.get("max_hp", 1)))
		var balls := GameState.item_count("pak_ball") + GameState.item_count("bell_ball") + GameState.item_count("scrap_ball")
		if frac <= 0.45 and balls > 0:
			svc.cmd_cup()
		elif frac <= 0.45 and balls <= 0:
			break
		else:
			svc.cmd_attack(_best_move(svc.player_mumon()))
		turns += 1
	if not svc.is_finished():
		return debug_auto_battle(max_turns)
	_refresh()
	return svc.result

func debug_return() -> void:
	_return()
