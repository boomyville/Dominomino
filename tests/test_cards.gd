extends "res://tests/harness.gd"
## Tests for the FULL domino card (scenes/domino_info.tscn) and the choice window (list + info panel). Run:
##   godot --headless -s tests/test_cards.gd

const Game = preload("res://scripts/game.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Rewards = preload("res://scripts/rewards.gd")
const Settings = preload("res://scripts/settings.gd")
const DominoArt = preload("res://scripts/domino_art.gd")
const Glossary = preload("res://scripts/glossary.gd")  # file level: Godot 4.1 lambdas cannot capture a function-local const



func _initialize() -> void:
	var g := Game.new()
	g.new_game(-1, false)
	test_panel_text(g)
	await test_borders(g)
	await test_fixed_height(g)
	await test_glossary(g)
	test_status_cards(g)
	await test_relic_cards(g)
	test_board()
	await test_card(g)
	await test_compare(g)
	await test_links(g)
	await test_weapon_card_and_inventory(g)
	test_vitals(g)
	await test_choice(g)
	await test_choice_many(g)
	finish()


func first_of(g: Game, rarity: String):
	for base in g.data:
		if base.rarity == rarity and base.id != null:
			return g.make_domino(base.id)
	return null


func test_panel_text(g: Game) -> void:
	var stable = g.make_named("Slash")
	var rt := RichTextLabel.new()
	DominoText.setup(rt)
	DominoText.fill(rt, g, stable, -1, false, true)
	var plain := rt.get_parsed_text()
	expect(not plain.contains("pip total") and not plain.contains("level") and not plain.contains("Left pip") and not plain.contains("Right pip") and not plain.contains("attack") and not plain.contains("skill"), "the card text has no pip total, level, pip lines or type: the picture, the name and the border say them")
	expect(plain.contains("Deal"), "it still says what the domino does")
	DominoText.fill(rt, g, stable)
	expect(rt.get_parsed_text().begins_with(stable.display_name()), "the plain text keeps its name header")
	g.hand = [stable]
	g.pl.add("power", 2)
	g.pl.add("boost", 3)
	DominoText.fill(rt, g, stable, 0, false, true)
	expect(not rt.get_parsed_text().contains("Includes") and not rt.get_parsed_text().contains("Boost") and not rt.get_parsed_text().contains("Power"), "your Power and Boost are not written in the domino's text")
	rt.free()
	var up = stable.copy()
	up.upgrade()
	expect(up.display_name() == "Slash+" and not DominoArt.sides(up).has("tag"), "an upgraded domino is shown with + in its name, and no badge on its picture")


func test_borders(g: Game) -> void:
	var c = first_of(g, "c")
	var u = first_of(g, "u")
	var r = first_of(g, "r")
	expect(DominoArt.sides(c).border == Color.BLACK and DominoArt.sides(u).border == DominoArt.BORDER_UNCOMMON and DominoArt.sides(r).border == DominoArt.BORDER_RARE, "the outline of a domino is black (common), royal blue (uncommon) or gold (rare)")
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	var attack = g.make_named("Slash")
	var skill = g.make_named("Guard")
	info.show_domino(g, attack)
	expect(info.card.get_theme_stylebox("panel").border_color == info.TYPE_BORDER.attack, "an attack card has a red border")
	info.show_domino(g, skill)
	expect(info.card.get_theme_stylebox("panel").border_color == info.TYPE_BORDER.skill, "a skill card has a green border")
	var junk = first_of(g, "g")
	if junk != null:
		info.show_domino(g, junk)
		expect(info.card.get_theme_stylebox("panel").border_color == info.TYPE_BORDER.none, "a domino that does nothing has a grey border")
	info.show_item(g, Relics.by_id("safety_glasses"))
	expect(not info.card.has_theme_stylebox_override("panel"), "an artifact card has the theme's own border")
	info.queue_free()


## The card keeps its size whichever domino it shows (it must not jump when the pointer moves over the hand).
func test_fixed_height(g: Game) -> void:
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	var heights := {}
	for d in [g.make_named("Slash"), g.make_named("Guard"), g.make_named("Quick Strike"), g.make_named("War Cry")]:
		info.show_domino(g, d)
		heights[info.card.get_combined_minimum_size().y] = true
		var up = d.copy()
		up.upgrade()
		info.show_domino(g, up)
		heights[info.card.get_combined_minimum_size().y] = true
	expect(heights.size() == 1, "the card is the same height for every domino, upgraded or not (%s)" % str(heights.keys()))
	expect(info.flat.custom_minimum_size == Vector2(56, 30) * info.flat.zoom, "the picture has no empty room above it")
	expect(not info.text.fit_content and info.text.custom_minimum_size.x == info.CARD_WIDTH and info.CARD_WIDTH <= 200, "the text box is small and does not stretch with its text")
	var line_h: float = info.text.get_theme_font("normal_font").get_height(info.text.get_theme_font_size("normal_font_size")) + info.text.get_theme_constant("line_separation")
	expect(abs(info.text.custom_minimum_size.y - (info.TEXT_LINES * line_h + 4.0)) < 0.5 and info.TEXT_LINES == 5, "it has room for 5 lines of text")
	info.queue_free()


## Unstable, volatile, ephemeral and temporary are cards under the domino, like Fury and Power.
func test_glossary(g: Game) -> void:
	var plain = g.make_named("Slash")
	expect(not Glossary.for_domino(plain).has("unstable") and not Glossary.for_domino(plain).has("ephemeral") and not Glossary.for_domino(plain).has("temporary"), "a plain domino has none of them")
	var ranged = null
	var volatile = null
	var ephemeral = null
	for base in g.data:
		var d = g.make_domino(base.id)
		if ranged == null and d.has_ranged() and not d.specs[0].is_volatile() and not d.specs[1].is_volatile():
			ranged = d
		if volatile == null and (d.specs[0].is_volatile() or d.specs[1].is_volatile()):
			volatile = d
		if ephemeral == null and d.data.ephemeral:
			ephemeral = d
	expect(ranged != null and Glossary.for_domino(ranged).has("unstable") and not Glossary.for_domino(ranged).has("volatile"), "a range pip gives an Unstable card")
	if volatile != null:
		expect(Glossary.for_domino(volatile).has("volatile") and not Glossary.for_domino(volatile).has("unstable"), "a volatile pip gives a Volatile card")
	expect(ephemeral != null and Glossary.for_domino(ephemeral).has("ephemeral"), "an ephemeral domino gives an Ephemeral card")
	var made = g.make_named("Slash")
	made.origin = "equipment"
	var made2 = g.make_named("Slash")
	made2.origin = "created"
	expect(Glossary.for_domino(made).has("temporary") and Glossary.for_domino(made2).has("temporary"), "a domino made during the battle gives a Temporary card")
	for id in ["unstable", "volatile", "ephemeral", "temporary"]:
		expect(Glossary.ENTRIES.has(id) and load("res://scripts/icons.gd").exists(Glossary.ENTRIES[id].icon), "%s has an entry and an icon" % id)
	var rt := RichTextLabel.new()
	DominoText.setup(rt)
	DominoText.fill(rt, g, ranged, -1, false, true)
	expect(not rt.get_parsed_text().contains("Unstable pips") and not rt.get_parsed_text().contains("rolled at the start"), "the explanation is not in the text of the domino any more")
	rt.free()
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	var was: bool = Settings.show_status_cards
	Settings.show_status_cards = false
	info.show_domino(g, ranged)
	expect(info.cards.get_child_count() == 3, "the cards show below like a status (Contact, Melee and Unstable), even with the status information setting off")
	Settings.show_status_cards = true
	var fury = g.make_named("War Cry")
	info.show_domino(g, fury)
	var with_setting: int = info.cards.get_child_count()
	Settings.show_status_cards = false
	info.show_domino(g, fury)
	expect(with_setting >= 1 and info.cards.get_child_count() == with_setting - DominoText.card_ids(g, fury).filter(func(id): return not Glossary.PROPERTIES.has(id)).size(), "the statuses (Power ...) still follow the setting")
	Settings.show_status_cards = was
	info.queue_free()


## The cards under a domino come from the words of its text (Fury, Shield, Max Shield, Thorns ...): a new status needs no mapping.
func test_status_cards(g: Game) -> void:
	var Icons = load("res://scripts/icons.gd")
	for id in Glossary.ENTRIES:
		var e: Dictionary = Glossary.entry(id)
		expect(e.text.length() > 20 and Icons.exists(e.icon), "%s has a text and an icon" % id)
		if id.begins_with("pin_"):
			continue
		var word: String = str(e.get("words", [e.name])[0])
		expect(Glossary.keywords("Gain 2 %s." % word) == [id], "the word %s finds the card %s (%s)" % [word, id, Glossary.keywords("Gain 2 %s." % word)])
	expect(Glossary.keywords("Lose all of your Fury. Gain max shield and shield.") == ["fury", "max_shield", "shield"], "the words come in the order of the text, Max Shield is not Shield")
	expect(Glossary.keywords("deals double damage, is doubled") == [], "double damage is a phrase, not the status")
	expect(Glossary.keywords("Gain 1 max :shield: and :fury:") == ["max_shield", "fury"], "icons written in a text count")
	expect(Glossary.highlight("Gain [color=#fff]5 shield[/color] on [url=a:Shield Bash:1]Shield Bash[/url]").count("[color=" + Glossary.KEYWORD_COLOR) == 1, "a keyword is coloured, a link is not touched")
	var rt := RichTextLabel.new()
	DominoText.setup(rt)
	root.add_child(rt)
	var shown := 0
	for base in g.data:
		var d = g.make_domino(base.id)
		rt.set_meta("icons", [])
		DominoText.fill(rt, g, d, -1, false, true, null)
		for id in Glossary.for_domino(d, Glossary.keywords(rt.get_parsed_text(), rt.get_meta("icons", []))):
			expect(id.begins_with("uptick:") or Glossary.ENTRIES.has(id), "%s: the card %s exists" % [base.id, id])
			shown += 1
		if d.data.title == "Levelheaded":
			var ids: Array = Glossary.keywords(rt.get_parsed_text())
			expect(ids == ["fury", "max_shield", "shield"], "Levelheaded names Fury, Max Shield and Shield (%s)" % [ids])
	rt.queue_free()
	expect(shown > 50, "the whole catalogue was checked (%d cards)" % shown)


## An artifact or weapon gets the cards of the words (and icons) of its text, with the same setting.
func test_relic_cards(g: Game) -> void:
	var Relics = load("res://scripts/relics/relics.gd")
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	var was: bool = Settings.show_status_cards
	Settings.show_status_cards = true
	var checked := 0
	for r in Relics.build() + Relics.build_weapons():
		var ids: Array = Glossary.for_relic(r, Glossary.keywords(DominoText.linked_text(r)))
		for id in ids:
			expect(Glossary.ENTRIES.has(id), "%s: the card %s exists" % [r.display_name(), id])
		info.show_item(g, r)
		expect(info.cards.get_child_count() == ids.size(), "%s shows %d card(s)" % [r.display_name(), ids.size()])
		checked += 1
	var bulwark = Relics.by_id("brigadine")
	expect(Glossary.keywords(DominoText.linked_text(bulwark)) == ["max_shield"], "Brigadine (max :shield:) shows Max Shield only")
	Settings.show_status_cards = was
	info.queue_free()
	expect(checked > 20, "the artifacts were checked (%d)" % checked)


func test_board() -> void:
	var p: Vector2 = Game.CH["p"]
	var c: Vector2 = Game.CH["c"]
	expect(Game.N == 16, "the board is 16 x 16")
	var s: int = Game.CHAR_SIZE
	expect(s == 2, "the characters are 2 x 2")
	expect(p.x >= 0 and p.y >= 0 and p.x + s <= Game.N and p.y + s <= Game.N and c.x >= 0 and c.y >= 0 and c.x + s <= Game.N and c.y + s <= Game.N, "both characters stand on the board")
	expect(p.x + s <= c.x or c.x + s <= p.x or p.y + s <= c.y or c.y + s <= p.y, "and do not overlap")
	expect(c.x == Game.N - p.x - s and c.y == Game.N - p.y - s, "they mirror each other through the centre")
	expect(p.y == c.y and p.x - c.x > s, "they stand on the same row, with room between them")


func test_card(g: Game) -> void:
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	var d = g.make_named("Slash")
	info.show_domino(g, d)
	expect(info.title.visible and info.title.text == d.display_name() and info.pic_box.visible, "the card has the name and a picture")
	expect(info.flat.zoom > 1.0 and info.flat.custom_minimum_size.x > 60, "the picture is big")
	var relic = Relics.by_id("safety_glasses")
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
	expect(info.title.get_theme_color("font_color") == DominoArt.LEVEL_DARK["+"] and not info.cost_l.visible, "without a compare the name keeps its level colour, and there is no cost")
	var down = up.copy()
	down.downgrade()
	down.downgrade()
	info.show_domino(g, down, -1, up)
	expect(info.title.get_theme_color("font_color") == DominoArt.LEVEL_DARK["-"], "a downgraded name is grey")
	info.queue_free()


## The dominoes a weapon adds are links; a click on one opens a window with the cards of the dominoes the weapon adds.
func test_links(g: Game) -> void:
	var w = Relics.by_id("short_sword")
	var linked: String = DominoText.linked_text(w)
	expect(linked.contains("[url=domino:Slash:1]") and linked.contains("[url=domino:Quick Strike:1]"), "the weapon text links the dominoes it adds")
	expect(not DominoText.linked_text(Relics.by_id("safety_glasses")).contains("[url"), "an artifact has no links")
	expect(DominoText.link_names(w, "Quick Strike")[0] == "Quick Strike" and DominoText.link_names(w, "Quick Strike").size() == 2
			and DominoText.link_names(null, "Slash") == ["Slash"], "the clicked domino comes first, then the others the weapon adds")
	var info = load("res://scenes/domino_info.tscn").instantiate()
	root.add_child(info)
	await process_frame
	info.show_item(g, w)
	expect(info.text.get_parsed_text().contains("Slash"), "the name is still written in the text")
	var modal = load("res://scripts/domino_modal.gd").of(self)
	expect(not modal.is_open(), "the window is closed until a name is clicked")
	info._link_clicked("domino:Slash:1")
	expect(modal.is_open() and modal.row.get_child_count() == 2 and modal.row.get_child(0).title.text == "Slash", "a click opens the window with the card of that domino and of the other one the weapon adds")
	expect(modal.title_l.text == w.display_name() + " adds", "the window says which weapon adds them")
	modal.close_b.pressed.emit()
	expect(not modal.is_open(), "the Close button closes it")
	info._link_clicked("domino:Quick Strike:2")
	expect(modal.is_open() and modal.row.get_child(0).title.text == "Quick Strike+", "the level of the weapon is the level of the dominoes")
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	modal._shade_input(ev)
	expect(not modal.is_open(), "a click outside the window closes it")
	info._link_clicked("domino:Quick Strike:2")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	modal._input(esc)
	expect(not modal.is_open(), "Escape closes it")
	expect(not modal.row.get_child(0).links_open_popup, "no windows inside the window")
	info.links_open_popup = false
	info._link_clicked("domino:Quick Strike:2")
	expect(not modal.is_open(), "a card that is turned off does not open it")
	info.queue_free()
	modal.queue_free()


## A weapon's card in the choice window is as tall as its text (nothing scrolls); a domino's card keeps its size. The inventory
## has the links too.
func test_weapon_card_and_inventory(g: Game) -> void:
	var w = Relics.by_id("short_sword")
	var win = load("res://scenes/choice_window.tscn").instantiate()
	root.add_child(win)
	await process_frame
	win.ask(g, "Choose a weapon", "x", [w], "Skip")
	await process_frame
	await process_frame
	var card = win.card_row.get_child(0).get_child(0)
	expect(win.cards_mode and card.fit_items and card.text.fit_content and not card.text.scroll_active, "a weapon card fits its text")
	expect(card.text.size.y >= card.text.get_content_height() - 1.0, "so none of its text is hidden")
	win.queue_free()
	var win2 = load("res://scenes/choice_window.tscn").instantiate()
	root.add_child(win2)
	await process_frame
	win2.ask(g, "Choose", "x", [g.make_named("Slash")], "Skip")
	await process_frame
	var dcard = win2.card_row.get_child(0).get_child(0)
	expect(not dcard.text.fit_content and dcard.text.scroll_active, "a domino card keeps its size")
	win2.queue_free()

	var inv = load("res://scenes/inventory_window.tscn").instantiate()
	root.add_child(inv)
	await process_frame
	g.weapon = w
	inv.open(g, true)
	await process_frame
	var linked_rows := 0
	for h in inv.rows.get_children():
		for c in h.get_children():
			if c is RichTextLabel and c.get_signal_connection_list("meta_clicked").size() > 0:
				linked_rows += 1
				expect(c.mouse_filter == Control.MOUSE_FILTER_PASS, "the weapon's text takes clicks")
	expect(linked_rows == 1, "in the inventory the weapon (also in a battle) has its links")
	inv.queue_free()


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
	h.add_relic(Relics.by_id("panacea"))
	expect(Rewards.prepare(h, heal).v == 30 and Rewards.prepare(h, hurt).v == 10, "Panacea: boons one level stronger, bad events unchanged")
	h.add_relic(Relics.by_id("pendulum"))
	expect(Rewards.prepare(h, heal).v == 30 and Rewards.prepare(h, hurt).v == 15, "Pendulum: bad events one level worse (tiers stop at the last one)")
	expect(Rewards.card(Rewards.prepare(h, hurt)).text.contains("Lose 15 HP"), "and the card says it")


## Claim a slot that does not wait for the player (the vitals).
func claim_vital(g: Game, slot: Dictionary) -> void:
	Rewards._vital(g, Rewards.prepare(g, slot))


func test_choice(g: Game) -> void:
	await test_choice_slow(g)
	Settings.quick_select = true      # the rest of this test is the one-click way
	var win = load("res://scenes/choice_window.tscn").instantiate()
	root.add_child(win)
	await process_frame
	var items := [g.make_named("Slash"), g.make_domino(g.data[3].id), g.make_domino(g.data[5].id), g.make_domino(g.data[7].id), g.make_domino(g.data[9].id)]
	var got := [-5]
	win.chosen.connect(func(i): got[0] = i)
	win.ask(g, "Choose", "x", items, "Skip")
	await process_frame
	expect(win.visible and not win.cards_mode and win.list.get_child_count() == 5 and win.skip_b.visible and win.skip_b.text == "Skip", "more than 4 choices are listed, with a Skip button")
	expect(win.list.get_child(0).get_child(0).get_child(1).text == items[0].display_name(), "a row has the name of the domino and not its pips (the picture shows them)")
	expect(win.highlighted == 0 and win.info.title.text == items[0].display_name(), "the first one is highlighted, its info panel is shown")
	win._hover(1)
	expect(win.highlighted == 1 and win.info.title.text == items[1].display_name(), "hovering a row highlights it and shows its info panel")
	expect(not win.choose_b.visible, "no Choose button when you pick one: the click is the choice")
	win.list.get_child(1).pressed.emit()
	await process_frame
	expect(got[0] == 1 and not win.visible, "a click on a row takes it")
	win.ask(g, "Choose", "x", items, "")
	await process_frame
	expect(not win.skip_b.visible, "no Skip button when you may not skip")
	win.list.get_child(2).pressed.emit()
	await process_frame
	expect(got[0] == 2, "a click on a row chooses it")
	# 4 choices or fewer: whole cards side by side
	var three := [items[0], items[1], items[2]]
	win.ask(g, "Choose", "x", three, "Skip")
	await process_frame
	expect(win.cards_mode and win.card_row.visible and not win.body.visible and win.card_row.get_child_count() == 3 and win.list.get_child_count() == 0, "3 choices are shown as 3 cards side by side")
	expect(win.card_row.get_child(1).get_child(0).title.text == three[1].display_name() and win.card_row.get_child(2).get_child(0).title.text == three[2].display_name(), "each card is the whole info card of its domino")
	expect(win.highlighted == 0 and win.card_row.get_child(0).get_child(0).card.self_modulate != Color.WHITE and win.card_row.get_child(1).get_child(0).card.self_modulate == Color.WHITE and win.card_row.get_child(0).self_modulate == Color.WHITE, "the first card is highlighted: its frame, not the whole button")
	win._hover(2)
	expect(win.highlighted == 2 and win.card_row.get_child(2).get_child(0).card.self_modulate != Color.WHITE and win.card_row.get_child(0).get_child(0).card.self_modulate == Color.WHITE, "the pointer over a card highlights it")
	win.card_row.get_child(1).pressed.emit()
	await process_frame
	expect(got[0] == 1 and not win.visible, "a click on a card chooses it")
	win.ask(g, "Choose", "x", [items[0], items[1], items[2], items[3]], "")
	await process_frame
	expect(win.cards_mode and win.card_row.get_child_count() == 4, "up to 4 cards fit")
	expect(not win.choose_b.visible, "no Choose button for 4 cards either")
	win.card_row.get_child(0).pressed.emit()
	await process_frame
	win.ask(g, "Choose", "x", items, "")
	await process_frame
	expect(not win.cards_mode and win.body.visible and not win.card_row.visible, "5 are a list again")
	win.list.get_child(2).pressed.emit()
	await process_frame
	win.ask(g, "Choose", "x", three, "Skip")
	await process_frame
	win.skip_b.pressed.emit()
	await process_frame
	expect(got[0] == -1, "Skip answers -1")
	# choosing a domino that is about to change: the card now and the card after, next to a narrow list
	var upg := [g.make_named("Slash"), g.make_named("Guard"), g.make_named("War Cry")]
	win.ask(g, "Upgrade", "x", upg, "Skip", "upgrade")
	await process_frame
	expect(not win.cards_mode and win.list.get_child_count() == 3, "a domino about to be upgraded is chosen from a list (not the row of cards)")
	expect(win.info_after.visible and win.info.title.text == "Slash" and win.info_after.title.text == "Slash+", "the card now and the card after the upgrade")
	expect(win.list_scroll.custom_minimum_size.x < 300 and win.info_scroll.custom_minimum_size.x > 400, "the list is narrow, the room is for the two cards")
	win._hover(1)
	expect(win.info.title.text == "Guard" and win.info_after.title.text == "Guard+", "hovering another one shows its two cards")
	win.skip_b.pressed.emit()
	await process_frame
	var up_slash = g.make_named("Slash")
	up_slash.upgrade()
	win.ask(g, "Downgrade", "x", [up_slash, g.make_named("Guard")], "", "downgrade")
	await process_frame
	expect(win.info_after.visible and win.info_after.title.text == "Slash", "a downgrade shows the card after it too")
	win.list.get_child(0).pressed.emit()
	await process_frame
	var hand_dom = g.make_named("Slash")
	g.hand = [hand_dom]
	win.ask(g, "Uptick", "x", [hand_dom], "", "uptick")
	await process_frame
	expect(win.info_after.visible and win.info_after.title.text == hand_dom.display_name(), "an uptick shows the domino after it (its pips +1)")
	win.list.get_child(0).pressed.emit()
	await process_frame
	win.ask(g, "Choose", "x", three, "Skip")
	await process_frame
	expect(not win.info_after.visible and win.cards_mode and win.list_scroll.custom_minimum_size.x > 300, "a plain choice has no second card and the wide list")
	win.skip_b.pressed.emit()
	await process_frame
	win.queue_free()
	Settings.quick_select = false


## Slow select (the default): a click only highlights, Confirm takes it.
func test_choice_slow(g: Game) -> void:
	var win = load("res://scenes/choice_window.tscn").instantiate()
	root.add_child(win)
	await process_frame
	var three := [g.make_named("Slash"), g.make_named("Guard"), g.make_named("War Cry")]
	var five := three + [g.make_named("Slash"), g.make_named("Guard")]
	for items in [[three[0]], three, five]:
		for skip in ["Skip", ""]:
			var got := [-5]
			var take := func(i): got[0] = i
			win.chosen.connect(take)
			win.ask(g, "Choose", "x", items, skip)
			await process_frame
			var box = win.card_row if win.cards_mode else win.list
			var last: int = items.size() - 1
			expect(win.choose_b.visible and win.choose_b.disabled and win.choose_b.text == "Confirm" and win.skip_b.visible == (skip != ""), "slow select: Confirm is off until something is clicked")
			win._hover(last)
			expect(win.selected == -1 and win.choose_b.disabled, "hovering selects nothing")
			box.get_child(last).pressed.emit()
			await process_frame
			expect(got[0] == -5 and win.visible and win.selected == last and not win.choose_b.disabled, "a click only highlights, even with one choice")
			win.choose_b.pressed.emit()
			await process_frame
			expect(got[0] == last and not win.visible, "Confirm takes the highlighted one")
			win.chosen.disconnect(take)
	win.queue_free()


## Choosing several (ask_many): the cards are ticked and unticked by a click, Choose confirms and waits for the minimum.
func test_choice_many(g: Game) -> void:
	var win = load("res://scenes/choice_window.tscn").instantiate()
	root.add_child(win)
	await process_frame
	var items := [g.make_named("Slash"), g.make_domino(g.data[3].id), g.make_domino(g.data[5].id), g.make_domino(g.data[7].id)]
	var got := [null]
	win.chosen.connect(func(r): got[0] = r)
	win.ask_many(g, "Choose", "x", [items[0], items[1], items[2]], 3, "", 1)
	await process_frame
	expect(win.cards_mode and win.card_row.get_child_count() == 3 and win.choose_b.visible and not win.skip_b.visible, "3 dominoes to tick are cards, with a Choose button and no Skip when you must take one")
	expect(win.choose_b.disabled and win.choose_b.text == "Choose (0/3)", "Choose waits until one is ticked")
	win.card_row.get_child(0).pressed.emit()
	expect(win.picked == [0] and not win.choose_b.disabled and win.choose_b.text == "Choose (1/3)" and win.card_row.get_child(0).get_child(0).card.self_modulate != Color.WHITE, "a click ticks a card (green) and Choose is on")
	win.card_row.get_child(0).pressed.emit()
	expect(win.picked.is_empty() and win.choose_b.disabled, "a second click unticks it")
	win.card_row.get_child(2).pressed.emit()
	win.card_row.get_child(0).pressed.emit()
	win.card_row.get_child(1).pressed.emit()
	expect(win.picked == [2, 0, 1], "up to 3 can be ticked, in the order they were")
	win.choose_b.pressed.emit()
	await process_frame
	expect(got[0] == [2, 0, 1] and not win.visible and not win.choose_b.visible, "Choose answers the ticked ones, and the Choose button is gone again")
	# the most: a 4th click does nothing
	win.ask_many(g, "Choose", "x", items, 2, "", 0)
	await process_frame
	expect(win.cards_mode and win.card_row.get_child_count() == 4 and win.skip_b.visible, "4 cards fit, and with a minimum of 0 there is a Skip button")
	for i in 3:
		win.card_row.get_child(i).pressed.emit()
	expect(win.picked == [0, 1], "no more than the maximum can be ticked")
	win.skip_b.pressed.emit()
	await process_frame
	expect(got[0] == [], "Skip takes none")
	# more than 4: a list, ticked the same way
	var many := items.duplicate()
	many.append(g.make_domino(g.data[9].id))
	win.ask_many(g, "Choose", "x", many, 5, "", 1)
	await process_frame
	expect(not win.cards_mode and win.list.get_child_count() == 5, "5 dominoes to tick are a list")
	win.list.get_child(4).pressed.emit()
	win.choose_b.pressed.emit()
	await process_frame
	expect(got[0] == [4], "a row is ticked the same way")
	win.queue_free()
