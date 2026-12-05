extends Node
## SceneRouter autoload (RFC-GAME-0045): scene transitions and return
## payloads. Owns no battle math. Map-to-map travel inside the
## overworld is handled by OverworldRoot; the router moves between
## top-level scenes only.

const SCENES := {
	"boot": "res://scenes/boot/Boot.tscn",
	"title": "res://scenes/title/TitleScreen.tscn",
	"hidden": "res://scenes/title/HiddenGlitchPlaceholder.tscn",
	"overworld": "res://scenes/overworld/OverworldRoot.tscn",
	"battle": "res://scenes/battle/BattleRoot.tscn",
	"interruption": "res://scenes/interruption/InterruptionRoot.tscn",
	"terminal": "res://scenes/terminal/DreamTerminalRoot.tscn",
	"debug": "res://scenes/debug/DebugMenu.tscn",
}

var payload: Dictionary = {}
var return_to: String = "title"

func go(scene_id: String, p: Dictionary = {}) -> void:
	if not SCENES.has(scene_id):
		printerr("[SceneRouter] unknown scene id: ", scene_id)
		return
	payload = p
	GameState.current_scene_id = scene_id
	print("[SceneRouter] -> ", scene_id, " payload=", p)
	var err := get_tree().change_scene_to_file(SCENES[scene_id])
	if err != OK:
		printerr("[SceneRouter] change_scene_to_file failed: ", err)

func scene_path(scene_id: String) -> String:
	return SCENES.get(scene_id, "")
