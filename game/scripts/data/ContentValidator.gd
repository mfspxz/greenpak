extends RefCounted
## ContentValidator (RFC-GAME-0046, DATA-046-002): cross-reference and
## range validation over the loaded corpus. Invalid content fails loudly:
## every problem becomes a structured error {code, group, id, message}.
## Error codes per RFC-0046: MISSING_ID, DUPLICATE_ID (raised by
## ContentGroup at load), BAD_REF, BAD_ENUM, BAD_RANGE, EMPTY_TEXT,
## ICEBOX_REF, MISSING_SEED.

const SEED_SPECIES := ["plug_slug", "bugcell", "slurm_limon", "hilo_tick", "lounge_larva", "cdeel"]
const SEED_ITEMS := ["bio_battery", "loose_cable", "bug_salt"]
const SEED_EVENTS := ["dll_do_battery_gate", "cd_ease_consult", "master_quef_invite"]
const SEED_MAPS := ["dustcourt", "ivy_lake", "dustcourt_verge", "ivy_causeway", "spillwalk_spur"]
const SEED_DUNGEON := "bell_spec_archive"
const RARITIES := ["common", "uncommon", "rare", "mega_rare"]  # the corpus's own rarity set

static func _err(errors: Array, code: String, group: String, id: String, msg: String) -> void:
	errors.append({"code": code, "group": group, "id": id, "message": msg})

static func validate_all(reg) -> Array:
	var errors: Array = []
	_validate_species(reg, errors)
	_validate_moves(reg, errors)
	_validate_encounters(reg, errors)
	_validate_events(reg, errors)
	_validate_trainers(reg, errors)
	_validate_maps(reg, errors)
	_validate_seeds(reg, errors)
	_validate_icebox(reg, errors)
	return errors

static func _validate_species(reg, errors: Array) -> void:
	for sp in reg.all_rec("species"):
		var id := str(sp.get("id", ""))
		for mv in sp.get("moves", []):
			if not reg.has_rec("moves", str(mv)):
				_err(errors, "BAD_REF", "species", id, "species '%s' references missing move '%s'" % [id, mv])
		var lr: Array = sp.get("level_range", [])
		if lr.size() == 2 and (int(lr[0]) < 1 or int(lr[1]) < int(lr[0]) or int(lr[1]) > 100):
			_err(errors, "BAD_RANGE", "species", id, "species '%s' level_range %s out of range" % [id, str(lr)])
		var cr := float(sp.get("catch_rate", -1.0))
		if cr < 0.0 or cr > 1.0:
			_err(errors, "BAD_RANGE", "species", id, "species '%s' catch_rate %f outside 0..1" % [id, cr])
		var rarity := str(sp.get("rarity", ""))
		if not rarity.is_empty() and not (rarity in RARITIES):
			_err(errors, "BAD_ENUM", "species", id, "species '%s' rarity '%s' outside known set" % [id, rarity])
		if str(sp.get("display_name", "")).is_empty() and str(sp.get("name", "")).is_empty():
			_err(errors, "EMPTY_TEXT", "species", id, "species '%s' has no display name" % id)
		var stats: Dictionary = sp.get("base_stats", {})
		for k in ["hp", "atk", "def"]:
			if int(stats.get(k, 0)) <= 0:
				_err(errors, "BAD_RANGE", "species", id, "species '%s' base_stats.%s must be > 0" % [id, k])

static func _validate_moves(reg, errors: Array) -> void:
	for mv in reg.all_rec("moves"):
		var id := str(mv.get("id", ""))
		if int(mv.get("power", 0)) < 0:
			_err(errors, "BAD_RANGE", "moves", id, "move '%s' negative power" % id)
		var acc := int(mv.get("accuracy", -1))
		if acc < 0 or acc > 100:
			_err(errors, "BAD_RANGE", "moves", id, "move '%s' accuracy %d outside 0..100" % [id, acc])

static func _validate_encounters(reg, errors: Array) -> void:
	for map_id in reg.encounters:
		for entry in reg.encounters[map_id]:
			var sid := str(entry.get("species_id", ""))
			if not reg.has_rec("species", sid):
				_err(errors, "BAD_REF", "encounters", map_id,
					"encounter table '%s' references missing species '%s'" % [map_id, sid])
			for ri in entry.get("reward_items", []):
				if not reg.has_rec("items", str(ri.get("item_id", ""))):
					_err(errors, "BAD_REF", "encounters", map_id,
						"encounter table '%s' grants missing item '%s'" % [map_id, ri.get("item_id", "")])
			if int(entry.get("weight", 0)) <= 0:
				_err(errors, "BAD_RANGE", "encounters", map_id,
					"encounter table '%s' entry '%s' has non-positive weight" % [map_id, sid])

static func _validate_events(reg, errors: Array) -> void:
	for ev in reg.all_rec("events"):
		var id := str(ev.get("id", ""))
		for step in ev.get("steps", []):
			match str(step.get("type", "")):
				"give_item":
					if not reg.has_rec("items", str(step.get("item_id", ""))):
						_err(errors, "BAD_REF", "events", id, "event '%s' grants missing item '%s'" % [id, step.get("item_id", "")])
				"start_battle":
					if not reg.has_rec("trainers", str(step.get("trainer_id", ""))):
						_err(errors, "BAD_REF", "events", id, "event '%s' starts battle with missing trainer '%s'" % [id, step.get("trainer_id", "")])
				"say":
					if str(step.get("text", "")).is_empty():
						_err(errors, "EMPTY_TEXT", "events", id, "event '%s' has an empty say step" % id)

