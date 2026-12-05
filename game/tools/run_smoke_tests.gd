extends SceneTree
## run_smoke_tests (RFC-GAME-0091 tool entry): the data + asset
## validators, runnable without launching the game. The scene-flow
## acceptance harness is a scene of its own:
##   godot --headless --path game res://tests/scene_flow/SmokeHarness.tscn -- --smoke
##
## Run: godot --headless --path game --script res://tools/run_smoke_tests.gd

func _init() -> void:
	var failures := 0
	var reg = load("res://scripts/data/DataRegistry.gd").new()
	reg.load_all()
	var fatal := 0
	for e in reg.validation_errors:
		if str(e.get("code", "")) != "ICEBOX_REF":
			fatal += 1
	print("[smoke] data validation fatal=%d (ICEBOX_REF findings reported by validate_data)" % fatal)
	failures += fatal
	# Scene resources parse + load. NOTE: in --script mode the scene
	# scripts report "Compilation failed" because autoload globals are
	# not bound in this context — script compilation is proven by the
	# real boot run and the scene-flow harness, not here.
	for path in ["res://scenes/boot/Boot.tscn", "res://scenes/title/TitleScreen.tscn",
			"res://scenes/title/HiddenGlitchPlaceholder.tscn", "res://scenes/overworld/OverworldRoot.tscn",
			"res://scenes/overworld/PlayerPawn.tscn", "res://scenes/battle/BattleRoot.tscn",
			"res://scenes/interruption/InterruptionRoot.tscn", "res://scenes/terminal/DreamTerminalRoot.tscn",
			"res://scenes/debug/DebugMenu.tscn"]:
		var ps: Resource = load(path)
		if ps == null:
			printerr("[smoke] scene failed to load: ", path)
			failures += 1
		else:
			print("[smoke] scene OK: ", path)
	print("[smoke] failures=%d verdict=%s" % [failures, "FAIL" if failures > 0 else "PASS"])
	quit(1 if failures > 0 else 0)
