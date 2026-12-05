extends Node
## DataRegistry autoload (RFC-GAME-0045/0046): owns loaded JSON content
## and validation errors. Never holds mutable game progress.
##
## Data source: the recovered GreenPAK corpus (INV-2026-004), copied
## verbatim into res://data/. List-shaped files load directly;
## dictionary-shaped files (encounters, dialogue, audio cues) are
## wrapped into records keyed by their dictionary key.

const ContentGroup := preload("res://scripts/data/ContentGroup.gd")
const ContentValidator := preload("res://scripts/data/ContentValidator.gd")

const LIST_GROUPS := {
	"species": "res://data/species/mvp_species.json",
	"moves": "res://data/moves/mvp_moves.json",
	"items": "res://data/items/mvp_items.json",
	"maps": "res://data/maps/mvp_maps.json",
	"trainers": "res://data/trainers/mvp_trainers.json",
	"events": "res://data/events/mvp_events.json",
	"dungeons": "res://data/dungeons/mvp_dungeons.json",
	"towns": "res://data/towns/mvp_towns.json",
	"routes": "res://data/routes/mvp_routes.json",
	"icebox": "res://data/icebox/icebox_species.json",
}

var groups: Dictionary = {}         # name -> ContentGroup
var encounters: Dictionary = {}     # map_id -> Array of encounter entries
var dialogue: Dictionary = {}       # dialogue_id -> Array of lines
var audio_cues: Dictionary = {}     # cue_id -> cue record
var validation_errors: Array = []
var loaded: bool = false

func _ready() -> void:
	load_all()

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		validation_errors.append({"code": "MISSING_FILE", "group": "", "id": "",
			"message": "data file not found: %s" % path})
		return null
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		validation_errors.append({"code": "PARSE_ERROR", "group": "", "id": "",
			"message": "JSON parse failed: %s" % path})
	return parsed

func load_all() -> void:
	groups.clear()
	validation_errors.clear()
	for gname in LIST_GROUPS:
		var grp := ContentGroup.new(gname)
		var data: Variant = _read_json(LIST_GROUPS[gname])
		if data is Array:
			for rec in data:
				if rec is Dictionary:
					grp.add_record(rec)
				else:
					grp.load_errors.append({"code": "BAD_RECORD", "group": gname, "id": "",
						"message": "non-dictionary record in %s" % gname})
		elif data != null:
			grp.load_errors.append({"code": "BAD_SHAPE", "group": gname, "id": "",
				"message": "expected top-level array in %s" % LIST_GROUPS[gname]})
		groups[gname] = grp
		validation_errors.append_array(grp.errors())

	var enc: Variant = _read_json("res://data/encounters/mvp_encounters.json")
	if enc is Dictionary:
		encounters = enc
	var dlg: Variant = _read_json("res://data/dialogue/mvp_dialogue.json")
	if dlg is Dictionary:
		dialogue = dlg
	var cues: Variant = _read_json("res://data/audio/cues.json")
	if cues is Dictionary:
		audio_cues = cues

	validation_errors.append_array(ContentValidator.validate_all(self))
	loaded = true
	var counts := []
	for gname in groups:
		counts.append("%s=%d" % [gname, groups[gname].count()])
	print("[DataRegistry] loaded: ", ", ".join(counts),
		" encounters_tables=", encounters.size(), " dialogue=", dialogue.size(),
		" cues=", audio_cues.size(), " validation_errors=", validation_errors.size())
	for e in validation_errors:
		printerr("[DataRegistry] %s [%s/%s] %s" % [e.get("code", "?"), e.get("group", ""), e.get("id", ""), e.get("message", "")])

# --- group accessors (RFC-0046 interface: get / has / all / validate / errors)

func group(gname: String) -> ContentGroup:
	return groups.get(gname, null)

func get_rec(gname: String, id: String) -> Dictionary:
	var g: ContentGroup = groups.get(gname, null)
	return g.get_rec(id) if g else {}

func has_rec(gname: String, id: String) -> bool:
	var g: ContentGroup = groups.get(gname, null)
	return g.has(id) if g else false

func all_rec(gname: String) -> Array:
	var g: ContentGroup = groups.get(gname, null)
	return g.all() if g else []

func get_dialogue(id: String) -> Array:
	var lines: Array = []
	var raw: Variant = dialogue.get(id, [])
	if raw is Array:
		for line in raw:
			lines.append(str(line))
	return lines

func get_encounter_table(map_id: String) -> Array:
	var raw: Variant = encounters.get(map_id, [])
	return raw if raw is Array else []

func get_cue(id: String) -> Dictionary:
	var raw: Variant = audio_cues.get(id, {})
	return raw if raw is Dictionary else {}
