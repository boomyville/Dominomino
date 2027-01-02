extends RefCounted
## What a domino DOES, in words a person filters by ("Fury", "Draw"): each tag is a set of engine effect kinds
## (effect_factory.gd). The Library filters on them and shows them as columns. A new effect type needs a tag here
## (tests/test_library_columns.gd fails until it has one). One kind may belong to more than one tag.

## [id, label, engine kinds]
const TAGS := [
	["damage", "Damage", ["dmg", "hit", "dmgdbl", "handDmg", "playedDmg", "waitDmg", "pctDmg", "playedpips", "unlessFatal", "shoot"]],
	["multi_hit", "Multi hit", ["hit"]],
	["execute", "Execute", ["execute"]],
	["shield", "Shield", ["shield", "shieldFirst", "shieldPct"]],
	["max_shield", "Max shield", ["maxs"]],
	["break_shield", "Break shield", ["breakshield"]],
	["lose_shield", "Lose shield", ["loseShield"]],
	["draw", "Draw", ["draw", "drawattack", "drawUntil", "drawPip", "drawGamble", "drawDown", "ddAtk", "ddSkl", "ddNonAtk", "ddNonSkl", "risky", "lookPick"]],
	["search", "Search pile", ["tutor", "playPile", "backToStack", "recall"]],
	["discard", "Discard", ["discard", "stackOut"]],
	["shuffle", "Shuffle in", ["shuffleHand", "stackIn"]],
	["create", "Create domino", ["gen", "addhand", "copySelf"]],
	["replay", "Replay", ["replay"]],
	["return", "Returns", ["returnOn", "backToStack"]],
	["change_pips", "Change pips", ["reroll", "uptick", "downtick"]],
	["upgrade", "Upgrade", ["upgrade"]],
	["mark", "Mark tile", ["mark"]],
	["fury", "Fury", ["fury", "furyE", "strikepower"]],
	["lose_fury", "Lose Fury", ["loseFury"]],
	["power", "Power", ["power"]],
	["boost", "Boost", ["boost"]],
	["enhance", "Enhance", ["enhance"]],
	["double_damage", "Double damage", ["doubled"]],
	["berserk", "Berserk", ["berserk"]],
	["vigour", "Vigour", ["vigour"]],
	["overdrive", "Overdrive", ["overdrive"]],
	["haste", "Haste", ["haste"]],
	["echo", "Echo", ["echo"]],
	["induction", "Induction", ["induction"]],
	["endurance", "Endurance", ["endurance"]],
	["fortitude", "Fortitude", ["fortitude"]],
	["stalwart", "Stalwart", ["stalwart"]],
	["regen", "Regen", ["regen", "regenerative"]],
	["thorns", "Thorns", ["thorns"]],
	["invincibility", "Invincible", ["invincibility"]],
	["heal", "Heal", ["heal"]],
	["lives", "Gain lives", ["life"]],
	["energy_gain", "Gain energy", ["gain", "risky", "makeFree"]],
	["energy_loss", "Lose energy", ["energy"]],
	["self_damage", "Self damage", ["selfdmg", "paylife"]],
	["impair_self", "Impair self", ["impS"]],
	["vulnerable_self", "Vulnerable self", ["vulnerableS"]],
	["impair_enemy", "Impair enemy", ["impE"]],
	["enfeeble_enemy", "Enfeeble enemy", ["enfeebleE"]],
	["vulnerable_enemy", "Vulnerable enemy", ["vulnerableE"]],
	["stun", "Stun", ["stunE"]],
	["burn", "Burn", ["burn", "burnE"]],
	["poison", "Poison", ["poison", "poisonE"]],
	["paralysis", "Paralysis", ["paralysis", "paralysisE"]],
	["frozen", "Frozen", ["frozen", "frozenE"]],
	["chaotic", "Chaotic", ["chaotic"]],
	["equalisation", "Equalise", ["equalisation"]],
	["enemy_discard", "Enemy discard", ["foediscard"]],
	["end_turn", "End turn", ["endturn"]],
	["arrows", "Arrows", ["shoot", "arrow", "quiver"]],
]


static func ids() -> Array:
	return TAGS.map(func(t): return t[0])


static func label(id: String) -> String:
	for t in TAGS:
		if t[0] == id:
			return t[1]
	return id


## The tags of a domino at its level (a DominoData): {id: true}.
static func of(data) -> Dictionary:
	var out := {}
	for e in data.effects:
		for t in TAGS:
			if t[2].has(e.kind):
				out[t[0]] = true
	return out
