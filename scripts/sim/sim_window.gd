extends PanelContainer
## The simulator. Three tabs and a bar at the bottom:
##   Gauntlet   the 10 nodes (battle / shop / event) that are played in order, and when to stop.
##   Player     how the simulated player plays and chooses (strategy, deck choices, thinking, starting stack, threads).
##   Report     the table of dominoes. Three sources: the last run, one saved CSV file, or all saved CSV files added up.
##   Bottom bar Start / Stop and what is going on. Stop (or the cycle limit) saves the report to user://sim/ with the date and time.
## The report compares what it shows with the newest other saved file and with all the other saved files added up, so you can see
## whether a batch of cycles is far from the norm.
## Point at a domino name to see its card. The settings of the tabs are remembered (user://sim_settings.cfg).
## (sim_stats.gd explains the statistics; the Method button of the report says it short.)

signal closed

const SimJournal = preload("res://scripts/sim/sim_journal.gd")
const SimRunner = preload("res://scripts/sim/sim_runner.gd")
const SimRemoval = preload("res://scripts/sim/sim_removal.gd")
const SimScenarios = preload("res://scripts/sim/sim_scenarios.gd")
const SimAddOne = preload("res://scripts/sim/sim_addone.gd")
const SimTrain = preload("res://scripts/sim/sim_train.gd")
const SimBot = preload("res://scripts/sim/sim_bot.gd")
const Characters = preload("res://scripts/characters.gd")
const SimStats = preload("res://scripts/sim/sim_stats.gd")
const SimFiles = preload("res://scripts/sim/sim_files.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")
const SimTree = preload("res://scripts/sim/sim_tree.gd")
const Game = preload("res://scripts/game.gd")
const InfoScene = preload("res://scenes/domino_info.tscn")

const SETTINGS := "user://sim_settings.cfg"
const PRESETS := {
	"Standard": ["battle", "battle", "shop", "battle", "event", "battle", "battle", "shop", "battle", "battle"],
	"All battles": ["battle", "battle", "battle", "battle", "battle", "battle", "battle", "battle", "battle", "battle"],
	"Battles and shops": ["battle", "battle", "shop", "battle", "battle", "shop", "battle", "battle", "shop", "battle"],
}
const KINDS := ["battle", "shop", "event"]
const RARITIES := [["All rarities", ""], ["Common", "c"], ["Uncommon", "u"], ["Rare", "r"], ["Legendary", "l"]]
const STRATEGY_NAMES := ["adaptive", "balanced", "aggressive", "conservative", "tempo", "rotate", "trained"]
const POLICY_NAMES := ["explore", "greedy", "mixed"]
const EFFORT_NAMES := ["fast", "normal", "deep"]
const HORIZONS := [1, 3, 5]
const REMOVAL_CYCLES := 20      # attempts of the removal test when no cycle limit is set
## Every column the table can show: [title, width, key of the row, text in the Columns menu]. The name is always shown; at most MAX_COLUMNS of
## these at a time (too many and the table is crammed). The compare columns exist only when there is something to compare with.
const ALL_COLUMNS := [
	["Battles", 84, "n1", "Battles (with it in the deck)"],
	["Win%", 76, "win_with", "Win% (battles with it in the deck)"],
	["GIH%", 76, "gih_win", "GIH% (win rate when drawn)"],
	["IWD", 70, "iwd", "IWD (improvement when drawn)"],
	["Score", 76, "d_score", "Score (effect with / without)"],
	["Win", 70, "d_win", "Win (effect with / without)"],
	["Adj.", 76, "beta", "Adj. (effect, other dominoes held equal)"],
	["+-", 66, "beta_se", "+- (error of Adj.)"],
	["q", 64, "q", "q (chance it is luck)"],
	["Verdict", 84, "verdict", "Verdict"],
	["Lift", 62, "pick_lift", "Lift (taken vs expected)"],
	["Taken", 76, "taken", "Taken (taken/offered)"],
	["Shop", 76, "shop", "Shop (bought/afforded)"],
	["Play%", 72, "play_rate", "Play% (played per draw)"],
	["Dmg", 66, "dmg_play", "Dmg (per play)"],
	["DS/E", 70, "per_energy", "DS/E (damage + shield per energy, as played)"],
	["xRarity", 80, "vs_rarity", "xRarity (DS/E against the typical of its rarity)"],
	["Win/last", 84, "c_last_win", "Win vs newest other file"],
	["Adj/last", 84, "c_last_beta", "Adj. vs newest other file"],
	["Win/all", 84, "c_total_win", "Win vs all other files"],
	["Adj/all", 84, "c_total_beta", "Adj. vs all other files"]]
const MAX_COLUMNS := 6
## The ones worth looking at first: how much data, the plain win rate, the effect, the ranking number, whether it is luck, and the call.
const DEFAULT_COLUMNS := ["n1", "win_with", "d_score", "beta", "q", "verdict"]
const NAME_COLUMN := ["Domino", 190, "title"]
const METHOD := "[font_size=11]Click a column title to sort; point at a name for its card. [b]Win%[/b]: win rate of the battles with the domino in the deck. [b]GIH%[/b]: win rate of those in which it was drawn. [b]IWD[/b]: GIH% minus the win rate of the battles that had it in the deck but never drew it (improvement when drawn; it leans a little on long battles drawing more). [b]Score[/b] / [b]Win[/b]: change of the battle score / win rate in points of 100, battles with it against without, compared within the same battle number (stratified). [b]Adj.[/b]: effect of one more copy with every other domino held equal (ridge regression, the ranking). [b]+-[/b]: standard error, widened because battles of one run share a deck. [b]q[/b]: Benjamini-Hochberg false discovery rate. [b]DS/E[/b]: damage dealt and shield gained per energy while it was played (not Poison, buffs, draws or heals). [b]xRarity[/b]: DS/E divided by the typical domino of its rarity (2.0 = twice as much). [b]Lift[/b]: taken / taken if all offered were equal. [b]Win/last, Adj/last[/b]: this table minus the newest other saved one; [b]/all[/b]: minus all the other saved ones added up. A + or - after a name is an upgrade level (- is downgraded). GOOD / BAD: q below 0.10 and both estimators agree.[/font_size]"

