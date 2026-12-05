extends RefCounted
## AudioService (RFC-GAME-0047 AUD-047-003 / RFC-GAME-0065): cue routing.
## Title and maps request cues by id from the recovered audio/cues.json.
## A missing cue file produces a WARNING, never a silent failure and
## never a crash — placeholder audio is explicitly acceptable.

static func play_cue(cue_id: String, player: AudioStreamPlayer = null) -> bool:
	var cue := DataRegistry.get_cue(cue_id)
	if cue.is_empty():
		push_warning("[AudioService] unknown cue id: %s" % cue_id)
		return false
	var path := str(cue.get("path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		if bool(cue.get("placeholder_missing_ok", false)):
			push_warning("[AudioService] cue '%s' placeholder missing (ok per data): %s" % [cue_id, path])
		else:
			push_warning("[AudioService] cue '%s' file missing: %s" % [cue_id, path])
		return false
	if player != null:
		var stream := load(path) as AudioStream
		if stream != null:
			player.stream = stream
			player.play()
			return true
	return false
