extends Node
## SmokeHarness bootstrap: when this scene is passed as the launch
## scene, the real main scene (Boot) never runs — so park the driver
## on the root viewport (scene changes only free current_scene),
## then hand over to Boot. The driver runs the RFC-GAME-0044 route
## from outside the swapped scenes.

func _ready() -> void:
	var driver := Node.new()
	driver.name = "HarnessDriver"
	driver.set_script(load("res://tests/scene_flow/harness_driver.gd"))
	get_tree().root.add_child.call_deferred(driver)
	get_tree().change_scene_to_file.call_deferred("res://scenes/boot/Boot.tscn")
