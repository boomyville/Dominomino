extends "res://tests/harness.gd"
## Tests for the dev tools: the entry as text and the random domino in the "Create a domino" window, the engine row ->
## readable row converter, and the debug "Add to hand" of the Settings window. Run:
##   godot --headless -s tests/test_dev_tools.gd

const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const DominoRandom = preload("res://scripts/domino_random.gd")
const Upgrades = preload("res://scripts/upgrades.gd")
const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")


func _initialize() -> void:
	_convert_tests()
	_text_tests()
	_random_tests()
	_debug_add_tests()
	await _creator_tests()
	finish()


func _strip_levels(r: Dictionary) -> Dictionary:
	var out := r.duplicate(true)
	out.erase("levels")
	return out


## engine -> readable -> engine gives the same engine row, for every domino and every level of it.
func _convert_tests() -> void:
	var bad := []
	var bad_levels := []
	for i in Dominoes.TY.size():
		var row: Dictionary = _strip_levels(Dominoes.TY[i])
		var back := DominoSchema.from_row(row)
		if not DominoSchema.validate(back).is_empty() or DominoSchema.to_row(back) != row:
			bad.append(row.n)
		for lv in [0, 2, 3, 4]:
			var lrow: Dictionary = _strip_levels(Upgrades.level_row(Dominoes.TY[i], lv))
			var lback := DominoSchema.from_row(lrow)
			if not DominoSchema.validate(lback).is_empty() or DominoSchema.to_row(lback) != lrow:
				bad_levels.append("%s %d" % [row.n, lv])
	expect(bad.is_empty(), "from_row() turns every engine row back into a valid readable row that converts the same %s" % [bad])
	expect(bad_levels.is_empty(), "...and every worked-out level too %s" % [bad_levels.slice(0, 5)])


func _text_tests() -> void:
	var bad := []
	for r in Dominoes.CATALOGUE:
		var got := DominoSchema.parse_text(DominoSchema.row_text(r))
		if not got.has("row") or DominoSchema.to_row(got.row) != DominoSchema.to_row(r):
			bad.append(r.name)
	expect(bad.is_empty(), "every entry of dominoes.gd reads back from its own text (levels included) %s" % [bad])
	var typed := DominoSchema.parse_text("""
	{
		"name": "Typed",   # a comment
		"rarity": "common",
		"pips": [2, 3],
		"effects": [
			{"type": "damage", "scaling": "rounded", "per_pip": 1.5, "plus": 2},
		],
		"levels": {
			0: {"condition": "shield_below_1"},
			"2": {"effects": [{"type": "damage", "scaling": "rounded", "per_pip": 1.5, "plus": 5},]},
		},
	},""")
	expect(typed.has("row") and DominoSchema.validate(typed.row).is_empty(), "text with comments, trailing commas and a number as a level key reads")
	if typed.has("row"):
		expect(typed.row.levels.has("0") and typed.row.levels.has("2") and typed.row.effects[0].per_pip == 1.5, "level keys become text, numbers keep their type")
	expect(DominoSchema.parse_text("{\"name\": \"x\", \"pips\": [1, 2]").has("error"), "a missing bracket is an error, not a crash")
	expect(DominoSchema.parse_text("[1, 2]").has("error"), "a list is not an entry")


func _random_tests() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var invalid := []
	var wrong_type := []
	var level_problems := []
	var made := 0
	for rarity in DominoRandom.RARITIES:
		for type in DominoRandom.TYPES:
			for k in 40:
				var l := rng.randi_range(0, 6)
				var r := rng.randi_range(0, 6)
				var row := DominoRandom.generate(rarity, type, l, r, {"levels": true, "condition": true}, rng)
				row["name"] = "Random Test %d" % made
				made += 1
				var errs := DominoSchema.validate(row)
				if not errs.is_empty():
					invalid.append([row, errs])
					continue
				var engine := DominoSchema.to_row(row)
				var d = Dominoes.make_data(Dominoes.TY.size(), engine)
				if d.type() != type:
					wrong_type.append(row)
				for lv in range(d.lowest_level(), d.max_level() + 1):
					var ld = Dominoes.make_data(Dominoes.TY.size(), Upgrades.level_row(engine, lv))
					if ld.type() != type:
						level_problems.append([row.name, lv])
				var top: int = d.max_level()
				var want_levels: int = top - 1 + (1 if d.lowest_level() == 0 else 0)
				if row.get("levels", {}).size() != want_levels:
					level_problems.append([row.name, "levels %d, want %d" % [row.get("levels", {}).size(), want_levels]])
	expect(invalid.is_empty(), "%d random dominoes all pass validate() %s" % [made, invalid.slice(0, 2)])
	expect(wrong_type.is_empty(), "a random attack is an attack and a random skill a skill %s" % [wrong_type.slice(0, 2)])
	expect(level_problems.is_empty(), "every level of a random domino is written out and keeps its type %s" % [level_problems.slice(0, 3)])
	var plain := DominoRandom.generate("rare", "skill", 3, 3, {"levels": false, "condition": false}, rng)
	expect(not plain.has("levels") and plain.condition == "always", "levels and the condition can be switched off")
	var leg := DominoRandom.generate("legendary", "attack", 0, 0, {}, rng)
	expect(leg.get("levels", {}).keys() == ["0"], "a legendary only gets a downgrade")
	var name := DominoRandom.random_name("attack", rng, func(n: String): return Dominoes.index_of(n) >= 0)
	expect(name != "" and Dominoes.index_of(name) < 0, "a suggested name is not taken: %s" % name)


