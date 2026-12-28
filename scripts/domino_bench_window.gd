extends Control
## The window of the domino creator's "Sim" button: runs domino_bench.gd and shows the result next to the earlier ones.
## The creator adds it to its own holder and calls show_for().

const DominoBench = preload("res://scripts/domino_bench.gd")
const DominoValue = preload("res://scripts/domino_value.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")

const SHOWN := 8                 # earlier runs of this domino, and other dominoes, in the tables

var bench = null
var title_l: Label
var size_o: OptionButton
var fresh_c: CheckBox
var run_b: Button
var stop_b: Button
var status_l: Label
var result_l: RichTextLabel
var _row := {}
var _level := 1


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tint := ColorRect.new()
	tint.color = Color(0.0, 0.0, 0.0, 0.6)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tint)
	var frame := MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 20)
	add_child(frame)
	var panel := PanelContainer.new()
	frame.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	title_l = Label.new()
	title_l.theme_type_variation = &"HeadingText"
	title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_l.clip_text = true
	head.add_child(title_l)
	head.add_child(_button("Back", func(): visible = false))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	box.add_child(bar)
	size_o = OptionButton.new()
	for label in DominoBench.SIZES:
		size_o.add_item(label)
	bar.add_child(size_o)
	run_b = _button("Run sim", run)
	bar.add_child(run_b)
	stop_b = _button("Stop", func(): bench.stop())
	stop_b.disabled = true
	bar.add_child(stop_b)
	fresh_c = CheckBox.new()
	fresh_c.text = "New baseline"
	fresh_c.tooltip_text = "Play the runs without the domino again (needed after changing the game's code)"
	bar.add_child(fresh_c)
	status_l = Label.new()
	status_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_l.visible = false
	box.add_child(status_l)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	ScrollPager.attach(scroll)
	result_l = RichTextLabel.new()
	result_l.bbcode_enabled = true
	result_l.fit_content = true
	result_l.scroll_active = false
	result_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(result_l)
	bench = DominoBench.new()
	add_child(bench)
	bench.finished.connect(_done)


## row: the readable row of the whole domino, level: the one shown in the form.
func show_for(row: Dictionary, level: int) -> void:
	visible = true
	if not bench.running:
		_row = row.duplicate(true)
		_level = level
		_say("")
	title_l.text = "Sim: %s%s" % [_row.get("name", ""), _level_mark(_level)]
	_fill()


func run() -> void:
	if bench.running:
		return
	run_b.disabled = true
	stop_b.disabled = false
	_say("Starting...")
	bench.start(_row, _level, DominoBench.SIZES[size_o.get_item_text(size_o.selected)], DominoBench.default_workers(),
			fresh_c.button_pressed)
	fresh_c.button_pressed = false


func _done(entry: Dictionary) -> void:
	run_b.disabled = false
	stop_b.disabled = true
	_say("Stopped, nothing was added to the history." if entry.is_empty() else "")
	_fill()


func _process(_delta: float) -> void:
	if bench.running:
		_say(bench.status())


func _say(text: String) -> void:
	status_l.text = text
	status_l.visible = text != ""


static func _level_mark(lv: int) -> String:
	return " (downgrade)" if lv == 0 else "+".repeat(maxi(0, lv - 1))


## "damage p+2, shield 3": the effects of one level of a row, to tell versions apart.
static func summary(row: Dictionary, level: int) -> String:
	var effects: Array = row.get("levels", {}).get(str(level), {}).get("effects", row.get("effects", []))
	var parts := PackedStringArray()
	for e in effects:
		var amount: String = DominoValue.format(e)
		parts.append(str(e.get("type", "?")) + ("" if amount == "" else " " + amount))
	return ", ".join(parts)


static func _signed(v: float) -> String:
	return "%+.2f" % v


## In words: does the domino help the run?
static func verdict(e: Dictionary) -> String:
	var ci := float(e.ci)
	if ci < 0.0:
		return "too few runs to tell"
	if float(e.score) > ci:
		return "[color=#80e080]helps[/color]"
	if float(e.score) < -ci:
		return "[color=#ff8080]hurts[/color]"
	return "[color=#ffd060]cannot tell from no change[/color]"


