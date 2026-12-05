extends Control
## HiddenGlitchPlaceholder (RFC-GAME-0047 SYS-047-004): the secret title
## path loads a NEUTRAL placeholder only. No final hidden content.

func _ready() -> void:
	GameState.set_flag("hidden_placeholder_seen", true)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.01, 0.02)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var label := Label.new()
	label.text = "░▒▓ HIDDEN PLACEHOLDER ▓▒░\n\nThe truth layer is not in this build.\nThis room is a labeled placeholder — nothing final hides here.\n\n[ X ] return to title"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.position = Vector2(-240, -70)
	label.size = Vector2(480, 140)
	label.add_theme_color_override("font_color", Color(0.65, 0.95, 0.75))
	add_child(label)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel") or event.is_action_pressed("interact"):
		SceneRouter.go("title")
