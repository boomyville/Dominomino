extends SceneTree
## Tests for lives on every battler: a Combatant has them (saved with it), the player's copy follows Game.lives, and an enemy
## with more than one life loses one instead of being defeated. Run:
##   godot --headless -s tests/test_lives.gd

const Game = preload("res://scripts/game.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const Combatant = preload("res://scripts/combatant.gd")
const Foe = preload("res://scripts/foe.gd")

var fails := 0
var checks := 0


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func _initialize() -> void:
	test_property()
	test_player_copy()
	test_revive()
	print("CHECKS: ", checks, "  FAILURES: ", fails)
	quit(fails)


func test_property() -> void:
	expect(Combatant.new().lives == 1 and Foe.new(1).lives == 1 and Foe.new(5).lives == 1, "a battler has 1 life unless it is given more")
	var c := Combatant.new()
	c.lives = 4
	var st := c.get_state()
	expect(st.lives == 4, "lives are in the state")
	var d := Combatant.new()
	d.set_state(st)
	expect(d.lives == 4, "and come back from it")
	st.erase("lives")
	d.set_state(st)
	expect(d.lives == 1, "a state from before lives has 1")
	c.lives = 3
	expect(c.snapshot().lives == 3, "a preview copy has the same lives")


func test_player_copy() -> void:
	var g := Game.new()
	expect(g.pl.lives == g.lives and g.lives == Game.START_LIVES, "your copy has your lives")
	g.lives = 2
	expect(g.pl.lives == 2, "losing a life updates it")
	g.lose_life()
	expect(g.pl.lives == 1 and g.lives == 1, "lose_life too")
	g.lives = 3
	expect(g.fresh_player().lives == 3, "a fresh player keeps your lives")
	g.new_game(-1, false)
	expect(g.pl.lives == Game.START_LIVES, "a new game starts with the start lives")
	g.lives = 2
	g.start_battle()
	var snap: Dictionary = g.capture_battle_state()
	expect(not snap.is_empty(), "a battle can be captured")
	g.lives = 3
	g.restore_battle_state(snap)
	expect(g.lives == 2 and g.pl.lives == 2, "restoring a battle restores your lives and your copy")


func test_revive() -> void:
	var g := Game.new()
	g.foe.lives = 2
	g.foe.hp = 5
	g.foe.shield = 4
	DamageCmd.deal(g, g.pl, g.foe, 100)
	expect(g.foe.lives == 1 and g.foe.hp == g.foe.max_hp and g.foe.shield == 0, "an enemy brought to 0 HP loses a life and comes back at full HP")
	DamageCmd.deal(g, g.pl, g.foe, 1000)
	expect(g.foe.lives == 1 and g.foe.hp == 0, "on its last life it is defeated")
	g.foe.lives = 3
	g.foe.hp = 5
	DamageCmd.lose_hp(g, g.foe, 50)
	expect(g.foe.lives == 2 and g.foe.hp == g.foe.max_hp, "losing HP works the same")
	g.foe.hp = 5
	var copy = g.foe.snapshot()
	DamageCmd.deal(g, g.pl, copy, 100, true)
	expect(copy.hp == 0 and copy.lives == 2 and g.foe.hp == 5, "a preview does not bring it back")
	g.pl.hp = 3
	g.pl.lives = 5
	DamageCmd.deal(g, g.foe, g.pl, 100)
	expect(g.pl.hp == 0 and g.pl.lives == 5, "you do not get back up here: your lives are Game's business")
