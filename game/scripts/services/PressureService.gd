extends RefCounted
## PressureService (RFC-GAME-0048 SYS-048-004 / RFC-GAME-0042): battery
## is the master survival resource. Movement drains it per step, tuned
## by map kind; dungeons drain faster than routes; towns barely drain.
## Battles cost power too (charged by BattleService).

const DRAIN_PER_STEP := {
	"town": 0.02,
	"route": 0.08,
	"dungeon": 0.18,
	"interior": 0.03,
}
const DEFAULT_DRAIN := 0.05
const BATTLE_INTRO_COST := 2.0
const BATTLE_TURN_COST := 1.0
const FIELD_SAVE_COST := 2.0
const LOW_BATTERY_THRESHOLD := 15.0
const INTERRUPTION_THRESHOLD := 5.0

static func drain_for(map_kind: String) -> float:
	return float(DRAIN_PER_STEP.get(map_kind, DEFAULT_DRAIN))

static func apply_step_drain(map_kind: String) -> float:
	var d := drain_for(map_kind)
	GameState.add_battery(-d)
	if int(GameState.maintenance_state.get("attention", 0)) < 99 and randf() < 0.02:
		GameState.maintenance_state["attention"] = int(GameState.maintenance_state.get("attention", 0)) + 1
	return d

static func interruption_due() -> bool:
	# Forced evaluation when charge collapses under the threshold and
	# the post-interruption cooldown has expired.
	return GameState.battery() <= INTERRUPTION_THRESHOLD and GameState.interruption_cooldown_steps <= 0

static func low_battery() -> bool:
	return GameState.battery() <= LOW_BATTERY_THRESHOLD