static func _validate_trainers(reg, errors: Array) -> void:
	for tr in reg.all_rec("trainers"):
		var id := str(tr.get("id", ""))
		for sid in tr.get("team", []):
			if not reg.has_rec("species", str(sid)):
				_err(errors, "BAD_REF", "trainers", id, "trainer '%s' team references missing species '%s'" % [id, sid])
		for ri in tr.get("reward_items", []):
			if not reg.has_rec("items", str(ri.get("item_id", ""))):
				_err(errors, "BAD_REF", "trainers", id, "trainer '%s' grants missing item '%s'" % [id, ri.get("item_id", "")])

static func _validate_maps(reg, errors: Array) -> void:
	for m in reg.all_rec("maps"):
		var id := str(m.get("id", ""))
		var table := str(m.get("encounter_table", ""))
		if not table.is_empty() and not reg.encounters.has(table):
			_err(errors, "BAD_REF", "maps", id, "map '%s' references missing encounter table '%s'" % [id, table])
		for ex in m.get("exits", []):
			if not reg.has_rec("maps", str(ex.get("target", ""))):
				_err(errors, "BAD_REF", "maps", id, "map '%s' exit '%s' targets missing map '%s'" % [id, ex.get("id", ""), ex.get("target", "")])
		for npc in m.get("npcs", []):
			var dlg := str(npc.get("dialogue_id", ""))
			if not dlg.is_empty() and not reg.dialogue.has(dlg):
				_err(errors, "BAD_REF", "maps", id, "map '%s' npc '%s' references missing dialogue '%s'" % [id, npc.get("id", ""), dlg])
			var evid := str(npc.get("event_id", ""))
			if not evid.is_empty() and not reg.has_rec("events", evid):
				_err(errors, "BAD_REF", "maps", id, "map '%s' npc '%s' references missing event '%s'" % [id, npc.get("id", ""), evid])
		for it in m.get("items", []):
			# Empty item_id = a switch/terminal interactable, dialogue-driven
			# (corpus pattern: archive_switch, false_care_terminal_unlock).
			var iid := str(it.get("item_id", ""))
			if not iid.is_empty() and not reg.has_rec("items", iid):
				_err(errors, "BAD_REF", "maps", id, "map '%s' pickup grants missing item '%s'" % [id, iid])
		var boss: Dictionary = m.get("boss_trigger", {})
		if not boss.is_empty():
			if not reg.has_rec("trainers", str(boss.get("trainer_id", ""))):
				_err(errors, "BAD_REF", "maps", id, "map '%s' boss_trigger references missing trainer '%s'" % [id, boss.get("trainer_id", "")])
			# Only relic bosses name a relic_id; other bosses grant via trainer rewards.
			var relic := str(boss.get("relic_id", ""))
			if not relic.is_empty() and not reg.has_rec("items", relic):
				_err(errors, "BAD_REF", "maps", id, "map '%s' boss_trigger references missing relic item '%s'" % [id, relic])

static func _validate_seeds(reg, errors: Array) -> void:
	for id in SEED_SPECIES:
		if not reg.has_rec("species", id):
			_err(errors, "MISSING_SEED", "species", id, "RFC-0046 first-hour seed species missing: '%s'" % id)
	for id in SEED_ITEMS:
		if not reg.has_rec("items", id):
			_err(errors, "MISSING_SEED", "items", id, "RFC-0046 first-hour seed item missing: '%s'" % id)
	for id in SEED_EVENTS:
		if not reg.has_rec("events", id):
			_err(errors, "MISSING_SEED", "events", id, "RFC-0046 first-hour seed event missing: '%s'" % id)
	for id in SEED_MAPS:
		if not reg.has_rec("maps", id):
			_err(errors, "MISSING_SEED", "maps", id, "RFC-0046 first-hour seed map missing: '%s'" % id)
	if not reg.has_rec("dungeons", SEED_DUNGEON):
		_err(errors, "MISSING_SEED", "dungeons", SEED_DUNGEON, "RFC-0046 first-hour seed dungeon missing: '%s'" % SEED_DUNGEON)

static func _validate_icebox(reg, errors: Array) -> void:
	# RFC-0046 ICEBOX_REF: first-hour content must not reference
	# future-game (icebox) entities.
	var icebox_ids := {}
	for rec in reg.all_rec("icebox"):
		icebox_ids[str(rec.get("id", ""))] = true
	var first_hour := ["dustcourt", "dustcourt_verge", "ivy_causeway", "ivy_lake",
		"spillwalk_spur", "bell_spec_archive_entry", "bell_spec_archive_stacks", "bell_spec_archive_relic"]
	for map_id in first_hour:
		var m: Dictionary = reg.get_rec("maps", map_id)
		var table := str(m.get("encounter_table", ""))
		if table.is_empty():
			continue
		for entry in reg.get_encounter_table(table):
			var sid := str(entry.get("species_id", ""))
			if icebox_ids.has(sid):
				_err(errors, "ICEBOX_REF", "encounters", map_id,
					"first-hour map '%s' encounter table references icebox species '%s'" % [map_id, sid])
