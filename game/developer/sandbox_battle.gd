extends "res://game/progression/auto_battle.gd"

const Access := preload("res://game/developer/access.gd")

const Sandbox := preload("res://game/developer/sandbox_run.gd")

var sandbox_run: Sandbox

func _init(run: Run) -> void:
	super(run)
	sandbox_run = run as Sandbox

func _damage(target: Dictionary, amount: float, impact_delay := 0.0, impact_cue := "", shield_bonus := 0.0, attacker: Variant = null, ranged := false, area := false, critical := false) -> float:
	if target.friendly and sandbox_run != null and sandbox_run.god_mode and Access.isolated(sandbox_run):
		return 0.0
	return super._damage(target, amount, impact_delay, impact_cue, shield_bonus, attacker, ranged, area, critical)
