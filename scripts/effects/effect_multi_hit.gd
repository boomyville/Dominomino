extends "res://scripts/effects/effect.gd"
## Deal damage several times (twice or three times).
##   "hits_from" (hf): the number of hits comes from the pips instead of "hits" (lowest, highest, sum ...): Multi Strike.
##   "double_if_no_shield" (dbl): a hit is doubled while the enemy has no shield (checked before each hit: Chop Chop).

var hits_src := ""       # "" = a fixed number of hits, else min / max / sum / diff / prod of the pips
var dbl := false


func setup(row: Dictionary) -> void:
	super.setup(row)
	hits_src = str(row.get("hf", ""))
	dbl = bool(row.get("dbl", false))


func is_attack() -> bool:
	return true


## How many hits this domino makes (its pips decide when "hits_from" is used).
func hits_for(domino) -> int:
	return hits if hits_src == "" or domino == null else boosted(PipMetric.of(hits_src, domino.a, domino.b))


func _dbl_note() -> String:
	return ", double if the enemy has no shield" if dbl else ""


func _per_hit(game, s: int) -> int:
	return value(s) * (2 if dbl and game.foe.shield == 0 else 1)


func text(game, s: int) -> String:
	return "Deal %d damage x%d%s" % [attack_value(game, value(s)), hits, _dbl_note()]


func text_for(game, domino, s: int) -> String:
	if hits_src == "":
		return text(game, s)
	return "Deal %d damage %d times%s (%s)" % [attack_value(game, value(s)), hits_for(domino), _dbl_note(), PipMetric.NOTES.get(hits_src, "the pip total")]


func caption(game, s: int) -> String:
	return "%dx%d" % [attack_value(game, value(s)), hits]


func caption_for(game, domino, s: int) -> String:
	var n := hits_for(domino)
	if not dbl or game == null or not game.in_battle:
		return "%dx%d" % [attack_value(game, value(s)), n]
	# Double with no shield: play the hits on copies. If the shield breaks part way, the hits differ ("3+6").
	var from: Dictionary = view if not view.is_empty() else {"pl": game.pl, "foe": game.foe}
	var sim := {"pl": from.pl.snapshot(), "foe": from.foe.snapshot()}
	var dealt: Array[int] = []
	for i in n:
		var base := value(s) * (2 if sim.foe.shield == 0 else 1)
		dealt.append(DamageCmd.attack_value(game, sim.pl, sim.foe, base))
		sim_attack(game, sim, base)
	if dealt.count(dealt[0]) == n:
		return "%dx%d" % [dealt[0], n]
	return "+".join(dealt.map(func(x): return str(x)))


func apply(game, domino, s: int) -> void:
	var n := hits_for(domino)
	for i in n:
		if game.foe.hp <= 0:
			break
		attack(game, _per_hit(game, s))
		game.ui.refresh()
		await game.ui.hit_beat(i < n - 1)


func preview(game, domino, s: int, sim: Dictionary) -> void:
	for i in hits_for(domino):
		sim_attack(game, sim, value(s) * (2 if dbl and sim.foe.shield == 0 else 1))
