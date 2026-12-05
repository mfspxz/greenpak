extends Node
## EventService (RFC-GAME-0048 ENG-048-003): runs data/events step
## lists against GameState. Step types in the corpus: say, give_item,
## set_flag, set_objective, start_battle. A start_battle step suspends
## the event into GameState.pending_event; OverworldRoot resumes it
## when the battle returns (win -> continue, anything else -> abort).

signal event_finished(event_id: String, completed: bool)

var _dialogue = null
var _event_id: String = ""
var _steps: Array = []
var _index: int = 0
var _ctx: Dictionary = {}
var running: bool = false

func setup(dialogue) -> void:
	_dialogue = dialogue

func run_event(event_id: String, ctx: Dictionary = {}) -> void:
	var ev := DataRegistry.get_rec("events", event_id)
	if ev.is_empty():
		push_warning("[EventService] unknown event: %s" % event_id)
		event_finished.emit(event_id, false)
		return
	_event_id = event_id
	_steps = ev.get("steps", [])
	_ctx = ctx
	_index = 0
	running = true
	print("[EventService] run ", event_id, " steps=", _steps.size())
	_advance()

func resume_pending(won: bool) -> void:
	var pending: Dictionary = GameState.pending_event
	if pending.is_empty():
		return
	_event_id = str(pending.get("event_id", ""))
	var ev := DataRegistry.get_rec("events", _event_id)
	_steps = ev.get("steps", [])
	_ctx = pending.get("ctx", {})
	_index = int(pending.get("next_index", 0))
	GameState.pending_event = {}
	running = true
	if won:
		_advance()
	else:
		_finish(false)

func _advance() -> void:
	while _index < _steps.size():
		var step: Dictionary = _steps[_index]
		match str(step.get("type", "")):
			"say":
				var lines: Array = []
				while _index < _steps.size() and str(_steps[_index].get("type", "")) == "say":
					var s: Dictionary = _steps[_index]
					lines.append("%s: %s" % [str(s.get("speaker", "")), str(s.get("text", ""))])
					_index += 1
				_say(lines)
				return
			"give_item":
				var item_id := str(step.get("item_id", ""))
				var count := int(step.get("count", 1))
				GameState.add_item(item_id, count)
				_index += 1
				var iname := str(DataRegistry.get_rec("items", item_id).get("name", item_id))
				_say(["Received %s x%d." % [iname, count]])
				return
			"set_flag":
				GameState.set_flag(str(step.get("flag_id", "")), true)
				_index += 1
			"set_objective":
				GameState.set_objective(str(step.get("text", "")))
				_index += 1
			"start_battle":
				var trainer_id := str(step.get("trainer_id", ""))
				GameState.pending_event = {"event_id": _event_id, "next_index": _index + 1, "ctx": _ctx}
				running = false
				SceneRouter.go("battle", {
					"trainer_id": trainer_id,
					"return_map_id": GameState.current_map_id,
					"return_pos": [GameState.player_position.x, GameState.player_position.y],
					"event_context": _event_id,
				})
				return
			_:
				push_warning("[EventService] unknown step type in %s: %s" % [_event_id, str(step.get("type", ""))])
				_index += 1
	_finish(true)

func _say(lines: Array) -> void:
	if _dialogue == null:
		_advance()
		return
	if not _dialogue.finished.is_connected(_on_dialogue_finished):
		_dialogue.finished.connect(_on_dialogue_finished)
	_dialogue.show_lines(lines)

func _on_dialogue_finished() -> void:
	if running:
		_advance()

func _finish(completed: bool) -> void:
	running = false
	if completed:
		for f in _ctx.get("completion_flags", []):
			GameState.set_flag(str(f), true)
		var once := str(_ctx.get("npc_once_flag", ""))
		if not once.is_empty():
			GameState.set_flag(once, true)
	print("[EventService] finished ", _event_id, " completed=", completed)
	event_finished.emit(_event_id, completed)
