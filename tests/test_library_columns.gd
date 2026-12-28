extends "res://tests/harness.gd"
## The Library's effect filter and columns mode. Run:
##   godot --headless -s tests/test_library_columns.gd

const Game = preload("res://scripts/game.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const EffectTags = preload("res://scripts/effect_tags.gd")
const LibraryScene = preload("res://scenes/library_window.tscn")


func _initialize() -> void:
	for kind_id in DominoSchema.EFFECT.values():
		expect(EffectTags.TAGS.any(func(t): return t[2].has(kind_id)), "effect %s has a tag" % kind_id)
	var w = LibraryScene.instantiate()
	root.add_child(w)
	await process_frame
	w.open(Game.new())
	var all: int = w.entries()

	for id in ["fury", "enhance", "draw"]:
		w.effect_b.select(EffectTags.ids().find(id) + 1)
		w._apply()
		expect(w.shown() > 0 and w.shown() < all, "%s filter hides some" % id)
		expect(w._rows.all(func(r): return r.node.visible == r.tags.has(id)), "%s filter shows the right ones" % id)

	w.set_columns_mode(true)
	await process_frame
	expect(w.shown() == all, "columns mode hides nothing")
	expect(w.picker_b.visible and w.header.visible and not w.effect_b.visible and not w.category_b.visible, "columns mode controls")
	expect(w.header_row.get_child_count() == w.columns.size(), "a heading per column")
	for r in w._rows:
		expect(r.cells.ticks == w.columns.map(func(k): return w.has_column(r, k)), "%s ticks" % r.name)

	w.sort_by_column("e:draw")
	var names: Array = w.shown_names()
	var has := names.map(func(n): return w._rows.filter(func(r): return r.name == n)[0].tags.has("draw"))
	expect(has[0] and not has[-1] and has.find(false) == has.count(true), "ticked dominoes first")

	w.set_columns(["t:ephemeral", "t:condition"])
	w._set_global_level(1)
	var luck: Dictionary = w._rows.filter(func(r): return r.name == "Beginner's Luck")[0]
	expect(luck.cells.ticks == [true, false], "Beginner's Luck: ephemeral, no condition: %s" % str(luck.cells.ticks))
	expect(w._rows.any(func(r): return r.which == "domino" and r.cells.ticks[1]), "some domino has a condition")

	w.set_columns(["c:aggressive"])
	expect(w.column_sort == "" and w.header_row.get_child_count() == 1, "one column")
	w._set_global_level(0)
	expect(w.shown() == all, "level change keeps all")

	# the Class tab: the class's own dominoes by section, the others greyed out behind the toggle
	w.show_class("ranger")
	expect(w.class_o.selected > 0 and w.kind == "domino", "a class is picked from the drop-down")
	var class_names: Array = w.shown_names()
	expect(class_names.has("Shoot") and class_names.has("Defend") and not class_names.has("Strike") and not class_names.has("Sharpen"), "a ranger has no sword dominoes")
	var class_order: Array = class_names.map(func(n): return [w._headings.keys().find(w._rows.filter(func(r): return r.name == n)[0].section), n])
	var class_sorted: Array = class_order.duplicate()
	class_sorted.sort()
	expect(class_order == class_sorted, "by section, then by name")
	w.other_c.button_pressed = true
	var sharpen: Dictionary = w._rows.filter(func(r): return r.name == "Sharpen")[0]
	expect(w.shown_names().has("Sharpen") and not sharpen.open and sharpen.node.modulate.a < 1.0, "the others show greyed out")
	w.other_c.button_pressed = false
	w.show_class("swordmaster")
	expect(w.shown_names().has("Sharpen") and w.shown_names().has("Strike") and not w.shown_names().has("Shoot"), "a swordmaster has sword dominoes")
	w._tab_pressed("weapon")
	w.show_class("ranger")
	expect(w.shown_names() == ["Wooden Bow"], "a ranger has only the bow: %s" % str(w.shown_names()))
	w.other_c.button_pressed = true
	expect(w.shown_names().has("Short Sword"), "locked weapons show greyed out")
	w.other_c.button_pressed = false
	# the Stats tab
	w._tab_pressed("stats")
	var stats = w.stats_view
	expect(stats.visible and not w.body.visible, "stats instead of the list")
	var total: int = 0
	for n in stats.data["Complexity"].values():
		total += n
	var pip_total: int = 0
	for n in stats.data["Pips (each half of a domino)"].values():
		pip_total += n
	expect(total > 0 and pip_total == 2 * total, "two halves for every domino (%d, %d)" % [total, pip_total])
	expect(stats.problems.any(func(p): return p.contains("Ranger: only 1 common attack")), "thin pools are reported %s" % str(stats.problems))
	w.show_class("")
	w._tab_pressed("domino")
	expect(w.body.visible and not stats.visible and not w.columns_mode(), "back to the cards")
	w.set_columns_mode(true)
	w.show_tab("artifact")
	expect(not w.header.visible and not w.effect_b.visible and not w.columns_mode(), "artifacts have no columns")
	w.show_tab("domino")
	expect(w.header.visible and w.columns_b.button_pressed, "the Tags tab is still there on back on dominoes")
	w.tab_buttons.domino.pressed.emit()
	expect(w.effect_b.visible and not w.header.visible, "the Dominoes tab: back to cards and filters")
	w.columns_b.pressed.emit()
	expect(w.header.visible and not w.tab_buttons.domino.button_pressed, "the Tags tab")
	# a click selects: hovering another does not change the card until a click elsewhere
	w.tab_buttons.domino.pressed.emit()
	for i in 4:
		await process_frame
	var first: Dictionary = w._rows.filter(func(r): return r.name == w.shown_names()[0])[0]
	var second: Dictionary = w._rows.filter(func(r): return r.name == w.shown_names()[1])[0]
	w._hover(second)
	expect(w._current == second, "with nothing selected the card follows the pointer")
	first.node.pressed.emit()
	w._hover(second)
	expect(w._pinned == first and w._current == first, "a selected domino stays on the card")
	_click(w, first.node.get_global_rect().get_center())
	_click(w, w._side.get_global_rect().get_center())
	expect(w._pinned == first, "clicks on a domino or on the card keep the selection")
	_click(w, w.count_l.get_global_rect().get_center())
	expect(w._pinned == null, "a click on anything else lets it go")
	w._hover(second)
	expect(w._current == second, "and hovering works again")
	second.node.pressed.emit()
	w.show_tab("artifact")
	expect(w._pinned == null, "another tab starts with nothing selected")
	# the dominoes weapons add are listed, under their weapon type
	w.tab_buttons.domino.pressed.emit()
	expect(w.shown_names().has("Slash") and w.shown_names().has("Death Blow"), "weapon dominoes are in the list")
	w.show_class("swordmaster")
	var slash: Dictionary = w._rows.filter(func(r): return r.name == "Slash")[0]
	expect(slash.open and slash.section == "Sword (exclusive)", "Slash is under Sword: %s" % slash.section)
	w.show_class("ranger")
	expect(not w.shown_names().has("Slash"), "a ranger has no sword dominoes")
	w.show_class("")
	w.rarity_b.select(w.RARITIES.find("Weapon"))
	w._apply()
	expect(w.shown_names().has("Slash") and not w.shown_names().has("Strike"), "the Weapon rarity filter")
	var by_weapon := {}
	for r in load("res://scripts/relics/relics.gd").build_weapons():
		for add in r.adds:
			by_weapon[add.t] = r.wtype
	for d in w._game.data:
		if d != null and d.rarity == "w" and not d.retired:
			expect(by_weapon.has(d.title) and d.categories.has(by_weapon.get(d.title, "")), "%s has the type of the weapon that adds it" % d.title)
	# tokens are listed too, under their own heading
	w.rarity_b.select(w.RARITIES.find("Token"))
	w._apply()
	expect(w.shown_names() == ["Phantom Arrow", "Throwing Knife"], "the Token filter %s" % str(w.shown_names()))
	w.rarity_b.select(0)
	w.show_class("ranger")
	var arrow: Dictionary = w._rows.filter(func(r): return r.name == "Phantom Arrow")[0]
	expect(arrow.open and arrow.section == "Token (exclusive)" and not w.shown_names().has("Throwing Knife"), "a ranger's token is the arrow")
	w.show_class("")
	w.show_class("ranger")
	var rows := {}
	for r in w._rows:
		rows[r.name] = r
	expect(rows["Shoot"].section == "Starter (exclusive)" and rows["Defend"].section == "Starter (non-exclusive)", "starters split")
	var mine := func(r): return r.label.has_theme_color_override("font_color") and r.label.get_theme_color("font_color") == w.EXCLUSIVE_COLOR
	expect(mine.call(rows["Shoot"]) and not mine.call(rows["Defend"]), "only exclusive names get the exclusive colour")
	expect(rows["Slash"].section == "Sword (locked)" and not rows["Slash"].exclusive, "another class's domino is locked")
	w.show_class("")
	expect(w._rows.all(func(r): return not (r.label.has_theme_color_override("font_color") and r.label.get_theme_color("font_color") == w.EXCLUSIVE_COLOR)), "all classes: no exclusive colour")
	finish()


func _click(w, at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		w._input(e)
