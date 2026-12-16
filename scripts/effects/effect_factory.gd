extends RefCounted
## Turns a row of the catalogue ({k, m, a, b, t}) into an Effect object of the right class.

const StatusEffect = preload("res://scripts/effects/effect_status.gd")      # every status kind: the table is in that file

const KINDS := {
	"dmg": preload("res://scripts/effects/effect_damage.gd"),
	"hit": preload("res://scripts/effects/effect_multi_hit.gd"),
	"shield": preload("res://scripts/effects/effect_shield.gd"),
	"maxs": preload("res://scripts/effects/effect_max_shield.gd"),
	"draw": preload("res://scripts/effects/effect_draw.gd"),
	"discR": preload("res://scripts/effects/effect_discard_random.gd"),
	"discP": preload("res://scripts/effects/effect_discard_pick.gd"),
	"tutor": preload("res://scripts/effects/effect_tutor.gd"),
	"heal": preload("res://scripts/effects/effect_heal.gd"),
	"rerollA": preload("res://scripts/effects/effect_reroll_all.gd"),
	"rerollP": preload("res://scripts/effects/effect_reroll_pick.gd"),
	"selfdmg": preload("res://scripts/effects/effect_self_damage.gd"),
	"gen": preload("res://scripts/effects/effect_generate.gd"),
	"life": preload("res://scripts/effects/effect_life.gd"),
	"paylife": preload("res://scripts/effects/effect_pay_life.gd"),
	"pipdmg": preload("res://scripts/effects/effect_pip_damage.gd"),
	"perDiscard": preload("res://scripts/effects/effect_per_discarded.gd"),
	"playedpips": preload("res://scripts/effects/effect_played_pips.gd"),
	"uptick": preload("res://scripts/effects/effect_uptick.gd"),
	"energy": preload("res://scripts/effects/effect_lose_energy.gd"),
	"endturn": preload("res://scripts/effects/effect_end_turn.gd"),
	"gain": preload("res://scripts/effects/effect_gain_energy.gd"),
	"upgradeall": preload("res://scripts/effects/effect_upgrade_all.gd"),
	"foediscard": preload("res://scripts/effects/effect_foe_discard.gd"),
	"upgradechoice": preload("res://scripts/effects/effect_upgrade_choice.gd"),
	"breakshield": preload("res://scripts/effects/effect_break_shield.gd"),
	"dmgdbl": preload("res://scripts/effects/effect_damage_double.gd"),
	"addhand": preload("res://scripts/effects/effect_add_hand.gd"),
	"replay": preload("res://scripts/effects/effect_replay.gd"),
	"drawattack": preload("res://scripts/effects/effect_draw_attack.gd"),
	"typedmg": preload("res://scripts/effects/effect_typed_damage.gd"),
	"playeddmg": preload("res://scripts/effects/effect_played_damage.gd"),
	"discAny": preload("res://scripts/effects/effect_discard_any.gd"),
	"discType": preload("res://scripts/effects/effect_discard_type.gd"),
	"shieldDmg": preload("res://scripts/effects/effect_shield_damage.gd"),
	"furyHit": preload("res://scripts/effects/effect_fury_hp_lost.gd"),
	"shieldFirst": preload("res://scripts/effects/effect_shield_first.gd"),
	"handDmg": preload("res://scripts/effects/effect_damage_less_hand.gd"),
	"shieldPct": preload("res://scripts/effects/effect_shield_percent.gd"),
	"loseShield": preload("res://scripts/effects/effect_lose_shield.gd"),
	"unlessFatal": preload("res://scripts/effects/effect_unless_fatal.gd"),
	"copySelf": preload("res://scripts/effects/effect_copy_self.gd"),
	"upHand": preload("res://scripts/effects/effect_uptick_hand.gd"),
	"rerollR": preload("res://scripts/effects/effect_reroll_random.gd"),
	"furyShield": preload("res://scripts/effects/effect_fury_to_shield.gd"),
	"waitDmg": preload("res://scripts/effects/effect_wait_damage.gd"),
	"discH": preload("res://scripts/effects/effect_discard_hand.gd"),
}


static func make(row: Dictionary):
	var e = (StatusEffect if StatusEffect.knows(row.k) else KINDS[row.k]).new()
	e.setup(row)
	return e
