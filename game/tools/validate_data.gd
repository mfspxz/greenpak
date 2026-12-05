extends SceneTree
## validate_data (RFC-GAME-0046 harness): loads the real corpus data
## through DataRegistry outside the autoload stack and prints a
## structured report. Exit 1 only on fatal codes (missing file, parse
## error, bad shape, broken references). ICEBOX_REF entries are
## reported as corpus findings, not build failures — the first-hour
## route deliberately keeps icebox species out of the main roster,
## and spillwalk_spur's table contradicting that is a corpus defect
## to surface, not to hide.
##
## Run: godot --headless --path game --script res://tools/validate_data.gd

const FATAL := ["MISSING_FILE", "PARSE_ERROR", "BAD_SHAPE", "BAD_RECORD",
	"MISSING_ID", "DUPLICATE_ID", "BAD_REF", "BAD_RANGE", "BAD_STAT"]

func _init() -> void:
	var reg = load("res://scripts/data/DataRegistry.gd").new()
	reg.load_all()
	var fatal := 0
	var findings := 0
	for e in reg.validation_errors:
		var code := str(e.get("code", ""))
		if code == "ICEBOX_REF":
			findings += 1
		else:
			fatal += 1
		print("[validate_data] %s [%s/%s] %s" % [code, e.get("group", ""), e.get("id", ""), e.get("message", "")])
	var counts := {}
	for gname in reg.groups:
		counts[gname] = reg.groups[gname].count()
	print("[validate_data] counts=", JSON.stringify(counts),
		" encounters_tables=", reg.encounters.size(),
		" dialogue=", reg.dialogue.size(), " cues=", reg.audio_cues.size())
	print("[validate_data] fatal=%d findings=%d verdict=%s" % [fatal, findings, "FAIL" if fatal > 0 else "PASS"])
	quit(1 if fatal > 0 else 0)
