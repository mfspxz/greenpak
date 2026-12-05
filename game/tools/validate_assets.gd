extends SceneTree
## validate_assets (RFC-GAME-0091): every asset path the code loads at
## runtime must exist on disk. Audio cue files are allowed to be
## missing — RFC-GAME-0047 makes the audio layer placeholder-safe by
## design — but they are counted and named.
##
## Run: godot --headless --path game --script res://tools/validate_assets.gd

const REQUIRED := [
	"res://assets/placeholders/mia/mia_title.png",
	"res://assets/placeholders/mia/mia_chibi.png",
	"res://assets/placeholders/mia/mia_silhouette.png",
	"res://assets/placeholders/ui/title_shell.png",
	"res://assets/placeholders/ui/logo_slot.png",
	"res://assets/placeholders/ui/overworld_menu_reference.png",
	"res://assets/placeholders/mumons/mumon_rough_1.png",
	"res://assets/placeholders/mumons/mumon_rough_2.png",
	"res://assets/placeholders/mumons/mumon_rough_3.png",
	"res://assets/placeholders/tiles/tile_floor.png",
	"res://assets/placeholders/tiles/tile_wall.png",
	"res://assets/placeholders/tiles/tile_grime.png",
	"res://assets/placeholders/fx/slime_splat.png",
	"res://icon.svg",
]

func _init() -> void:
	var missing := 0
	for p in REQUIRED:
		if FileAccess.file_exists(p):
			print("[validate_assets] OK   ", p)
		else:
			missing += 1
			printerr("[validate_assets] MISS ", p)
	# Audio cues: report placeholder coverage, never fatal.
	var cues_text := FileAccess.get_file_as_string("res://data/audio/cues.json")
	var cues: Variant = JSON.parse_string(cues_text)
	var cue_total := 0
	var cue_missing := 0
	if cues is Dictionary:
		for id in cues:
			cue_total += 1
			var f := str(cues[id].get("file", ""))
			if f.is_empty() or not FileAccess.file_exists(f):
				cue_missing += 1
	print("[validate_assets] audio cues: %d total, %d without files (placeholder-safe per RFC-0047)" % [cue_total, cue_missing])
	print("[validate_assets] missing_required=%d verdict=%s" % [missing, "FAIL" if missing > 0 else "PASS"])
	quit(1 if missing > 0 else 0)
