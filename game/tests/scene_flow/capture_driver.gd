extends Node
## CaptureDriver: walks title -> overworld -> battle -> terminal and
## saves a PNG at each stop. Lives on the root viewport so scene
## changes don't free it (same pattern as the smoke harness).

var _dir: String

func _ready() -> void:
	_dir = ProjectSettings.globalize_path("res://../receipts")
	DirAccess.make_dir_recursive_absolute(_dir)
	_run.call_deferred()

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

func _snap(name: String) -> void:
	await get_tree().create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := _dir.path_join(name)
	var err := img.save_png(path)
	print("[Capture] ", name, " -> ", path, " err=", err, " size=", img.get_size())

func _run() -> void:
	if not await _wait_scene("TitleScreen"):
		print("[Capture] FAIL: no title")
		get_tree().quit(1)
		return
	await _snap("shot_title.png")
	_scene().press_new_game()
	if not await _wait_scene("OverworldRoot"):
		print("[Capture] FAIL: no overworld")
		get_tree().quit(1)
		return
	var ow := _scene()
	# Close the intro dialogue for a clean shot.
	var rounds := 0
	while ow.debug_dialogue_active() and rounds < 30:
		ow.debug_advance_dialogue()
		await get_tree().create_timer(0.12).timeout
		rounds += 1
	await _snap("shot_overworld_dustcourt.png")
	# Travel to the Verge (Dustcourt itself has no encounter zones).
	for ex in ow.map_data.get("exits", []):
		if str(ex.get("target", "")) == "dustcourt_verge":
			ow.debug_goto_exit(str(ex.get("id", "")))
			break
	await get_tree().create_timer(0.3).timeout
	ow = _scene()
	DebugFlags.force_encounter = true
	ow.debug_place_in_first_zone()
	ow.debug_walk_steps(1)
	if await _wait_scene("BattleRoot", 10.0):
		await _snap("shot_battle.png")
		_scene().debug_return()
		await _wait_scene("OverworldRoot")
	SceneRouter.return_to = "overworld"
	SceneRouter.go("terminal")
	if await _wait_scene("DreamTerminalRoot", 10.0):
		_scene().debug_submit("look")
		await _snap("shot_terminal.png")
	print("[Capture] done")
	get_tree().quit(0)