func _table(entries: Array, first: String, cell: Callable, current: String) -> String:
	var out := "[table=6]"
	for h in [first, "score", "+-", "cleared", "played", "effects"]:
		out += "[cell][b]%s[/b]   [/cell]" % h
	for e in entries:
		var old := "" if str(e.version) == current else " *"
		for c in [str(cell.call(e)) + old, _signed(float(e.score)), "?" if float(e.ci) < 0.0 else "%.2f" % float(e.ci),
				"%+d%%" % roundi(float(e.cleared) * 100.0), "%d%%" % roundi(float(e.play_rate) * 100.0),
				summary(e.row, int(e.level))]:
			out += "[cell]%s   [/cell]" % c
	return out + "[/table]"


func _fill() -> void:
	var history: Array = bench.read().history.filter(func(e): return str(e.get("bench", "")) == DominoBench.ID)
	history.reverse()          # newest first
	var name_ := str(_row.get("name", ""))
	var mine: Array = history.filter(func(e): return e.name == name_ and int(e.level) == _level)
	var current: String = DominoBench.SimStats.data_version() if not bench.running else ""
	var out := ""
	if not mine.is_empty():
		var e: Dictionary = mine[0]
		out += "Last run (%s): battle score %s +- %s, so it %s.\n" % [e.time, _signed(float(e.score)),
				"?" if float(e.ci) < 0.0 else "%.2f" % float(e.ci), verdict(e)]
		out += "Runs cleared %+d%%. Played %d%% of the times it was drawn.\n" % [roundi(float(e.cleared) * 100.0),
				roundi(float(e.play_rate) * 100.0)]
		if float(e.play_rate) < 0.25:
			out += "[color=#ffd060]The computer rarely plays it: the result says more about the AI than the domino.[/color]\n"
		if float(e.base_cleared) > 0.9:
			out += "[color=#ffd060]Almost every run is cleared without it, so there is little to gain.[/color]\n"
		if mine.size() > 1:
			var before: Dictionary = mine[1]
			var d := DominoBench.between(e, before)
			if not d.is_empty():
				var sure := float(d.ci) >= 0.0 and absf(float(d.change)) > float(d.ci)
				out += "Against the run before (same seeds): %s +- %s, %s.\n" % [_signed(float(d.change)),
						"?" if float(d.ci) < 0.0 else "%.2f" % float(d.ci),
						("stronger" if float(d.change) > 0.0 else "weaker") if sure else "no clear difference"]
				if str(e.version) != str(before.version):
					out += "[color=#ffd060]The domino data changed in between, so not all of that is this domino.[/color]\n"
		out += "\n[b]Runs of this domino[/b]\n" + _table(mine.slice(0, SHOWN), "when", func(x): return "%s, %d runs" % [x.time, int(x.runs)], current)
	else:
		out += "No run of this domino at this level yet. Press Run sim.\n"
	var others := []
	var seen := {name_: true}
	for e in history:          # the newest run of every other domino of the same rarity and class
		if not seen.has(e.name) and e.rarity == _row.get("rarity", "") \
				and e.character == DominoBench.character_for(_row.get("categories", [])):
			seen[e.name] = true
			others.append(e)
	others.sort_custom(func(a, b): return float(a.score) > float(b.score))
	if not others.is_empty():
		out += "\n\n[b]Other %s dominoes you have tested[/b]\n" % _row.get("rarity", "")
		out += _table(others.slice(0, SHOWN), "domino", func(x): return str(x.name) + _level_mark(int(x.level)), current)
	else:
		out += "\n\nSim a few dominoes of the same rarity (load one, press Sim, Run) to have something to compare with."
	out += "\n\nScore: change in battle score over 3 battles with %d copies in the starting stack, against the same seeds without it. " \
			% DominoBench.COPIES + "+- is the 95% range. * = the domino data changed since that run."
	result_l.text = out


func _button(text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.x = 78
	b.pressed.connect(fn)
	return b
