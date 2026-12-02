extends SceneTree
## Tests for the FULL domino card (scenes/domino_info.tscn) and the choice window (list + info panel). Run:
##   godot --headless -s tests/test_cards.gd

const Game = preload("res://scripts/game.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Rewards = preload("res://scripts/rewards.gd")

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
	await test_compare(g)
	await test_links(g)
	test_vitals(g)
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


## An upgrade shown next to the old card: the changes are tinted, the text itself does not change.
func test_compare(g: Game) -> void:
	var old = g.make_named("Slash")
	var up = old.copy()
	up.upgrade()
	var changed: Dictionary = DominoText._changed_effects(g, up, old)
	expect(not changed.is_empty(), "an upgraded Slash has an effect that says something different")
	expect(DominoText._changed_effects(g, old, old.copy()).is_empty(), "the same domino has no changed effect")
	var rt := RichTextLabel.new()
	DominoText.setup(rt)
	DominoText.fill(rt, g, up, -1, false, true)
	var plain: String = rt.get_parsed_text()
	DominoText.fill(rt, g, up, -1, false, true, old)
	expect(rt.get_parsed_text() == plain, "tinting the changes does not change the words")
	rt.free()
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	info.show_domino(g, up, -1, old, 4)
	expect(info.title.has_theme_color_override("font_color") and info.cost_l.visible and info.cost_l.text == "Cost: 4 gems", "the new name is tinted and the cost line shows")
	info.show_domino(g, up)
	expect(not info.title.has_theme_color_override("font_color") and not info.cost_l.visible, "without a compare there is no tint and no cost")
	var down = up.copy()
	down.downgrade()
	info.show_domino(g, down, -1, up)
	expect(info.title.get_theme_color("font_color") == DominoText.DOWN_TINT, "a downgrade is tinted red")
	info.queue_free()


## The dominoes a weapon adds are links; a click on one opens a popup with that domino's card.
func test_links(g: Game) -> void:
	var w = Relics.by_id("short_sword")
	var linked: String = DominoText.linked_text(w)
	expect(linked.contains("[url=domino:Sword Slash:1]") and linked.contains("[url=domino:Quick Strike:1]"), "the weapon text links the dominoes it adds")
	expect(not DominoText.linked_text(Relics.by_id("iron_cloak")).contains("[url"), "an artifact has no links")
	var info = load("res://scenes/domino_info.tscn").instantiate()
	info.touch = true
	root.add_child(info)
	await process_frame
	info.show_item(g, w)
	expect(info.text.get_parsed_text().contains("Sword Slash"), "the name is still written in the text")
	var pop = load("res://scripts/domino_popup.gd").of(self)
	info._link_clicked("domino:Sword Slash:1")
	expect(pop.visible and pop.info.title.text == "Sword Slash", "a click opens the popup with that domino's card")
	info._link_clicked("domino:Sword Slash:1")
	expect(not pop.visible, "a second click on the same name closes it")
	info._link_clicked("domino:Quick Strike:2")
	expect(pop.visible and pop.info.title.text == "Quick Strike+", "the level of the weapon is the level of the domino")
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.position = Vector2(-500, -500)
	pop._input(ev)
	expect(not pop.visible, "a click anywhere else closes it")
	info._link_clicked("domino:Quick Strike:2")
	expect(not pop.visible, "(the tap that closed it does not open it again)")
	var pop_info = pop.info
	expect(not pop_info.links_open_popup, "no popups inside the popup")
	info.queue_free()
	pop.queue_free()


func test_vitals(g: Game) -> void:
	g.pl.hp = 10
	g.pl.max_hp = 50
	claim_vital(g, {"k": "heal", "lo": 25, "hi": 25, "pct": true})
	expect(g.pl.hp == 23, "heal 25% of 50 max HP = 13 (rounded up)")
	g.pl.max_hp = 33
	g.pl.hp = 1
	claim_vital(g, {"k": "heal", "lo": 10, "hi": 10, "pct": true})
	expect(g.pl.hp == 5, "10% of 33 = 3.3 rounds up to 4")
	var tiers := {"k": "heal", "tiers": [10, 20, 30], "lv": 2}
	expect(Rewards.prepare(g, tiers).v == 20 and Rewards.prepare(g, {"k": "heal", "tiers": [10, 20, 30], "lv": 9}).v == 30 and Rewards.prepare(g, {"k": "heal", "tiers": [10, 20, 30]}).v == 10, "the amount of each level (the level is kept inside the tiers)")
	expect(Rewards.card({"k": "heal", "lo": 25, "hi": 25, "pct": true}).text.contains("25% of max HP"), "an unprepared percent card says the percent")
	g.pl.max_hp = 50
	g.pl.hp = 5
	var pct := Rewards.prepare(g, {"k": "heal", "lo": 25, "hi": 25, "pct": true})
	var words: String = Rewards.card(pct).text
	expect(pct.hp == 13 and words.contains("Heal 13 HP") and words.contains("25% of your max HP = 13 HP"), "the card shows how much the percent really is for you")
	# artifacts move the tiers
	var h := Game.new()
	h.new_game(-1, false)
	var heal := {"k": "heal", "tiers": [10, 20, 30], "lv": 2}
	var hurt := {"k": "hurt", "tiers": [5, 10, 15], "lv": 2}
	expect(Rewards.prepare(h, heal).v == 20 and Rewards.prepare(h, hurt).v == 10, "normal: the middle tier")
	h.add_relic(Relics.by_id("fortune_idol"))
	expect(Rewards.prepare(h, heal).v == 30 and Rewards.prepare(h, hurt).v == 10, "Fortune Idol: boons one level stronger, bad events unchanged")
	h.add_relic(Relics.by_id("devils_bargain"))
	expect(Rewards.prepare(h, heal).v == 30 and Rewards.prepare(h, hurt).v == 15, "Devil's Bargain: bad events one level worse (tiers stop at the last one)")
	expect(Rewards.card(Rewards.prepare(h, hurt)).text.contains("Lose 15 HP"), "and the card says it")


## Claim a slot that does not wait for the player (the vitals).
func claim_vital(g: Game, slot: Dictionary) -> void:
	Rewards._vital(g, Rewards.prepare(g, slot))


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