var runner: Node = null
var tabs: TabContainer
var kind_buttons: Array = []
var strategy_b: OptionButton
var policy_b: OptionButton
var effort_b: OptionButton
var class_b: OptionButton
var extra_s: SpinBox
var intro_c: CheckBox
var horizon_b: OptionButton
var removal_c: CheckBox
var removal = null
var addone = null
var train_hours_s: SpinBox
var train_b: Button
var train_l: Label
var train_dir := SimTrain.DIR       # the swordmaster's; other classes have a folder in it
var _train_run_dir := ""           # where the training that was started last writes
var _train_pid := -1
var _train_timer: Timer
var rarity_b: OptionButton
var names_edit: LineEdit
var seeds_s: SpinBox
var level_b: OptionButton
var copies_s: SpinBox
var addone_start_b: Button
var addone_resume_b: Button
var addone_l: Label
var scenarios_c: CheckBox
var addone_tree: Tree
var addone_dir := SimAddOne.DIR
var _stopped := false
var autosave_c: CheckBox
var cycles_s: SpinBox
var seed_mode_b: OptionButton
var seed_edit: LineEdit
var columns_b: MenuButton
var delete_dialog: ConfirmationDialog
var shown_keys: Array = DEFAULT_COLUMNS.duplicate()   # the columns that are shown (in the order of ALL_COLUMNS)
var _delete_path := ""
var workers_s: SpinBox
var status_l: Label
var start_b: Button
var stop_b: Button
var source_l: Label
var summary_l: RichTextLabel
var tree: Tree
var files_box: VBoxContainer
var files_list: ItemList
var file_dialog: FileDialog
var export_l: Label
var rows: Array = []              # the table that is shown (row dictionaries, see SimStats._domino_row)
var meta: Dictionary = {}         # {title, runs, battles, cleared, files, has_last, has_total} of the table that is shown
var report: Dictionary = {}       # the report of the last run (when that is what is shown, else {})
var shown_path := ""              # the saved file that is shown ("" when it is not one)
var saved_path := ""              # where the last run was saved
var best_path := ""               # where the best run of the last simulation was saved
var resume_b: Button              # carry on the newest unfinished simulation
var runs_dialog: FileDialog       # choose a saved run to watch
var journal_dir := SimJournal.DIR
var sort_key := "beta"
var sort_down := true
var _files: Array = []
var _timer: Timer
var _game = null
var _card_game = null
var _ids := {}


func _ready() -> void:
	visible = false
	custom_minimum_size = Vector2(860, 470)
	theme_type_variation = &"WindowPanel"
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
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
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(tabs)
	_build_gauntlet()
	_build_player()
	_build_report()
	_build_addone()
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	box.add_child(bar)
	status_l = Label.new()
	status_l.text = "Idle."
	status_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_l.clip_text = true
	bar.add_child(status_l)
	stop_b = Button.new()
	stop_b.text = "Stop and save"
	stop_b.disabled = true
	stop_b.pressed.connect(_stop)
	bar.add_child(stop_b)
	resume_b = Button.new()
	resume_b.text = "Resume"
	resume_b.visible = false
	resume_b.pressed.connect(_resume)
	bar.add_child(resume_b)
	start_b = Button.new()
	start_b.text = "Start simulation"
	start_b.custom_minimum_size = Vector2(160, 32)
	start_b.pressed.connect(_start)
	start_b.tooltip_text = "Plays the gauntlet of the Gauntlet tab over and over and reports how it went (Report tab). Not the Add one test."
	bar.add_child(start_b)
	_timer = Timer.new()
	_timer.wait_time = 0.5
	_timer.timeout.connect(_tick)
	add_child(_timer)
	_load_settings()


# ---- the tabs -------------------------------------------------------------------------------------------------------------

func _tab(name: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.name = name
	page.add_theme_constant_override("separation", 10)
	tabs.add_child(page)
	return page


func _note(parent: Control, text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(300, 0)
	parent.add_child(l)
	return l


func _option(items: Array, tip: String) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.tooltip_text = tip
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return o


func _build_gauntlet() -> void:
	var page := _tab("Gauntlet")
	_note(page, "The player plays these 10 nodes in order, then starts again with a new seed.")
	var presets := HBoxContainer.new()
	page.add_child(presets)
	var pl := Label.new()
	pl.text = "Presets:"
	presets.add_child(pl)
	for name in PRESETS:
		var b := Button.new()
		b.text = name
		b.pressed.connect(_apply_preset.bind(name))
		presets.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	page.add_child(grid)
	for i in 10:
		var o := OptionButton.new()
		for it in ["Battle", "Shop", "Event"]:
			o.add_item(it)
		o.tooltip_text = "Node %d" % (i + 1)
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kind_buttons.append(o)
		grid.add_child(o)
	_apply_preset("Standard")
	intro_c = CheckBox.new()
	intro_c.text = "Start every run like the game does (the boon and 3 starting rewards)"
	intro_c.button_pressed = true
	page.add_child(intro_c)
	var cyc := HBoxContainer.new()
	page.add_child(cyc)
	var cl := Label.new()
	cl.text = "Stop by itself after this many cycles (0 = only when stopped):"
	cyc.add_child(cl)
	cycles_s = SpinBox.new()
	cycles_s.max_value = 1000000
	cycles_s.step = 1
	cyc.add_child(cycles_s)
	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 8)
	page.add_child(seed_row)
	var sl := Label.new()
	sl.text = "Seed:"
	seed_row.add_child(sl)
	seed_mode_b = _option(["A new seed every cycle", "One fixed seed (the same world every cycle)"],
			"A fixed seed: the same enemies, shops and rewards on offer in every cycle, played with different decisions each time. The best run is kept and saved, so it can be played again exactly.")
	seed_mode_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_mode_b)
	seed_edit = LineEdit.new()
	seed_edit.placeholder_text = "number or any text"
	seed_edit.custom_minimum_size = Vector2(170, 0)
	seed_row.add_child(seed_edit)
	var roll := Button.new()
	roll.text = "Random"
	roll.pressed.connect(func(): seed_edit.text = str(100000000 + randi() % 900000000))
	seed_row.add_child(roll)
	removal_c = CheckBox.new()
	removal_c.text = "Then take out one domino at a time (very slow)"
	removal_c.tooltip_text = "After the run, the runs that had a domino are played again without it, one domino at a time. New seeds: every domino seen. Fixed seed: the dominoes of the best run. Uses explore deck choices, and %d runs when the cycle limit is 0." % REMOVAL_CYCLES
	page.add_child(removal_c)
	var play_b := Button.new()
	play_b.text = "Play it yourself against the AI"
	play_b.tooltip_text = "You play this gauntlet. After each turn you see what the AI would have played, and both are scored."
	play_b.pressed.connect(_play_yourself)
	page.add_child(play_b)


