extends "res://tests/harness.gd"
## The AI playing the whole gauntlet next to you (replay/ai_run.gd) and the "entire run" part of the compare window.
##   godot --headless -s tests/test_versus.gd

const AiRun = preload("res://scripts/replay/ai_run.gd")
const CompareWindow = preload("res://scripts/replay/compare_window.gd")
const Library = preload("res://scripts/library.gd")


func _initialize() -> void:
	Library.recording = false
	var ai := AiRun.new()
	await ai.start(self, {"seq": ["battle", "battle"], "intro": true, "seed": 777, "effort": "fast", "strategy": "adaptive"})
	expect(ai.finished and not ai.progress.is_empty(), "the AI's own run is played and keeps a line for every turn (%d)" % ai.progress.size())
	var first: Dictionary = ai.progress[0]
	expect(int(first.battle) == 1 and int(first.turn) == 1 and first.max_hp > 0, "the first line is turn 1 of battle 1")
	expect(ai.covers(1, 1) and ai.covers(2, 99), "a finished run covers every turn")
	var won_lines := ai.progress.filter(func(p): return p.won)
	expect(not won_lines.is_empty(), "a battle won is a line too")
	var s1 := ai.at(1, 1)
	expect(s1.state in ["playing", "won_now"] and int(s1.line.battle) == 1, "at battle 1 turn 1 it was playing battle 1 (%s)" % s1.state)
	var late := ai.at(1, 500)
	expect(late.state in ["battle_over", "dead"], "a turn later than its battle lasted: it had finished that battle (%s)" % late.state)
	var carried := false
	for i in range(1, ai.progress.size()):
		var p: Dictionary = ai.progress[i]
		var q: Dictionary = ai.progress[i - 1]
		if int(p.battle) == 2 and int(q.battle) == 1:
			carried = true
			expect(int(p.hp) <= int(q.max_hp) and int(p.lives) <= int(q.lives) + 1, "HP and lives carry on from the battle before")
			break
	expect(carried or ai.progress.back().dead, "the second battle follows the first in the AI's own run")
	var text := CompareWindow.entire_run({"you": {"battle": 1, "turn": 1, "hp": 48, "max_hp": 70, "foe_hp": 30, "lives": 3, "gems": 0, "deck": 20, "turns": 1, "battles_won": 0}, "ai": s1, "ai_over": true})
	expect(text.contains("THE ENTIRE RUN") and text.contains("48 / 70") and text.contains("own run"), "the window text has both columns")
	expect(CompareWindow.entire_run({"you": {}, "ai": {"state": "not_reached", "line": {}}}).contains("not played a turn"), "and says so when the AI has nothing yet")
	# versus.gd puts the two together after each of your turns
	var versus = load("res://scripts/replay/versus.gd").new()
	var g = load("res://scripts/sim/sim_run.gd").new()
	g.new_game(5, false)
	versus.run = g
	versus.ai_run = ai
	var entire: Dictionary = await versus._entire_run(g, 1)
	expect(entire.you.battle == 1 and entire.you.max_hp == g.pl.max_hp and entire.ai.state in ["playing", "won_now", "dead"], "versus pairs your state with the AI's own run at the same battle and turn")
	expect(CompareWindow.describe({"turn": 1, "you": _numbers(), "ai": _numbers(), "you_moves": [], "ai_moves": [], "line_moves": [], "you_battle": _battle(), "ai_battle": _battle(), "ai_battle_over": 0, "wins": {"you": 0, "ai": 0, "even": 0}, "entire": entire}).contains("THE ENTIRE RUN"), "the turn window shows the entire run")
	versus.free()
	finish()


func _numbers() -> Dictionary:
	return {"dealt": 1, "taken": 2, "lost": 0, "healed": 0, "shield": 0, "setup": 0.0, "harm": 0.0, "won": false, "dead": false, "foe_hp": 10, "hp": 40, "score": 1.0}


func _battle() -> Dictionary:
	var n := _numbers()
	n["start_foe_hp"] = 20
	n["start_hp"] = 50
	n["start_lives"] = 3
	n["lives"] = 3
	return n
