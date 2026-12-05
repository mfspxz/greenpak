extends CanvasLayer
## DialogueBox: bottom-panel dialogue used by the overworld for NPC
## dialogue (data/dialogue) and event "say" steps (data/events).
## Lines advance with the interact action; emits `finished` at the end.

signal finished

var _lines: Array = []
var _index: int = 0
var _panel: PanelContainer
var _label: RichTextLabel
var active: bool = false

func _ready() -> void:
	layer = 10
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 16
	_panel.offset_right = -16
	_panel.offset_top = -108
	_panel.offset_bottom = -12
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.04, 0.96)
	sb.border_color = Color(0.6, 0.9, 0.6)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_panel.add_theme_stylebox_override("panel", sb)
	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_panel.add_child(_label)
	add_child(_panel)
	_panel.visible = false

func show_lines(lines: Array) -> void:
	_lines = lines.duplicate()
	_index = 0
	active = true
	_panel.visible = true
	_show_current()

func _show_current() -> void:
	if _index >= _lines.size():
		close()
		return
	_label.text = str(_lines[_index]) + "\n[color=#7dd069]Z ▸[/color]"

func advance() -> void:
	if not active:
		return
	_index += 1
	_show_current()

func close() -> void:
	active = false
	_panel.visible = false
	finished.emit()

func _unhandled_input(event: InputEvent) -> void:
	if active and event.is_action_pressed("interact"):
		advance()
		get_viewport().set_input_as_handled()