func _build_player() -> void:
	var page := _tab("Player")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	page.add_child(grid)
	strategy_b = _option(STRATEGY_NAMES, "adaptive: switches by the situation. balanced / aggressive / conservative / tempo: one way of judging a turn. rotate: a different one every cycle, to compare them in the report. trained: the numbers found by 'Train AI' below (use with look ahead 1).")
	policy_b = _option(["explore (by chance: best for measuring)", "greedy (takes the best so far)", "mixed (half and half)"],
			"How it chooses dominoes, artifacts and events. explore: every offered domino is equally likely, which is what lets the statistics tell what a domino does. greedy: takes the best scored domino so far (checks the ranking). mixed: alternates.")
	effort_b = _option(EFFORT_NAMES, "How hard it thinks about a turn. Deeper plays better and slower.")
	effort_b.select(1)
	class_b = _option(Characters.LIST.keys().map(func(id): return Characters.hero(id).title),
			"Which class the simulator plays: its starting deck, weapon, dominoes and artifacts. Add-one tests and playing against the AI use it too.")
	class_b.item_selected.connect(func(_i): _sync_trained())
	extra_s = SpinBox.new()
	extra_s.min_value = 0
	extra_s.max_value = 48
	extra_s.value = 10
	extra_s.tooltip_text = "Random dominoes added to the starting stack (two of each starter). The starting rewards come on top. With 0, only rewards and shops add other dominoes."
	horizon_b = _option(["1 turn (fast)", "3 turns", "5 turns (very slow)"],
			"How far the player looks before it plays, like the tabs of the hint window. It does not see the real draw pile.")
	workers_s = SpinBox.new()
	workers_s.max_value = 8
	workers_s.value = SimRunner.default_threads()
	workers_s.tooltip_text = "How many games are played at once, each in its own background process (0: in small slices between frames, slow)."
	for pair in [["Class", class_b], ["Strategy", strategy_b], ["Deck choices", policy_b], ["Thinking", effort_b], ["Look ahead", horizon_b], ["Extra random dominoes", extra_s], ["Players at once", workers_s]]:
		var l := Label.new()
		l.text = pair[0]
		grid.add_child(l)
		grid.add_child(pair[1])
	var train := HBoxContainer.new()
	train.add_theme_constant_override("separation", 8)
	page.add_child(train)
	train_b = Button.new()
	train_b.text = "Train AI"
	train_b.tooltip_text = "The AI plays thousands of gauntlets and tunes what it values in a turn. Leave it overnight; stop whenever you like, it carries on next time. Then pick the strategy 'trained'. Uses the gauntlet, extra dominoes and thinking set here."
	train_b.pressed.connect(_toggle_training)
	train.add_child(train_b)
	train_hours_s = SpinBox.new()
	train_hours_s.min_value = 1
	train_hours_s.max_value = 72
	train_hours_s.value = 8
	train_hours_s.suffix = "hours"
	train_hours_s.custom_minimum_size = Vector2(140, 0)
	train.add_child(train_hours_s)
	train_l = Label.new()
	train_l.clip_text = true
	train_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train.add_child(train_l)
	_train_timer = Timer.new()
	_train_timer.wait_time = 2.0
	_train_timer.timeout.connect(_train_tick)
	add_child(_train_timer)
	autosave_c = CheckBox.new()
	autosave_c.text = "Save the report (dated) when the simulation ends"
	autosave_c.button_pressed = true
	page.add_child(autosave_c)
	_note(page, "Why explore and a random stack: the dominoes in a deck are then there by chance, so a difference in how battles go is the domino and not the taste of the player. Players at once: each is its own background program when the game runs from the editor; elsewhere set 0 if the simulator crashes.")


func _build_report() -> void:
	var page := _tab("Report")
	page.add_theme_constant_override("separation", 4)
	var src := HBoxContainer.new()
	src.add_theme_constant_override("separation", 6)
	page.add_child(src)
	for item in [["Last run", _show_last], ["Open CSV...", _open_files], ["Aggregate all CSVs", _show_aggregate]]:
		var b := Button.new()
		b.text = item[0]
		b.pressed.connect(item[1])
		src.add_child(b)
	source_l = Label.new()
	source_l.clip_text = true
	source_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	src.add_child(source_l)
	files_box = VBoxContainer.new()
	files_box.visible = false
	page.add_child(files_box)
	files_list = ItemList.new()
	files_list.custom_minimum_size = Vector2(0, 110)
	files_list.item_activated.connect(func(_i): _open_selected())
	files_box.add_child(files_list)
	var frow := HBoxContainer.new()
	files_box.add_child(frow)
	for item in [["Open", _open_selected], ["Browse...", _browse], ["Delete", _ask_delete], ["Cancel", func(): files_box.visible = false]]:
		var b := Button.new()
		b.text = item[0]
		b.pressed.connect(item[1])
		frow.add_child(b)
	summary_l = RichTextLabel.new()
	summary_l.bbcode_enabled = true
	summary_l.fit_content = true
	summary_l.scroll_active = false
	page.add_child(summary_l)
	tree = SimTree.new()
	tree.card_maker = card_for
	tree.column_titles_visible = true
	tree.hide_root = true
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size = Vector2(0, 170)
	tree.column_title_clicked.connect(_sort_by)
	page.add_child(tree)
	var method_l := RichTextLabel.new()
	method_l.bbcode_enabled = true
	method_l.fit_content = true
	method_l.scroll_active = false
	method_l.text = METHOD
	method_l.visible = false
	page.add_child(method_l)
	var row := HBoxContainer.new()
	page.add_child(row)
	columns_b = MenuButton.new()
	columns_b.flat = false
	columns_b.tooltip_text = "Which columns the table shows (at most %d). Choosing a seventh drops the one chosen first." % MAX_COLUMNS
	var pm := columns_b.get_popup()
	pm.hide_on_checkable_item_selection = false
	for c in ALL_COLUMNS:
		pm.add_check_item(c[3])
	pm.add_separator()
	pm.add_item("Reset to the default columns", 1000)
	pm.id_pressed.connect(_column_menu_pressed)
	row.add_child(columns_b)
	_sync_column_menu()
	var help := Button.new()
	help.text = "Method"
	help.toggle_mode = true
	help.toggled.connect(func(on): method_l.visible = on)
	row.add_child(help)
	var export_b := Button.new()
	export_b.text = "Save as CSV now"
	export_b.pressed.connect(_export)
	row.add_child(export_b)
	var best_b := Button.new()
	best_b.text = "Save best run"
	best_b.tooltip_text = "Saves every decision of the best run of the last simulation (nodes cleared first, then battle score) with its seed, to play again exactly."
	best_b.pressed.connect(_save_best)
	row.add_child(best_b)
	var watch_b := Button.new()
	watch_b.text = "Watch best run"
	watch_b.tooltip_text = "Plays the best run of the last simulation again on the battle screen."
	watch_b.pressed.connect(_watch_best)
	row.add_child(watch_b)
	var saved_b := Button.new()
	saved_b.text = "Watch saved..."
	saved_b.pressed.connect(_browse_runs)
	row.add_child(saved_b)
	runs_dialog = FileDialog.new()
	runs_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	runs_dialog.access = FileDialog.ACCESS_USERDATA
	runs_dialog.filters = PackedStringArray(["*.json ; Saved runs"])
	runs_dialog.file_selected.connect(_watch_path)
	add_child(runs_dialog)
	export_l = Label.new()
	export_l.clip_text = true
	export_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(export_l)
	delete_dialog = ConfirmationDialog.new()
	delete_dialog.title = "Delete report"
	delete_dialog.ok_button_text = "Delete"
	delete_dialog.confirmed.connect(_delete_confirmed)
	add_child(delete_dialog)
	file_dialog = FileDialog.new()
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = PackedStringArray(["*.csv ; Simulator tables"])
	file_dialog.file_selected.connect(_open_path)
	add_child(file_dialog)


