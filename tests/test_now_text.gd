extends SceneTree
## Tests that the "(3 now)" / "{0} now" notes in domino texts only show in a battle: outside one there is no board or hand
## to count. Run:
##   godot --headless -s tests/test_now_text.gd

const Game = preload("res://scripts/game.gd")
const DescText = preload("res://scripts/desc_text.gd")

var fails := 0
var checks := 0


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func _initialize() -> void:
	var g := Game.new()
	var in_texts := 0
	var in_longs := 0
	for i in g.data.size():
		var d = g.make_domino(i)
		for e in d.data.effects:
			if e.shown_text(g, d).contains(" now"):
				in_texts += 1
		if DescText.without_now(g, d.data.long).contains(" now"):
			in_longs += 1
	expect(in_texts > 0, "in a battle some effect texts say what the number is now (%d)" % in_texts)
	expect(in_longs > 0, "in a battle some long texts say what the number is now (%d)" % in_longs)
	g.leave_battle()
	var out_texts := 0
	var out_longs := 0
	for i in g.data.size():
		var d = g.make_domino(i)
		for e in d.data.effects:
			if e.shown_text(g, d).contains(" now"):
				out_texts += 1
		if DescText.without_now(g, d.data.long).contains(" now"):
			out_longs += 1
	expect(out_texts == 0, "out of battle no effect text says \"now\" (%d)" % out_texts)
	expect(out_longs == 0, "out of battle no long text says \"now\" (%d)" % out_longs)
	var tpl := "Deal {v0} damage for each {earth} pip on the board: {0} now."
	expect(DescText.without_now(g, tpl) == "Deal {v0} damage for each {earth} pip on the board.", "the note is cut and the sentence still ends: %s" % DescText.without_now(g, tpl))
	g.start_battle()
	expect(DescText.without_now(g, tpl) == tpl, "a battle keeps the note")
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)
