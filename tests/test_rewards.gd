extends "res://tests/harness.gd"
## Tests for the reward system (scripts/rewards.gd): the slots, the REWARD window, skipping, and the boons and the
## victory reward that now use it. Run:
##   godot --headless -s tests/test_rewards.gd

const Game = preload("res://scripts/game.gd")
const Rewards = preload("res://scripts/rewards.gd")
const Boons = preload("res://scripts/boons.gd")
const Relics = preload("res://scripts/relics/relics.gd")



## A UI that remembers every screen (title, number of cards, the Skip text) and answers from `picks` (else with the first card).
class RecUI extends "res://scripts/null_ui.gd":
	var screens: Array = []

	func _choose(spec: Dictionary) -> Array:
		var one_card: bool = str(spec.get("window", "pick")) == "reward" and spec.items.size() <= 1
		if int(spec.max) <= 1 and not one_card:
			screens.append({"title": spec.title, "list": spec.items.duplicate(), "skip": spec.skip})
		return super._choose(spec)


func run_game() -> Game:
	var g := Game.new()
	g.new_game(-1, false)
	g.ui = RecUI.new()
	return g


func levels(g: Game) -> int:
	var n := 0
	for d in g.collection:
		n += d.level()
	return n


func _initialize() -> void:
	await test_levels()
	await test_vitals()
	await test_removing()
	await test_window()
	await test_gaining()
	await test_users()
	finish()


func test_levels() -> void:
	var g := run_game()
	var before := levels(g)
	g.ui.picks = [0, 0]
	await Rewards.claim(g, {"k": "upgrade_pick", "n": 2})
	expect(levels(g) == before + 2 and g.ui.screens.size() == 2, "upgrade_pick: you choose 2 dominoes and they go up")
	expect(g.ui.screens[0].skip == "Skip", "an upgrade can be skipped")
	g.ui.screens.clear()
	g.ui.picks = [-1, 0]
	before = levels(g)
	await Rewards.claim(g, {"k": "upgrade_pick", "n": 2})
	expect(levels(g) == before + 1, "skipping one of the two screens only skips that one")
	# only one domino can still go up: it goes up without asking
	var h := run_game()
	for d in h.collection:
		while d.upgrade():
			pass
	h.collection[3].downgrade()
	before = levels(h)
	await Rewards.claim(h, {"k": "upgrade_pick", "n": 3})
	expect(levels(h) == before + 1 and h.ui.screens.is_empty(), "fewer eligible dominoes than asked for: all of them go up, nothing to choose")
	for d in h.collection:
		while d.upgrade():
			pass
	expect(not Rewards.available(h, {"k": "upgrade_random", "n": 2}) and not Rewards.available(h, {"k": "upgrade_pick", "n": 2}), "nothing can go up: the slot is not offered")
	# downgrade
	var k := run_game()
	before = levels(k)
	await Rewards.claim(k, {"k": "downgrade_random", "n": 2})
	expect(levels(k) == before - 2, "downgrade_random: two dominoes go down")
	k.ui.screens.clear()
	k.ui.picks = [-1, 0]       # a cancel on a screen without Skip asks again
	before = levels(k)
	await Rewards.claim(k, {"k": "downgrade_pick", "n": 1})
	expect(levels(k) == before - 1 and k.ui.screens.size() == 2 and k.ui.screens[0].skip == "", "downgrade_pick: no Skip button, a cancel asks again")
	# innate: a domino made by a weapon is never touched
	var m := run_game()
	var made = m.make_named("Slash")
	made.origin = "equipment"
	m.collection.append(made)
	expect(not Rewards._eligible(m, true).has(made) and not Rewards._eligible(m, false).has(made), "dominoes made by equipment are never offered")


func test_vitals() -> void:
	var g := run_game()
	g.pl.hp = 10
	await Rewards.claim(g, {"k": "heal", "lo": 5, "hi": 5})
	expect(g.pl.hp == 15, "heal 5")
	g.pl.hp = g.pl.max_hp
	expect(not Rewards.available(g, {"k": "heal", "lo": 5, "hi": 5}), "heal is not offered at full HP")
	await Rewards.claim(g, {"k": "maxhp", "lo": 10, "hi": 10})
	expect(g.pl.max_hp == 60 and g.pl.hp == 60, "+10 max HP (and as much HP)")
	await Rewards.claim(g, {"k": "maxhp_loss", "lo": 20, "hi": 20})
	expect(g.pl.max_hp == 40 and g.pl.hp == 40, "-20 max HP, HP cannot be above it")
	g.pl.hp = 3
	await Rewards.claim(g, {"k": "hurt", "lo": 10, "hi": 10})
	expect(g.pl.hp == 1, "lose HP never kills you")
	var rolled := Rewards.prepare(g, {"k": "heal", "lo": 3, "hi": 6})
	expect(rolled.v >= 3 and rolled.v <= 6, "an amount from lo to hi is rolled")
	expect(Rewards.skippable({"k": "heal"}) and not Rewards.skippable({"k": "hurt"}) and not Rewards.skippable({"k": "maxhp_loss"})
			and not Rewards.skippable({"k": "remove_random"}) and not Rewards.skippable({"k": "downgrade_random"}) and Rewards.skippable({"k": "hurt", "skip": true}),
			"what hurts cannot be skipped (unless the slot says so)")


