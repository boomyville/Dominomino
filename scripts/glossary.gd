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
	"shield": {"name": "Shield", "icon": "shield",
		"text": "Damage is dealt to shields before health. Lost at start of the turn"},
	"max_shield": {"name": "Max Shield", "icon": "max_shield",
		"text": "Retain shields at start of the turn"},
	"life": {"name": "Lives", "icon": "life",
		"text": "When lives reach 0, the user is defeated"},
}

## effect kind -> the glossary entries it uses
const BY_KIND := {
	"fury": ["fury"], "impS": ["impair"], "impE": ["impair"], "power": ["power"], "boost": ["boost"], "berserk": ["berserk"],
	"shield": ["shield"], "maxs": ["max_shield"], "paylife": ["life"], "life": ["life"],
}


## The glossary ids (in order, no repeats) for the effects of a domino.
static func for_domino(d) -> Array:
	var out := []
	for e in d.data.effects:
		for id in BY_KIND.get(e.kind, []):
			if not out.has(id):
				out.append(id)
	return out