func _build_addone() -> void:
	var page := _tab("Add one")
	page.add_theme_constant_override("separation", 6)
	_note(page, "Finds strong dominoes: the gauntlet is played on the same seeds without and with each domino added to the starting stack. Uses the nodes of the Gauntlet tab and the AI of the Player tab.")
	_note(page, "Start test (here): which of the chosen dominoes are strong? Results fill the table below.\nStart simulation (bottom right): how does the gauntlet go? Results are on the Report tab. It does not use the settings of this tab.")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	rarity_b = _option(RARITIES.map(func(r): return r[0]), "Which dominoes are tested when no names are typed.")
	row.add_child(rarity_b)
	names_edit = LineEdit.new()
	names_edit.placeholder_text = "or only these: Fireball, Quick Draw"
	names_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names_edit)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	page.add_child(row2)
	seeds_s = SpinBox.new()
	seeds_s.min_value = 5
	seeds_s.max_value = 5000
	seeds_s.value = 100
	seeds_s.tooltip_text = "Runs for each domino. More runs, smaller differences can be told. 4 times the runs halves the range."
	level_b = _option(["Not upgraded", "Upgraded (+)"], "Which level of the domino is added.")
	level_b.size_flags_horizontal = Control.SIZE_FILL
	copies_s = SpinBox.new()
	copies_s.min_value = 1
	copies_s.max_value = 4
	copies_s.tooltip_text = "How many copies are added. 2 makes a difference easier to see."
	for pair in [["Runs each", seeds_s], ["", level_b], ["Copies", copies_s]]:
		if pair[0] != "":
			var l := Label.new()
			l.text = pair[0]
			row2.add_child(l)
		row2.add_child(pair[1])
	addone_start_b = Button.new()
	addone_start_b.text = "Start test"
	addone_start_b.pressed.connect(_start_addone)
	addone_start_b.tooltip_text = "Tests each chosen domino, one after the other, by adding it to the starting stack."
	row2.add_child(addone_start_b)
	addone_resume_b = Button.new()
	addone_resume_b.text = "Resume"
	addone_resume_b.visible = false
	addone_resume_b.pressed.connect(_resume_addone)
	row2.add_child(addone_resume_b)
	scenarios_c = CheckBox.new()
	scenarios_c.text = "Mix %d scenarios (runs are shared out between them)" % SimScenarios.LIST.size()
	scenarios_c.button_pressed = true
	scenarios_c.tooltip_text = "\n".join(SimScenarios.LIST.map(func(s): return "%s: %s" % [s.id, s.name]))
	page.add_child(scenarios_c)
	addone_l = _note(page, "")
	addone_tree = SimTree.new()
	addone_tree.card_maker = card_for
	addone_tree.column_titles_visible = true
	addone_tree.hide_root = true
	addone_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	addone_tree.custom_minimum_size = Vector2(0, 150)
	var cols := [["Domino", 170], ["Rarity", 60], ["Change", 70], ["+-", 60], ["vs rarity", 80], ["q", 60], ["Play%", 60], ["Verdict", 170]]
	addone_tree.columns = cols.size()
	for i in cols.size():
		addone_tree.set_column_title(i, cols[i][0])
		addone_tree.set_column_expand(i, i == 0)
		addone_tree.set_column_custom_minimum_width(i, cols[i][1])
	page.add_child(addone_tree)


# ---- the add-one test -----------------------------------------------------------------------------------------------------

## True while something is being simulated.
func _busy() -> bool:
	return (runner != null and runner.running) or (removal != null and removal.running) or (addone != null and addone.running)


func _addone_dominoes() -> Array:
	var typed := SimAddOne.parse_names(names_edit.text)
	if not typed.unknown.is_empty():
		addone_l.text = "No domino called: %s" % ", ".join(typed.unknown)
		return []
	if not typed.titles.is_empty():
		return typed.titles
	return SimAddOne.candidates(Characters.categories(character_id()), RARITIES[rarity_b.selected][1])


## The class picked on the Player tab.
func character_id() -> String:
	return Characters.LIST.keys()[class_b.selected]


func _new_addone() -> void:
	if addone != null:
		addone.queue_free()
	addone = SimAddOne.new()
	add_child(addone)
	addone.save_dir = addone_dir
	addone.finished.connect(_addone_finished)


func _start_addone() -> void:
	if _busy():
		addone_l.text = "Something is already being simulated."
		return
	var names := _addone_dominoes()
	if names.is_empty():
		return
	var seq := _sequence()
	if not seq.has("battle"):
		seq[0] = "battle"
	_save_settings()
	_new_addone()
	var fixed := seed_mode_b.selected == 1 and not seed_edit.text.strip_edges().is_empty()
	addone.start({"seq": seq, "strategy": STRATEGY_NAMES[strategy_b.selected], "effort": EFFORT_NAMES[effort_b.selected], "character": character_id(),
			"horizon": HORIZONS[horizon_b.selected], "extra": int(extra_s.value), "intro": intro_c.button_pressed,
			"workers": int(workers_s.value), "max_cycles": int(seeds_s.value),
			"seed": _seed_value() if fixed else 100000 + randi() % 900000000,
			"scenarios": scenarios_c.button_pressed}, names, level_b.selected + 1, int(copies_s.value))
	_addone_running()


func _resume_addone() -> void:
	if _busy():
		return
	var state := SimAddOne.read_state(addone_dir)
	if state.is_empty():
		return
	_new_addone()
	addone.resume(state, int(workers_s.value))
	_addone_running()


func _addone_running() -> void:
	start_b.disabled = true
	addone_start_b.disabled = true
	resume_b.visible = false
	addone_resume_b.visible = false
	stop_b.disabled = false
	_fill_addone()
	_timer.start()
	_tick()


func _addone_finished() -> void:
	_timer.stop()
	start_b.disabled = false
	addone_start_b.disabled = false
	stop_b.disabled = true
	_fill_addone()
	status_l.text = "Add-one test: %d of %d dominoes.%s" % [addone.rows.size(), addone.titles.size(),
			(" Saved " + addone.path.get_file()) if not addone.rows.is_empty() and addone.path != "" else ""]
	_sync_resume()


func _fill_addone() -> void:
	addone_tree.clear()
	if addone == null:
		return
	addone_l.text = addone.summary() + ("\nChange: battle score of a run with the domino added. vs rarity: the same against the typical domino of its rarity." if not addone.base.is_empty() else "")
	var root := addone_tree.create_item()
	for r in addone.ranked():
		var item := addone_tree.create_item(root)
		var cells := [SimKey.label("%s|%d" % [r.title, addone.level]), str(r.rarity).to_upper(), "%+.2f" % r.score,
				"%.2f" % r.ci if float(r.ci) >= 0.0 else "", "%+.2f" % r.vs, "%.2f" % r.q if r.has("q") else "",
				("%d" % int(round(100.0 * float(r.play_rate)))) if float(r.drawn) > 0.0 else "", r.verdict]
		for i in cells.size():
			item.set_text(i, cells[i])
			if i > 1 and i < 7:
				item.set_text_alignment(i, HORIZONTAL_ALIGNMENT_RIGHT)
		if str(r.verdict).begins_with("OP") or str(r.verdict).begins_with("strong"):
			item.set_custom_color(7, Color(0.5, 0.85, 0.5))
		elif str(r.verdict).begins_with("WEAK") or str(r.verdict).begins_with("weak"):
			item.set_custom_color(7, Color(0.9, 0.5, 0.5))
		item.set_tooltip_text(0, "card:%s|%d" % [r.title, addone.level])


