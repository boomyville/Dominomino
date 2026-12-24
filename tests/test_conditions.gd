extends "res://tests/harness.gd"
## Tests for the play conditions with a number in their name (cond_count.gd), the status ones (cond_status.gd), their
## readable names (domino_schema.gd PATTERNS) and the X / Y boxes of the "Create a domino" window. Run:
##   godot --headless -s tests/test_conditions.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Domino = preload("res://scripts/domino.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")
const Combatant = preload("res://scripts/combatant.gd")
const ConditionFactory = preload("res://scripts/conditions/condition_factory.gd")

var cat: Array = Dominoes.build()


func _initialize() -> void:
	_name_tests()
	_count_tests()
	_flag_tests()
	_status_tests()
	await _creator_tests()
	finish()


func dom(title: String, a: int, b: int):
	return Domino.new(cat[Dominoes.index_of(title)], a, b)


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 200
	g.foe.max_hp = 200
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	return g


func met(g: Game, readable: String, i := 0) -> bool:
	return ConditionFactory.make(DominoSchema.condition_id(readable)).met(g, i)


func played(g: Game, attack: bool) -> void:
	g.history.add("domino_played", {"a": 1, "b": 1, "cost": 2, "attack": attack})


func _name_tests() -> void:
	expect(DominoSchema.condition_id("played_3_or_more_this_turn") == "n:tPlay:ge:3", "a name with X becomes an engine id")
	expect(DominoSchema.condition_id("played_13_or_more_this_turn") == "n:tPlay:ge:13", "any X works, not only 0 to 5")
	expect(DominoSchema.condition_id("3_or_more_4_pips_in_hand") == "n:pips:ge:3:4", "X and Y both go in")
	expect(DominoSchema.condition_id("no_7_pips_in_hand") == null, "a pip above 6 is not a condition")
	for old in ["first_play_this_turn", "no_six_in_hand", "no_shield", "more_than_1_life", "first_turn_of_battle", "not_first_turn"]:
		expect(DominoSchema.condition_id(old) == null, "the old name %s is gone (it has a pattern now)" % old)
	var old_used := []
	for r in Dominoes.CATALOGUE:
		var full: Dictionary = DominoSchema.expand(r)
		for row in [full] + full.get("levels", {}).values():
			if row.has("condition") and DominoSchema.condition_id(row.condition) == null:
				old_used.append(r.name)
	expect(old_used.is_empty(), "every condition in dominoes.gd is a current one %s" % [old_used])
	expect(DominoSchema.condition_id("hand_has_five_or_more") == null, "a word for X is not a number")
	expect(DominoSchema.condition_id("whenever") == null, "an unknown name is not a condition")
	var bad := []
	for p in DominoSchema.PATTERNS:
		for x in [0, 2, 5, 13]:
			var n := DominoSchema.fill_pattern(p, {"X": x, "Y": 4})
			var id = DominoSchema.condition_id(n)
			if id == null or not ConditionFactory.has(id):
				bad.append(n)
				continue
			var back := DominoSchema.condition_name(id)
			if DominoSchema.condition_id(back) != id:
				bad.append(n)
			var c = ConditionFactory.make(id)
			if c.text == "" or c.text.contains("%"):
				bad.append(n + " text")
	for k in DominoSchema.CONDITION:
		var id: String = DominoSchema.CONDITION[k]
		if id != "" and (not ConditionFactory.has(id) or DominoSchema.condition_name(id) != k or ConditionFactory.make(id).text == ""):
			bad.append(k)
	expect(bad.is_empty(), "every pattern (X = 0, 2, 5, 13) and every fixed name makes a condition with a text and converts back %s" % [bad])
	var row := {"name": "T", "rarity": "common", "pips": [1, 2], "condition": "hp_below_20",
			"effects": [{"type": "damage", "scaling": "fixed", "amount": 3}]}
	expect(DominoSchema.validate(row).is_empty(), "validate() accepts a condition with a number")
	expect(DominoSchema.to_row(row).c == "n:hp:lt:20" and DominoSchema.from_row(DominoSchema.to_row(row)).condition == "hp_below_20", "...and it goes to the engine and back")
	row["condition"] = "hp_below_lots"
	expect(not DominoSchema.validate(row).is_empty(), "validate() refuses a name that fits no pattern")
	expect(ConditionFactory.make("n:sh:lt:1").text == "you have no shield", "shield_below_1 reads 'you have no shield'")
	expect(ConditionFactory.make("n:tPlay:le:2").text == "you have played 2 or fewer dominoes this turn", "the text has the number")
	expect(ConditionFactory.make("n:pips:ge:3:4").text == "your other dominoes have 3 or more 4 pips", "the pip text: %s" % ConditionFactory.make("n:pips:ge:3:4").text)
	expect(ConditionFactory.make("n:turn:ge:3").text == "it is turn 3 or later of the battle", "the turn text")
	expect(ConditionFactory.make("n:hand:le:2").hand_size and not ConditionFactory.make("n:hp:lt:2").hand_size, "hand conditions are hand-size ones (Eye Patch ignores them)")


