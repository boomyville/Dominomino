extends "res://scripts/effects/effect.gd"
## Put a status on you or on the enemy. One class serves every effect of that shape; each kind is a row of KINDS:
##   status   the status that changes (Impair is Fury going down, so it uses "fury")
##   sign     +1 adds the number, -1 takes it away
##   enemy    true when it lands on the enemy (the camera pans there)
##   text     the line on the card, %d is the number
##   icon     optional: the icon id when it is not the kind (Berserk wears the Fury icon)
## This table is the one place that gives a status: domino effects (apply, preview) and artifacts (Relic._do, through give())
## both use it. It also takes part in the damage preview (the change is made to the copies), so a domino that gives itself
## Impair before its hit shows the lower damage. A status that does not change damage (Berserk) changes nothing there.
## To add another status: its class in status/ registered in combatant.gd, and a row here. Nothing else: the factory and
## the artifacts ("do": <kind>) find the kind in this table. A kind may not share its name with another effect or artifact action.

const KINDS := {
	"fidgety": {"status": "fidgety", "sign": 1, "icon": "reroll", "text": "Become Fidgety %d (no domino twice in a turn)"},
	"restraint": {"status": "restraint", "sign": 1, "icon": "end_turn", "text": "Gain %d Restraint (attacks you may play each turn)"},
	"quiver": {"status": "quiver", "sign": 1, "icon": "draw", "text": "Gain %d Magic Quiver (a Phantom Arrow at the start of every turn)"},
	"strikepower": {"status": "strikepower", "sign": 1, "icon": "damage", "text": "Gain %d Strikepower (your Strike attacks deal more)"},
	"furyE": {"status": "fury", "sign": 1, "enemy": true, "icon": "fury", "text": "The enemy gains %d Fury"},
	"fury": {"status": "fury", "sign": 1, "text": "Gain %d Fury"},
	"power": {"status": "power", "sign": 1, "text": "Gain %d Power"},
	"boost": {"status": "boost", "sign": 1, "text": "Gain %d Boost"},
	"impS": {"status": "fury", "sign": -1, "text": "Apply %d Impair to yourself"},
	"impE": {"status": "fury", "sign": -1, "enemy": true, "text": "Apply %d Impair to the enemy"},
	"berserk": {"status": "berserk", "sign": 1, "icon": "fury", "text": "Apply %d Berserk to yourself (only attack dominoes can be played)"},
	"stalwart": {"status": "stalwart", "sign": 1, "text": "Gain %d Stalwart"},
	"regenerative": {"status": "regenerative", "sign": 1, "text": "Gain %d Regenerative"},
	"enhance": {"status": "enhance", "sign": 1, "icon": "boost", "text": "Gain %d Enhance"},
	"doubled": {"status": "doubled", "sign": 1, "icon": "damage", "text": "Your next %d attack(s) deal Double Damage"},
	"fortitude": {"status": "fortitude", "sign": 1, "icon": "shield", "text": "Gain %d Fortitude"},
	"vulnerableS": {"status": "vulnerable", "sign": 1, "icon": "damage", "text": "Apply %d Vulnerable to yourself"},
	"overdrive": {"status": "overdrive", "sign": 1, "icon": "energy", "text": "Gain %d Overdrive (that much extra energy every turn)"},
	"vigour": {"status": "vigour", "sign": 1, "text": "Gain %d Vigour"},
	"burn": {"status": "burn", "sign": 1, "text": "Gain %d Burn"},
	"poison": {"status": "poison", "sign": 1, "text": "Gain %d Poison"},
	"paralysis": {"status": "paralysis", "sign": 1, "text": "Gain %d Paralysis"},
	"frozen": {"status": "frozen", "sign": 1, "text": "Gain %d Frozen"},
	"chaotic": {"status": "chaotic", "sign": 1, "text": "Become Chaotic"},
	"regen": {"status": "regen", "sign": 1, "text": "Gain %d Regen"},
	"thorns": {"status": "thorns", "sign": 1, "icon": "war_gloves", "text": "Gain %d Thorns"},
	"invincibility": {"status": "invincibility", "sign": 1, "text": "Gain %d Invincibility"},
	"haste": {"status": "haste", "sign": 1, "text": "Gain %d Haste"},
	"echo": {"status": "echo", "sign": 1, "text": "Gain %d Echo"},
	"enfeebleE": {"status": "enfeeble", "sign": 1, "enemy": true, "text": "Apply %d Enfeeble to the enemy"},
	"vulnerableE": {"status": "vulnerable", "sign": 1, "enemy": true, "icon": "damage", "text": "Apply %d Vulnerable to the enemy"},
	"stunE": {"status": "stun", "sign": 1, "enemy": true, "text": "Stun the enemy for %d turn(s)"},
	"burnE": {"status": "burn", "sign": 1, "enemy": true, "text": "Apply %d Burn to the enemy"},
	"poisonE": {"status": "poison", "sign": 1, "enemy": true, "text": "Apply %d Poison to the enemy"},
	"paralysisE": {"status": "paralysis", "sign": 1, "enemy": true, "text": "Apply %d Paralysis to the enemy"},
	"frozenE": {"status": "frozen", "sign": 1, "enemy": true, "text": "Apply %d Frozen to the enemy"},
	"equalisation": {"status": "equalisation", "sign": 1, "icon": "energy", "text": "Become Equalised (every domino costs 3 energy)"},
	"induction": {"status": "induction", "sign": 1, "icon": "lightning", "text": "Gain %d Induction"},
	"endurance": {"status": "endurance", "sign": 1, "icon": "life", "text": "Gain %d Endurance"},
}


## Is this kind a status of the table above?
static func knows(kind: String) -> bool:
	return KINDS.has(kind)


## Give n of the kind: to you or to the enemy, as its row says (Impair takes Fury away).
static func give(game, kind: String, n: int) -> void:
	var row: Dictionary = KINDS[kind]
	PowerCmd.apply(game, game.foe if row.get("enemy", false) else game.pl, row.status, row.sign * n)


## The same on the copies of the fighters (silent), for the damage preview.
static func give_to_copies(sim: Dictionary, kind: String, n: int) -> void:
	var row: Dictionary = KINDS[kind]
	PowerCmd.apply(null, sim.foe if row.get("enemy", false) else sim.pl, row.status, row.sign * n, true)


## "enemy" in the table means the other side from whoever uses it.
func act(game, user, target, n: int) -> void:
	var row: Dictionary = KINDS[kind]
	PowerCmd.apply(game, target if row.get("enemy", false) else user, row.status, row.sign * n)


func text(_game, s: int) -> String:
	return KINDS[kind].text % value(s)


func icon() -> String:
	return KINDS[kind].get("icon", kind)


func targets_enemy() -> bool:
	return KINDS[kind].get("enemy", false)


func apply(game, _domino, s: int) -> void:
	give(game, kind, value(s))


func preview(_game, _domino, s: int, sim: Dictionary) -> void:
	give_to_copies(sim, kind, value(s))
