extends PanelContainer
## The simulator: pick a gauntlet of 10 nodes, pick how the player plays, press Start. The game then plays that gauntlet again and
## again in the background (sim_runner.gd) while the window counts the cycles. Stop (or the cycle limit) ends it and the report
## shows what every domino did (sim_stats.gd explains the methods; the Method box at the bottom of the report says it short).
## The report can also be opened while the simulation runs.

signal closed

const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")

const PRESETS := {
	"Standard": ["battle", "battle", "shop", "battle", "event", "battle", "battle", "shop", "battle", "battle"],
	"All battles": ["battle", "battle", "battle", "battle", "battle", "battle", "battle", "battle", "battle", "battle"],
	"Battles and shops": ["battle", "battle", "shop", "battle", "battle", "shop", "battle", "battle", "shop", "battle"],
}
const KINDS := ["battle", "shop", "event"]
const STRATEGY_NAMES := ["adaptive", "balanced", "aggressive", "conservative", "tempo", "rotate"]
const STRATEGY_TIPS := "adaptive: switches by the situation. balanced / aggressive / conservative / tempo: one way of judging a turn. rotate: a different one every cycle, to compare them in the report."
const POLICY_NAMES := ["explore", "greedy", "mixed"]
const EFFORT_NAMES := ["fast", "normal", "deep"]
const COLUMNS := [
	["Domino", 130, "title"], ["R", 22, "rarity"], ["Offered", 52, "offered"], ["Taken", 48, "picked"], ["Lift", 40, "pick_lift"],
	["Bought", 50, "shop_bought"], ["Battles", 54, "n1"], ["Play%", 46, "play_rate"], ["Dmg/play", 56, "dmg_play"],
	["Score", 48, "d_score"], ["+-", 40, "d_score_se"], ["Win", 44, "d_win"], ["Adj.", 48, "beta"], ["+-", 40, "beta_se"], ["q", 42, "q"],
	["Verdict", 62, "verdict"]]

var runner: Node = null
var report: Dictionary = {}
var kind_buttons: Array = []
var strategy_b: OptionButton
var policy_b: OptionButton
var effort_b: OptionButton
var start_deck_b: OptionButton
var intro_c: CheckBox
var cycles_s: SpinBox
var workers_s: SpinBox
var setup_box: VBoxContainer
var run_box: VBoxContainer
var report_box: VBoxContainer
var status_l: Label
var stop_b: Button
var live_b: Button
var summary_l: RichTextLabel
var tree: Tree
var method_l: RichTextLabel
var export_l: Label
var sort_key := "beta"
var sort_down := true
var _timer: Timer


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(900, 480)
	theme_type_variation = &"WindowPanel"
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "SIMULATOR"
	title.theme_type_variation = &"HeadingText"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_b := Button.new()
	close_b.text = "Close"
	close_b.pressed.connect(close)
	head.add_child(close_b)
	_build_setup(box)
	_build_running(box)
	_build_report(box)
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_show("setup")


# ---- the three pages ---------------------------------------------------------------------------------------------------

