extends Control
## Boot (RFC-GAME-0045 ENG-045-001): validates project boot, then loads
## the title scene. Smoke mode skips the boot delay entirely.

var _advanced := false

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.025)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var label := Label.new()
	label.text = "GREEN PAK BOOT\nMIA ZAHOLE: GREEN PAK EDUSHUN\n(reconstruction build)\n\nspecies %d / moves %d / maps %d — validation errors: %d" % [
		DataRegistry.group("species").count(), DataRegistry.group("moves").count(),
		DataRegistry.group("maps").count(), DataRegistry.validation_errors.size()]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.position = Vector2(-220, -60)
	label.size = Vector2(440, 120)
	add_child(label)
	if DebugFlags.smoke_mode:
		_advance.call_deferred()
	else:
		get_tree().create_timer(1.2).timeout.connect(_advance)

func _advance() -> void:
	if _advanced:
		return
	_advanced = true
	SceneRouter.go("title")