# ---- training the AI (its own processes, see sim_train.gd) -----------------------------------------------------------------

func training() -> bool:
	return _train_pid > 0 and OS.is_process_running(_train_pid)


func _toggle_training() -> void:
	if training():
		var f := FileAccess.open(_train_run_dir + "/" + SimTrain.STOP, FileAccess.WRITE)
		if f != null:
			f.store_string("stop")
		train_l.text = "Stopping ..."
		return
	_save_settings()
	_train_run_dir = SimTrain.dir_for(character_id(), train_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_train_run_dir))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_train_run_dir + "/" + SimTrain.STATUS))
	_train_pid = OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
			"-s", "tools/train_bot.gd", "--", "hours=%d" % int(train_hours_s.value), "dir=" + _train_run_dir, "class=" + character_id()])
	train_l.text = "Starting ..." if _train_pid > 0 else "Could not start the training."
	_train_tick()
	_train_timer.start()


func _train_tick() -> void:
	var status := _train_run_dir + "/" + SimTrain.STATUS
	if FileAccess.file_exists(status):
		var text := FileAccess.get_file_as_string(status)
		if text != "":
			train_l.text = text
			train_l.tooltip_text = text
	var on := training()
	train_b.text = "Stop training" if on else "Train AI"
	if not on:
		_train_timer.stop()


## What the Player tab says about the training of the class picked (while a training runs, it says how that goes).
func _sync_trained() -> void:
	if training():
		return
	var id := character_id()
	var title: String = Characters.hero(id).title
	var d := SimTrain.read_json(SimBot.weights_file(id))
	if d.is_empty():
		train_l.text = "%s: not trained yet ('trained' plays with starting guesses)." % title
	else:
		train_l.text = "%s: trained, generation %d, %+.2f against the normal AI." % [title, int(d.get("generation", 0)), float(d.get("margin", 0.0))]
	train_l.tooltip_text = train_l.text


# ---- settings -------------------------------------------------------------------------------------------------------------

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) != OK:
		return
	var seq: Array = cfg.get_value("sim", "seq", [])
	if seq.size() == 10:
		for i in 10:
			kind_buttons[i].select(maxi(0, KINDS.find(str(seq[i]))))
	strategy_b.select(clampi(int(cfg.get_value("sim", "strategy", 0)), 0, STRATEGY_NAMES.size() - 1))
	policy_b.select(clampi(int(cfg.get_value("sim", "policy", 0)), 0, POLICY_NAMES.size() - 1))
	effort_b.select(clampi(int(cfg.get_value("sim", "effort", 1)), 0, EFFORT_NAMES.size() - 1))
	extra_s.value = int(cfg.get_value("sim", "extra", 10))
	class_b.select(maxi(0, Characters.LIST.keys().find(str(cfg.get_value("sim", "character", Characters.DEFAULT)))))
	intro_c.button_pressed = bool(cfg.get_value("sim", "intro", true))
	scenarios_c.button_pressed = bool(cfg.get_value("sim", "scenarios", true))
	horizon_b.select(clampi(int(cfg.get_value("sim", "horizon", 0)), 0, HORIZONS.size() - 1))
	removal_c.button_pressed = bool(cfg.get_value("sim", "removal", false))
	autosave_c.button_pressed = bool(cfg.get_value("sim", "autosave", true))
	cycles_s.value = int(cfg.get_value("sim", "cycles", 0))
	seed_mode_b.select(clampi(int(cfg.get_value("sim", "seed_mode", 0)), 0, 1))
	seed_edit.text = str(cfg.get_value("sim", "seed_text", ""))
	var keys: Array = cfg.get_value("sim", "columns", DEFAULT_COLUMNS)
	var known := ALL_COLUMNS.map(func(c): return c[2])
	var ok := []
	for k in keys:
		if known.has(k) and not ok.has(k):
			ok.append(k)
	shown_keys = ok.slice(0, MAX_COLUMNS) if not ok.is_empty() else DEFAULT_COLUMNS.duplicate()
	_sync_column_menu()
	workers_s.value = clampi(int(cfg.get_value("sim", "workers", SimRunner.default_threads())), 0, 8)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sim", "seq", _sequence())
	cfg.set_value("sim", "strategy", strategy_b.selected)
	cfg.set_value("sim", "policy", policy_b.selected)
	cfg.set_value("sim", "effort", effort_b.selected)
	cfg.set_value("sim", "extra", int(extra_s.value))
	cfg.set_value("sim", "character", character_id())
	cfg.set_value("sim", "intro", intro_c.button_pressed)
	cfg.set_value("sim", "scenarios", scenarios_c.button_pressed)
	cfg.set_value("sim", "horizon", horizon_b.selected)
	cfg.set_value("sim", "removal", removal_c.button_pressed)
	cfg.set_value("sim", "autosave", autosave_c.button_pressed)
	cfg.set_value("sim", "cycles", int(cycles_s.value))
	cfg.set_value("sim", "seed_mode", seed_mode_b.selected)
	cfg.set_value("sim", "seed_text", seed_edit.text)
	cfg.set_value("sim", "columns", shown_keys)
	cfg.set_value("sim", "workers", int(workers_s.value))
	cfg.save(SETTINGS)


# ---- the flow -------------------------------------------------------------------------------------------------------------

func open(game = null) -> void:
	_game = game
	visible = true
	_sync_resume()
	_sync_trained()
	_tick()


func close() -> void:
	_stopped = true
	if runner != null and runner.running:
		runner.stop()
	if removal != null and removal.running:
		removal.stop()
	if addone != null and addone.running:
		addone.stop()
	_save_settings()
	visible = false
	closed.emit()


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
	if _busy():
		return
	_stopped = false
	var seq := _sequence()
	if not seq.has("battle"):
		seq[0] = "battle"
	var fixed := seed_mode_b.selected == 1
	if fixed and seed_edit.text.strip_edges().is_empty():
		seed_edit.text = str(100000000 + randi() % 900000000)
	_save_settings()
	if runner != null:
		runner.queue_free()
	SimJournal.prune(journal_dir)
	runner = SimRunner.new()
	add_child(runner)
	runner.finished.connect(_finished)
	saved_path = ""
	best_path = ""
	var removing := removal_c.button_pressed
	runner.start({"journal": SimJournal.new_path(SimFiles.stamp(), journal_dir), "horizon": HORIZONS[horizon_b.selected], "fixed_seed": fixed, "seq": seq, "strategy": STRATEGY_NAMES[strategy_b.selected], "policy": "explore" if removing else POLICY_NAMES[policy_b.selected],
			"effort": EFFORT_NAMES[effort_b.selected], "character": character_id(), "extra": int(extra_s.value), "intro": intro_c.button_pressed,
			"max_cycles": REMOVAL_CYCLES if removing and cycles_s.value == 0 else int(cycles_s.value), "workers": int(workers_s.value), "seed": _seed_value() if fixed else 100000 + randi() % 900000000})
	_running_now()


