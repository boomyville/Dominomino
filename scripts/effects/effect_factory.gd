extends RefCounted
## Turns a row of the catalogue ({k, m, a, b, t}) into an Effect object of the right class.

const StatusEffect = preload("res://scripts/effects/effect_status.gd")      # every status kind: the table is in that file

const KINDS := {
	"lifedmg": preload("res://scripts/effects/effect_life_attack.gd"),
	"discH": preload("res://scripts/effects/effect_hamper.gd"),
	"mill": preload("res://scripts/effects/effect_hamper.gd"),
	"junk": preload("res://scripts/effects/effect_hamper.gd"),
	"dmg": preload("res://scripts/effects/effect_damage.gd"),
	"hit": preload("res://scripts/effects/effect_multi_hit.gd"),
	"shield": preload("res://scripts/effects/effect_shield.gd"),
	"maxs": preload("res://scripts/effects/effect_max_shield.gd"),
	"draw": preload("res://scripts/effects/effect_draw.gd"),
	"tutor": preload("res://scripts/effects/effect_tutor.gd"),
	"heal": preload("res://scripts/effects/effect_heal.gd"),
	"selfdmg": preload("res://scripts/effects/effect_self_damage.gd"),
	"gen": preload("res://scripts/effects/effect_generate.gd"),
	"life": preload("res://scripts/effects/effect_life.gd"),
	"paylife": preload("res://scripts/effects/effect_pay_life.gd"),
	"playedpips": preload("res://scripts/effects/effect_played_pips.gd"),
	"energy": preload("res://scripts/effects/effect_lose_energy.gd"),
	"endturn": preload("res://scripts/effects/effect_end_turn.gd"),
	"gain": preload("res://scripts/effects/effect_gain_energy.gd"),
	"foediscard": preload("res://scripts/effects/effect_foe_discard.gd"),
	"breakshield": preload("res://scripts/effects/effect_break_shield.gd"),
	"dmgdbl": preload("res://scripts/effects/effect_damage_double.gd"),
	"addhand": preload("res://scripts/effects/effect_add_hand.gd"),
	"replay": preload("res://scripts/effects/effect_replay.gd"),
	"drawattack": preload("res://scripts/effects/effect_draw_attack.gd"),
	"discard": preload("res://scripts/effects/effect_discard.gd"),
	"reroll": preload("res://scripts/effects/effect_reroll.gd"),
	"uptick": preload("res://scripts/effects/effect_uptick.gd"),
	"upgrade": preload("res://scripts/effects/effect_upgrade.gd"),
	"mark": preload("res://scripts/effects/effect_mark.gd"),
	"loseFury": preload("res://scripts/effects/effect_lose_fury.gd"),
	"handDmg": preload("res://scripts/effects/effect_damage_less_hand.gd"),
	"shieldFirst": preload("res://scripts/effects/effect_shield_first.gd"),
	"shieldPct": preload("res://scripts/effects/effect_shield_percent.gd"),
	"loseShield": preload("res://scripts/effects/effect_lose_shield.gd"),
	"unlessFatal": preload("res://scripts/effects/effect_unless_fatal.gd"),
	"copySelf": preload("res://scripts/effects/effect_copy_self.gd"),
	"returnOn": preload("res://scripts/effects/effect_return_on.gd"),
	"waitDmg": preload("res://scripts/effects/effect_wait_damage.gd"),
	"pctDmg": preload("res://scripts/effects/effect_pct_damage.gd"),
	"stackOut": preload("res://scripts/effects/effect_stack_out.gd"),
	"playPile": preload("res://scripts/effects/effect_play_pile.gd"),
	"backToStack": preload("res://scripts/effects/effect_return_discard.gd"),
	"risky": preload("res://scripts/effects/effect_risky.gd"),
	"drawDown": preload("res://scripts/effects/effect_raid.gd"),
	"playedDmg": preload("res://scripts/effects/effect_damage_less_played.gd"),
	"drawUntil": preload("res://scripts/effects/effect_draw_until.gd"),
	"lookPick": preload("res://scripts/effects/effect_look_pick.gd"),
	"shuffleHand": preload("res://scripts/effects/effect_shuffle_hand.gd"),
	"stackIn": preload("res://scripts/effects/effect_stack_in.gd"),
	"drawPip": preload("res://scripts/effects/effect_draw_pip.gd"),
	"drawGamble": preload("res://scripts/effects/effect_draw_gamble.gd"),
	"execute": preload("res://scripts/effects/effect_execute.gd"),
	"shoot": preload("res://scripts/effects/effect_shoot.gd"),
	"arrow": preload("res://scripts/effects/effect_arrow.gd"),
}


static func make(row: Dictionary):
	var e = (StatusEffect if StatusEffect.knows(row.k) else KINDS[row.k]).new()
	e.setup(row)
	return e