func _count_tests() -> void:
	var g := fresh()
	g.history.turn = 1
	expect(met(g, "played_0_or_fewer_this_turn") and not met(g, "played_1_or_more_this_turn"), "nothing played: first play only")
	played(g, true)
	played(g, false)
	expect(met(g, "played_2_or_fewer_this_turn") and not met(g, "played_1_or_fewer_this_turn"), "2 played: '2 or fewer' yes, '1 or fewer' no")
	expect(met(g, "played_2_or_more_this_turn") and not met(g, "played_3_or_more_this_turn"), "2 played: '2 or more' yes, '3 or more' no")
	g.history.next_turn()
	expect(met(g, "played_0_or_fewer_this_turn") and met(g, "played_2_or_more_this_battle") and not met(g, "played_1_or_fewer_this_battle"), "a new turn starts the turn count again, not the battle count")
	expect(met(g, "turn_2_or_later") and not met(g, "turn_3_or_later") and met(g, "turn_2_or_earlier"), "turn number")
	g.hand = [dom("Slash", 4, 4), dom("Slash", 4, 1), dom("Spare Parts", 6, 2)]
	expect(met(g, "hand_has_3_or_more") and not met(g, "hand_has_4_or_more") and met(g, "hand_has_3_or_fewer"), "hand size counts this one too")
	expect(met(g, "3_or_more_4_pips_in_hand", 2) and not met(g, "3_or_more_4_pips_in_hand", 0), "pips: a double counts twice, this domino does not count")
	expect(not met(g, "no_6_pips_in_hand", 0) and met(g, "no_6_pips_in_hand", 2), "no 6 pips in the other dominoes")
	g.stack = [dom("Slash", 1, 1), dom("Slash", 1, 1)]
	g.discard = [dom("Slash", 1, 1)]
	expect(met(g, "stack_has_2_or_fewer") and not met(g, "stack_has_1_or_fewer") and met(g, "discard_has_1_or_more") and not met(g, "discard_has_2_or_more"), "the piles")
	g.pl.shield = 0
	expect(met(g, "shield_below_1") and ConditionFactory.make("n:sh:lt:1").text == "you have no shield", "no shield: shield_below_1")
	g.pl.shield = 5
	g.pl.max_shield = 3
	expect(met(g, "shield_below_6") and not met(g, "shield_below_5") and met(g, "shield_5_or_more"), "shield below X / X or more")
	expect(met(g, "shield_over_max_by_more_than_1") and not met(g, "shield_over_max_by_more_than_2"), "shield over max shield")
	g.pl.hp = 20
	expect(met(g, "hp_below_21") and not met(g, "hp_below_20") and met(g, "hp_above_19") and not met(g, "hp_above_20"), "HP below / above")
	g.lives = 2
	expect(met(g, "more_than_1_lives") and not met(g, "more_than_2_lives") and ConditionFactory.make("n:lives:gt:1").text == "you have more than 1 life", "lives")
	expect(not met(g, "hp_lost_1_or_more_times_this_battle"), "no HP lost yet")
	g.history.add("hp_lost", {"who": "p", "amount": 3, "kind": "attack"})
	g.history.add("hp_lost", {"who": "c", "amount": 3, "kind": "attack"})
	g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "self"})
	expect(met(g, "hp_lost_2_or_more_times_this_battle") and not met(g, "hp_lost_3_or_more_times_this_battle"), "HP lost counts only your losses")
	g.energy = 3
	expect(met(g, "energy_3_or_more") and not met(g, "energy_4_or_more"), "energy")
	g.foe.hp = 30
	expect(met(g, "enemy_hp_below_31") and not met(g, "enemy_hp_below_30"), "enemy HP")
	expect(ConditionFactory.make("n:hand:ge:1").met(g, -1), "a relic can ask (no domino: index -1)")


