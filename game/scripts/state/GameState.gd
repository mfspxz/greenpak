extends Node
## GameState autoload (RFC-GAME-0045): runtime state, party, inventory,
## device, maintenance. Owns NO content-loading policy.
## State shape mirrors the corpus debug presets (version 2), so presets
## and saves are interchangeable.

const SAVE_PATH := "user://miazahole_green_pak_save.json"
const BATTERY_MAX := 100.0

var version: int = 2
var current_scene_id: String = "title"
var current_map_id: String = "dustcourt"
var current_spawn_id: String = "start"
var return_scene_id: String = ""
var player_position: Vector2 = Vector2(20, 72)
var current_map_kind: String = "town"
var flags: Dictionary = {}
var relics: Array = []
var party: Array = []               # Array of Mumon instance dictionaries
var reserve: Array = []
var inventory: Dictionary = {}      # item_id -> count
var discovered_species: Dictionary = {}
var caught_species: Dictionary = {}
var slime_cup_state: Dictionary = {"fill": 0, "type": "base_slurm"}
var device_state: Dictionary = {}
var maintenance_state: Dictionary = {}
var options: Dictionary = {"text_speed": "mid", "volume": 5}
var objective_text: String = ""
var objective_history: Array = []
var shame: int = 0
var interruption_cooldown_steps: int = 0

# Transient flow context (not saved): pending event resumed after battle,
# and the last battle's return payload (RFC-GAME-0044 battle contract).
var pending_event: Dictionary = {}
var last_battle_result: Dictionary = {}

func _ready() -> void:
	reset_device()

func reset_device() -> void:
	device_state = {
		"power_mode": "stable",
		"battery_charge": 60.0,
		"signal_stability": 82,
		"shell_corruption": 0,
		"plug_state": "plugged",
		"active_interruption": "none",
	}
	maintenance_state = {"slime": 6, "filth": 4, "bugs": 2, "attention": 5, "vanity": 3, "pain": 0}

# --- battery ---------------------------------------------------------------

func battery() -> float:
	return float(device_state.get("battery_charge", 0.0))

func set_battery(v: float) -> void:
	device_state["battery_charge"] = clampf(v, 0.0, BATTERY_MAX)
	if battery() <= 0.0:
		device_state["power_mode"] = "dead"
	elif battery() <= 15.0:
		device_state["power_mode"] = "brownout"
	else:
		device_state["power_mode"] = "stable"

func add_battery(delta: float) -> void:
	set_battery(battery() + delta)

# --- flags / objectives ------------------------------------------------------

func set_flag(id: String, value: Variant = true) -> void:
	flags[id] = value

func get_flag(id: String, default_value: Variant = false) -> Variant:
	return flags.get(id, default_value)

func has_flag(id: String) -> bool:
	return bool(flags.get(id, false))

func set_objective(text: String) -> void:
	objective_text = text
	if not text.is_empty():
		objective_history.append(text)
	print("[GameState] objective: ", text)

# --- inventory ---------------------------------------------------------------

func add_item(id: String, count: int = 1) -> void:
	inventory[id] = int(inventory.get(id, 0)) + count

func remove_item(id: String, count: int = 1) -> bool:
	if int(inventory.get(id, 0)) < count:
		return false
	inventory[id] = int(inventory[id]) - count
	if int(inventory[id]) <= 0:
		inventory.erase(id)
	return true

func item_count(id: String) -> int:
	return int(inventory.get(id, 0))

# --- party -------------------------------------------------------------------

func make_mumon(species_id: String, level: int) -> Dictionary:
	var sp := DataRegistry.get_rec("species", species_id)
	var stats: Dictionary = sp.get("base_stats", {"hp": 18, "atk": 9, "def": 8, "spec": 8, "spd": 8, "luck": 5})
	var moves: Array = []
	for mv in sp.get("moves", []):
		moves.append(str(mv))
		if moves.size() >= 4:
			break
	var max_hp := int(stats.get("hp", 18)) + level * 3
	return {
		"species_id": species_id,
		"display_name": str(sp.get("display_name", sp.get("name", species_id))),
		"level": level,
		"exp": 0,
		"moves": moves,
		"max_hp": max_hp,
		"hp": max_hp,
		"attack": int(stats.get("atk", 9)) + level,
		"defense": int(stats.get("def", 8)) + level,
		"speed": int(stats.get("spd", 8)) + level,
		"catch_rate": float(sp.get("catch_rate", 0.5)),
	}

