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
	_hardening_tests()
	_level_tests()
	# ---------- the catalogue and the engine table line up ----------
	expect(Dominoes.CATALOGUE.size() == Dominoes.TY.size(), "one engine row per readable row")
	expect(Dominoes.CATALOGUE.size() >= 97, "the built-in 97 dominoes are there")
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
	var plain := DominoSchema.effect_row({"type": "reroll", "pick": "all"})
	expect(plain == {"k": "reroll", "pick": "all"}, "an effect with no number has no m")
	var elem := DominoSchema.effect_row({"type": "damage", "per": "pips", "pip_number": 1, "where": "board", "scaling": "fixed", "amount": 2})
	expect(elem == {"k": "dmg", "per": "pips", "p": 1, "w": "board", "m": "K", "a": 0, "b": 2}, "per, pip_number and where")
	var chained := DominoSchema.effect_row({"type": "shield", "scaling": "fixed", "amount": 4, "from": 0})
	expect(chained == {"k": "shield", "fr": 0, "m": "K", "a": 0, "b": 4}, "from is the effect it is chained to")
	var lv := DominoSchema.to_row({"name": "x", "rarity": "uncommon", "pips": [2, 2], "levels": {
			"2": {"starts_on_top": true}, "0": {"condition": "played_0_or_fewer_this_turn", "effects": [{"type": "gain_energy", "scaling": "fixed", "amount": 3}]}}})
	expect(lv.levels["2"] == {"top": true} and lv.levels["0"] == {"c": "n:tPlay:le:0", "fx": [{"k": "gain", "m": "K", "a": 0, "b": 3}]},
			"level patches convert and are not filled in")

	# ---------- the engine rows in the game ----------
	var s: Dictionary = Dominoes.TY[Dominoes.index_of("Slash")]
	expect(s.n == "Slash" and s.r == "w" and s.p == [1, 2] and s.fx[0].k == "dmg", "Dominoes.TY holds the converted Slash")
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
	expect(text.begins_with("\t{\n\t\t\"name\": \"Test Jab\",\n") and text.contains("\t\t\t{\"type\": \"damage\", \"scaling\": \"linear\", \"per_pip\": 1, \"plus\": [") and text.ends_with("\t},"), "row_text() lays the row out")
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
## One definition per domino, with a list per level: nothing may be missing.
func _level_tests() -> void:
	var missing := []
	for r in Dominoes.CATALOGUE:
		if r.has("levels"):
			missing.append("%s (old \"levels\" key)" % r.name)
		elif DominoSchema.level_ids(r).size() > 1:
			if not DominoSchema.is_leveled(r) or not DominoSchema.validate(r).is_empty():
				missing.append(r.name)
			else:
				var got: Array = DominoSchema.expand(r).levels.keys()
				for i in DominoSchema.level_ids(r):
					if i != 1 and not got.has(str(i)):
						missing.append("%s level %d" % [r.name, i])
	expect(missing.is_empty(), "every domino spells out every one of its levels %s" % [missing])
	var rare := {"name": "Probe", "rarity": "rare", "pips": [1, 2], "effects": [
			{"type": "damage", "scaling": "fixed", "amount": [4, 6, 9]},
			{"type": ["end_turn", null, null]}]}
	expect(DominoSchema.validate(rare).is_empty(), "levels: a list per level is valid")
	var rows := DominoSchema.to_row(rare)
	expect(rows.fx.size() == 1 and rows.fx[0].b == 6, "levels: level 1 is the base, without the null effect")
	expect(rows.levels["0"].fx.size() == 2 and rows.levels["2"].fx[0].b == 9, "levels: each level takes its own entry")
	var short := rare.duplicate(true)
	short.effects[0].amount = [4, 6]
	expect(not DominoSchema.validate(short).is_empty(), "levels: a list that is too short is a problem")
	var gap := rare.duplicate(true)
	gap.effects[0].amount = [4, 6, null]
	expect(not DominoSchema.validate(gap).is_empty(), "levels: a null where a number is needed is a problem")
	var ordered := rare.duplicate(true)
	ordered.effects = [[{"type": "draw", "amount": 1}], [{"type": "heal", "amount": 1}]]
	expect(not DominoSchema.validate(ordered).is_empty(), "levels: a missing effect list is a problem")
	ordered.effects.append([{"type": "heal", "amount": 2}, {"type": "draw", "amount": 1}])
	expect(DominoSchema.validate(ordered).is_empty() and DominoSchema.to_row(ordered).levels["2"].fx[0].k == "heal",
			"levels: a list per level keeps its order")
	var draft := {"name": "Probe", "rarity": "common", "pips": [1, 2], "effects": [{"type": "damage", "scaling": "fixed", "amount": 6}]}
	var full := DominoSchema.compact(draft)
	expect(full.effects[0].amount is Array and full.effects[0].amount.size() == 5 and DominoSchema.validate(full).is_empty(),
			"levels: compact() fills in the levels that were not written")


