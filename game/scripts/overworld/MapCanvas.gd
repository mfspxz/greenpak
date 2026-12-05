extends Node2D
## MapCanvas: draws one map from its recovered data record — bounds
## floor in the map's own bg/accent colors, encounter-zone tint, exit
## pads, boss-trigger pad, heal markers. Deliberately rough
## (RFC: world stays rough on purpose; Mia is the premium lane).

var map_data: Dictionary = {}

func set_map(m: Dictionary) -> void:
	map_data = m
	queue_redraw()

func _col(arr: Array, a: float = 1.0) -> Color:
	if arr.size() < 3:
		return Color(0.2, 0.3, 0.2, a)
	return Color(float(arr[0]) / 255.0, float(arr[1]) / 255.0, float(arr[2]) / 255.0, a)

func _rect(r: Array) -> Rect2:
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))

func _draw() -> void:
	if map_data.is_empty():
		return
	# Whole handheld field, then the walkable bounds.
	draw_rect(Rect2(0, 0, 160, 144), Color(0.015, 0.02, 0.018))
	var bounds := _rect(map_data.get("bounds", [8, 14, 144, 106]))
	var bg := _col(map_data.get("bg_color", [24, 39, 33]))
	var accent := _col(map_data.get("accent_color", [70, 99, 80]))
	draw_rect(bounds, bg)
	draw_rect(bounds, accent, false, 1.0)
	# Deterministic grime dots from the map id (stable per map).
	var seed := 0
	for ch in str(map_data.get("id", "")).to_ascii_buffer():
		seed = (seed * 31 + int(ch)) % 100000
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for i in 90:
		var p := Vector2(bounds.position.x + rng.randf() * bounds.size.x,
			bounds.position.y + rng.randf() * bounds.size.y)
		draw_rect(Rect2(p, Vector2(2, 2)), accent.darkened(0.35))
	# Encounter zones: tall-grass tint.
	for z in map_data.get("encounter_zones", []):
		draw_rect(_rect(z.get("rect", [0, 0, 0, 0])), Color(0.35, 0.65, 0.3, 0.28))
	# Exits: accent pads.
	for ex in map_data.get("exits", []):
		draw_rect(_rect(ex.get("rect", [0, 0, 0, 0])), accent.lightened(0.25))
	# Boss trigger: warning pad.
	var boss: Dictionary = map_data.get("boss_trigger", {})
	if not boss.is_empty():
		draw_rect(_rect(boss.get("rect", [0, 0, 0, 0])), Color(0.65, 0.25, 0.2, 0.5))
	# Heal spots: pale cross markers.
	for h in map_data.get("heals", []):
		var pos: Array = h.get("pos", [0, 0])
		var r := Rect2(float(pos[0]), float(pos[1]), 10, 10)
		draw_rect(r, Color(0.75, 0.95, 0.85, 0.35))
