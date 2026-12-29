extends "res://tests/harness.gd"
## Tests for the Event editor (scripts/event_editor.gd) and the class limit of events. Run:
##   godot --headless -s tests/test_event_editor.gd

const Game = preload("res://scripts/game.gd")
const Events = preload("res://scripts/events.gd")
const Editor = preload("res://scripts/event_editor.gd")

const COPY := "user://test_events.json"


func _initialize() -> void:
	test_class()
	await test_editor()
	await test_fields()
	finish()


func test_class() -> void:
	var seen := {"swordmaster": {}, "ranger": {}}
	for cls in seen:
		var g := Game.new()
		g.character = cls
		g.new_game(7)
		for node in 300:
			seen[cls][Events.pick(g, node)] = true
	expect(seen.swordmaster.has("sacrificial_altar"), "a swordmaster meets the altar")
	expect(not seen.ranger.has("sacrificial_altar") and seen.ranger.has("woods_shrine"), "a ranger never meets it")
	var either := {"categories": ["melee", "bow"]}
	expect(Events.for_class(either, ["sword"]) and Events.for_class(either, ["bow"]) and not Events.for_class(either, ["magic"]),
			"one matching category is enough")


func test_editor() -> void:
	Events.save(Events.LIST, COPY)
	var e: Control = Editor.new()
	e.path = COPY
	root.add_child(e)
	await process_frame
	for id in e.list:
		e.select(id)
		e.play()
		await process_frame
		expect(e.window != null and not e.game.event.options.is_empty(), "%s plays" % id)
		e.all_c.button_pressed = true
		e.window._next.emit()
		await process_frame
		var options: int = e.game.event.options.size()
		for i in options:
			e.replay()
			e.window._next.emit()
			await process_frame
			e.window.chosen.emit(i)
			await process_frame
			expect(e.note_l.text.begins_with("PREVIEW"), "%s option %d tells what it gives" % [id, i])
		e.stop()
	var n: int = e.list.size()
	e.select("spiny_treasure")
	e.add_event(e.list["spiny_treasure"])
	expect(e.list.size() == n + 1 and Events.errors(e.list[e.current]).is_empty(), "a copy is a good event")
	e.add_event(Editor.BLANK)
	expect(Events.errors(e.list[e.current]).is_empty(), "a new event is a good event")
	e.delete_option(e.list[e.current].options.keys()[0])
	e.save()
	expect(e.status.text.begins_with("Not saved"), "an event with no options is not saved")
	e.add_option()
	e.save()
	expect(Events.load_file(COPY).size() == n + 2, "saved and read back")
	e.queue_free()
	await process_frame
	expect(Events.LIST.size() == n, "the game has the real events again")
	DirAccess.remove_absolute(COPY)


func test_fields() -> void:
	Events.save(Events.LIST, COPY)
	var e: Control = Editor.new()
	e.path = COPY
	root.add_child(e)
	await process_frame
	for id in e.list:
		e.select(id)
		await process_frame
		for def in e.list[id].options.values():
			for body in def.get("variants", [def]):
				for slot in body.slots:
					for key in slot:
						expect(key == "k" or Editor.FIELDS[slot.k].has(key), "%s has a field for %s" % [slot.k, key])
	expect(e.list == Events.load_file(COPY) and not e.dirty, "looking at the events changes nothing")
	e.select("water_drink" if e.list.has("water_drink") else "corrupted_waters")
	await process_frame
	var amount: LineEdit = null
	for c in e.form.find_children("*", "LineEdit", true, false):
		if amount == null and c.has_meta("key") and c.get_meta("key") == "n":
			amount = c
	amount.text_changed.emit("5")
	expect(e.list[e.current].options.water_drink.slots[0].n == 5, "a typed number is a number")
	amount.text_changed.emit("{rare_pct}")
	expect(e.list[e.current].options.water_drink.slots[0].n is String, "a roll name is kept")
	e.add_follow()
	expect(not Events.errors(e.list[e.current]).is_empty(), "a follow-up without options is named")
	var name: String = e.list[e.current].follow.keys()[0]
	e.list[e.current].follow[name].options.append("water_heal")
	expect(Events.errors(e.list[e.current]).is_empty(), "with an option it is fine")
	e.delete_follow(name)
	e.queue_free()
	await process_frame
	DirAccess.remove_absolute(COPY)