## Rows that are wrong must be reported (never crash), and a row is only written when it is whole.
func _hardening_tests() -> void:
	var base := {"name": "Probe", "rarity": "common", "pips": [1, 2]}
	var fx := func(e: Dictionary) -> Array:
		var r := base.duplicate(true)
		r["effects"] = [e]
		return DominoSchema.validate(r)
	expect(DominoSchema.validate(base).is_empty(), "hardening: the plain row is fine")
	var bad := base.duplicate(true)
	bad["pips"] = [2.5, 3]
	expect(not DominoSchema.validate(bad).is_empty(), "a fractional pip is refused")
	bad["pips"] = [{"unstable": ["a", 2]}, 1]
	expect(not DominoSchema.validate(bad).is_empty(), "a pip range of text is refused, not a crash")
	bad = base.duplicate(true)
	bad["name"] = 5
	expect(not DominoSchema.validate(bad).is_empty(), "a name that is not text is refused")
	bad = base.duplicate(true)
	bad["ephemeral"] = "yes"
	expect(not DominoSchema.validate(bad).is_empty(), "ephemeral must be true or false")
	bad = base.duplicate(true)
	bad["short_text"] = 7
	expect(not DominoSchema.validate(bad).is_empty(), "a text that is not text is refused")
	expect(not fx.call({"type": "damage"}).is_empty(), "a damage effect with no scaling or amount is refused")
	expect(fx.call({"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2}).is_empty(), "a damage effect with scaling is fine")
	expect(fx.call({"type": "heal", "amount": 3}).is_empty(), "an amount is a number source too")
	expect(fx.call({"type": "upgrade"}).is_empty() and fx.call({"type": "reroll"}).is_empty(), "effects with no number of their own need none")
	expect(not fx.call({"type": "damage", "scaling": "linear", "per_pip": "1"}).is_empty(), "a per_pip that is text is refused")
	expect(not fx.call({"type": "damage", "scaling": "divided_up", "pips_per_point": [2]}).is_empty(), "a list as pips_per_point is refused, not a crash")
	expect(DominoSchema.duplicate_names([{"name": "A"}, {"name": "B"}, {"name": "A"}]) == ["A"], "two rows with one name are found")
	expect(DominoSchema.duplicate_names(Dominoes.CATALOGUE).is_empty(), "no two dominoes of the catalogue share a name")
	expect(DominoSchema.literal(1.0) == "1.0" and DominoSchema.literal(3.0) == "3.0" and DominoSchema.literal(1.2) == "1.2" and DominoSchema.literal(3) == "3", "a whole float is written with its .0 on every Godot version")
	# writing into a copy of the file
	var tmp := "user://catalogue_test.gd"
	var real := FileAccess.get_file_as_string("res://scripts/dominoes.gd")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(real)
	f.close()
	var made := {"name": "Test Jab", "rarity": "common", "pips": [1, 2], "condition": "always",
			"effects": [{"type": "damage", "scaling": "linear", "per_pip": 1.0, "plus": 2}]}
	expect(DominoSchema.save_to_file(made, "", tmp) == "", "a good new row is written")
	var written := FileAccess.get_file_as_string(tmp)
	expect(written.contains("\"name\": \"Test Jab\"") and written.contains("\"per_pip\": [") and written.contains("1.0"), "and it is in the file, written the way the window writes it")
	expect(DominoSchema.save_to_file(made, "", tmp).contains("already exists"), "a second row with that name is refused")
	var edited := made.duplicate(true)
	edited["rarity"] = "rare"
	expect(DominoSchema.save_to_file(edited, "Test Jab", tmp) == "" and FileAccess.get_file_as_string(tmp).contains("\"rarity\": \"rare\""), "an edit replaces the entry")
	var broken := "const CATALOGUE := [\n\t{\n\t\t\"name\": \"Old\",\n\t},\n\t" + DominoSchema.END_MARKER + " ====\n"      # no closing ]
	f = FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string(broken)
	f.close()
	Engine.print_error_messages = false      # Godot's parse error for this text is expected, so keep it out of the log
	var msg := DominoSchema.save_to_file(made, "", tmp)
	Engine.print_error_messages = true
	expect(msg.contains("break") and FileAccess.get_file_as_string(tmp) == broken, "text that would not load is refused and the file is left as it was")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))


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
	e.amount.text = "3"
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
	expect(w._effect_rows.size() == 4 and w.read_row().effects.size() == 1, "four effect slots, empty ones are not effects")
	w._add_effect()
	expect(w._effect_rows.size() == 5 and w.read_row().effects.size() == 2, "a fifth slot can be added")
	# ---------- editing ----------
	w.open(g, "Slash")
	expect(w._editing == "Slash" and not w.name_e.editable and w.title_l.text == "Edit a domino: Slash", "open(game, name) starts an edit with the name locked")
	var orig: Dictionary = w.catalogue_row("Slash")
	expect(w.read_row() == orig, "an unchanged Slash reads back as the row in dominoes.gd, animation included")
	w.long_e.text = "Deal {0} damage. (edited)"
	expect(w.read_row().long_text.ends_with("(edited)") and w.read_row().animation == orig.animation, "a change shows in the row and the hand-written animation stays")
	w.start("Berserk")
	expect(w.read_row().has("levels") and w.read_row() == w.catalogue_row("Berserk"), "levels stay as they are")
	# levels: Berserk has a downgrade and two upgrades written out
	w.start("Berserk")
	expect(w._level_ids == [1, 0, 2, 3] and w._levels.keys() == [0, 2, 3] and w.level_o.item_count == 4, "an uncommon domino has the base, the downgrade and levels 2 and 3")
	w._switch_level(2)
	expect(w.level_custom.button_pressed and w.level_custom.visible and w._effect_rows[1].amount.text == "8" and not w.name_e.editable and w.rarity_o.disabled, "level 2 shows its own numbers with the name and rarity locked")
	expect(w.read_row() == w.catalogue_row("Berserk"), "looking at a level changes nothing")
	w._effect_rows[1].amount.text = "9"
	var levels9: Dictionary = w.read_row().levels
	expect(levels9["2"].effects[1].amount == 9 and levels9["3"] == w.catalogue_row("Berserk").levels["3"], "changing a level changes only that level")
	w._switch_level(0)
	expect(w.long_e.editable and w._effect_rows[1].amount.text == "4" and w._condition_name() == "always", "the downgrade shows its own numbers (4 Fury)")
	w._switch_level(1)
	expect(w._condition_name() == "always" and w._effect_rows[1].amount.text == "6" and w.read_row().levels["2"].effects[1].amount == 9, "back on the base domino, level 2 keeps the change")
	# a new domino: levels not written by hand show what the game makes
	w.start("")
	w.name_e.text = "Level Draft"
	w.rarity_o.select(0)
	w.rarity_o.item_selected.emit(0)
	w._switch_level(2)
	expect(not w.level_custom.button_pressed and not w.long_e.editable and not w.read_row().has("levels"), "a level that is worked out by the game is shown greyed out")
	w.level_custom.button_pressed = true
	var made_l2: Dictionary = w._generated(2)
	expect(w.long_e.editable and w.read_row().levels.keys() == ["2"] and w.read_form().effects == made_l2.effects, "ticking the box starts a level as what the game makes")
	w.long_e.text = "Level two text"
	expect(w.read_row().levels["2"].long_text == "Level two text", "a change to a level is kept")
	var full := DominoSchema.compact(w.read_row())
	expect(full.long_text == ["", "", "Level two text", "", ""] and DominoSchema.validate(full).is_empty(), "written out as one definition with every level")
	w.level_custom.button_pressed = false
	expect(not w.read_row().has("levels"), "unticking the box takes the level out again")
	w._switch_level(1)
	w.start("")
	w.rarity_o.select(0)
	w.rarity_o.item_selected.emit(0)
	expect(w._level_ids == [1, 0, 2, 3, 4], "a common domino has levels up to 4")
	w.rarity_o.select(2)
	w.rarity_o.item_selected.emit(2)
	expect(w._level_ids == [1, 0, 2], "a rare one has levels up to 2")
	w.rarity_o.select(4)
	w.rarity_o.item_selected.emit(4)
	expect(w._level_ids == [1] and w.level_o.disabled, "junk has only the one level")

	await _creator_list_tests(w)
	await _creator_extra_tests(w)

	w.start("Nonexistent")
	expect(w._editing == "" and w.name_e.editable, "an unknown name falls back to a new domino")
	var bad := []
	for r in Dominoes.CATALOGUE:
		w.start(r.name)
		if w.read_row() != DominoSchema.expand(r):
			bad.append(r.name)
	expect(bad.is_empty(), "every domino loads into the form and reads back unchanged %s" % [bad])
	w.start("")
	expect(w._editing == "" and w.name_e.text == "" and w.read_row().effects.size() == 1 and w.title_l.text == "Create a domino", "the form can be cleared for a new domino")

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
	# levels: a click on the card's picture cycles, Reset level and the top buttons set them
	var cyc: Array = lib.level_cycle(lib._current.item)
	for i in cyc.size():
		lib.cycle_level()
	expect(lib._current.item.level() == 1, "clicking through every level of a domino comes back to level 1")
	lib.cycle_level()
	expect(lib._current.item.level() == (2 if cyc.size() > 1 else 1) and not lib.reset_b.disabled, "a click moves a domino to its next level")
	lib._reset_pressed()
	expect(lib._current.item.level() == 1 and lib.reset_b.disabled, "Reset level puts it back")
	lib._set_global_level(4)
	var right := true
	for r in lib._rows:
		right = right and r.item.level() == mini(4, r.item.max_level())
	expect(right, "the top Level 4 shows every domino at level 4, or at its highest")
	lib._set_global_level(1)
	var picked: String = lib._selected
	lib._edit_pressed()
	expect(w.is_open() and w._editing == picked, "Edit opens the editor on that domino")
	lib.show_tab("artifact")
	expect(not lib.edit_b.visible, "an artifact has no Edit button")
	lib.queue_free()
	w.close()
	expect(not w.is_open(), "close() hides it")
	w.queue_free()


## The amount box, the list of values per level and the click on the card.
func _creator_list_tests(w) -> void:
	var Value = load("res://scripts/domino_value.gd")
	for s in ["7", "-2", "p", "p+2", "p-1", "2p", "1.5p+1", "~0.5p", "p/3", "p//2+1"]:
		expect(Value.format(Value.parse(s)) == s, "amount %s reads back" % s)
	for s in ["x", "p+", "2p/3", "p/0", "++1", "3p4"]:
		expect(Value.parse(s) == null, "amount %s is refused" % s)
	w.start("")
	var slot: Dictionary = w._effect_rows[0]
	w.name_e.text = "List Test"
	w._refresh()
	expect(w.card_holder.get_child_count() == 1, "there is a card")
	w.name_e.text = ""
	w._refresh()
	expect(w.card_holder.get_child_count() == 1 and w.card_holder.modulate.a == 1.0, "a new domino has a card before it has a name")
	w.name_e.text = "List Test"
	slot.levels.text = "1, 2, 3"
	slot.levels.text_changed.emit(slot.levels.text)
	expect(slot.error.contains("4 commas") and w.save_b.disabled and not w.read_row().has("levels"), "a common domino needs five values: %s" % slot.error)
	slot.levels.text = "1, 3, 5, 7, 9"
	slot.levels.text_changed.emit(slot.levels.text)
	var row: Dictionary = w.read_row()
	expect(slot.error == "" and slot.amount.text == "3" and row.effects[0].amount == 3, "the second value is the base domino")
	expect(row.levels["0"].effects[0].amount == 1 and row.levels["4"].effects[0].amount == 9, "the others are the levels: %s" % row.levels)
	expect(DominoSchema.validate(row).is_empty(), "and the whole row is fine")
	var second: Dictionary = w._effect_rows[1]
	second.type.select(1 + DominoSchema.EFFECT.keys().find("shield"))
	second.type.item_selected.emit(second.type.selected)
	second.levels.text = "-, 2, 2, 3, p"
	second.levels.text_changed.emit(second.levels.text)
	row = w.read_row()
	expect(row.effects.size() == 2 and row.levels["0"].effects.size() == 1 and row.levels["4"].effects[1].scaling == "linear", "\"-\" leaves an effect out of a level")
	expect(w._column(second) == ["-", "2", "2", "3", "p"], "the list reads back: %s" % str(w._column(second)))
	slot.type.select(1 + DominoSchema.EFFECT.keys().find("heal"))
	slot.type.item_selected.emit(slot.type.selected)
	expect(w.read_row().levels["4"].effects[0].type == "heal", "a changed type is changed on every level")
	for s in [slot, second]:
		s.levels.text = ""
		s.levels.text_changed.emit("")
	expect(not w.read_row().has("levels"), "empty lists give the levels back to the game: %s" % w.read_row())
	w._refresh()
	await process_frame
	w._card_clicked("fx:1")
	expect(w.pop_holder.visible and w.pop_amount.text == "2", "a click on the second effect of the card opens its number")
	w._popup_step(1)
	expect(second.amount.text == "3" and w.read_row().effects[1].amount == 3, "+1 changes the domino")
	w.pop_holder.visible = false
	for name_ in ["Slash", "Berserk"]:
		w.start(name_)
		for s in w._effect_rows:
			if w._type_of(s) == "(none)":
				continue
			s.levels.text = ", ".join(PackedStringArray(w._column(s)))
			s.levels.text_changed.emit(s.levels.text)
		expect(w.read_row() == w.catalogue_row(name_), "%s: typing the lists it already has changes nothing" % name_)


## Undo, Duplicate, all levels and the similar dominoes.
func _creator_extra_tests(w) -> void:
	w.pop_holder.visible = false
	w.open(w._game)
	w.undo_pause_ms = 0
	expect(w.undo_b.disabled, "nothing to undo in a fresh window")
	var slot: Dictionary = w._effect_rows[0]
	slot.amount.text = "5"
	w._refresh()
	slot.amount.text = "8"
	w._refresh()
	slot.amount.text = "x"
	w._refresh()
	w.undo()
	expect(w.read_row().effects[0].amount == 5, "undo goes back one good state, a half-typed one is not one: %s" % w.read_row())
	w.start("Berserk")
	var berserk: Dictionary = w.read_row()
	w.undo()
	expect(w._editing == "" and w.name_e.editable and w.read_row().effects[0].amount == 5, "undo takes back a switch to another domino")
	w.start("Berserk")
	w.duplicate_domino()
	var copy: Dictionary = w.read_row()
	expect(w._editing == "" and w.name_e.editable and copy.name == "Berserk Copy", "Duplicate makes a new domino")
	expect(copy.effects == berserk.effects and copy.levels == berserk.levels, "with the same effects and levels")
	w.undo()
	expect(w._editing == "Berserk" and w.read_row() == berserk, "and undo returns to the original")
	w.show_all_levels()
	await process_frame
	expect(w.cards_holder.visible and w.cards_flow.get_child_count() == 4, "all four levels of an uncommon domino")
	w.cards_flow.get_child(2).get_child(0).pressed.emit()
	expect(not w.cards_holder.visible and w._view == 2 and w.read_row() == berserk, "a level button goes to that level, nothing changes")
	w.start("")
	w.duplicate_domino()
	var hits: Array = w._similar.find(w.read_row(), "")
	expect(not hits.is_empty() and hits[0].score >= 0.65, "a plain attack is like something: %s" % str(hits))
	w.start("Berserk")
	w.duplicate_domino()
	hits = w._similar.find(w.read_row(), "")
	expect(hits[0].name == "Berserk" and hits[0].score >= 0.95 and w.similar_l.text.contains("near copy"), "a copy is flagged: %s" % str(hits))
	w.show_similar("Berserk")
	expect(w.cards_holder.visible and w.cards_flow.get_child_count() == 4, "its cards can be looked at")
	w.cards_holder.visible = false
