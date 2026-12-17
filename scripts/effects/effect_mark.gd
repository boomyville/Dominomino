extends "res://scripts/effects/effect_targets.gd"
## Put a mark (marks.gd) on dominoes: "mark_kind" burned, electrified, frostbite or petrified, and the number of the effect is its
## number. A domino that already has a mark keeps it, so those are not chosen. It produces the dominoes it marked.

const Marks = preload("res://scripts/marks.gd")

var mark_kind := "burned"


func setup(row: Dictionary) -> void:
	super.setup(row)
	mark_kind = str(row.get("mk", "burned"))


func verb() -> String:
	return "mark"


func past() -> String:
	return "marked"


func icon() -> String:
	return {"burned": "burn", "electrified": "paralysis"}.get(mark_kind, "frozen")


func can_target(d) -> bool:
	return d != null and d.mark == ""


func line_end(s: int) -> String:
	return " as %s %d" % [Marks.NAMES.get(mark_kind, mark_kind), value(s)]


func prompt(n_text: String) -> String:
	return "Choose %s to mark as %s." % [n_text, Marks.NAMES.get(mark_kind, mark_kind)]


func do_all(game, targets: Array, s: int) -> void:
	var n := 0
	for d in targets:
		if game.mark_domino(d, mark_kind, value(s)):
			n += 1
	produce(game, n)