func _running_now() -> void:
	start_b.disabled = true
	resume_b.visible = false
	stop_b.disabled = false
	_timer.start()
	_tick()


## The newest journal of this version of the game that can be carried on: {path, done, config}, {} if there is none.
func _unfinished() -> Dictionary:
	var all := SimJournal.list(journal_dir)
	if all.is_empty():
		return {}
	var j := SimJournal.read(all[0])
	if j.is_empty() or j.results.is_empty() or j.version != SimStats.data_version():
		return {}
	var limit := int(j.config.get("max_cycles", 0))
	if limit > 0 and j.results.size() >= limit and FileAccess.file_exists(all[0] + ".report"):
		return {}
	return {"path": all[0], "done": j.results.size(), "config": j.config}


func _sync_resume() -> void:
	if _busy():
		resume_b.visible = false
		addone_resume_b.visible = false
		return
	var state := SimAddOne.read_state(addone_dir)
	addone_resume_b.visible = not state.is_empty()
	if not state.is_empty():
		addone_resume_b.text = "Resume (%d of %d)" % [state.rows.size(), state.titles.size()]
	var u := _unfinished()
	resume_b.visible = not u.is_empty()
	if resume_b.visible:
		resume_b.text = "Resume (%d done)" % u.done
		resume_b.tooltip_text = "Carries on the last simulation that was stopped or interrupted, with its own settings. Its %d finished runs are kept." % u.done


func _resume() -> void:
	if _busy():
		return
	var u := _unfinished()
	if u.is_empty():
		return
	_stopped = false
	if runner != null:
		runner.queue_free()
	runner = SimRunner.new()
	add_child(runner)
	runner.finished.connect(_finished)
	saved_path = ""
	best_path = ""
	var cfg: Dictionary = u.config.duplicate(true)
	cfg["journal"] = u.path
	cfg["workers"] = int(workers_s.value)
	status_l.text = "Reading %d finished runs ..." % u.done
	runner.start(cfg)
	_running_now()


## A resumed simulation saves one report with everything: the report of the earlier part goes, so it is not counted twice by
## "Aggregate all CSVs".
func _replace_report(journal: String) -> void:
	if journal == "" or saved_path == "":
		return
	var note := journal + ".report"
	if FileAccess.file_exists(note):
		var old := FileAccess.get_file_as_string(note)
		if old != saved_path and old != "":
			for p in [old, old.replace("sim_dominoes_", "sim_battles_")]:
				if FileAccess.file_exists(p):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var f := FileAccess.open(note, FileAccess.WRITE)
	if f != null:
		f.store_string(saved_path)


# ---- watching a run -------------------------------------------------------------------------------------------------------

signal watch_requested(saved: Dictionary)
signal versus_requested(cfg: Dictionary)


## Play this gauntlet yourself; the settings of the Player tab are the AI you are compared with.
func _play_yourself() -> void:
	if _busy():
		status_l.text = "Stop the simulation before playing."
		return
	var seq := _sequence()
	if not seq.has("battle"):
		seq[0] = "battle"
	_save_settings()
	var typed := seed_mode_b.selected == 1 and not seed_edit.text.strip_edges().is_empty()
	versus_requested.emit({"seq": seq, "intro": intro_c.button_pressed, "extra": int(extra_s.value),
			"seed": _seed_value() if typed else 100000 + randi() % 900000000, "effort": EFFORT_NAMES[effort_b.selected], "character": character_id(),
			"horizon": HORIZONS[horizon_b.selected], "strategy": STRATEGY_NAMES[strategy_b.selected]})


func _watch(saved: Dictionary) -> void:
	if _busy():
		export_l.text = "Stop the simulation before watching a run."
		return
	if saved.is_empty():
		export_l.text = "That run could not be read."
		return
	watch_requested.emit(saved)


func _watch_best() -> void:
	var best: Dictionary = runner.best if runner != null else {}
	if best.is_empty():            # not simulated in this session: the newest journal knows it
		var all := SimJournal.list(journal_dir)
		if not all.is_empty():
			for res in SimJournal.read(all[0]).get("results", []):
				var rank := SimRunner.run_rank(res)
				if best.is_empty() or rank > float(best.rank):
					best = {"rank": rank, "result": res}
	if best.is_empty():
		export_l.text = "No run to watch yet."
		return
	_watch(JSON.parse_string(JSON.stringify(SimFiles.run_to_dict(best.result))))      # the same as a saved file gives


func _browse_runs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SimFiles.RUN_DIR))
	runs_dialog.current_dir = SimFiles.RUN_DIR
	runs_dialog.popup_centered(Vector2i(640, 420))


func _watch_path(path: String) -> void:
	_watch(SimFiles.load_run(path))


## The seed typed in the box, read the way the title screen reads it: a number as it is, any other text turned into a number.
func _seed_value() -> int:
	var s := seed_edit.text.strip_edges()
	if s.is_valid_int():
		return absi(int(s))
	return absi(hash(s)) % 1000000000


func _stop() -> void:
	_stopped = true
	if addone != null and addone.running:
		addone.stop()
		stop_b.disabled = true
		status_l.text = "Stopping ..."
	if removal != null and removal.running:
		removal.stop()
		stop_b.disabled = true
		status_l.text = "Stopping ..."
	if runner != null and runner.running:
		runner.stop()
		stop_b.disabled = true
		status_l.text = "Stopping ..."


func _finished() -> void:
	_timer.stop()
	start_b.disabled = false
	stop_b.disabled = true
	if runner.stats.runs == 0:
		status_l.text = "Stopped before a cycle was finished."
		return
	var text: String = "Finished: %d cycles." % runner.cycles
	if autosave_c.button_pressed:
		saved_path = SimFiles.save(runner.stats, runner.stats.report())
		_replace_report(str(runner.config.get("journal", "")))
		text += " Saved " + (saved_path.get_file() if saved_path != "" else "- could not save the report")
		if seed_mode_b.selected == 1 and not runner.best.is_empty():
			best_path = SimFiles.save_run(runner.best.result)
			text += "; best run saved as " + best_path.get_file()
	status_l.text = text
	_show_last()
	_sync_resume()
	if not _stopped and removal_c.button_pressed:
		_start_removal()


func _start_removal() -> void:
	if removal != null:
		removal.queue_free()
	removal = SimRemoval.new()
	add_child(removal)
	removal.finished.connect(_removal_finished)
	start_b.disabled = true
	stop_b.disabled = false
	_timer.start()
	removal.save_dir = SimRemoval.DIR
	removal.start(runner)