func _debug_add_tests() -> void:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 200
	g.foe.max_hp = 200
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	g.in_battle = false
	var slash := Dominoes.index_of("Slash")
	g.debug_add_to_hand(slash, 3)
	expect(g.hand.is_empty(), "debug add does nothing outside a battle")
	g.in_battle = true
	g.debug_add_to_hand(slash, 3)
	expect(g.hand.size() == 1 and g.hand[0].data.title == "Slash" and g.hand[0].level() == 3 and g.hand[0].origin == "created",
			"debug add puts a created Slash of level 3 in the hand")
	g.debug_add_to_hand(Dominoes.index_of("Beginner's Luck"), 0)
	expect(g.hand.size() == 2 and g.hand[1].level() == 0, "a level 0 (downgraded) domino can be added")
	g.debug_add_to_hand(-1, 1)
	g.debug_add_to_hand(99999, 1)
	expect(g.hand.size() == 2, "a kind that does not exist is ignored")


func _creator_tests() -> void:
	var g = Game.new()
	g.new_game(-1, false)
	var w = load("res://scripts/domino_creator.gd").of(self)
	await process_frame
	w.open(g, "Momentum Strike")     # (a domino that does not spell its levels out)
	var base_fx: Array = w.read_row().effects
	w._show_text(true)
	expect(w.text_e.text.begins_with("{") and w.text_e.text.contains("\"name\": \"Momentum Strike\""), "Edit as text shows the entry")
	# write a level 2 by hand in the text
	var t: String = w.text_e.text
	t = t.trim_suffix("}") + "\t\"levels\": {\"2\": {\"effects\": [{\"type\": \"damage\", \"scaling\": \"linear\", \"per_pip\": 1, \"plus\": 9}]}},\n}"
	w.text_e.text = t
	w._apply_text()
	var row: Dictionary = w.read_row()
	expect(row.has("levels") and row.levels.has("2") and row.levels["2"].effects[0].plus == 9, "Apply text puts a hand-written level into the form: %s" % [row.get("levels", {})])
	expect(row.name == "Momentum Strike" and row.effects == base_fx, "the base domino stays as the text has it")
	w._write_out_levels()
	row = w.read_row()
	expect(row.levels.keys().size() == 4 and row.levels.has("0") and row.levels.has("3") and row.levels.has("4"),
			"Write out levels adds the levels the game would make: %s" % [row.levels.keys()])
	expect(row.levels["2"].effects[0].plus == 9, "...and keeps the one written by hand")
	expect(w.text_e.text.contains("\"4\": {"), "the text box shows the written-out levels")
	# a level not written by hand shows what the game makes
	w.start("Spare Parts")
	w._switch_level(2)
	var shown: Dictionary = w.read_form()
	var expected := DominoSchema.from_row(Upgrades.level_row(Dominoes.TY[Dominoes.index_of("Spare Parts")], 2))
	expect(shown.effects == expected.effects, "a worked-out level shows its own numbers, not the base's: %s" % [shown.effects])
	w.level_custom.button_pressed = true
	expect(w._levels.has(2) and w.read_form().effects == expected.effects, "ticking 'write by hand' starts from what the game makes")
	# random
	w.rand_rarity.select(DominoRandom.RARITIES.find("uncommon"))
	w.rand_type.select(DominoRandom.TYPES.find("skill"))
	w.rand_pips[0].value = 4
	w.rand_pips[1].value = 1
	w._generate_random()
	row = w.read_row()
	expect(w._editing == "" and row.rarity == "uncommon" and row.pips == [4, 1] and row.name != "", "Random fills the form with a new domino: %s" % [row])
	expect(DominoSchema.validate(row).is_empty() and Dominoes.index_of(row.name) < 0, "...that is valid and has a free name")
	expect(row.get("levels", {}).size() == 3, "...with its downgrade and both upgrades written out")
	w.close()
