extends RefCounted
## ContentGroup (RFC-GAME-0046, DATA-046-001): one loaded content group.
## Exposes get(id) / has(id) / all() / validate() / errors() per the RFC.
## Records are plain Dictionaries, each carrying a canonical "id".

var group_name: String = ""
var records: Dictionary = {}        # id -> record
var order: Array = []               # ids in file order
var load_errors: Array = []         # {code, group, id, message}

func _init(p_name: String = "") -> void:
	group_name = p_name

func add_record(rec: Dictionary) -> void:
	if not rec.has("id") or str(rec.get("id", "")).is_empty():
		load_errors.append({"code": "MISSING_ID", "group": group_name, "id": "",
			"message": "record without canonical id in group '%s': %s" % [group_name, str(rec).left(120)]})
		return
	var id := str(rec["id"])
	if records.has(id):
		load_errors.append({"code": "DUPLICATE_ID", "group": group_name, "id": id,
			"message": "duplicate id '%s' in group '%s'" % [id, group_name]})
		return
	records[id] = rec
	order.append(id)

func get_rec(id: String) -> Dictionary:
	return records.get(id, {})

func has(id: String) -> bool:
	return records.has(id)

func all() -> Array:
	var out: Array = []
	for id in order:
		out.append(records[id])
	return out

func ids() -> Array:
	return order.duplicate()

func count() -> int:
	return records.size()

func errors() -> Array:
	return load_errors

func validate() -> Array:
	return load_errors
