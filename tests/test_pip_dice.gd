extends "res://tests/harness.gd"
## Tests for the pip dice in domino text (scripts/pip_formula.gd): a number that comes from the pips is written as dice
## ("2 x [6] (12)"), the finished number follows in brackets, and numbers that do not come from the pips stay as they are.
## Run:
##   godot --headless -s tests/test_pip_dice.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Icons = preload("res://scripts/icons.gd")
const PipFormula = preload("res://scripts/pip_formula.gd")
const DominoText = preload("res://scripts/domino_text.gd")


func fresh() -> Game:
	install_test_dominoes()
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 1000
	g.foe.max_hp = 1000
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	return g


## A domino with these pips, rolled (so they count as they are).
func made(g: Game, name: String, a: int, b: int):
	var d = g.make_named(name)
	d.a = a
	d.b = b
	d.rolled = true
	return d


func line(g: Game, d, i: int = 0) -> String:
	return PipFormula.entries(g, d)[i].text


func _initialize() -> void:
	test_icons()
	test_formulas()
	test_unsettled()
	test_card()
	finish()


func test_icons() -> void:
	for n in 7:
		for suffix in ["", "_hi", "_lo"]:
			var name := "die_%d%s" % [n, suffix]
			expect(Icons.exists(name) and Icons.size_of(name) == 13, "%s is an icon, drawn 13 x 13" % name)
			var tex := Icons.texture(name)
			expect(tex.get_width() == 13 and tex.get_height() == 13, "%s is a 13 x 13 picture" % name)
	expect(Icons.size_of("damage") == Icons.SIZE, "the other icons keep their size")


func test_formulas() -> void:
	var g := fresh()
	var product = made(g, "Product Smash", 3, 6)
	expect(line(g, product) == "Deal :die_3: x :die_6: (18) damage", "a product: [3] x [6], then what it deals (%s)" % line(g, product))
	g.pl.add("power", 2)
	expect(line(g, product) == "Deal :die_3: x :die_6: (20) damage", "Power is in the number in brackets, not in the dice (%s)" % line(g, product))
	g.pl.statuses.clear()
	var skew = made(g, "Skew Strike", 2, 5)
	expect(line(g, skew).contains(":die_5: - :die_2:") and line(g, skew).contains("3 x (") and line(g, skew).contains("+ 3 ("), "a difference: the higher pip first, times 3, plus 3 (%s)" % line(g, skew))
	var guard = made(g, "Guard", 1, 3)
	expect(line(g, guard) == "Gain 2 x (:die_1: + :die_3:) (8) shield", "a total: 2 x ([1] + [3]) (%s)" % line(g, guard))
	var fortify = made(g, "Test Bulwark", 2, 4)
	expect(line(g, fortify, 0) == "Max shield +:die_2_lo: (2)" and line(g, fortify, 1) == "Gain :die_4_hi: (4) shield", "the lower pip (arrow down) and the higher pip (arrow up) are one die (%s | %s)" % [line(g, fortify, 0), line(g, fortify, 1)])
	var fortify_rev = made(g, "Test Bulwark", 5, 1)
	expect(line(g, fortify_rev, 0) == "Max shield +:die_1_lo: (1)" and line(g, fortify_rev, 1) == "Gain :die_5_hi: (5) shield", "whichever half is higher")
	# numbers that do not follow the pips stay as they were
	var reckless = made(g, "Reckless Strike", 1, 6)
	expect(line(g, reckless) == "Deal 15 damage" and not line(g, reckless).contains("die"), "a fixed number has no dice (%s)" % line(g, reckless))
	var twin = made(g, "Twin Strike", 2, 2)
	expect(line(g, twin) == "Deal 3 damage x2", "so does the number of hits")
	# the old text is still what game.fx_entries() says (the log, the tests ...)
	expect(g.fx_entries(product)[0].text.contains("18") and not g.fx_entries(product)[0].text.contains("die"), "the other texts of the game have no dice")


func test_unsettled() -> void:
	var g := fresh()
	var chaos = g.make_named("Chaotic Force")
	expect(chaos.unsettled() and chaos.pips_text() == "1-6|1-6", "Chaotic Force has two 1-6 halves before the battle")
	var t0 := line(g, chaos, 0)
	var t1 := line(g, chaos, 1)
	expect(t0.contains(":die_1_lo: (1)"), "the lower pip, unsettled: the lowest it can be (%s)" % t0)
	expect(t1.contains(":die_6_hi: (6)"), "the higher pip, unsettled: the highest it can be (%s)" % t1)
	var smash = g.make_named("Product Smash")
	expect(smash.unsettled(), "Product Smash is unsettled in the library")
	expect(line(g, smash) == "Deal :die_5: x :die_5: (25) damage", "a product, unsettled: the average of each half, rounded up (4-6 is 5, 3-6 is 4.5, so 5: %s)" % line(g, smash))
	var skew = g.make_named("Skew Strike")
	if skew.unsettled():
		expect(line(g, skew).contains("(") and not line(g, skew).contains("-6"), "no ranges in the text (%s)" % line(g, skew))
	expect(chaos.pips_text() == "1-6|1-6", "the pips of the domino itself still show their ranges")


func test_card() -> void:
	var g := fresh()
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	var shiv = made(g, "Test Shiv", 3, 4)
	DominoText.fill(rt, g, shiv, -1, false, true)
	expect(rt.get_parsed_text().contains("+ 2 (9) damage."), "the card of a long text: dice, then (9) (%s)" % rt.get_parsed_text().replace("\n", " | "))
	var product = made(g, "Product Smash", 3, 6)
	DominoText.fill(rt, g, product, -1, false, true)
	expect(rt.get_parsed_text().contains("x (18) damage") or rt.get_parsed_text().contains("(18) damage"), "the card of a one-line-per-effect domino (%s)" % rt.get_parsed_text().replace("\n", " | "))
	var plain := rt.get_parsed_text()
	var old = product.copy()
	DominoText.fill(rt, g, product, -1, false, true, old)
	expect(rt.get_parsed_text() == plain, "tinting a change does not change the words")
	# the long text of a domino that counts pips on the board keeps its numbers
	var inferno = made(g, "Shining Light", 1, 3)
	DominoText.fill(rt, g, inferno, -1, false, true)
	expect(rt.get_parsed_text().contains("Deal 2 damage for each"), "a per pip number that is fixed stays a number (%s)" % rt.get_parsed_text().replace("\n", " | "))
	rt.free()
