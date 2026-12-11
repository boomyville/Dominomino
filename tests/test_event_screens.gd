extends "res://tests/harness.gd"
## Every option of every event, played through the REAL screens (main.tscn): the event screen, the pick window, the change window
## and the map. An option that opens a window the event screen covers freezes the game, so each one must get back to the map
## (or end the run). Run:
##   godot --headless -s tests/test_event_screens.gd

const Events = preload("res://scripts/events.gd")
const RunMap = preload("res://scripts/run_map.gd")


func _initialize() -> void:
	var cases := 0
	for event_id in Events.LIST:
		var ids: Array = Events.LIST[event_id].pool
		for option_id in ids:
			cases += 1
			await play(event_id, option_id)
	expect(cases >= 17, "%d options played through the real screens" % cases)
	finish()


func play(event_id: String, option_id: String) -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var g = main.game
	var hud = main.hud
	g.relic_chance = 0.0
	g.start_battle()
	g.leave_battle()
	g.pl.hp = 30
	g.gems = 20
	# the first level-up of a few dominoes, so the Blessing's downgrade has something to take
	var ups := 0
	for d in g.collection:
		if ups < 4 and d.can_upgrade():
			d.upgrade()
			ups += 1
	g.map.current = -1
	g.map.visited = []
	var node: int = g.map.in_col(0)[0]
	g.map.nodes[node].type = RunMap.EVENT
	var found := false
	for s in 400:                                  # a seed where this option is offered
		g.seed_value = s
		for o in Events.make(g, event_id, node).options:
			if o.id == option_id:
				found = true
		if found:
			break
	var label := "%s / %s" % [event_id, option_id]
	if not found:
		expect(false, "%s: the option shows up for some seed" % label)
		main.queue_free()
		return
	g.next_event = event_id
	var done := [false]
	var run := func():
		await g.travel(true)
		done[0] = true
	run.call()
	var stage := "map"
	var ok := false
	var steps := 0
	var chose := 0
	for i in 400:
		await process_frame
		var ew = hud.event_window
		if g.ended:
			ok = true
			break
		if hud.map_window.visible and stage == "map":
			hud.map_window.buttons[node].pressed.emit()
			stage = "event"
		elif hud.map_window.visible and stage == "after":
			ok = true
			break
		elif ew.visible and ew.continue_b.visible:
			ew.continue_b.pressed.emit()
		elif ew.visible and not ew.option_buttons.is_empty() and not ew.option_buttons[0].disabled:
			var pick := 0
			if chose == 0:
				var ev: Dictionary = g.event
				for k in ev.options.size():
					if ev.options[k].id == option_id:
						pick = k
			ew.option_buttons[pick].pressed.emit()
			chose += 1
			stage = "after"
		elif hud.pick_window.visible:
			hud.pick_window._choose(0)
		elif hud.upgrade_window.visible:
			hud.upgrade_window.ok_b.pressed.emit()
		steps += 1
	expect(ok and not hud.event_window.visible or g.ended, "%s: played through the real screens to the end (%d frames)" % [label, steps])
	main.queue_free()
	await process_frame
