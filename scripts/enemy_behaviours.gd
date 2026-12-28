extends RefCounted
## How an enemy with real dominoes chooses each domino. In enemies.gd it gives a "primary" behaviour, and may give a
## "secondary" one. A domino matching the primary is picked before one matching only the secondary; whatever matches
## neither is the fallback, picked at random. Dominoes that tie are also picked at random (the run's seed, so a restart
## plays the same). Each pick still has to fit the energy, Restraint and Fidgety.
## Whatever is picked is played in this order: defence, then buffs, then attacks.
## To add one: a row in LIST (the library shows its text) and a case in matches().

const LIST := {
	"top_first": {"name": "Top stack first", "text": "Plays dominoes that come from the top of its stack."},
	"attack_first": {"name": "Aggressive", "text": "Plays an attack."},
	"defend_first": {"name": "Cautious", "text": "Plays a defensive domino."},
	"buff_first": {"name": "Preparer", "text": "Plays a buff or other non-attack that is not defence."},
	"debuff_first": {"name": "Hexer", "text": "Plays a domino that debuffs you or messes with your dominoes."},
	"skill_first": {"name": "Tactician", "text": "Plays a skill (anything that is not an attack)."},
	"use_ephemeral": {"name": "Use it or lose it", "text": "Plays ephemeral dominoes, which would be lost at the end of the turn."},
	"attack_when_fury": {"name": "Frenzied", "text": "While it has Fury, plays an attack."},
	"defend_when_low": {"name": "Survivor", "text": "At half HP or less, plays a defensive domino."},
}


## d: {kind: "defence" | "buff" | "attack", top: bool, ephemeral: bool, debuff: bool}
static func matches(id: String, foe, d: Dictionary) -> bool:
	match id:
		"top_first":
			return d.top
		"attack_first":
			return d.kind == "attack"
		"defend_first":
			return d.kind == "defence"
		"buff_first":
			return d.kind == "buff"
		"debuff_first":
			return d.debuff
		"skill_first":
			return d.kind != "attack"
		"use_ephemeral":
			return d.ephemeral
		"attack_when_fury":
			return d.kind == "attack" and foe.value("fury") > 0
		"defend_when_low":
			return d.kind == "defence" and foe.hp * 2 <= foe.max_hp
	push_error("unknown enemy behaviour: " + id)
	return false


## Lower is picked first: 0 matches the primary, 1 the secondary, 2 neither.
static func rank(def: Dictionary, foe, d: Dictionary) -> int:
	var keys := ["primary", "secondary"]
	for i in keys.size():
		if def.get(keys[i], "") != "" and matches(str(def[keys[i]]), foe, d):
			return i
	return keys.size()