func test_removing() -> void:
	var g := run_game()
	var n := g.collection.size()
	g.ui.picks = [-1]
	await Rewards.claim(g, {"k": "remove_pick", "n": 1})
	expect(g.collection.size() == n, "remove_pick can be skipped: nothing is removed")
	var first = g.collection[0]
	g.ui.picks = [2]
	await Rewards.claim(g, {"k": "remove_pick", "n": 1})
	expect(g.collection.size() == n - 1 and g.collection[0] == first, "you remove the one you chose (not the first)")
	expect(g.ui.shown_upgrades.size() == 1 and g.ui.shown_upgrades[0].size() == 1, "the removed domino is shown in a window")
	g.ui.shown_upgrades.clear()
	await Rewards.claim(g, {"k": "remove_random", "n": 2})
	expect(g.collection.size() == n - 3, "remove_random: two are gone")
	expect(g.ui.shown_upgrades.size() == 1 and g.ui.shown_upgrades[0].size() == 2 and g.ui.shown_upgrades[0][0].label != "", "the lost dominoes are listed in one window")
	g.ui.shown_upgrades.clear()
	g.ui.picks = [-1]
	await Rewards.claim(g, {"k": "remove_pick", "n": 1})
	expect(g.ui.shown_upgrades.is_empty(), "nothing lost, no window")
	g.collection = [g.collection[0]]
	expect(not Rewards.available(g, {"k": "remove_pick", "n": 1}) and not Rewards.available(g, {"k": "remove_random", "n": 1}), "your last domino is never removed")


func test_window() -> void:
	var g := run_game()
	g.pl.hp = 10
	var slots := []
	for i in 7:
		slots.append({"k": "heal", "lo": 1, "hi": 1})
	g.ui.picks = [1]
	await Rewards.offer(g, "Reward", "x", slots)
	expect(g.ui.screens.size() == 1 and g.ui.screens[0].list.size() == 5 and g.pl.hp == 11, "the window shows 5 slots at most and you take one")
	expect(g.ui.screens[0].skip == "Skip", "a window of slots that may be skipped has a Skip button")
	g.ui.screens.clear()
	g.ui.picks = [0]
	await Rewards.offer(g, "Reward", "x", [{"k": "heal", "lo": 1, "hi": 1}, {"k": "hurt", "lo": 2, "hi": 2}])
	expect(g.ui.screens[0].skip == "" and g.pl.hp == 12, "with a slot that cannot be skipped there is no Skip button")
	g.ui.screens.clear()
	g.ui.picks = [-1]
	var hp: int = g.pl.hp
	await Rewards.offer(g, "Reward", "x", [{"k": "heal", "lo": 1, "hi": 1}, {"k": "maxhp", "lo": 1, "hi": 1}])
	expect(g.pl.hp == hp, "skipping the window takes nothing")
	g.ui.screens.clear()
	g.pl.hp = g.pl.max_hp
	await Rewards.offer(g, "Reward", "x", [{"k": "heal", "lo": 1, "hi": 1}])
	expect(g.ui.screens.is_empty(), "a window with no usable slot is not shown")
	# a window with one slot that has screens of its own is not shown: its screens are the window
	await Rewards.offer(g, "Reward", "x", [{"k": "domino", "n": 1, "of": 3, "rarity": "c", "title": "First"}])
	expect(g.ui.screens.size() == 1 and g.ui.screens[0].title == "First" and g.ui.screens[0].list.size() == 3, "one slot with screens: just its screens")
	# the heal that is shown with one slot only (no screens of its own) is shown, so the player sees it
	g.pl.hp = 5
	g.ui.screens.clear()
	await Rewards.offer(g, "Reward", "x", [{"k": "heal", "lo": 2, "hi": 2}])
	expect(g.pl.hp == 7, "a single heal slot is taken")


