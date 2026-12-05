extends Node
## DebugFlags autoload (RFC-GAME-0045): debug toggles, force events,
## smoke-test mode. Owns no production secrets.
## Also registers the project's input actions at runtime (keeps
## project.godot free of serialized InputEvent blobs) and parses
## command-line user args used by the verification harness:
##   --smoke            deterministic smoke mode (seeded RNG, no delays)
##   --auto-quit=<sec>  quit the game after N seconds (boot evidence)

var smoke_mode: bool = false
var auto_quit_seconds: float = 0.0
var force_encounter: bool = false
var show_debug_overlay: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _quit_timer: float = 0.0

func _ready() -> void:
	_register_input()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "--smoke":
			smoke_mode = true
		elif a.begins_with("--auto-quit="):
			auto_quit_seconds = float(a.trim_prefix("--auto-quit="))
	if smoke_mode:
		rng.seed = 20261205
	else:
		rng.randomize()
	print("[DebugFlags] smoke_mode=", smoke_mode, " auto_quit=", auto_quit_seconds)

func _process(delta: float) -> void:
	if auto_quit_seconds > 0.0:
		_quit_timer += delta
		if _quit_timer >= auto_quit_seconds:
			print("[DebugFlags] auto-quit after ", auto_quit_seconds, "s")
			get_tree().quit()

func _key_event(physical: int = 0, keycode: int = 0) -> InputEventKey:
	var e := InputEventKey.new()
	if physical != 0:
		e.physical_keycode = physical
	if keycode != 0:
		e.keycode = keycode
	return e

func _add(action: StringName, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for e in events:
		InputMap.action_add_event(action, e)

func _register_input() -> void:
	# Original control scheme (corpus README): arrows move, Z/Enter confirm,
	# X/Esc cancel, C pause menu, F1 debug; title hooks P / T / D.
	_add(&"move_up", [_key_event(KEY_W, 0), _key_event(0, KEY_UP)])
	_add(&"move_down", [_key_event(KEY_S, 0), _key_event(0, KEY_DOWN)])
	_add(&"move_left", [_key_event(KEY_A, 0), _key_event(0, KEY_LEFT)])
	_add(&"move_right", [_key_event(KEY_D, 0), _key_event(0, KEY_RIGHT)])
	_add(&"interact", [_key_event(KEY_Z, 0), _key_event(0, KEY_ENTER), _key_event(0, KEY_KP_ENTER), _key_event(0, KEY_SPACE)])
	_add(&"cancel", [_key_event(KEY_X, 0), _key_event(0, KEY_ESCAPE)])
	_add(&"pause_menu", [_key_event(KEY_C, 0)])
	_add(&"debug_menu", [_key_event(0, KEY_F1)])
	_add(&"title_hidden", [_key_event(KEY_P, 0)])
	_add(&"title_terminal", [_key_event(KEY_T, 0)])
	_add(&"title_debug", [_key_event(KEY_D, 0)])
