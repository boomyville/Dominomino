extends "res://tests/harness.gd"
## Tests for the readable domino catalogue (dominoes.gd CATALOGUE) and its converter (domino_schema.gd). Run:
##   godot --headless -s tests/test_schema.gd

const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")


func _initialize() -> void:
	_tests()
	await _creator_tests()
	finish()


func _tests() -> void:
	# ---------- the catalogue and the engine table line up ----------
	expect(Dominoes.CATALOGUE.size() == Dominoes.TY.size(), "one engine row per readable row")
	expect(Dominoes.CATALOGUE.size() >= 127, "the built-in 127 dominoes are there")
	expect(Dominoes.CATALOGUE[Dominoes.GARBAGE].name == "Garbage", "Garbage stays at its index")
	var all_ok := true
	for i in Dominoes.CATALOGUE.size():
		var errs := DominoSchema.validate(Dominoes.CATALOGUE[i])
		if not errs.is_empty():
			all_ok = false
			print("      ", Dominoes.CATALOGUE[i].get("name", "?"), ": ", errs)
	expect(all_ok, "every domino in dominoes.gd passes validate()")

	# ---------- readable -> engine, row by row ----------
	var slash := DominoSchema.to_row({
		"name": "Slash", "rarity": "common", "pips": [1, 4], "condition": "always",
		"short_text": "{0}{damage}", "long_text": "Deal {0} damage.",
		"effects": [{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2}],
		"animation_fast": ["slash"],
	})
	expect(slash == {"n": "Slash", "r": "c", "p": [1, 4], "c": "", "s": "{0}{damage}", "d": "Deal {0} damage.",
			"fx": [{"k": "dmg", "m": "S", "a": 1, "b": 2}], "quick": ["slash"]}, "Slash converts to its engine row")
	var fang := DominoSchema.to_row({"name": "Twin Fang", "rarity": "common", "pips": [3, 1], "condition": "always",
			"effects": [{"type": "multi_hit", "scaling": "divided_up", "pips_per_point": 2, "plus": 1, "hits": 2}]})
	expect(fang == {"n": "Twin Fang", "r": "c", "p": [3, 1], "c": "", "fx": [{"k": "hit", "m": "C", "a": 2, "b": 1, "t": 2}]}, "multi_hit / divided_up / hits")
	var wild := DominoSchema.to_row({"name": "Wild Swing", "rarity": "common", "pips": [{"unstable": [1, 5]}, {"unstable": [1, 3]}],
			"effects": [{"type": "damage", "scaling": "linear", "per_pip": 2, "plus": 1, "pips_used": "highest"}]})
	expect(wild.p == [[1, 5, "u"], [1, 3, "u"]] and wild.fx[0].src == "max" and wild.c == "", "unstable pips, pips_used, default condition")
	var risky := DominoSchema.to_row({"name": "x", "rarity": "rare", "pips": [{"volatile": [3, 6]}, 6]})
	expect(risky.p == [[3, 6, "v"], 6] and risky.fx == [], "volatile pips, no effects")
	var fixed := DominoSchema.effect_row({"type": "draw", "scaling": "fixed", "amount": 2})
	expect(fixed == {"k": "draw", "m": "K", "a": 0, "b": 2}, "fixed amount becomes b with a = 0")
	var plain := DominoSchema.effect_row({"type": "reroll_all"})
	expect(plain == {"k": "rerollA"}, "an effect with no number has no m")
	var elem := DominoSchema.effect_row({"type": "damage_per_pip", "pip_number": 1, "where": "board", "scaling": "fixed", "amount": 2})
	expect(elem == {"k": "pipdmg", "p": 1, "w": "board", "m": "K", "a": 0, "b": 2}, "pip_number and where")
	var lv := DominoSchema.to_row({"name": "x", "rarity": "uncommon", "pips": [2, 2], "levels": {
			"2": {"starts_on_top": true}, "0": {"condition": "first_play_this_turn", "effects": [{"type": "gain_energy", "scaling": "fixed", "amount": 3}]}}})
	expect(lv.levels["2"] == {"top": true} and lv.levels["0"] == {"c": "first", "fx": [{"k": "gain", "m": "K", "a": 0, "b": 3}]},
			"level patches convert and are not filled in")

	# ---------- the engine rows in the game ----------
	var s: Dictionary = Dominoes.TY[Dominoes.index_of("Slash")]
	expect(s.n == "Slash" and s.r == "c" and s.p == [1, 4] and s.fx[0].k == "dmg", "Dominoes.TY holds the converted Slash")
	expect(Dominoes.build().size() == Dominoes.CATALOGUE.size(), "build() makes a DominoData for every row")

	# ---------- validation ----------
	expect(DominoSchema.validate({"name": "A", "rarity": "common", "pips": [1, 2]}).is_empty(), "a minimal domino is valid")
	expect(not DominoSchema.validate({"rarity": "common", "pips": [1, 2]}).is_empty(), "a name is required")
	expect(not DominoSchema.validate({"name": "A", "rarity": "shiny", "pips": [1, 2]}).is_empty(), "unknown rarity")
	expect(not DominoSchema.validate({"name": "A", "rarity": "common", "pips": [1, 7]}).is_empty(), "pips above 6")
	expect(not DominoSchema.validate({"name": "A", "rarity": "common", "pips": [1]}).is_empty(), "two pips are needed")
	expect(not DominoSchema.validate({"name": "A", "rarity": "common", "pips": [1, 2], "condition": "sometimes"}).is_empty(), "unknown condition")
	expect(not DominoSchema.validate({"name": "A", "rarity": "common", "pips": [1, 2], "colour": "red"}).is_empty(), "unknown key (a typo is caught)")
	expect(not DominoSchema.validate({"name": "A", "rarity": "common", "pips": [1, 2], "effects": [{"type": "explode"}]}).is_empty(), "unknown effect type")
	expect(not DominoSchema.validate({"name": "A", "rarity": "common", "pips": [1, 2],
			"effects": [{"type": "damage", "scaling": "divided_up"}]}).is_empty(), "divided scaling needs pips_per_point")
	expect(not DominoSchema.validate({"name": "A", "rarity": "common", "pips": [{"unstable": [5, 2]}, 1]}).is_empty(), "a range needs lo <= hi")

	# ---------- writing a row back ----------
	var made := {"name": "Test Jab", "rarity": "common", "pips": [1, {"unstable": [1, 3]}], "condition": "always",
			"effects": [{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2}]}
	expect(DominoSchema.literal(made.pips) == "[1, {\"unstable\": [1, 3]}]", "literal() writes JSON-like text")
	var text := DominoSchema.row_text(made)
	expect(text.begins_with("\t{\n\t\t\"name\": \"Test Jab\",\n") and text.contains("\t\t\t{\"type\": \"damage\", \"scaling\": \"linear\", \"per_pip\": 1, \"plus\": 2},\n") and text.ends_with("\t},"), "row_text() lays the row out")
	var src := "const CATALOGUE := [\n\t{\"x\": 1},\n\n\t" + DominoSchema.END_MARKER + " ====\n]\n"
	var out := DominoSchema.insert_into(src, made)
	expect(out.find("Test Jab") > out.find("\"x\"") and out.find("Test Jab") < out.find(DominoSchema.END_MARKER), "insert_into() puts the row above the marker")
	expect(DominoSchema.insert_into("no marker here", made) == "", "no marker, nothing inserted")
	var again := DominoSchema.to_row(made)
	expect(again.p == [1, [1, 3, "u"]] and again.fx[0].k == "dmg", "a written row reads back the same way")


	# ---------- replacing an entry ----------
	var src2 := "\t{\n\t\t\"name\": \"A\",\n\t\t\"levels\": {\n\t\t\t\"2\": {\n\t\t\t},\n\t\t},\n\t},\n\t{\n\t\t\"name\": \"B\",\n\t},\n"
	var out2 := DominoSchema.replace_in(src2, "A", {"name": "A", "rarity": "rare", "pips": [1, 1]})
	expect(out2.contains("\"rarity\": \"rare\"") and not out2.contains("levels") and out2.contains("\"name\": \"B\"") and out2.ends_with("\t},\n"), "replace_in() swaps one entry and leaves the next alone")
	expect(DominoSchema.replace_in(src2, "Nope", {"name": "Nope"}) == "", "no entry of that name, nothing replaced")
	# every entry of the real file is laid out exactly the way the window writes it, so an edit changes only that entry
	var real := FileAccess.get_file_as_string("res://scripts/dominoes.gd")
	var odd := []
	for r in Dominoes.CATALOGUE:
		if DominoSchema.replace_in(real, r.name, r) != real:
			odd.append(r.name)
	expect(odd.is_empty(), "replacing any domino with its own row changes nothing in dominoes.gd %s" % [odd])

