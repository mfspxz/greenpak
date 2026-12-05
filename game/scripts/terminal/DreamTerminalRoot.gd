extends Control
## DreamTerminalRoot (RFC-GAME-0044 STEP-008): the terminal mini-shell.
## Verbs: LOOK / ASK / TAKE / PLUG / WAIT / HELP. Authored responses;
## invalid input returns readable failure text, never silence.
## Reachable from the title screen (T) and returns along
## SceneRouter.return_to.

var _log: RichTextLabel
var _input: LineEdit

const RESPONSES := {
	"look": "TERMINAL: You are looking at a maintenance terminal that dreams in green.\nA charge ledger blinks. Somewhere below, the archive breathes.",
	"ask": "TERMINAL: You ask about custody. The terminal answers in printouts:\n'CHARGE IS A PROMISE. KEEP THE RECEIPT.'",
	"take": "TERMINAL: You take a printed receipt. It reads: WITNESS — MIA WAS HERE.\n(It goes in the archive of true things.)",
	"plug": "TERMINAL: You seat the cable. The Pak hums a half-step happier.\nSomewhere a slug approves.",
	"wait": "TERMINAL: You wait. The cursor blinks. The dream does not hurry.",
	"help": "TERMINAL: verbs — LOOK / ASK / TAKE / PLUG / WAIT / HELP. X or ESC leaves.",
}

func _ready() -> void:
	GameState.set_flag("first_terminal_seen", true)
	_build_ui()
	_print_line("GREEN PAK DREAM TERMINAL — session open. Type HELP.")
	print("[Terminal] opened")

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.05, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_log = RichTextLabel.new()
	_log.position = Vector2(24, 20)
	_log.size = Vector2(592, 480)
	_log.scroll_following = true
	add_child(_log)
	_input = LineEdit.new()
	_input.position = Vector2(24, 512)
	_input.size = Vector2(592, 40)
	_input.placeholder_text = "> type a verb…"
	_input.text_submitted.connect(_on_submit)
	add_child(_input)
	_input.grab_focus()

func _print_line(t: String) -> void:
	_log.text += t + "\n"

func _on_submit(text: String) -> void:
	var cmd := text.strip_edges().to_lower()
	_input.clear()
	_print_line("> " + cmd.to_upper())
	if cmd.is_empty():
		return
	if cmd in ["exit", "quit", "leave"]:
		_exit()
		return
	if RESPONSES.has(cmd):
		_print_line(RESPONSES[cmd])
		if cmd == "look":
			GameState.set_flag("terminal_looked", true)
		if cmd == "plug":
			GameState.add_battery(2.0)
	else:
		_print_line("TERMINAL: '%s' is not a verb it knows. It prints your word back, underlined, like a teacher. Try HELP." % cmd.to_upper())

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		_exit()

func _exit() -> void:
	var back := SceneRouter.return_to if not SceneRouter.return_to.is_empty() else "title"
	SceneRouter.return_to = ""
	SceneRouter.go(back)

# Debug / harness API.
func debug_submit(cmd: String) -> void:
	_on_submit(cmd)

func debug_exit() -> void:
	_exit()