func _flag_tests() -> void:
	var g := fresh()
	g.history.turn = 1
	expect(met(g, "attacks_played_0_or_fewer_this_turn") and not met(g, "attacks_played_1_or_more_this_turn") and not met(g, "last_1_played_were_skills"), "nothing played yet")
	played(g, false)
	expect(met(g, "attacks_played_0_or_fewer_this_turn") and met(g, "skills_played_1_or_more_this_turn") and met(g, "last_1_played_were_skills"), "a skill played")
	played(g, true)
	expect(not met(g, "attacks_played_0_or_fewer_this_turn") and met(g, "attacks_played_1_or_more_this_turn") and met(g, "last_1_played_were_attacks") and not met(g, "last_1_played_were_skills"), "then an attack")
	played(g, true)
	expect(met(g, "last_2_played_were_attacks") and not met(g, "last_3_played_were_attacks") and met(g, "attacks_played_2_or_more_this_turn"), "the last plays in a row")
	g.history.next_turn()
	expect(not met(g, "last_1_played_were_attacks") and not met(g, "attacks_played_1_or_more_this_turn"), "a new turn forgets last turn's plays")
	g.hand = [dom("Slash", 1, 1), dom("Slash", 2, 2)]
	expect(met(g, "0_or_fewer_skills_in_hand", 0) and met(g, "1_or_more_attacks_in_hand", 0) and not met(g, "2_or_more_attacks_in_hand", 0), "only attacks in hand: no skill (this one does not count)")
	g.hand.append(dom("Spare Parts", 3, 3))
	expect(not met(g, "0_or_fewer_skills_in_hand", 0) and met(g, "0_or_fewer_skills_in_hand", 2), "a skill in hand (the domino itself does not count)")
	g.foe.shield = 0
	expect(met(g, "enemy_shield_below_1") and not met(g, "enemy_shield_1_or_more"), "enemy shield")
	g.foe.shield = 4
	expect(met(g, "enemy_shield_4_or_more") and not met(g, "enemy_shield_5_or_more") and met(g, "enemy_shield_below_5"), "enemy shield X")
	g.foe.intent = [{"k": "blk", "v": 5}]
	expect(met(g, "enemy_intends_0_or_less_damage") and not met(g, "enemy_intends_1_or_more_damage"), "a block is not an attack")
	g.foe.intent = [{"k": "blk", "v": 5}, {"k": "lifeatk", "v": 3}, {"k": "atk", "v": 4}]
	expect(met(g, "enemy_intends_7_or_more_damage") and not met(g, "enemy_intends_8_or_more_damage") and met(g, "enemy_intends_7_or_less_damage"), "every attack in the intent adds up")
	g.foe.hp = 100
	expect(met(g, "enemy_hp_50_percent_or_less") and not met(g, "enemy_hp_49_percent_or_less") and met(g, "enemy_hp_50_percent_or_more"), "enemy at half HP")
	g.foe.hp = 101
	expect(not met(g, "enemy_hp_50_percent_or_less"), "enemy above half HP")
	g.pl.max_hp = 40
	g.pl.hp = 10
	expect(met(g, "hp_25_percent_or_less") and not met(g, "hp_24_percent_or_less") and met(g, "hp_25_percent_or_more"), "your HP percent")
	expect(met(g, "hp_lost_0_or_fewer_times_this_battle"), "no HP lost")
	g.history.add("hp_lost", {"who": "p", "amount": 1, "kind": "self"})
	expect(not met(g, "hp_lost_0_or_fewer_times_this_battle") and met(g, "hp_lost_1_or_fewer_times_this_battle"), "HP lost once")
	for pair in [["n:hpPct:le:50", "your HP is half or less"], ["n:enSh:ge:1", "the enemy has shield"], ["n:atkHand:le:0", "you have no attack dominoes in hand"],
			["n:sklPlay:le:0", "you have played only attack dominoes this turn"], ["n:enAtk:ge:1", "the enemy intends to attack"], ["n:hpLost:le:0", "you have not lost HP this battle"]]:
		expect(ConditionFactory.make(pair[0]).text == pair[1], "%s keeps its old text: %s" % [pair[0], ConditionFactory.make(pair[0]).text])