func test_gaining() -> void:
	var g := run_game()
	var n := g.collection.size()
	await Rewards.claim(g, {"k": "domino", "n": 2, "of": 3, "rarity": "u", "type": "attack"})
	var ok: bool = g.ui.screens.size() == 2 and g.collection.size() == n + 2
	for s in g.ui.screens:
		ok = ok and s.list.size() == 3
		for d in s.list:
			ok = ok and d.data.rarity == "u" and d.type() == "attack"
	expect(ok, "gain 2 uncommon attack dominoes: two screens, each with 3 to choose from")
	g.ui.screens.clear()
	await Rewards.claim(g, {"k": "domino", "n": 1, "of": 1, "rarity": "r"})
	expect(g.ui.screens.size() == 1 and g.ui.screens[0].list.size() == 1 and g.collection.size() == n + 3, "1 of 1: the screen still shows the domino you get")
	g.ui.screens.clear()
	g.ui.picks = [-1]
	await Rewards.claim(g, {"k": "domino", "n": 1, "of": 3, "rarity": "c"})
	expect(g.collection.size() == n + 3, "a domino reward can be skipped")
	# weapons and artifacts
	expect(Rewards.available(g, {"k": "equip", "rarity": "c", "wtype": "sword"}) and not Rewards.available(g, {"k": "equip", "rarity": "c", "wtype": "axe"}), "weapons have a type: they are all swords for now")
	expect(Relics.by_id("rapier").wtype == "sword" and Relics.by_id("safety_glasses").wtype == "", "a weapon is a sword, an artifact has no weapon type")
	g.ui.screens.clear()
	await Rewards.claim(g, {"k": "equip", "n": 1, "of": 2, "rarity": "u"})
	expect(g.ui.screens[0].list.size() == 2 and g.weapon.rarity == "u", "gain an uncommon weapon (pick 1 of 2): it is equipped")
	await Rewards.claim(g, {"k": "give_relic", "what": "safety_glasses"})
	expect(g.has_relic("safety_glasses"), "give THIS artifact")
	await Rewards.claim(g, {"k": "give_equip", "what": "machete"})
	expect(g.weapon.id == "machete", "give THIS weapon")
	await Rewards.claim(g, {"k": "give_domino", "what": "Beginner's Luck"})
	expect(g.collection.back().data.title == "Beginner's Luck", "give THIS domino")
	g.ui.screens.clear()
	g.ui.picks = [-1]
	var coll: int = g.collection.size()
	await Rewards.claim(g, {"k": "give_domino", "what": "Beginner's Luck"})
	expect(g.collection.size() == coll and g.ui.screens[0].skip == "Skip", "giving can be skipped")


func test_users() -> void:
	# the boons are slots
	var ok := true
	for b in Boons.LIST:
		ok = ok and not Boons.slot_of(b).is_empty() and Boons.slot_of(b).get("name", b.name) == b.name
	expect(ok, "every boon is a reward slot")
	# the start of a run: a window of 3 boons that you may skip
	var g := Game.new()
	g.new_game(-1, false)
	g.ui = RecUI.new()
	g.ui.picks = [-1]
	var size: int = g.collection.size()
	await g.run_intro()
	expect(g.ui.screens[0].title == "Choose a boon" and g.ui.screens[0].list.size() == 3 and g.ui.screens[0].skip == "Skip", "the boon window has a Skip button")
	expect(g.collection.size() == size + 3 and not g.turn_snap.is_empty(), "skipping the boon: no boon (just the 3 starting rewards), the run goes on")
	# victory: one slot with the dominoes, and one with an artifact when it is offered
	var v := run_game()
	var opts := [v.new_domino(), v.new_domino(), v.new_domino()]
	v.artifact_offered = false
	expect(v.victory_slots(opts).size() == 1, "a victory offers the dominoes")
	v.artifact_offered = true
	var slots: Array = v.victory_slots(opts)
	expect(slots.size() == 2 and slots[1].k == "relic", "and an artifact with RELIC_CHANCE")
	v.ui.picks = [1]
	var relics: int = v.relics.size()
	await v._reward_step(opts)
	expect(v.relics.size() == relics + 1 and v.reward_note.begins_with("New artifact:"), "taking the artifact slot gives the artifact")
	v.artifact_offered = false
	v.ui.picks = [2]
	var n: int = v.collection.size()
	await v._reward_step(opts)
	expect(v.collection.size() == n + 1 and v.collection.back().data.title == opts[2].data.title, "with only the dominoes you just pick one")
