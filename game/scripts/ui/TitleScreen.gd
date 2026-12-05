extends Control
## TitleScreen (RFC-GAME-0047 UI-047-001 + SYS-047-004; corpus README):
## start path, continue (save-aware), Mumon Dex, options/credits stubs,
## and the title-only hidden hooks: P hidden placeholder, T terminal,
## D debug menu. No final art required: Mia title art is the recovered
## corpus image; everything else is labeled placeholder.

const AudioService := preload("res://scripts/services/AudioService.gd")

var _buttons: Array[Button] = []
var _selected: int = 0
var _panel: PanelContainer = null
var _panel_text: RichTextLabel = null
var _audio: AudioStreamPlayer

func _ready() -> void:
	_audio = AudioStreamPlayer.new()
	add_child(_audio)
	_build_ui()
	AudioService.play_cue("cue_title", _audio)
	_refresh_menu()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.09, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Handheld shell frame.
	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 24
	frame.offset_top = 20
	frame.offset_right = -24
	frame.offset_bottom = -20
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.14, 0.10)
	sb.border_color = Color(0.45, 0.75, 0.45)
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(18)
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.add_child(v)

	var authority := Label.new()
	authority.text = "LICENSED BY NOBODY  //  CUSTODY CARTRIDGE No.27  //  FAKE CARTRIDGE AUTHORITY"
	authority.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	authority.add_theme_color_override("font_color", Color(0.55, 0.75, 0.55))
	v.add_child(authority)

	var art := TextureRect.new()
	art.custom_minimum_size = Vector2(150, 150)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tex := load("res://assets/placeholders/mia/mia_title.png") as Texture2D
	if tex != null:
		art.texture = tex
	v.add_child(art)

	var logo := Label.new()
	logo.text = "MIA ZAHOLE"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_theme_font_size_override("font_size", 52)
	logo.add_theme_color_override("font_color", Color(0.72, 1.0, 0.62))
	v.add_child(logo)

	var sub := Label.new()
	sub.text = "GREEN PAK EDUSHUN"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 24)
	sub.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	v.add_child(sub)

	var menu := VBoxContainer.new()
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	menu.add_theme_constant_override("separation", 4)
	v.add_child(menu)
	_add_button(menu, "NEW GAME", press_new_game)
	_add_button(menu, "CONTINUE", press_continue)
	_add_button(menu, "MUMON DEX", _show_dex)
	_add_button(menu, "OPTIONS", _show_options)
	_add_button(menu, "CREDITS", _show_credits)

	var hint := Label.new()
	hint.text = "Arrows/WASD + Z: select    (title secrets: P / T / D — dev hooks)"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color(0.5, 0.6, 0.5))
	v.add_child(hint)

	var build := Label.new()
	build.text = "RECONSTRUCTION BUILD — built Dec 2026 from the recovered data corpus.\nNot the lost original project."
	build.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build.add_theme_color_override("font_color", Color(0.45, 0.5, 0.45))
	v.add_child(build)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-260, -170)
	_panel.size = Vector2(520, 340)
	_panel.visible = false
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.04, 0.07, 0.05, 0.97)
	psb.border_color = Color(0.6, 0.9, 0.6)
	psb.set_border_width_all(2)
	_panel.add_theme_stylebox_override("panel", psb)
	_panel_text = RichTextLabel.new()
	_panel_text.fit_content = false
	_panel.add_child(_panel_text)
	add_child(_panel)

func _add_button(parent: Container, text: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(260, 34)
	b.pressed.connect(fn)
	parent.add_child(b)
	_buttons.append(b)

func _refresh_menu() -> void:
	# CONTINUE is a readable disabled state until a save exists (RFC-0047).
	_buttons[1].disabled = not GameState.save_exists()
	_buttons[1].text = "CONTINUE" if not _buttons[1].disabled else "CONTINUE (no save)"
	for i in _buttons.size():
		_buttons[i].modulate = Color(1.4, 1.4, 1.2) if i == _selected else Color.WHITE
	_buttons[_selected].grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible:
		if event.is_action_pressed("cancel") or event.is_action_pressed("interact"):
			_panel.visible = false
			_refresh_menu()
		return
	if event.is_action_pressed("move_down"):
		_selected = mini(_selected + 1, _buttons.size() - 1)
		_refresh_menu()
	elif event.is_action_pressed("move_up"):
		_selected = maxi(_selected - 1, 0)
		_refresh_menu()
	elif event.is_action_pressed("title_hidden"):
		SceneRouter.go("hidden")
	elif event.is_action_pressed("title_terminal"):
		SceneRouter.return_to = "title"
		SceneRouter.go("terminal")
	elif event.is_action_pressed("title_debug"):
		SceneRouter.return_to = "title"
		SceneRouter.go("debug")

# --- player paths --------------------------------------------------------------

func press_new_game() -> void:
	GameState.new_game()
	SceneRouter.go("overworld", {"map_id": "dustcourt", "intro": true})

func press_continue() -> void:
	if GameState.load_game():
		SceneRouter.go("overworld", {"map_id": GameState.current_map_id,
			"pos": [GameState.player_position.x, GameState.player_position.y]})

func _show_dex() -> void:
	var lines: Array = ["[b]MUMON DEX[/b] — %d species on record\n" % DataRegistry.group("species").count()]
	var n := 0
	for sp in DataRegistry.all_rec("species"):
		n += 1
		var seen := "seen" if GameState.discovered_species.has(sp["id"]) else "----"
		lines.append("%03d  %-22s %-6s [%s]" % [n, str(sp.get("display_name", sp["id"])), str(sp.get("type_category", "")), seen])
	_panel_text.text = "\n".join(lines)
	_panel.visible = true

func _show_options() -> void:
	_panel_text.text = "[b]OPTIONS[/b] (shell settings stub)\n\nText speed: %s\nVolume: %d\n\nOptions are readable placeholders for the first-hour slice." % [
		str(GameState.options.get("text_speed", "mid")), int(GameState.options.get("volume", 5))]
	_panel.visible = true

func _show_credits() -> void:
	_panel_text.text = "[b]CREDITS[/b]\n\nMIA ZAHOLE: GREEN PAK EDUSHUN\nDesign + data: Zachary Cameron (recovered corpus, Apr–May 2026)\nReconstruction build: Dec 2026, from INV-2026-004 evidence.\n\nThe handheld layer is the lie."
	_panel.visible = true
