extends RefCounted
## Turns a condition id from the catalogue into a Condition object ("" means no condition).

const HandSize = preload("res://scripts/conditions/cond_hand_size.gd")       # hand6, hand4, handLe3
const Turn = preload("res://scripts/conditions/cond_turn.gd")                    # turn1, turn2

const IDS := {
	"noSix": preload("res://scripts/conditions/cond_no_six.gd"),
	"hand6": HandSize,
	"handLe3": HandSize,
	"noShield": preload("res://scripts/conditions/cond_no_shield.gd"),
	"noAtk": preload("res://scripts/conditions/cond_no_attack.gd"),
	"noHpLost": preload("res://scripts/conditions/cond_no_hp_lost.gd"),
	"first": preload("res://scripts/conditions/cond_first_play.gd"),
	"played9": preload("res://scripts/conditions/cond_played_nine.gd"),
	"lowHp": preload("res://scripts/conditions/cond_low_hp.gd"),
	"enShield": preload("res://scripts/conditions/cond_enemy_shield.gd"),
	"lives2": preload("res://scripts/conditions/cond_lives.gd"),
	"turn1": Turn,
	"hand4": HandSize,
	"onlyAttacks": preload("res://scripts/conditions/cond_only_attacks.gd"),
	"turn2": Turn,
	"never": preload("res://scripts/conditions/cond_never.gd"),
}


static func make(id: String):
	if id == "":
		return null
	var c = IDS[id].new()
	c.configure(id)
	return c
