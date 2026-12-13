extends PanelContainer
## The hint window: the best way to play this turn, four ways (scripts/solver/solver.gd). The solver works a little every
## frame while the window is open. First the answers for this turn alone appear, then they are refined by looking ahead.

signal closed
signal show_pressed(steps: Array)

const Solver = preload("res://scripts/solver/solver.gd")

const FRAME_MS := 25
const HEADINGS := {
	"balanced": "Balanced: hurt, stay safe, set up",
	"attack": "Attack: most damage now",
	"defend": "Defence: lose the least",
	"tempo": "Tempo: most energy and dominoes",
}

var solver = null
var status_l: Label
var cards := {}        # mode -> {text: Label, show: Button, steps: Array}
var _shown_quick := false


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(920, 524)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := Label.new()
	title.text = "HINT"
	title.theme_type_variation = &"HeadingText"
	header.add_child(title)
	status_l = Label.new()
	status_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(status_l)
	var close_b := Button.new()
	close_b.text = "Close"
	close_b.custom_minimum_size = Vector2(90, 30)
	close_b.pressed.connect(close)
	header.add_child(close_b)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(grid)
	for mode in Solver.MODES:
		grid.add_child(_card(mode))


func _card(mode: String) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(446, 232)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var head := Label.new()
	head.text = HEADINGS[mode]
	head.theme_type_variation = &"HeadingText"
	box.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var text := Label.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(text)
	var show_b := Button.new()
	show_b.text = "Show on board"
	show_b.pressed.connect(func():
		var steps: Array = cards[mode].steps
		close()
		show_pressed.emit(steps))
	box.add_child(show_b)
	cards[mode] = {"text": text, "show": show_b, "steps": []}
	return panel


func open(game) -> void:
	for mode in cards:
		cards[mode].text.text = "..."
		cards[mode].show.disabled = true
		cards[mode].steps = []
	_shown_quick = false
	solver = Solver.new()
	solver.begin(game)
	status_l.text = solver.progress
	visible = true


func close() -> void:
	solver = null
	visible = false
	closed.emit()


func _process(_delta: float) -> void:
	if not visible or solver == null or solver.done:
		return
	if solver.step(FRAME_MS):
		status_l.text = "Done"
		_fill(solver.results(), false)
		return
	status_l.text = solver.progress
	if not _shown_quick and solver.searched():
		_shown_quick = true
		_fill(solver.results(), true)


func _fill(results: Dictionary, quick: bool) -> void:
	for mode in cards:
		var plan = results.get(mode)
		if plan == null:
			continue
		cards[mode].steps = plan.steps
		cards[mode].show.disabled = plan.steps.is_empty()
		cards[mode].text.text = describe(plan, quick)


## "12" or "9-15 (usually 12)" when other draws or rolls change it.
static func _number(m: Dictionary, key: String) -> String:
	if m.has(key + "_lo") and m[key + "_lo"] != m[key + "_hi"]:
		return "%d-%d (usually %d)" % [m[key + "_lo"], m[key + "_hi"], m[key]]
	return str(m[key])


static func describe(plan: Dictionary, quick: bool = false) -> String:
	var m: Dictionary = plan.m
	var lines := PackedStringArray()
	lines.append("Deal %s damage.  Take %s HP." % [_number(m, "dealt"), _number(m, "taken")])
	if m.dead:
		lines.append("WARNING: you can be defeated.")
	elif m.won:
		lines.append("Wins the battle!")
	if m.lives > 0:
		lines.append("Costs %d li%s." % [m.lives, "fe" if m.lives == 1 else "ves"])
	lines.append("Energy %d, dominoes %d, blocked %d, shield left %d%s." % [m.spent, m.played, m.blocked, m.shield,
			", healed %d" % m.healed if m.healed > 0 else ""])
	if plan.has("next_dealt") and not m.won:
		lines.append("Next turn (guess): deal %d, take %d." % [plan.next_dealt, plan.next_taken])
	for i in plan.steps.size():
		var s: Dictionary = plan.steps[i]
		var choose := ""
		if not s.choices.is_empty():
			choose = ", choose %s" % ", ".join(s.choices)
		lines.append("%d. %s %s (cost %d)%s" % [i + 1, s.name, s.pips, s.cost, choose])
	if plan.steps.is_empty():
		lines.append("Play nothing, just end the turn.")
	elif not m.won:
		lines.append("Then end the turn.")
	if m.random:
		lines.append("Has random parts: draws or rolls can change this. Ask again after them.")
	if quick:
		lines.append("(This turn only so far, still looking ahead.)")
	return "\n".join(lines)