func _removal_finished() -> void:
	_timer.stop()
	start_b.disabled = false
	stop_b.disabled = true
	var path: String = SimRemoval.save(removal, SimRemoval.DIR)
	status_l.text = "Removal test: %d of %d dominoes. %s" % [removal.rows.size(), removal.titles.size(),
			("Saved " + path.get_file()) if path != "" else "Could not save it."]
	var dialog := AcceptDialog.new()
	dialog.title = "Without each domino (most missed first)"
	var text := RichTextLabel.new()
	text.custom_minimum_size = Vector2(620, 360)
	text.text = removal.text()
	dialog.add_child(text)
	add_child(dialog)
	dialog.popup_centered()


func _tick() -> void:
	if addone != null and addone.running:
		var done: int = addone.runner.cycles if addone.runner != null else 0
		status_l.text = "Add-one test: %s, run %d of %d" % [("baseline" if addone.current == "" else "domino %d of %d (%s)" % [addone.rows.size() + 1, addone.titles.size(), addone.current]), done, int(seeds_s.value) if addone.base.is_empty() else int(addone.base.runs)]
		if addone_tree.get_root() == null or addone_tree.get_root().get_child_count() != addone.rows.size() or (not addone.base.is_empty() and addone_l.text == ""):
			_fill_addone()
		return
	if removal != null and removal.running:
		status_l.text = "Removal test: domino %d of %d (%s), run %d" % [removal.rows.size() + 1, removal.titles.size(), removal.current, removal.runner.cycles]
		return
	if runner == null or not runner.running:
		return
	var secs: float = maxf(1.0, runner.elapsed_msec / 1000.0)
	var limit := int(cycles_s.value)
	status_l.text = "Running: %d cycles completed%s - %.1f per minute, %d s" % [runner.cycles, (" of %d" % limit) if limit > 0 else "", runner.cycles * 60.0 / secs, int(secs)]


# ---- the report: three sources --------------------------------------------------------------------------------------------

func _go_report() -> void:
	tabs.current_tab = tabs.get_tab_idx_from_control(tabs.get_node("Report"))


func _show_last() -> void:
	_go_report()
	if runner == null or runner.stats == null or runner.stats.runs == 0:
		source_l.text = "No run yet in this session. Open a saved CSV."
		return
	report = runner.stats.report()
	shown_path = saved_path if not runner.running else ""
	_present(report.dominoes, {"title": "Last run", "runs": report.runs, "battles": report.battles, "cleared": report.cleared, "files": 1},
			shown_path, report)


func _open_files() -> void:
	_files = SimFiles.list()
	files_list.clear()
	for f in _files:
		files_list.add_item("%s     %s" % [f.name, Time.get_datetime_string_from_unix_time(int(f.time), true)])
	if _files.is_empty():
		files_list.add_item("No saved reports yet (a run saves one when it ends). Use Browse ...")
	files_box.visible = true


func _open_selected() -> void:
	var sel := files_list.get_selected_items()
	if sel.is_empty() or _files.is_empty():
		return
	_open_path(_files[sel[0]].path)


func _ask_delete() -> void:
	var sel := files_list.get_selected_items()
	if sel.is_empty() or _files.is_empty():
		return
	_delete_path = _files[sel[0]].path
	delete_dialog.dialog_text = "Delete %s and its battles file?\nThis cannot be undone." % _delete_path.get_file()
	delete_dialog.popup_centered()


func _delete_confirmed() -> void:
	if _delete_path == "":
		return
	var ok := SimFiles.delete(_delete_path)
	source_l.text = ("Deleted " + _delete_path.get_file()) if ok else ("Could not delete " + _delete_path.get_file())
	if shown_path == _delete_path:
		shown_path = ""
	_delete_path = ""
	_open_files()


func _browse() -> void:
	file_dialog.current_dir = ProjectSettings.globalize_path(SimFiles.DIR)
	file_dialog.popup_centered(Vector2i(700, 400))


func _open_path(path: String) -> void:
	var data := SimFiles.load_file(path)
	files_box.visible = false
	if data.rows.is_empty():
		source_l.text = "Could not read " + path.get_file()
		return
	data["title"] = path.get_file()
	report = {}
	shown_path = path
	_present(data.rows, data, path, {})


func _show_aggregate() -> void:
	var all := []
	for f in SimFiles.list():
		all.append(SimFiles.load_file(f.path))
	var sets := SimFiles.matching(all, SimStats.data_version())
	if sets.is_empty():
		source_l.text = "No saved reports of this version of the game to add up."
		return
	var data := SimFiles.aggregate(sets)
	data["title"] = "%d saved files added up (%d left out: other version or settings)" % [sets.size(), all.size() - sets.size()]
	report = {}
	shown_path = ""
	_present(data.rows, data, "", {}, false)


## Show a table. own_path: the saved file the rows come from (left out of the comparison). compare: false for the aggregate.
func _present(table: Array, info: Dictionary, own_path: String, rep: Dictionary, compare: bool = true) -> void:
	_go_report()
	rows = table
	meta = info
	for r in rows:
		r["taken"] = "%d/%d" % [int(r.get("picked", 0)), int(r.get("offered", 0))]
		r["shop"] = "%d/%d" % [int(r.get("shop_bought", 0)), int(r.get("shop_afforded", 0))]
	var others := []
	if compare:
		for f in SimFiles.list():
			if f.path != own_path:
				others.append(f)
	meta["has_last"] = not others.is_empty()
	meta["has_total"] = not others.is_empty()
	if not others.is_empty():
		SimFiles.add_compare(rows, SimFiles.load_file(others[0].path).rows, "last")
		var sets := []
		for f in others:
			sets.append(SimFiles.load_file(f.path))
		sets = SimFiles.matching(sets, SimStats.data_version())
		meta["has_total"] = not sets.is_empty()
		if not sets.is_empty():
			SimFiles.add_compare(rows, SimFiles.aggregate(sets).rows, "total")
	source_l.text = "%s%s" % [info.title, (" - compared with %s (totals: files of this version and settings only)" % others[0].name) if not others.is_empty() else " - nothing saved to compare with"]
	_fill(rep)


## True when a column can be shown for the table that is on screen (the compare columns need another file).
func _available(key: String) -> bool:
	if key.begins_with("c_last"):
		return bool(meta.get("has_last", false))
	if key.begins_with("c_total"):
		return bool(meta.get("has_total", false))
	return true


func _columns() -> Array:
	var cols := [NAME_COLUMN]
	for c in ALL_COLUMNS:
		if shown_keys.has(c[2]) and _available(c[2]):
			cols.append(c)
	return cols


## Put a column on or off. At most MAX_COLUMNS are shown: a seventh takes the place of the one that was put on first.
func _toggle_column(key: String) -> void:
	if shown_keys.has(key):
		if shown_keys.size() > 1:
			shown_keys.erase(key)
	else:
		shown_keys.append(key)
		while shown_keys.size() > MAX_COLUMNS:
			shown_keys.pop_front()
	_sync_column_menu()
	_fill(report)


