extends RefCounted
## What each status (and shield, lives) means, for the "status effect information" cards that can be
## shown under a domino's info. Add an entry here and map the effect kinds that use it in BY_KIND.

const ENTRIES := {
	"fury": {"name": "Fury", "icon": "fury",
		"text": "Adds its value to attack damage. Decays per attack played"},
	"impair": {"name": "Impair", "icon": "impair",
		"text": "Subtracts its value from attack damage. Decays per attack played"},
	"power": {"name": "Power", "icon": "power",
		"text": "Adds its value to attack damage. Lasts the whole battle"},
	"boost": {"name": "Boost", "icon": "boost",
		"text": "Adds its value to the next attack only"},
	"berserk": {"name": "Berserk", "icon": "fury",
		"text": "User can only play attacks. Decays per turn"},
	"stalwart": {"name": "Stalwart", "icon": "shield",
		"text": "Doubles shield gained. Decays per turn"},
	"regenerative": {"name": "Regenerative", "icon": "heal",
		"text": "Doubles healing. Decays per turn"},
	"enfeeble": {"name": "Enfeeble", "icon": "shield",
		"text": "Shield gained is halved (rounded up). Decays per turn"},
	"vulnerable": {"name": "Vulnerable", "icon": "damage",
		"text": "Takes 50% more damage from attacks (rounded up). Decays per turn"},
	"thorns": {"name": "Thorns", "icon": "spiked_buckler",
		"text": "Attackers take this much damage for each contact attack. Lasts the whole battle"},
	"regen": {"name": "Regen", "icon": "heal",
		"text": "Heal at the start of the turn. Decays by 1 after healing"},
	"invincibility": {"name": "Invincibility", "icon": "shield",
		"text": "The next hit does no damage. Each hit uses up 1"},
	"haste": {"name": "Haste", "icon": "draw",
		"text": "Draw extra dominoes each turn. Lasts the whole battle"},
	"encumbered": {"name": "Encumbered", "icon": "draw",
		"text": "Draw fewer dominoes each turn. Lasts the whole battle"},
	"stun": {"name": "Stun", "icon": "end_turn",
		"text": "Skips its next action. On you: no dominoes this turn. Decays per turn"},
	"echo": {"name": "Echo", "icon": "reroll",
		"text": "The next domino played is played twice. Each domino played uses up 1"},
	"burn": {"name": "Burn", "icon": "fire",
		"text": "Take damage (blockable) when attacking. Decays per trigger and per turn"},
	"poison": {"name": "Poison", "icon": "darkness",
		"text": "Lose HP (unblockable) at the end of the turn. Decays per turn"},
	"paralysis": {"name": "Paralysis", "icon": "energy",
		"text": "Gain less energy at the start of the turn. Decays per turn"},
	"frozen": {"name": "Frozen", "icon": "water",
		"text": "Cannot rotate dominoes. Decays per turn"},
	"enhance": {"name": "Enhance", "icon": "uptick",
		"text": "The next domino played has all its numbers increased. Used up when a domino is played"},
	"vigour": {"name": "Vigour", "icon": "energy",
		"text": "Gain extra energy at the start of the turn. Decays per turn"},
	"chaotic": {"name": "Chaotic", "icon": "volatile",
		"text": "Drawn dominoes become volatile. Lasts the whole battle"},
	"shield": {"name": "Shield", "icon": "shield",
		"text": "Damage is dealt to shields before health. Excess over Max Shield is lost at start of the turn"},
	"max_shield": {"name": "Max Shield", "icon": "max_shield",
		"text": "Most shield kept at the start of the turn (9 to start with)"},
	"life": {"name": "Lives", "icon": "life",
		"text": "When lives reach 0, the user is defeated"},
	# what a domino itself is (not an effect it has)
	"unstable": {"name": "Unstable", "icon": "unstable",
		"text": "Randomise pip value at the start of battle"},
	"volatile": {"name": "Volatile", "icon": "volatile",
		"text": "Randomise pip value at the start of the turn"},
	"burned": {"name": "Burned", "icon": "fire",
		"text": "Costs HP to play (shield blocks it). Dominoes played next to it cost its number in HP and catch it. Decays per turn"},
	"electrified": {"name": "Electrified", "icon": "lightning",
		"text": "Costs extra energy to play. Dominoes played next to it lose its number in energy afterwards. Decays per turn"},
	"frostbite": {"name": "Frostbite", "icon": "water",
		"text": "Can only touch 1 other domino when played, and no domino can be played next to it. Decays per turn, also on the board"},
	"petrified": {"name": "Petrified", "icon": "earth",
		"text": "Cannot be played. Decays per turn"},
	"ephemeral": {"name": "Ephemeral", "icon": "ephemeral",
		"text": "Discarded at the end of the turn"},
	"temporary": {"name": "Temporary", "icon": "temporary",
		"text": "Removed permanently when the battle ends"},
	"doubled": {"name": "Double Damage", "icon": "damage",
		"text": "Your next attack deals double damage. Each attack you make uses up 1 stack"},
	"fortitude": {"name": "Fortitude", "icon": "shield",
		"text": "Every time you gain shield it is higher by the Fortitude. Lasts the whole battle"},
	# categories (domino_schema.gd CATEGORIES)
	"contact": {"name": "Contact", "icon": "damage",
		"text": "An attack that touches its target. Thorns hurt the attacker"},
	"melee": {"name": "Melee", "icon": "damage",
		"text": "A close combat domino"},
	# enhancements: what an event did to this one domino for good ("uptick:N" is made by entry())
	"pin_top": {"name": "Top of the stack", "icon": "uptick",
		"text": "Starts every battle on top of the stack: drawn first"},
	"pin_bottom": {"name": "Bottom of the stack", "icon": "impair",
		"text": "Starts every battle at the bottom of the stack: drawn last"},
}