func active_mumon() -> Dictionary:
	return party[0] if not party.is_empty() else {}

func heal_party_full() -> void:
	for m in party:
		m["hp"] = m["max_hp"]
	for m in reserve:
		m["hp"] = m["max_hp"]

# --- lifecycle -----------------------------------------------------------------

func new_game() -> void:
	flags = {"mia_age": 27, "death_count": 0}
	relics = []
	party = [make_mumon("snake_slake", 4)]
	reserve = []
	# Starter kit mirrors the corpus first_battle debug preset's loadout.
	inventory = {"snack_heal": 1, "battery_cell": 1}
	discovered_species = {"snake_slake": true}
	caught_species = {"snake_slake": true}
	slime_cup_state = {"fill": 0, "type": "base_slurm"}
	reset_device()
	shame = 0
	interruption_cooldown_steps = 0
	current_scene_id = "overworld"
	current_map_id = "dustcourt"
	current_spawn_id = "start"
	var spawn: Array = DataRegistry.get_rec("maps", "dustcourt").get("spawn", [20, 72])
	player_position = Vector2(float(spawn[0]), float(spawn[1]))
	current_map_kind = "town"
	pending_event = {}
	last_battle_result = {}
	set_flag("started_game", true)
	set_objective("Boot the Green Pak. Talk to DLL.DO about charge custody.")
	print("[GameState] new game started")

func to_dict() -> Dictionary:
	return {
		"version": version,
		"current_scene_id": current_scene_id,
		"current_map_id": current_map_id,
		"current_spawn_id": current_spawn_id,
		"return_scene_id": return_scene_id,
		"player_position": {"x": player_position.x, "y": player_position.y},
		"current_map_kind": current_map_kind,
		"flags": flags.duplicate(true),
		"relics": relics.duplicate(),
		"party": party.duplicate(true),
		"reserve": reserve.duplicate(true),
		"inventory": inventory.duplicate(true),
		"discovered_species": discovered_species.duplicate(true),
		"caught_species": caught_species.duplicate(true),
		"slime_cup_state": slime_cup_state.duplicate(true),
		"device_state": device_state.duplicate(true),
		"maintenance_state": maintenance_state.duplicate(true),
		"options": options.duplicate(true),
		"objective_text": objective_text,
		"objective_history": objective_history.duplicate(),
		"shame": shame,
		"interruption_cooldown_steps": interruption_cooldown_steps,
	}

func from_dict(d: Dictionary) -> void:
	version = int(d.get("version", 2))
	current_scene_id = str(d.get("current_scene_id", "overworld"))
	current_map_id = str(d.get("current_map_id", "dustcourt"))
	current_spawn_id = str(d.get("current_spawn_id", "start"))
	return_scene_id = str(d.get("return_scene_id", ""))
	var pp: Dictionary = d.get("player_position", {"x": 20, "y": 72})
	player_position = Vector2(float(pp.get("x", 20)), float(pp.get("y", 72)))
	current_map_kind = str(d.get("current_map_kind", "town"))
	flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	relics = (d.get("relics", []) as Array).duplicate()
	party = (d.get("party", []) as Array).duplicate(true)
	reserve = (d.get("reserve", []) as Array).duplicate(true)
	inventory = (d.get("inventory", {}) as Dictionary).duplicate(true)
	discovered_species = (d.get("discovered_species", {}) as Dictionary).duplicate(true)
	caught_species = (d.get("caught_species", {}) as Dictionary).duplicate(true)
	slime_cup_state = (d.get("slime_cup_state", {"fill": 0, "type": "base_slurm"}) as Dictionary).duplicate(true)
	device_state = (d.get("device_state", {}) as Dictionary).duplicate(true)
	maintenance_state = (d.get("maintenance_state", {}) as Dictionary).duplicate(true)
	options = (d.get("options", {"text_speed": "mid", "volume": 5}) as Dictionary).duplicate(true)
	objective_text = str(d.get("objective_text", ""))
	objective_history = (d.get("objective_history", []) as Array).duplicate()
	shame = int(d.get("shame", 0))
	interruption_cooldown_steps = int(d.get("interruption_cooldown_steps", 0))
	pending_event = {}
	last_battle_result = {}

func save_game() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		printerr("[GameState] save failed: ", FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(to_dict(), "\t"))
	print("[GameState] saved to ", SAVE_PATH)
	return true

func save_exists() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not save_exists():
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if parsed is Dictionary:
		from_dict(parsed)
		print("[GameState] loaded save")
		return true
	return false