func _label(text: String, tip: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.tooltip_text = tip
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


func _option(items: Array, tip: String) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.tooltip_text = tip
	return o


func _build_setup(parent: Control) -> void:
	setup_box = VBoxContainer.new()
	setup_box.add_theme_constant_override("separation", 8)
	parent.add_child(setup_box)
	setup_box.add_child(_label("The gauntlet: 10 nodes, played in order. The player starts a new run, plays them one after the other, and then it starts again with a new seed."))
	var presets := HBoxContainer.new()
	setup_box.add_child(presets)
	presets.add_child(_label("Presets:"))
	for name in PRESETS:
		var b := Button.new()
		b.text = name
		b.pressed.connect(_apply_preset.bind(name))
		presets.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	setup_box.add_child(grid)
	for i in 10:
		var o := _option(["Battle", "Shop", "Event"], "Node %d" % (i + 1))
		o.custom_minimum_size = Vector2(150, 30)
		kind_buttons.append(o)
		grid.add_child(o)
	_apply_preset("Standard")
	var opts := GridContainer.new()
	opts.columns = 4
	opts.add_theme_constant_override("h_separation", 10)
	opts.add_theme_constant_override("v_separation", 6)
	setup_box.add_child(opts)
	strategy_b = _option(STRATEGY_NAMES, STRATEGY_TIPS)
	policy_b = _option(["explore (by chance: best for measuring)", "greedy (takes the best so far)", "mixed (half and half)"],
			"How it chooses dominoes, artifacts and events. explore: every offered domino is equally likely, which is what lets the statistics tell what a domino does. greedy: takes the best scored domino so far (checks the ranking). mixed: alternates.")
	effort_b = _option(["fast", "normal", "deep"], "How hard it thinks about a turn. Deeper plays better and slower.")
	effort_b.select(1)
	start_deck_b = _option(["Random 20 dominoes (best for measuring)", "The usual starting stack"],
			"With the usual stack every run holds the same 20 dominoes, so nothing can be compared between them. A random stack gives every domino a fair turn.")
	opts.add_child(_label("Strategy"))
	opts.add_child(strategy_b)
	opts.add_child(_label("Deck choices"))
	opts.add_child(policy_b)
	opts.add_child(_label("Thinking"))
	opts.add_child(effort_b)
	opts.add_child(_label("Starting stack"))
	opts.add_child(start_deck_b)
	intro_c = CheckBox.new()
	intro_c.text = "Start of a run (boon and 3 rewards)"
	intro_c.button_pressed = true
	opts.add_child(intro_c)
	var cyc := HBoxContainer.new()
	cyc.add_child(_label("Stop after cycles (0 = until stopped)"))
	cycles_s = SpinBox.new()
	cycles_s.max_value = 1000000
	cycles_s.step = 10
	cyc.add_child(cycles_s)
	opts.add_child(cyc)
	var wk := HBoxContainer.new()
	wk.add_child(_label("Threads (experimental, 0 = off)", "How many threads play at once: faster on a many core machine, but Godot 4.1 can rarely fail with script errors when it does. 0 (recommended) plays in small slices between frames."))
	workers_s = SpinBox.new()
	workers_s.max_value = 16
	workers_s.value = SimRunner.default_threads()
	wk.add_child(workers_s)
	opts.add_child(wk)
	var start_b := Button.new()
	start_b.text = "Start simulation"
	start_b.custom_minimum_size = Vector2(200, 36)
	start_b.pressed.connect(_start)
	setup_box.add_child(start_b)
	var last := Button.new()
	last.text = "Show the last report"
	last.pressed.connect(func():
		if runner != null and runner.stats != null:
			_show_report())
	setup_box.add_child(last)


func _build_running(parent: Control) -> void:
	run_box = VBoxContainer.new()
	run_box.add_theme_constant_override("separation", 10)
	parent.add_child(run_box)
	status_l = Label.new()
	status_l.theme_type_variation = &"HeadingText"
	run_box.add_child(status_l)
	var row := HBoxContainer.new()
	run_box.add_child(row)
	stop_b = Button.new()
	stop_b.text = "Stop and show the report"
	stop_b.custom_minimum_size = Vector2(220, 36)
	stop_b.pressed.connect(func():
		if runner != null:
			runner.stop()
		_show_report())
	row.add_child(stop_b)
	live_b = Button.new()
	live_b.text = "Report so far (keeps running)"
	live_b.pressed.connect(_show_report)
	row.add_child(live_b)


func _build_report(parent: Control) -> void:
	report_box = VBoxContainer.new()
	report_box.add_theme_constant_override("separation", 4)
	report_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(report_box)
	summary_l = RichTextLabel.new()
	summary_l.bbcode_enabled = true
	summary_l.fit_content = true
	summary_l.scroll_active = false
	report_box.add_child(summary_l)
	tree = Tree.new()
	tree.columns = COLUMNS.size()
	tree.column_titles_visible = true
	tree.hide_root = true
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size = Vector2(0, 200)
	for i in COLUMNS.size():
		tree.set_column_title(i, COLUMNS[i][0])
		tree.set_column_expand(i, i == 0)
		tree.set_column_custom_minimum_width(i, COLUMNS[i][1])
	tree.column_title_clicked.connect(_sort_by)
	report_box.add_child(tree)
	method_l = RichTextLabel.new()
	method_l.bbcode_enabled = true
	method_l.fit_content = true
	method_l.scroll_active = false
	method_l.text = "[font_size=11]Click a column title to sort. [b]Score[/b] / [b]Win[/b]: change of the battle score / win rate in points of 100, battles with the domino against battles without it, compared within the same battle number (stratified, Mantel-Haenszel weights). [b]Adj.[/b]: ridge regression effect of one more copy with every other domino held equal (the ranking). [b]+-[/b]: standard error, widened for battles of one run sharing a deck. [b]q[/b]: Benjamini-Hochberg false discovery rate. [b]Lift[/b]: taken / taken if all offered were equal. GOOD / BAD: q below 0.10 and both estimators agree.[/font_size]"
	report_box.add_child(method_l)
	var row := HBoxContainer.new()
	report_box.add_child(row)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(func(): _show("run" if runner != null and runner.running else "setup"))
	row.add_child(back)
	var export_b := Button.new()
	export_b.text = "Export CSV"
	export_b.pressed.connect(_export)
	row.add_child(export_b)
	export_l = Label.new()
	row.add_child(export_l)


# ---- the flow ----------------------------------------------------------------------------------------------------------

func open(_game = null) -> void:
	visible = true
	_show("run" if runner != null and runner.running else "setup")


func close() -> void:
	if runner != null and runner.running:
		runner.stop()
	visible = false
	closed.emit()


func _show(page: String) -> void:
	setup_box.visible = page == "setup"
	run_box.visible = page == "run"
	report_box.visible = page == "report"
	if _timer != null:
		if page == "run":
			_timer.start()
		else:
			_timer.stop()
	if page == "run":
		_tick()


func _apply_preset(name: String) -> void:
	var seq: Array = PRESETS[name]
	for i in 10:
		kind_buttons[i].select(KINDS.find(seq[i]))


func _sequence() -> Array:
	var seq := []
	for b in kind_buttons:
		seq.append(KINDS[b.selected])
	return seq


func _start() -> void:
	var seq := _sequence()
	if not seq.has("battle"):
		seq[0] = "battle"
	if runner != null:
		runner.queue_free()
	runner = SimRunner.new()
	add_child(runner)
	runner.finished.connect(func():
		if run_box.visible:
			_show_report())
	runner.start({"seq": seq, "strategy": STRATEGY_NAMES[strategy_b.selected], "policy": POLICY_NAMES[policy_b.selected],
			"effort": EFFORT_NAMES[effort_b.selected], "random_start": start_deck_b.selected == 0, "intro": intro_c.button_pressed,
			"max_cycles": int(cycles_s.value), "workers": int(workers_s.value), "seed": 100000 + randi() % 900000000})
	_show("run")


func _tick() -> void:
	if runner == null or not runner.running:
		return
	var secs: float = maxf(1.0, runner.elapsed_msec / 1000.0)
	var limit := int(cycles_s.value)
	status_l.text = "Running: %d cycles completed%s\n%.1f per minute, %d s" % [runner.cycles, (" of %d" % limit) if limit > 0 else "", runner.cycles * 60.0 / secs, int(secs)]


func _show_report() -> void:
	if runner == null or runner.stats == null:
		return
	report = runner.stats.report()
	_fill()
	_show("report")


func _sort_by(column: int, _button: int) -> void:
	var key: String = COLUMNS[column][2]
	if key == sort_key:
		sort_down = not sort_down
	else:
		sort_key = key
		sort_down = key != "title"
	_fill()


func _fmt(v, digits: int = 1) -> String:
	if v is float:
		return String.num(v, digits)
	return str(v)


func _fill() -> void:
	var r := report
	var ci: Vector2 = r.clear_ci
	var wci: Vector2 = r.win_ci
	var t := "[b]%d cycles[/b], %d battles. Cleared the whole gauntlet: %.1f%% (95%%: %.1f to %.1f). Battles won: %.1f%% (%.1f to %.1f). Average battle score %.1f, HP lost per battle %.1f%%, nodes cleared %.1f.\n" % [
			r.runs, r.battles, 100.0 * r.clear_rate, 100.0 * ci.x, 100.0 * ci.y, 100.0 * r.win_rate, 100.0 * wci.x, 100.0 * wci.y,
			100.0 * r.mean_score, 100.0 * r.mean_loss, r.nodes_mean]
	for group in [["Strategy", r.strategies], ["Deck choices", r.policies]]:
		if group[1].size() > 1 or group[0] == "Strategy":
			var parts := []
			for s in group[1]:
				parts.append("%s: %d runs, clear %.0f%% (%.0f-%.0f), score %.1f" % [s.name, s.runs, 100.0 * s.clear_rate, 100.0 * s.clear_ci.x, 100.0 * s.clear_ci.y, 100.0 * s.score])
			t += "%s: %s\n" % [group[0], "  |  ".join(parts)]
	if r.regression_ok:
		t += "[color=#7fd67f]Best: %s[/color]   [color=#e08080]Worst: %s[/color]   (battles of a run are alike: ICC %.2f, errors widened x%.2f)" % [
				", ".join(r.best), ", ".join(r.worst), r.icc, sqrt(r.deff)]
	else:
		t += "Not enough battles yet for the regression (the ranking needs a few hundred)."
	summary_l.text = t
	var rows: Array = r.dominoes.duplicate()
	var text_key: bool = sort_key in ["title", "rarity", "verdict"]
	var missing = "" if text_key else (-INF if sort_down else INF)
	rows.sort_custom(func(a, b):
		var x = a.get(sort_key, missing)
		var y = b.get(sort_key, missing)
		return x > y if sort_down else x < y)
	tree.clear()
	var root := tree.create_item()
	for row in rows:
		var item := tree.create_item(root)
		for i in COLUMNS.size():
			var key: String = COLUMNS[i][2]
			var v = row.get(key, "")
			var digits := 2 if key in ["pick_lift", "q"] else 1
			if key in ["offered", "picked", "shop_bought", "n1"]:
				v = int(v)
			elif key == "play_rate":
				v = 100.0 * float(v)
				digits = 0
			item.set_text(i, _fmt(v, digits))
			if i > 0:
				item.set_text_alignment(i, HORIZONTAL_ALIGNMENT_RIGHT)
		var verdict := str(row.verdict)
		var col := Color(0.75, 0.75, 0.78)
		if verdict.begins_with("GOOD") or verdict == "good?":
			col = Color(0.5, 0.85, 0.5)
		elif verdict.begins_with("BAD") or verdict == "bad?":
			col = Color(0.9, 0.5, 0.5)
		item.set_custom_color(COLUMNS.size() - 1, col)
		item.set_custom_color(0, col)


func _export() -> void:
	if runner == null or runner.stats == null:
		return
	var rep: Dictionary = runner.stats.report()
	var a := FileAccess.open("user://sim_dominoes.csv", FileAccess.WRITE)
	var b := FileAccess.open("user://sim_battles.csv", FileAccess.WRITE)
	if a == null or b == null:
		export_l.text = "Could not write the files."
		return
	a.store_string(runner.stats.domino_csv(rep))
	b.store_string(runner.stats.battles_csv())
	a.close()
	b.close()
	export_l.text = "Written: %s (and sim_battles.csv)" % ProjectSettings.globalize_path("user://sim_dominoes.csv")
