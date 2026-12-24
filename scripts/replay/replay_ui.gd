extends "res://scripts/sim/sim_ui.gd"

const PipSpec = preload("res://scripts/pip_spec.gd")
## The UI of a run that is being watched. The decisions come from the record (sim_ui.gd reads them); everything there is to SEE
## goes to the real battle screen (main.gd). Before each decision it waits for the person: paused until Next or Play, and a short
## while when playing so each step can be followed. The screens that are not battles (rewards, shop, events) are told in a line.


signal stepped          # Next, Play or Stop was pressed

var view = null         # main.gd
var bar = null          # replay_bar.gd
var playing := true
var dead := false       # the person left: nothing is shown any more
var _next := false


func play(on: bool) -> void:
	playing = on
	stepped.emit()


func next() -> void:
	_next = true
	stepped.emit()


func stop() -> void:
	dead = true
	playing = false
	stepped.emit()


## Wait for the person, then say what is about to happen.
func _gate(text: String) -> void:
	if dead:
		return
	bar.say("Next: " + text)
	while not playing and not _next and not dead:
		await stepped
	if dead:
		return
	if not _next:
		await view.pause(0.6)
		while not playing and not _next and not dead:          # paused during the wait
			await stepped
	_next = false
	if not dead:
		bar.say(text)


## Called by the bot before it replays an entry of a battle (sim_bot.gd replay_turn).
func before_step(g, e: Dictionary) -> void:
	match str(e.get("t", "")):
		"play":
			var i := int(e.m.i)
			var name := str(g.hand[i].display_name()) if i < g.hand.size() else str(e.get("key", "?"))
			await _gate("play %s (%s|%s)" % [name, PipSpec.symbol(int(e.m.a)), PipSpec.symbol(int(e.m.b))])
		"rewind":
			await _gate("rewind the turn")
		"restart":
			await _gate("restart the battle")
		"load":
			await _gate("load the saved game")
		"debug_win", "debug_add", "debug_mark":
			await _gate("a debug button")
		_:
			await _gate("end the turn")


# ---- decisions: shown, then answered from the record ------------------------------------------------------------------

func choose(spec: Dictionary) -> Array:
	var e: Dictionary = game.runlog.peek() if game != null else {}
	var names := []
	if str(e.get("t", "")) == "choose":
		for i in e.pick:
			if int(i) >= 0 and int(i) < spec.items.size():
				var item = spec.items[int(i)]
				names.append(str(item.display_name()) if item is Object and item.has_method("display_name") else "option %d" % (int(i) + 1))
	await _gate("%s: %s" % [str(spec.get("title", "Choose")), ", ".join(names) if not names.is_empty() else "nothing / skip"])
	return _choose(spec) if not dead else super.choose(spec)


func pick(title: String, sub: String, list: Array, skip: String = "") -> int:
	return Options.first(await choose(Options.spec(title, sub, list, 0 if skip != "" else 1, 1, skip)))


func pick_many(title: String, sub: String, list: Array, max_count: int, change: String = "", min_count: int = 0) -> Array:
	return await choose(Options.spec(title, sub, list, min_count, max_count, "", change))


func pick_change(title: String, sub: String, list: Array, skip: String = "", change: String = "") -> int:
	return Options.first(await choose(Options.spec(title, sub, list, 0 if skip != "" else 1, 1, skip, change)))


func reward(title: String, sub: String, list: Array, skip: String = "") -> int:
	return Options.first(await choose(Options.spec(title, sub, list, 0 if skip != "" else 1, 1, skip, "", "", "reward")))


func choose_node(g) -> int:
	await _gate("go to the next place")
	var e = g.runlog.take("node")
	if e == null:          # the record ends here (the run was left at the map): stop the walk
		g.ended = true
		return -1
	return int(e.id)


func shop(g) -> void:
	await _gate("visit the shop")
	super.shop(g)
	if not dead and not shops.is_empty():
		var bought: Array = shops.back().bought
		await _gate("left the shop, bought: %s" % (", ".join(bought) if not bought.is_empty() else "no dominoes"))
		view.refresh()


func event(g, first: bool = true) -> int:
	var e: Dictionary = g.runlog.peek()
	var o := int(e.get("option", -1))
	await _gate("event: %s" % ("take option %d" % (o + 1) if o >= 0 else "leave"))
	return super.event(g, first)


# ---- what there is to see: passed to the real screen -----------------------------------------------------------------

func refresh() -> void:
	if not dead:
		view.refresh()


func pause(sec: float) -> void:
	if not dead:
		await view.pause(sec)


func choreograph(d, cursor) -> void:
	if dead:
		await cursor.run_rest()
	else:
		await view.choreograph(d, cursor)


func foe_act(it: Dictionary, act: Callable) -> void:
	if dead:
		act.call()
	else:
		await view.foe_act(it, act)


func foe_died(type: String) -> bool:
	if dead:
		return false
	return await view.foe_died(type)


func hit_beat(more: bool) -> void:
	if not dead:
		await view.hit_beat(more)


func hit_taken(who: String, taken: int, absorbed: int) -> void:
	if not dead:
		view.hit_taken(who, taken, absorbed)


func float_text(who: String, text: String) -> void:
	if not dead:
		view.float_text(who, text)


func float_number(who: String, text: String, kind: String) -> void:
	if not dead:
		view.float_number(who, text, kind)


func float_status(who: String, icon_kind: String, text: String) -> void:
	if not dead:
		view.float_status(who, icon_kind, text)


func toast(text: String, kind: String = "info") -> void:
	if not dead:
		view.toast(text, kind)


func hand_full() -> void:
	if not dead:
		view.hand_full()


func flash() -> void:
	if not dead:
		view.flash()


func card_entered(card, source: String) -> void:
	super.card_entered(card, source)
	if not dead:
		view.card_entered(card, source)


func card_discarded(card) -> void:
	if not dead:
		view.card_discarded(card)


func log_added(entry: Dictionary) -> void:
	if not dead:
		view.log_added(entry)


func spawn_special(cell: Vector2, kind: String) -> void:
	if not dead:
		await view.spawn_special(cell, kind)


func camera_event(kind: String) -> void:
	if not dead:
		view.camera_event(kind)


func note_play() -> void:
	if not dead:
		view.note_play()


func finished() -> void:
	if not dead:
		view.refresh()
