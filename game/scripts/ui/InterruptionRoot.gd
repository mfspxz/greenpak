extends Control
## InterruptionRoot (RFC-GAME-0044 STEP-007 / RFC-GAME-0047 shell
## pattern): shown when battery pressure interrupts play. The player
## can burn a battery item, return once charge exists, or — dead with
## nothing left — take the custody fallback to Dustcourt with shame.
## Exiting always arms the interruption cooldown so play doesn't
## instantly re-trigger.

const AudioService := preload("res://scripts/services/AudioService.gd")
const COOLDOWN_STEPS := 60
const FALLBACK_BATTERY := 12.0

var _status: Label
var _actions: VBoxContainer
var _payload: Dictionary
var _audio: AudioStreamPlayer

func _ready() -> void:
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_payload = SceneRouter.payload
	GameState.set_flag("first_interruption_seen", true)
	AudioService.play_cue("cue_interruption_sting", _audio)
	_build_ui()
	_refresh()
	print("[Interruption] shown battery=", GameState.battery())

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.03, 0.03)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var title := Label.new()
	title.text = "⚠ INTERRUPTION — CHARGE CUSTODY"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.55, 0.4))
	title.position = Vector2(40, 48)
	add_child(title)
	_status = Label.new()
	_status.position = Vector2(40, 110)
	_status.size = Vector2(560, 120)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_actions = VBoxContainer.new()
	_actions.position = Vector2(40, 250)
	_actions.size = Vector2(420, 260)
	_actions.add_theme_constant_override("separation", 10)
	add_child(_actions)

func _mk_button(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 44)
	b.pressed.connect(cb)
	_actions.add_child(b)

func _refresh() -> void:
	for c in _actions.get_children():
		c.queue_free()
	var b := GameState.battery()
	var mode := str(GameState.device_state.get("power_mode", "stable"))
	_status.text = "Battery %d%% — power mode: %s.\nThe Pak sputters. Custody of the charge is in question.\nBurn a battery to keep moving, or crawl back to Dustcourt." % [int(round(b)), mode.to_upper()]
	if GameState.item_count("bio_battery") > 0:
		_mk_button("BURN BIO BATTERY (+30)", func() -> void:
			GameState.remove_item("bio_battery")
			GameState.add_battery(30.0)
			_refresh())
	if GameState.item_count("battery_cell") > 0:
		_mk_button("BURN BATTERY CELL (+15)", func() -> void:
			GameState.remove_item("battery_cell")
			GameState.add_battery(15.0)
			_refresh())
	if GameState.battery() > 0.0:
		_mk_button("RETURN TO THE FIELD", _exit_to_field)
	else:
		_mk_button("CUSTODY FALLBACK → DUSTCOURT (shame +1)", _custody_fallback)

func _exit_to_field() -> void:
	GameState.interruption_cooldown_steps = COOLDOWN_STEPS
	SceneRouter.go("overworld", {"map_id": str(_payload.get("return_map_id", GameState.current_map_id)),
		"pos": _payload.get("return_pos", [GameState.player_position.x, GameState.player_position.y])})

func _custody_fallback() -> void:
	GameState.interruption_cooldown_steps = COOLDOWN_STEPS
	GameState.shame += 1
	GameState.set_battery(FALLBACK_BATTERY)
	GameState.heal_party_full()
	GameState.set_objective("Recovered by custody fallback. Recharge and try again.")
	SceneRouter.go("overworld", {"map_id": "dustcourt", "pos": [20, 72]})

# Debug / harness API: burn a battery if held, else return, else fallback.
func debug_exit_via_best_option() -> String:
	if GameState.item_count("bio_battery") > 0:
		GameState.remove_item("bio_battery")
		GameState.add_battery(30.0)
		_exit_to_field()
		return "burned bio_battery, returned"
	if GameState.item_count("battery_cell") > 0:
		GameState.remove_item("battery_cell")
		GameState.add_battery(15.0)
		_exit_to_field()
		return "burned battery_cell, returned"
	if GameState.battery() > 0.0:
		_exit_to_field()
		return "returned on remaining charge"
	_custody_fallback()
	return "custody fallback"