## What a domino itself is. These cards always show under a domino: the explanation used to be a line of its text, and a
## player needs it. The statuses (Fury, Power ...) show only with the "status effect information" setting.
const PROPERTIES := ["burned", "electrified", "frostbite", "petrified", "unstable", "volatile", "ephemeral", "temporary"]
## Categories and the enhancements of this one domino (uptick, top or bottom of the stack) show under it too, always.
const CATEGORY_IDS := ["contact", "melee"]


## The entry for a glossary id ("uptick:2" is made here: its amount is the domino's own).
static func entry(id: String) -> Dictionary:
	if id.begins_with("uptick:"):
		var n := int(id.substr(7))
		return {"name": "Uptick +%d" % n, "icon": "uptick", "text": "Every pip was raised by %d for good (never past 6)" % n}
	return ENTRIES[id]


## Does this card always show (without the "status effect information" setting)?
static func always(id: String) -> bool:
	return PROPERTIES.has(id) or CATEGORY_IDS.has(id) or id.begins_with("uptick:") or id.begins_with("pin_")

## effect kind -> the glossary entries it uses
const BY_KIND := {
	"fury": ["fury"], "impS": ["impair"], "impE": ["impair"], "power": ["power"], "boost": ["boost"], "berserk": ["berserk"],
	"regen": ["regen"], "thorns": ["thorns"], "invincibility": ["invincibility"], "haste": ["haste"], "echo": ["echo"],
	"enfeebleE": ["enfeeble"], "vulnerableE": ["vulnerable"], "stunE": ["stun"],
	"doubled": ["doubled"], "fortitude": ["fortitude"], "vulnerableS": ["vulnerable"], "burnE": ["burn"], "poisonE": ["poison"], "paralysisE": ["paralysis"], "frozenE": ["frozen"], "enhance": ["enhance"], "vigour": ["vigour"],
	"shield": ["shield"], "maxs": ["max_shield"], "paylife": ["life"], "life": ["life"], "unlessFatal": ["life"],
	# the statuses you or the enemy get (a kind that is not here shows no card)
	"stalwart": ["stalwart"], "regenerative": ["regenerative"], "chaotic": ["chaotic"], "burn": ["burn"], "poison": ["poison"],
	"paralysis": ["paralysis"], "frozen": ["frozen"],
	# dominoes that work with shield, Fury and Max Shield without being a status of their own
	"shieldFirst": ["shield"], "shieldPct": ["shield"], "scrap": ["shield"], "discShield": ["shield"], "shieldDmg": ["shield"],
	"breakshield": ["shield"], "loseShield": ["shield"], "furyHit": ["fury"], "furyShield": ["fury", "shield", "max_shield"],
}


## The glossary ids for an artifact: what its action gives (Fury, Power, shield, Max Shield, lives ...). A weapon has none: it adds dominoes.
static func for_relic(r) -> Array:
	var act: String = str(r.act)
	if act == "max_shield":
		return ["max_shield"]
	return BY_KIND.get(act, []).duplicate()


## The glossary ids (in order, no repeats) for a domino: what its effects use, then what the domino itself is
## (unstable or volatile pips, ephemeral, made during the battle).
static func for_domino(d) -> Array:
	var out := []
	for e in d.data.effects:
		var ids: Array = BY_KIND.get(e.kind, [])
		if e.kind == "furyShield" and str(e.get("mode_pick")) != "keep":
			ids = ids + ["impair"]               # it uses the Fury up and gives you that much Impair in its place
		for id in ids:
			if not out.has(id):
				out.append(id)
	if d.mark != "":
		out.append(d.mark)
	for c in d.data.categories:                  # what kind of domino it is
		if ENTRIES.has(c) and not out.has(c):
			out.append(c)
	if d.uptick_total > 0:                       # what events did to this one domino
		out.append("uptick:%d" % d.uptick_total)
	if d.pin != "":
		out.append("pin_" + d.pin)
	var volatile := false
	var unstable := false
	for spec in d.specs:
		if spec.is_volatile():
			volatile = true
		elif spec.ranged():
			unstable = true
	if unstable:
		out.append("unstable")
	if volatile:
		out.append("volatile")
	if d.data.ephemeral or d.extra_ephemeral:
		out.append("ephemeral")
	if d.origin == "equipment" or d.origin == "created":
		out.append("temporary")
	return out