## The "Create a domino" window.
func _creator_tests() -> void:
	var Game = load("res://scripts/game.gd")
	var g = Game.new()
	g.new_game(-1, false)
	var w = load("res://scripts/domino_creator.gd").of(self)
	await process_frame
	expect(not w.is_open(), "the window is closed until it is opened")
	w.open(g)
	expect(w.is_open(), "open() shows it")
	var row: Dictionary = w.read_row()
	expect(row.rarity == "common" and row.pips == [2, 1] and row.condition == "always" and row.effects.size() == 1
			and row.effects[0] == {"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 0}, "the form starts as a plain attack: %s" % row)
	expect(not DominoSchema.validate(row).is_empty(), "...but it has no name yet")
	w.name_e.text = "Creator Test Jab"
	w.rarity_o.select(1)     # the second rarity in the list (uncommon)
	w.pip_mode[1].select(1)
	w.pip_mode[1].item_selected.emit(1)
	w.pip_lo[1].value = 1
	w.pip_hi[1].value = 3
	var e = w._effect_rows[0]
	e.scaling.select(e.scaling.item_count - 1)
	e.scaling.item_selected.emit(e.scaling.item_count - 1)
	e.b.value = 3
	e.hits.value = 2
	e.extra.text = "where=board, count=2"
	row = w.read_row()
	expect(row.name == "Creator Test Jab" and row.rarity == "uncommon" and row.pips[1] == {"unstable": [1, 3]}, "name and an unstable pip are read")
	expect(row.effects[0] == {"type": "damage", "scaling": "fixed", "amount": 3, "hits": 2, "where": "board", "count": 2}, "an effect with a fixed amount, hits and extras: %s" % row.effects[0])
	w.anim_o.select(2)
	w.anim_o.item_selected.emit(2)
	w.fx_e.text = "strike"
	row = w.read_row()
	expect(row.animation[2] == ["fx", "strike", {"wait": 8}] and row.animation_fast == ["slash"], "the melee-with-sprite animation puts the fx name in the steps")
	var before: int = w._effect_rows.size()
	w._add_effect()
	expect(w._effect_rows.size() == before + 1 and w.read_row().effects.size() == before + 1, "Add effect adds a row")
	# ---------- editing ----------
	w.open(g, "Slash")
	expect(w._editing == "Slash" and not w.name_e.editable and w.title_l.text == "Edit a domino: Slash", "open(game, name) starts an edit with the name locked")
	var orig: Dictionary = w.catalogue_row("Slash")
	expect(w.read_row() == orig, "an unchanged Slash reads back as the row in dominoes.gd, animation included")
	w.long_e.text = "Deal {0} damage. (edited)"
	expect(w.read_row().long_text.ends_with("(edited)") and w.read_row().animation == orig.animation, "a change shows in the row and the hand-written animation stays")
	w.start("Berserk")
	expect(w.read_row().has("levels") and w.read_row() == w.catalogue_row("Berserk"), "levels stay as they are")
	w.start("Nonexistent")
	expect(w._editing == "" and w.name_e.editable, "an unknown name falls back to a new domino")
	var bad := []
	for r in Dominoes.CATALOGUE:
		w.start(r.name)
		if w.read_row() != r:
			bad.append(r.name)
	expect(bad.is_empty(), "every domino loads into the form and reads back unchanged %s" % [bad])
	w.start("")
	expect(w._editing == "" and w.name_e.text == "" and w._effect_rows.size() == 1 and w.title_l.text == "Create a domino", "the form can be cleared for a new domino")

	# ---------- help ----------
	expect(not w.help_holder.visible, "the help is closed")
	w._open_help()
	expect(w.help_holder.visible and w.help_text.get_parsed_text().contains("How to make a domino"), "Help opens the text")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	w._input(esc)
	expect(not w.help_holder.visible and w.is_open(), "Escape closes the help first, not the window")

	# ---------- the library's Edit button ----------
	var lib = load("res://scripts/library_window.gd").new()
	root.add_child(lib)
	await process_frame
	lib.open(g)
	expect(lib.edit_b.visible and lib._selected != "", "a highlighted domino shows the Edit button")
	var picked: String = lib._selected
	lib._edit_pressed()
	expect(w.is_open() and w._editing == picked, "Edit opens the editor on that domino")
	lib.show_tab("artifact")
	expect(not lib.edit_b.visible, "an artifact has no Edit button")
	lib.queue_free()
	w.close()
	expect(not w.is_open(), "close() hides it")
	w.queue_free()
