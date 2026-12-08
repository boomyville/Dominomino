extends SceneTree
## Tests for Game.in_battle and Game.leave_battle: on the title screen, during the boon and the starting rewards, and from
## the victory screen until the next battle there is no board, hand, stack or enemy, and the HUD shows no battle parts. Run:
##   godot --headless -s tests/test_battle_state.gd

const Game = preload("res://scripts/game.gd")
const SaveGame = preload("res://scripts/save_game.gd")

var fails := 0
var checks := 0


## A UI that notes what the game looked like when the victory screen and the screen between battles opened.
class RecUI extends "res://scripts/null_ui.gd":
	var game
	var seen: Dictionary = {}

	func victory(_g, _summary: Dictionary) -> void:
		seen["victory"] = _snap()

	func intermission(_g) -> void:
		seen["intermission"] = _snap()

	func _snap() -> Dictionary:
		return {"in_battle": game.in_battle, "hand": game.hand.size(), "stack": game.stack.size(),
				"discard": game.discard.size(), "placed": game.placed.size(), "deck": game.battle_deck.size()}


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func _initialize() -> void:
	test_leave_battle()
	await test_victory_flow()
	await test_hud()
	await test_new_run()
	test_restart_refuses_broken_snapshot()
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)


func test_leave_battle() -> void:
	var g := Game.new()
	expect(g.in_battle, "a new Game starts its first battle")
	expect(g.hand.size() > 0 and g.stack.size() > 0, "the battle has a hand and a stack")
	var rolled := true
	for d in g.hand:
		rolled = rolled and d.rolled
	expect(rolled, "the dominoes of the battle are rolled")
	var made = g.make_domino(0)
	made.origin = "created"
	g.collection.append(made)
	g.pl.shield = 5
	g.leave_battle()
	expect(not g.in_battle, "leave_battle: no battle")
	expect(g.hand.is_empty() and g.stack.is_empty() and g.discard.is_empty() and g.battle_deck.is_empty(), "leave_battle: no hand, stack, discard pile or battle deck")
	expect(g.placed.is_empty() and g.occ.is_empty() and g.chars.is_empty(), "leave_battle: nothing on the board")
	expect(not g.collection.has(made), "leave_battle: a temporary domino is gone")
	expect(g.pl.shield == 0, "leave_battle: the player has no shield left")
	var none_rolled := true
	for d in g.collection:
		none_rolled = none_rolled and not d.rolled
	expect(none_rolled, "the dominoes you own are not rolled, so they show their ranges")
	g.start_battle()
	expect(g.in_battle and g.hand.size() > 0, "start_battle brings the battle back")
	g.leave_battle()
	g.foe.hp = 50
	g.debug_end_battle()
	expect(g.battle_no == 1 and g.foe.hp == 50, "debug end battle does nothing out of battle")
	expect(not g.restart_battle() and not g.can_rewind_turn(), "restart battle and rewind do nothing out of battle")


func test_victory_flow() -> void:
	var g := Game.new()
	var ui := RecUI.new()
	ui.game = g
	g.ui = ui
	g.foe.hp = 0
	await g.battle_won()
	for screen in ["victory", "intermission"]:
		var s: Dictionary = ui.seen.get(screen, {})
		expect(not s.is_empty() and not s.in_battle and s.hand == 0 and s.stack == 0 and s.discard == 0 and s.placed == 0 and s.deck == 0,
				"the %s screen opens with no battle: %s" % [screen, str(s)])
	expect(g.in_battle and g.battle_no == 2 and g.hand.size() > 0, "then battle 2 starts")


func test_hud() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var g = main.game
	var hud = main.hud
	expect(not g.in_battle and g.hand.is_empty(), "the game starts with no battle")
	expect(not hud.hint_l.visible and not hud.energy_badge.visible, "no hint or energy out of battle")
	expect(not hud.tray.visible and not hud.end_b.visible and not hud.stack_b.visible and not hud.discard_b.visible, "no tray, End turn, Stack or Discard out of battle")
	expect(not hud.enemy_tag.visible and not hud.player_tag.visible, "no HP tags out of battle")
	expect(hud.lives_view.visible and hud.settings_b.visible, "lives and the settings button stay")
	g.start_battle()
	main._refresh_ui()
	expect(hud.tray.visible and hud.end_b.visible and hud.enemy_tag.visible and hud.energy_badge.visible, "a battle shows the tray, End turn, tags and energy")
	expect(hud.views.size() == g.hand.size() and g.hand.size() > 0, "the hand is in the tray")
	g.leave_battle()
	main._refresh_ui()
	expect(not hud.tray.visible and hud.views.is_empty(), "leaving the battle empties and hides the tray")
	main.queue_free()


## New game: the boon screen is up, and still no battle (the first one starts after the starting rewards).
func test_new_run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.3).timeout
	main._start_new_run()
	await create_timer(0.5).timeout
	var g = main.game
	var hud = main.hud
	expect(not g.in_battle and g.hand.is_empty() and g.stack.is_empty() and g.placed.is_empty(), "New game: the boon screen has no battle behind it")
	expect(not hud.tray.visible and not hud.enemy_tag.visible and not hud.end_b.visible, "New game: no tray, tags or End turn behind the boon screen")
	expect(hud.reward_window.visible or hud.pick_window.visible, "New game: the boon screen is open")
	main.queue_free()


## Restart Battle trusts the saved battle, so a broken one (a hand-edited save) is refused and nothing changes.
func test_restart_refuses_broken_snapshot() -> void:
	var g := Game.new()
	expect(SaveGame.battle_state_ok(g, g.battle_snap), "a captured battle passes the check")
	expect(SaveGame.battle_state_ok(g, {}), "an empty one passes (Restart Battle is not offered)")
	g.hand[0].a = 6
	var hand_before: Array = g.hand.duplicate()
	g.battle_snap.hand = [9999]
	expect(not g.restart_battle(), "a snapshot whose pile points nowhere is refused")
	expect(g.hand == hand_before and g.hand[0].a == 6, "and the battle is untouched")
	g.battle_snap = g.capture_battle_state()
	g.battle_snap.dominoes[0].specs = "nope"
	expect(not g.restart_battle(), "a snapshot with a broken domino is refused")
	g.battle_snap = g.capture_battle_state()
	expect(g.restart_battle(), "a good snapshot still restarts the battle")
