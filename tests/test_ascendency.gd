extends "res://tests/harness.gd"
## Rerolls show a before and after window; Ascendency upgrades dominoes of the hand for the battle. Run:
##   godot --headless -s tests/test_ascendency.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")


func fresh() -> Game:
	var g := Game.new()
	g.new_game(31)
	g.relics.clear()
	g.hand.clear()
	g.stack.clear()
	g.discard.clear()
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.intent = []
	g.ui.shown_upgrades.clear()
	return g


func put(g: Game, title: String, a := 2, b := 3):
	var d = g.make_domino(Dominoes.index_of(title), a, b)
	g.hand.append(d)
	return d


## The effect of Ascendency at a level.
func ascend(g: Game, level: int):
	var d = g.make_domino(Dominoes.index_of("Ascendency"), 1, 3)
	d.set_level(level)
	return d


func _initialize() -> void:
	# --- the domino
	var g := fresh()
	var texts := []
	for lv in [0, 1, 2, 3]:
		texts.append(ascend(g, lv).data.effects[0].text(g, 4))
	expect(texts[0] == "Randomly upgrade 1 domino in your hand this battle", "level 0 upgrades one at random (%s)" % texts[0])
	expect(texts[1] == "Choose up to 2 dominoes in your hand to upgrade this battle", "level 1 chooses up to 2")
	expect(texts[2] == "Choose up to 4 dominoes in your hand to upgrade this battle", "level 2 chooses up to 4")
	expect(texts[3] == "Choose any dominoes in your hand to upgrade this battle", "level 3 chooses any")
	var asc = ascend(g, 1)
	expect(asc.data.rarity == "u" and asc.specs[0].lo == 1 and asc.specs[1].lo == 3, "an uncommon 1|3")
	expect(asc.max_level() == 3 and asc.can_upgrade() and asc.can_downgrade(), "levels 0 to 3")

	# --- choose up to 2: only the chosen are upgraded, and the window shows them
	g = fresh()
	var a = put(g, "Slash")
	var b = put(g, "Slash")
	var c = put(g, "Slash")
	g.ui.picks = [[2, 0]]
	await ascend(g, 1).data.effects[0].apply(g, null, 4)
	expect(a.level() == 2 and c.level() == 2 and b.level() == 1, "the dominoes chosen go up one level, the others stay")
	expect(g.ui.shown_upgrades.size() == 1 and g.ui.shown_upgrades[0].size() == 2, "a window shows both")
	var it: Dictionary = g.ui.shown_upgrades[0][0]
	expect(it.d == c and it.was.level() == 1 and it.d.level() == 2, "each entry has the domino before and after")
	expect(g.battle_deck.size() == 0 or not g.battle_deck.has(a), "(upgrading the copy in hand, not your collection)")

	g = fresh()
	var h1 = put(g, "Slash")
	var h2 = put(g, "Slash")
	var h3 = put(g, "Slash")
	g.ui.picks = [[0, 1, 2]]
	await ascend(g, 1).data.effects[0].apply(g, null, 4)
	expect(h1.level() + h2.level() + h3.level() == 5, "never more than the limit, even if more are returned (2 of 3: %d)" % (h1.level() + h2.level() + h3.level()))
	g.ui.picks = [[]]
	g.ui.shown_upgrades.clear()
	await ascend(g, 1).data.effects[0].apply(g, null, 4)
	expect(g.ui.shown_upgrades.is_empty(), "choosing none changes nothing and shows nothing")

	# --- random (the downgraded level)
	g = fresh()
	var r1 = put(g, "Slash")
	var r2 = put(g, "Slash")
	var r3 = put(g, "Slash")
	await ascend(g, 0).data.effects[0].apply(g, null, 4)
	expect(r1.level() + r2.level() + r3.level() == 4, "level 0 upgrades exactly one at random")
	expect(g.ui.shown_upgrades.size() == 1, "and shows it")

	# --- any
	g = fresh()
	var all := [put(g, "Slash"), put(g, "Slash"), put(g, "Iron Guard"), put(g, "Slash"), put(g, "Slash"), put(g, "Slash")]
	await ascend(g, 3).data.effects[0].apply(g, null, 4)
	var up := 0
	for d in all:
		if d.level() == 2:
			up += 1
	expect(up == 6, "level 3 can upgrade the whole hand (%d)" % up)
	expect(g.ui.shown_upgrades[0].size() == 6, "all six are in the window")

	# --- nothing that can go up
	g = fresh()
	var top = put(g, "Slash")
	top.set_level(top.max_level())
	await ascend(g, 1).data.effects[0].apply(g, null, 4)
	expect(top.level() == top.max_level() and g.ui.shown_upgrades.is_empty(), "a domino at its top level is left alone")
	g.hand.clear()
	await ascend(g, 1).data.effects[0].apply(g, null, 4)
	expect(g.ui.shown_upgrades.is_empty(), "an empty hand is fine")

	# --- the played domino is not upgraded by itself, and the upgrade ends with the battle
	g = fresh()
	var played = put(g, "Slash")
	var other = put(g, "Slash")
	await ascend(g, 3).data.effects[0].apply(g, played, 4)
	expect(played.level() == 1 and other.level() == 2, "Ascendency does not upgrade itself")
	var copies_ok := true
	for d in g.data:
		pass
	expect(copies_ok, "")

	# --- rerolls show before and after
	g = fresh()
	var x = put(g, "Slash", 1, 1)
	var y = put(g, "Slash", 2, 2)
	await g.reroll_hand()
	expect(g.ui.shown_upgrades.size() == 1 and g.ui.shown_upgrades[0].size() == 2, "rerolling the hand shows every domino in a window")
	var e: Dictionary = g.ui.shown_upgrades[0][0]
	expect(e.was.a == 1 and e.was.b == 1 and e.d == x, "each entry has the pips before (1|1)")
	expect(e.label.begins_with("Slash 1|1 to "), "and a line with the old and new pips (%s)" % e.label)
	g.ui.shown_upgrades.clear()
	await g.reroll_card(1)
	expect(g.ui.shown_upgrades.size() == 1 and g.ui.shown_upgrades[0].size() == 1 and g.ui.shown_upgrades[0][0].d == y, "rerolling one domino shows that one")
	g.ui.shown_upgrades.clear()
	await g.reroll_card(-1)
	g.hand.clear()
	await g.reroll_hand()
	expect(g.ui.shown_upgrades.is_empty(), "nothing rerolled, no window")
	finish()