func _reset_columns() -> void:
	shown_keys = DEFAULT_COLUMNS.duplicate()
	_sync_column_menu()
	_fill(report)


func _sync_column_menu() -> void:
	var pm := columns_b.get_popup()
	for i in ALL_COLUMNS.size():
		pm.set_item_checked(i, shown_keys.has(ALL_COLUMNS[i][2]))
		pm.set_item_disabled(i, not _available(ALL_COLUMNS[i][2]))
	columns_b.text = "Columns (%d/%d)" % [shown_keys.size(), MAX_COLUMNS]


func _column_menu_pressed(id: int) -> void:
	if id == 1000:
		_reset_columns()
	elif id >= 0 and id < ALL_COLUMNS.size():
		_toggle_column(ALL_COLUMNS[id][2])


func _sort_by(column: int, _button: int) -> void:
	var key: String = _columns()[column][2]
	if key == sort_key:
		sort_down = not sort_down
	else:
		sort_key = key
		sort_down = key != "title"
	_fill(report)


func _fmt(v, digits: int = 1) -> String:
	if v is float:
		return String.num(v, digits)
	return str(v)


func _fill(rep: Dictionary) -> void:
	var text := "[b]%d cycles[/b], %d battles." % [int(meta.runs), int(meta.battles)]
	if int(meta.runs) > 0:
		var ci := SimStats.wilson(float(meta.cleared), float(meta.runs))
		text += " Gauntlet cleared in %.1f%% of cycles (95%%: %.1f to %.1f)." % [100.0 * float(meta.cleared) / float(meta.runs), 100.0 * ci.x, 100.0 * ci.y]
	if not rep.is_empty() and rep.runs > 0:
		var wci: Vector2 = rep.win_ci
		text += " Battles won: %.1f%% (%.1f to %.1f). Average battle score %.1f, HP lost per battle %.1f%%, nodes cleared %.1f.\n" % [
				100.0 * rep.win_rate, 100.0 * wci.x, 100.0 * wci.y, 100.0 * rep.mean_score, 100.0 * rep.mean_loss, rep.nodes_mean]
		var parts := []
		for s in rep.strategies:
			parts.append("%s: %d runs, clear %.0f%% (%.0f-%.0f), score %.1f" % [s.name, s.runs, 100.0 * s.clear_rate, 100.0 * s.clear_ci.x, 100.0 * s.clear_ci.y, 100.0 * s.score])
		text += "Strategy: " + "  |  ".join(parts) + "\n"
	else:
		text += "\n"
	var ranked: Array = rows.filter(func(r): return float(r.get("n1", 0.0)) >= 30.0 and r.has("beta"))
	ranked.sort_custom(func(a, b): return float(a.beta) > float(b.beta))
	if ranked.size() >= 4:
		var best := ranked.slice(0, 5).map(func(r): return r.title)
		var tail := ranked.duplicate()
		tail.reverse()
		var worst := tail.slice(0, 5).map(func(r): return r.title)
		text += "[color=#7fd67f]Best: %s[/color]   [color=#e08080]Worst: %s[/color]" % [", ".join(best), ", ".join(worst)]
	else:
		text += "Not enough battles yet for a ranking (it needs a few hundred)."
	summary_l.text = text + _best_line()
	var cols := _columns()
	tree.clear()
	tree.columns = cols.size()
	for i in cols.size():
		tree.set_column_title(i, cols[i][0])
		tree.set_column_expand(i, i == 0)
		tree.set_column_custom_minimum_width(i, cols[i][1])
	var text_key: bool = sort_key in ["title", "verdict", "taken", "shop"]
	var missing = "" if text_key else (-INF if sort_down else INF)
	var sorted: Array = rows.duplicate()
	sorted.sort_custom(func(a, b):
		var x = a.get(sort_key, missing)
		var y = b.get(sort_key, missing)
		return x > y if sort_down else x < y)
	var root := tree.create_item()
	for row in sorted:
		var item := tree.create_item(root)
		var verdict := str(row.get("verdict", ""))
		var col := Color(0.75, 0.75, 0.78)
		if verdict == "GOOD" or verdict == "good?":
			col = Color(0.5, 0.85, 0.5)
		elif verdict == "BAD" or verdict == "bad?":
			col = Color(0.9, 0.5, 0.5)
		for i in cols.size():
			var key: String = cols[i][2]
			var v = row.get(key, "")
			var digits := 2 if key in ["pick_lift", "q"] else 1
			if key == "n1":
				v = int(v)
			elif key == "play_rate":
				v = 100.0 * float(v)
				digits = 0
			item.set_text(i, _fmt(v, digits))
			if i > 0:
				item.set_text_alignment(i, HORIZONTAL_ALIGNMENT_RIGHT)
			if key.begins_with("c_") and v is float:
				item.set_custom_color(i, Color(0.55, 0.85, 0.55) if v > 0.0 else Color(0.9, 0.55, 0.55))
			if key == "verdict":
				item.set_custom_color(i, col)
		item.set_tooltip_text(0, "card:" + str(row.get("key", "")))
		item.set_custom_color(0, col)


## The card of a domino key ("Slash|2"), for the tooltip of the table. Null when the kind is not known.
func card_for(key: String):
	var game = _game if _game != null else _card_game
	if game == null:
		_card_game = Game.new()
		game = _card_game
	if _ids.is_empty():
		for d in game.data:
			_ids[d.title] = d.id
	var t := SimKey.title(key)
	if not _ids.has(t):
		return null
	var d = game.make_domino(_ids[t])
	d.set_level(SimKey.level(key))
	var info = InfoScene.instantiate()
	info.links_open_popup = false
	info.ready.connect(func(): info.show_item(game, d), CONNECT_ONE_SHOT)
	return info


func _save_best() -> void:
	if runner == null or runner.best.is_empty():
		export_l.text = "No run to save yet."
		return
	best_path = SimFiles.save_run(runner.best.result)
	export_l.text = ("Saved " + ProjectSettings.globalize_path(best_path)) if best_path != "" else "Could not write the file."


func _best_line() -> String:
	if runner == null or runner.best.is_empty() or report.is_empty():
		return ""
	var r: Dictionary = runner.best.result
	var score := 0.0
	for b in r.battles:
		score += float(b.score)
	return "\n[b]Best run[/b] (seed %d): %s, %d of %d nodes cleared, battle score %.1f, %d plays.%s" % [int(r.seed),
			"cleared" if r.cleared else "not cleared", int(r.nodes_cleared), int(r.nodes), score, r.log.plays(),
			(" Saved: " + best_path.get_file()) if best_path != "" else ""]


func _export() -> void:
	if runner == null or runner.stats == null or runner.stats.runs == 0:
		export_l.text = "Nothing from a run to save."
		return
	var path := SimFiles.save(runner.stats, runner.stats.report())
	if path == "":
		export_l.text = "Could not write the files."
		return
	saved_path = path
	export_l.text = "Saved " + ProjectSettings.globalize_path(path)