func _status_tests() -> void:
	var g := fresh()
	expect(DominoSchema.condition_id("have_at_least_3_condition_fury") == "s:p:ge:3:fury", "a status name becomes an engine id")
	expect(DominoSchema.condition_id("enemy_has_less_than_2_condition_power") == "s:e:lt:2:power", "enemy, less than")
	expect(DominoSchema.condition_id("have_at_least_1_condition_glamour") == null, "an unknown status is not a condition (yet)")
	expect(DominoSchema.condition_name("s:p:ge:3:fury") == "have_at_least_3_condition_fury", "and back")
	for st in Combatant.STATUS_ORDER:
		expect(DominoSchema.condition_id("have_at_least_1_condition_" + st) != null, "every status works: " + st)
	expect(not met(g, "have_at_least_1_condition_fury") and met(g, "have_less_than_1_condition_fury"), "no Fury yet")
	g.pl.add("fury", 3)
	expect(met(g, "have_at_least_3_condition_fury") and not met(g, "have_at_least_4_condition_fury") and met(g, "have_less_than_4_condition_fury"), "3 Fury")
	expect(ConditionFactory.make("s:p:ge:3:fury").text == "you have at least 3 Fury" and ConditionFactory.make("s:e:lt:1:fury").text == "the enemy has no Fury", "texts")
	g.foe.add("fury", -2)
	expect(met(g, "enemy_has_at_least_2_condition_impair") and not met(g, "enemy_has_at_least_1_condition_fury"), "Impair is Fury below 0")
	g.foe.add("stalwart", 1)
	expect(met(g, "enemy_has_at_least_1_condition_stalwart") and not met(g, "have_at_least_1_condition_stalwart"), "the enemy's statuses, not yours")
	# A status that is only on or off ignores X.
	var sc := GDScript.new()
	sc.source_code = 'extends "res://scripts/conditions/cond_status.gd"\nfunc is_numbered() -> bool:\n\treturn false\n'
	sc.reload()
	var on_off = sc.new()
	on_off.configure("s:p:ge:9:fury")
	expect(on_off.met(g, 0) and on_off.text == "you have Fury", "an on / off status ignores X: %s" % on_off.text)
	on_off = sc.new()
	on_off.configure("s:p:lt:9:fury")
	expect(not on_off.met(g, 0) and on_off.text == "you have no Fury", "less than: you do not have it")
	var shown := []
	for k in DominoSchema.CONDITION.keys() + DominoSchema.PATTERNS.keys():
		if k.contains("condition_S"):
			shown.append(k)
	expect(shown.is_empty(), "status conditions are not in the creator's list")


func _creator_tests() -> void:
	var g = Game.new()
	g.new_game(-1, false)
	var w = load("res://scripts/domino_creator.gd").of(self)
	await process_frame
	w.open(g, "")
	expect(not w.cond_x.visible and not w.cond_y.visible, "no number boxes for 'always'")
	w._set_condition("played_3_or_more_this_turn")
	expect(w.condition_o.get_item_text(w.condition_o.selected) == "played_X_or_more_this_turn" and w.cond_x.visible and w.cond_x.value == 3 and not w.cond_y.visible,
			"a condition with X shows its pattern and the X box")
	expect(w.read_form().condition == "played_3_or_more_this_turn", "the form gives the name back with the number")
	w._set_condition("2_or_more_5_pips_in_hand")
	expect(w.cond_x.visible and w.cond_y.visible and w.read_form().condition == "2_or_more_5_pips_in_hand", "X and Y")
	w._set_condition("hand_has_13_or_more")
	expect(w.read_form().condition == "hand_has_13_or_more", "an X above 5 (written in dominoes.gd) is kept: %s" % w.read_form().condition)
	w._set_condition("enemy_hp_below_yours")
	expect(w.condition_o.get_item_text(w.condition_o.selected) == "enemy_hp_below_yours" and not w.cond_x.visible, "a name without a number has no X box")
	var listed: int = w.condition_o.item_count
	w._set_condition("have_at_least_3_condition_fury")
	expect(w.condition_o.get_item_text(w.condition_o.selected) == "have_at_least_3_condition_fury" and not w.cond_x.visible
			and w.read_form().condition == "have_at_least_3_condition_fury", "a status condition is shown and kept as written")
	w._set_condition("enemy_has_less_than_2_condition_boost")
	expect(w.condition_o.item_count == listed + 1 and w.read_form().condition == "enemy_has_less_than_2_condition_boost", "only one typed-in item at a time")
	w._set_condition("always")
	expect(w.condition_o.item_count == listed, "and it goes when another condition is chosen")
	w.close()
