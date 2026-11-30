extends SceneTree
## Tests for the short / long domino descriptions (scripts/desc_text.gd) and the helper icon set.
## Run:
##   godot --headless -s tests/test_descriptions.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DescText = preload("res://scripts/desc_text.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Icons = preload("res://scripts/icons.gd")

var fails := 0
var checks := 0


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 1000
	g.foe.max_hp = 1000
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	return g


func make(g: Game, name: String, a: int, b: int):
	var d = g.make_domino(Dominoes.index_of(name))
	d.a = a
	d.b = b
	return d


func _initialize() -> void:
	test_tokens()
	test_short()
	test_long()
	test_catalogue()
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)


func test_tokens() -> void:
	var t := DescText.tokens("{0}{damage} {first} x{v1}")
	expect(t.size() == 6 and t[0].t == "num" and t[0].i == 0 and t[1].t == "icon" and t[1].s == "damage", "tokens: {0}{damage} is a number and an icon")
	expect(t[3].t == "icon" and t[3].s == "first" and t[5].t == "val" and t[5].i == 1, "tokens: {first} is an icon, {v1} is a base value")
	expect(DescText.used("{0}{damage} {2}{draw} {v1}") == [0, 2, 1], "used() lists the effects a template names")
	expect(DescText.tokens("{rerollA} {impS}")[2].s == "impS", "icon names may use capitals (the kinds)")


func test_short() -> void:
	var g := fresh()
	var slash = make(g, "Slash", 3, 4)
	g.hand = [slash]
	var c := g.caps(0)
	expect(c.size() == 1 and c[0].k == "damage" and c[0].num == "9", "Slash: the calculated damage and a sword (%s)" % [c])
	g.pl.add("power", 2)
	expect(g.caps(0)[0].num == "11", "the number includes Power: 9 + 2")
	var quick = make(g, "Quick Strike", 1, 1)
	g.hand = [quick]
	c = g.caps(0)
	expect(c.size() == 2 and c[0].k == "damage" and c[0].num != "" and c[1].k == "first" and c[1].num == "", "Quick Strike: damage, then the 1st marker (%s)" % [c])
	g.played_this_turn = true
	c = g.caps(0)
	expect(c.size() == 2 and c[0].k == "x" and c[0].num == "" and c[1].k == "first", "after a domino was played: a red X and the 1st marker stay (%s)" % [c])
	g = fresh()
	var inferno = make(g, "Inferno", 4, 2)
	g.hand = [inferno]
	expect(g.caps(0)[0].k == "damage" and g.caps(0)[0].num == "3", "Inferno: damage and a sword; it counts its own 4 pip (3 x 1)")
	g = fresh()
	var lvl = make(g, "Slash", 3, 4)
	var cond_data = Dominoes.make_data(lvl.data.id, _with(lvl.data.row, {"c": "first"}))
	lvl.data = cond_data
	g.hand = [lvl]
	expect(g.caps(0).size() == 2 and g.caps(0)[1].k == "first", "a level that adds a first-only condition gets the 1st marker even with its own short text")
	var cheap = make(g, "Cheap Shot", 2, 4)
	cheap.data = Dominoes.make_data(cheap.data.id, _with(cheap.data.row, {"c": ""}))
	g.hand = [cheap]
	expect(g.caps(0).size() == 1 and g.caps(0)[0].k == "damage", "a level that removes the condition drops the 1st marker")
	var plain = make(g, "Mend", 2, 1)
	expect(DescText.short_template(plain.data) == "{0}{heal}", "no custom text: every effect as {i}{icon}")
	var fb = make(g, "Cheap Shot", 2, 4)
	expect(DescText.short_template(fb.data).contains("{first}"), "a first-turn domino carries the marker")
	var up = make(g, "Slash", 3, 4)
	up.data.effects.append(up.data.effects[0])         # an upgrade can add an effect the text does not name
	g.hand = [up]
	expect(g.caps(0).size() == 2, "an effect the short text does not name is added")


func _with(row: Dictionary, changes: Dictionary) -> Dictionary:
	var out: Dictionary = row.duplicate(true)
	for k in changes:
		out[k] = changes[k]
	return out


func test_long() -> void:
	var g := fresh()
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	var slash = make(g, "Slash", 3, 4)
	g.hand = [slash]
	DominoText.fill(rt, g, slash, 0)
	expect(rt.get_parsed_text().contains("Deal 9 damage."), "Slash long text: Deal 9 damage. (%s)" % rt.get_parsed_text().replace("\n", " | "))
	var inferno = make(g, "Inferno", 4, 2)
	g.hand = [inferno]
	g.placed.append({"x": 0, "y": 0, "rot": 0, "a": 4, "b": 4, "owner": "pl"})
	g.occ[Vector2i(0, 0)] = {"id": 1, "owner": "pl", "pip": 4}
	DominoText.fill(rt, g, inferno, 0)
	var txt := rt.get_parsed_text()
	expect(txt.contains("Deal 3 damage for each") and txt.contains("pip on the board: ") and not txt.contains("{"), "Inferno long text names the per-pip damage and the total (%s)" % txt.replace("\n", " | "))
	var mend = make(g, "Mend", 2, 1)
	DominoText.fill(rt, g, mend, -1)
	expect(rt.get_parsed_text().contains("Restore") or rt.get_parsed_text().contains("Heal") or rt.get_parsed_text().contains("heal"), "no long text: the one-line-per-effect text is used (%s)" % rt.get_parsed_text().replace("\n", " | "))
	rt.free()


## Every template in the catalogue must use real icons and name real effects.
func test_catalogue() -> void:
	var bad := []
	var with_text := 0
	for row in Dominoes.TY:
		for key in ["s", "d"]:
			if not row.has(key):
				continue
			with_text += 1
			var named := []
			for t in DescText.tokens(row[key]):
				if t.t == "icon" and not Icons.exists(t.s):
					bad.append("%s: no icon {%s}" % [row.n, t.s])
				if (t.t == "num" or t.t == "val"):
					named.append(t.i)
					if t.i >= row.fx.size():
						bad.append("%s: {%d} but only %d effects" % [row.n, t.i, row.fx.size()])
			for i in row.fx.size():
				if not named.has(i):
					bad.append("%s: %s does not name effect %d" % [row.n, key, i])
	expect(with_text > 0 and bad.is_empty(), "every short / long text uses known icons and names every effect %s" % [bad])
