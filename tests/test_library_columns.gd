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
	expect(w.class_bar.visible and not w.columns_b.visible and not w.header.visible, "the class tab has no columns")
	var class_names: Array = w.shown_names()
	expect(class_names.has("Shoot") and class_names.has("Defend") and not class_names.has("Strike") and not class_names.has("Sharpen"), "a ranger has no sword dominoes")
	var class_order: Array = class_names.map(func(n): return [w.SECTIONS.find(w._rows.filter(func(r): return r.name == n)[0].section), n])
	var class_sorted: Array = class_order.duplicate()
	class_sorted.sort()
	expect(class_order == class_sorted, "by section, then by name")
	w.other_c.button_pressed = true
	var sharpen: Dictionary = w._rows.filter(func(r): return r.name == "Sharpen")[0]
	expect(w.shown_names().has("Sharpen") and not sharpen.open and sharpen.node.modulate.a < 1.0, "the others show greyed out")
	w.other_c.button_pressed = false
	w.show_class("swordmaster")
	expect(w.shown_names().has("Sharpen") and w.shown_names().has("Strike") and not w.shown_names().has("Shoot"), "a swordmaster has sword dominoes")
	w.show_tab("artifact")
	expect(not w.header.visible and not w.columns_b.visible and not w.effect_b.visible, "artifacts have no columns")
	w.show_tab("domino")
	expect(w.header.visible, "columns mode is still on back on dominoes")
	w.set_columns_mode(false)
	expect(w.effect_b.visible and not w.header.visible, "back to filters")
	finish()
