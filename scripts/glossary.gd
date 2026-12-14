extends RefCounted
## What each status (and shield, lives) means, for the "status effect information" cards that can be
## shown under a domino's info. Add an entry here and map the effect kinds that use it in BY_KIND.

const ENTRIES := {
	"fury": {"name": "Fury", "icon": "fury",
		"text": "Increase damage dealt by attacks. Decays per attack played"},
	"impair": {"name": "Impair", "icon": "impair",
		"text": "Decreases damage dealt by attacks. Decays per attack played"},
	"power": {"name": "Power", "icon": "power",
		"text": "Increase damage dealt by attacks"},
	"boost": {"name": "Boost", "icon": "boost",
		"text": "The next attack deals additional damage"},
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
		"text": "Damage is dealt to shields before health. Lost at start of the turn"},
	"max_shield": {"name": "Max Shield", "icon": "max_shield",
		"text": "Retain shields at start of the turn"},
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
}

## What a domino itself is. These cards always show under a domino: the explanation used to be a line of its text, and a
## player needs it. The statuses (Fury, Power ...) show only with the "status effect information" setting.
const PROPERTIES := ["burned", "electrified", "frostbite", "petrified", "unstable", "volatile", "ephemeral", "temporary"]

## effect kind -> the glossary entries it uses
const BY_KIND := {
	"fury": ["fury"], "impS": ["impair"], "impE": ["impair"], "power": ["power"], "boost": ["boost"], "berserk": ["berserk"],
	"regen": ["regen"], "thorns": ["thorns"], "invincibility": ["invincibility"], "haste": ["haste"], "echo": ["echo"],
	"enfeebleE": ["enfeeble"], "vulnerableE": ["vulnerable"], "stunE": ["stun"],
	"burnE": ["burn"], "poisonE": ["poison"], "paralysisE": ["paralysis"], "frozenE": ["frozen"], "enhance": ["enhance"], "vigour": ["vigour"],
	"shield": ["shield"], "maxs": ["max_shield"], "paylife": ["life"], "life": ["life"],
}


## The glossary ids (in order, no repeats) for a domino: what its effects use, then what the domino itself is
## (unstable or volatile pips, ephemeral, made during the battle).
static func for_domino(d) -> Array:
	var out := []
	for e in d.data.effects:
		for id in BY_KIND.get(e.kind, []):
			if not out.has(id):
				out.append(id)
	if d.mark != "":
		out.append(d.mark)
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
	if d.data.ephemeral:
		out.append("ephemeral")
	if d.origin == "equipment" or d.origin == "created":
		out.append("temporary")
	return out
