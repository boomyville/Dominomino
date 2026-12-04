extends SceneTree
## Tests for the battle log: the lines the game writes, the log window, and the save. Run:
##   godot --headless -s tests/test_battle_log.gd

const Game = preload("res://scripts/game.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const PowerCmd = preload("res://scripts/cmd/power_cmd.gd")
const CreatureCmd = preload("res://scripts/cmd/creature_cmd.gd")
const BattleLog = preload("res://scripts/battle_log.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const TEST_SAVE := "user://test_battle_log_save.dat"

var fails := 0
var checks := 0


## A UI that remembers the lines of the log it was told about.
class RecUI extends "res://scripts/null_ui.gd":
	var lines: Array = []
	var camera: Array = []

	func log_added(entry: Dictionary) -> void:
		lines.append(entry.text)

	func camera_event(kind: String) -> void:
		camera.append(kind)


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func last(g: Game) -> String:
	return g.battle_log.back().text


func has_line(g: Game, fragment: String) -> bool:
	for e in g.battle_log:
		if e.text.contains(fragment):
			return true
	return false


func _initialize() -> void:
	SaveGame.path = TEST_SAVE
	SaveGame.delete()
	test_lines()
	await test_window()
	await test_debug_end()
	test_save()
	test_clean()
	SaveGame.delete()
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)


func test_lines() -> void:
	var g := Game.new()
	var ui := RecUI.new()
	g.ui = ui
	g.new_game(-1, false)
	g.start_battle()
	expect(has_line(g, "Battle 1 begins: ") and has_line(g, "Turn 1: Player draws") and has_line(g, "plans to"), "a battle starts with who you fight, your draw and the enemy's plan")
	expect(ui.lines.size() == g.battle_log.size(), "the UI is told about every line (it shows the newest at the top)")
	var foe: String = g.foe.title
	g.foe.shield = 3
	var hp: int = g.foe.hp
	DamageCmd.deal(g, g.pl, g.foe, 5)
	expect(last(g) == "Player deals 5 damage to %s (3 blocked, 2 taken). %s has %d/%d HP." % [foe, foe, hp - 2, g.foe.max_hp], "damage says how much was blocked and taken, and the HP left: " + last(g))
	DamageCmd.deal(g, g.foe, g.pl, 4)
	expect(last(g).begins_with("%s deals 4 damage to Player (0 blocked, 4 taken). Player has " % foe), "the enemy's hits are logged too")
	PowerCmd.apply(g, g.foe, "fury", -2)
	expect(last(g) == "%s is afflicted with Impair 2 (now Impair 2)." % foe, "impair applied: " + last(g))
	PowerCmd.apply(g, g.pl, "fury", 3)
	expect(last(g) == "Player gains 3 Fury (now Fury 3).", "fury gained: " + last(g))
	DamageCmd.finish_attack(g, g.pl)
	expect(last(g) == "Player's Fury drops by 1 (now Fury 2).", "a status ticks down: " + last(g))
	DamageCmd.finish_attack(g, g.pl)
	DamageCmd.finish_attack(g, g.pl)
	expect(last(g) == "Player's Fury wears off.", "and wears off: " + last(g))
	PowerCmd.apply(g, g.pl, "power", 2)
	expect(last(g) == "Player gains 2 Power (now Power 2).", "power gained: " + last(g))
	CreatureCmd.gain_shield(g, g.pl, 6)
	expect(last(g) == "Player gains 6 shield (%d in total)." % g.pl.shield, "shield: " + last(g))
	g.pl.hp = 20
	CreatureCmd.heal(g, g.pl, 5)
	expect(last(g).begins_with("Player heals 5 HP. Player has 25/"), "healing: " + last(g))
	g.gain_energy(2)
	expect(last(g).begins_with("Player gains 2 energy"), "energy: " + last(g))
	g.lose_life()
	expect(last(g).begins_with("Player loses a life ("), "a life: " + last(g))
	var n: int = g.battle_log.size()
	DamageCmd.deal(g, g.pl, g.foe, 1, true)
	expect(g.battle_log.size() == n, "a preview (silent) writes nothing")
	for e in g.battle_log:
		if e.b != 1 or e.t < 1 or not (e.who in ["p", "c", ""]):
			expect(false, "every entry has its battle, turn and who")
			break
	g.new_game(-1, false)
	expect(g.battle_log.is_empty(), "a new run starts with an empty log")


func test_window() -> void:
	var g := Game.new()
	g.new_game(-1, false)
	g.start_battle()
	g.battle_no = 2
	g.say("p", "Second battle line")
	var win = load("res://scenes/battle_log_window.tscn").instantiate()
	root.add_child(win)
	await process_frame
	win.open(g)
	var shown: String = win.text_l.get_parsed_text()
	expect(win.visible and shown.contains("Second battle line") and not shown.contains("Battle 1 begins"), "the window shows this battle")
	win.all_b.button_pressed = true
	shown = win.text_l.get_parsed_text()
	expect(shown.contains("Battle 1") and shown.contains("Battle 2") and shown.contains("Battle 1 begins"), "and with the toggle every battle, each under its heading")
	var h := Game.new()
	h.new_game(-1, false)
	win.open(h)
	expect(win.text_l.get_parsed_text().contains("Nothing has happened yet"), "an empty log says so")
	var closed := [false]
	win.closed.connect(func(): closed[0] = true)
	win.close_b.pressed.emit()
	expect(not win.visible and closed[0], "Close closes it")
	win.queue_free()


func test_debug_end() -> void:
	var g := Game.new()
	g.ui = RecUI.new()
	g.new_game(-1, false)
	g.start_battle()
	await g.debug_end_battle()
	expect(g.battle_no == 2 and has_line(g, "Debug: the battle is ended.") and has_line(g, "Victory! Gruff Hare is defeated."), "the debug End battle wins the battle right away (the next one starts)")


func test_save() -> void:
	var g := Game.new()
	g.new_game(-1, false)
	g.start_battle()
	g.say("p", "A line [with brackets]")
	expect(SaveGame.write(g), "a game with a log is saved")
	var h := Game.new()
	expect(SaveGame.read_into(h), "and loaded")
	expect(h.battle_log == g.battle_log and not h.battle_log.is_empty(), "the log comes back as it was")
	expect(BattleLog.line(h.battle_log.back()).contains("[lb]with brackets]"), "square brackets in a line are escaped so they show")
	# a damaged log never stops the save from loading, its bad entries are dropped
	var data = str_to_var(FileAccess.get_file_as_string(SaveGame.path))
	data.battle_log.append({"b": "x"})
	data.battle_log.append(7)
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(var_to_str(data))
	f.close()
	var k := Game.new()
	expect(SaveGame.read_into(k) and k.battle_log == g.battle_log, "bad log entries are dropped, the save still loads")
	data.erase("battle_log")
	f = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(var_to_str(data))
	f.close()
	var m := Game.new()
	expect(SaveGame.read_into(m) and m.battle_log.is_empty(), "a save without a log loads with an empty one")
	data.version = 1
	f = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string(var_to_str(data))
	f.close()
	expect(not SaveGame.read_into(Game.new()), "a version 1 save (another board size) is refused")


func test_clean() -> void:
	var raw := [{"b": 1, "t": 1, "who": "p", "text": "ok"}, {"b": 1}, "x", {"b": 1, "t": 2, "who": 5, "text": "bad"}]
	expect(BattleLog.clean(raw).size() == 1 and BattleLog.clean(5).is_empty(), "clean keeps only well-formed entries")
	var big := []
	for i in BattleLog.MAX + 50:
		big.append({"b": 1, "t": 1, "who": "", "text": str(i)})
	var cleaned := BattleLog.clean(big)
	expect(cleaned.size() == BattleLog.MAX and cleaned.back().text == str(BattleLog.MAX + 49), "the log is capped, the newest entries stay")
