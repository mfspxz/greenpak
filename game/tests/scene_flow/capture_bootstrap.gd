extends Node
## CaptureTool: screenshot evidence for the build receipts. Runs the
## real game under a virtual display (xvfb-run, NOT --headless) and
## saves PNG captures of title, overworld, battle and terminal to
## ~/workspace/greenpak/receipts/.
##
## Run: xvfb-run -a -s "-screen 0 1280x720x24" \
##   engine/Godot_v4.3-stable_linux.x86_64 --path game \
##   res://tests/scene_flow/CaptureTool.tscn -- --smoke

func _ready() -> void:
	var driver := Node.new()
	driver.name = "CaptureDriver"
	driver.set_script(load("res://tests/scene_flow/capture_driver.gd"))
	get_tree().root.add_child.call_deferred(driver)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot/Boot.tscn")
