extends SceneTree
## Tests for the FULL domino card (scenes/domino_info.tscn) and the choice window (list + info panel). Run:
##   godot --headless -s tests/test_cards.gd

const Game = preload("res://scripts/game.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Relics = preload("res://scripts/relics/relics.gd")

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
	g.new_game(-1, false)
	test_pip_lines(g)
	await test_card(g)
	await test_choice(g)
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)


## A domino with a range on one half, and one with only stable pips.
func find_ranged(g):
	for base in g.data:
		var d = g.make_domino(base.id)
		if d.specs[0].ranged() and d.unsettled():
			return d
	return null


func test_pip_lines(g: Game) -> void:
	var d = find_ranged(g)
	expect(d != null, "the catalogue has a domino with a pip range")
	if d == null:
		return
	var lines: String = DominoText.pip_lines(d)
	expect(lines.contains("Left pip: Dynamic (%s)" % d.specs[0].text()) or lines.contains("Left pip: Volatile (%s)" % d.specs[0].text()), "an unrolled range is written: Left pip: Dynamic (1-6)")
	d.roll_all(g.rng)
	lines = DominoText.pip_lines(d)
	expect(lines.contains("Left pip: %d (" % d.a), "a rolled range shows its value and the range")
	var stable = g.make_named("Slash")
	expect(DominoText.pip_lines(stable).contains("Left pip: %d\n" % stable.a) and DominoText.pip_lines(stable).contains("Right pip: %d" % stable.b), "stable pips: just the numbers")
	var rt := RichTextLabel.new()
	DominoText.setup(rt)
	DominoText.fill(rt, g, stable, -1, false, true)
	var plain := rt.get_parsed_text()
	expect(plain.contains("Left pip:") and not plain.begins_with(stable.display_name() + "  ["), "the panel text has the pip lines and no name header (the title is above the picture)")
	DominoText.fill(rt, g, stable)
	expect(rt.get_parsed_text().begins_with(stable.display_name()) and not rt.get_parsed_text().contains("Left pip:"), "the small card text keeps its header and has no pip lines")
	rt.free()


func test_card(g: Game) -> void:
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	var d = g.make_named("Slash")
	info.show_domino(g, d)
	expect(info.title.visible and info.title.text == d.display_name() and info.pic_box.visible, "the card has the name and a picture")
	expect(info.flat.zoom > 1.0 and info.flat.custom_minimum_size.x > 60, "the picture is big")
	var relic = Relics.by_id("iron_cloak")
	info.show_item(g, relic)
	expect(not info.title.visible and not info.pic_box.visible and info.text.get_parsed_text().contains("artifact"), "an artifact has no picture, its text says what it is")
	info.show_item(g, {"text": "[b]Heal 5 HP[/b]\nRestore 5 HP."})
	expect(info.text.get_parsed_text().begins_with("Heal 5 HP") and not info.pic_box.visible, "a reward slot shows its text")
	info.show_item(g, d)
	expect(info.pic_box.visible and info.title.text == d.display_name(), "and back to a domino")
	info.queue_free()


func test_choice(g: Game) -> void:
	var win = load("res://scenes/choice_window.tscn").instantiate()
	root.add_child(win)
	await process_frame
	var items := [g.make_named("Slash"), g.make_domino(g.data[3].id), g.make_domino(g.data[5].id)]
	var got := [-5]
	win.chosen.connect(func(i): got[0] = i)
	win.ask(g, "Choose", "x", items, "Skip")
	await process_frame
	expect(win.visible and win.list.get_child_count() == 3 and win.skip_b.visible and win.skip_b.text == "Skip", "the window lists the dominoes and has a Skip button")
	expect(win.highlighted == 0 and win.info.title.text == items[0].display_name(), "the first one is highlighted, its info panel is shown")
	win._hover(1)
	expect(win.highlighted == 1 and win.info.title.text == items[1].display_name(), "hovering a row highlights it and shows its info panel")
	win.choose_b.pressed.emit()
	await process_frame
	expect(got[0] == 1 and not win.visible, "the Choose button takes the highlighted one")
	win.ask(g, "Choose", "x", items, "")
	await process_frame
	expect(not win.skip_b.visible, "no Skip button when you may not skip")
	win.list.get_child(2).pressed.emit()
	await process_frame
	expect(got[0] == 2, "a click on a row chooses it")
	win.ask(g, "Choose", "x", items, "Skip")
	await process_frame
	win.skip_b.pressed.emit()
	await process_frame
	expect(got[0] == -1, "Skip answers -1")
	win.queue_free()
