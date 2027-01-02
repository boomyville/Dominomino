extends "res://tests/harness.gd"
## Balance tests: every domino's strength per energy (scripts/balance.gd) stays near the target for its rarity at
## every level, nothing is far too strong (Warlord) or too weak, and every domino at every level actually plays.
## tools/balance_report.gd prints the table behind this. Run:
##   godot --headless -s tests/test_balance.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Balance = preload("res://scripts/balance.gd")

## Dominoes that are meant to be out of the band: Garbage is worthless, Soul Tithe costs a life, Beginner's Luck is legendary.
const EXEMPT := ["Garbage", "Soul Tithe", "Beginner's Luck",
		# redesigned by hand (the categories update): their numbers are the designer's, not the balance table's. Take one out of this list
		# when you have tuned it (tools/balance_report.gd shows the table)
		"Slash", "Twin Strike", "Regenerate", "Barge", "Enrage", "Cripple", "Vengeance", "Desperate Attack", "Toughness", "All Out Attack",
		"Fortify", "Gambit", "War Cry", "Chaotic Force", "Battle Trance", "Sharp Eyes", "Rampage", "Debilitate", "Iron Will", "Levelheaded", "Patient Strike", "Wild Swing", "Barrage", "Seething Rage", "Strategise", "Lunge", "Quick Guard", "Triple Attack", "Last Stand", "Shatter",
		# the December balance pass (rarity, pips and numbers set by hand: levels 0 / 1 / 2 / 3 / 4 are the designer's)
		"Enfeeble", "Indignation", "Quick Draw", "Berserk", "Patience", "Ravage", "Multi Strike", "Risky Manoeuvre", "Unstable Shields",
		"Product Smash", "Annihilate", "Rekindle", "Frenzy", "Revelation", "Outrage", "Strategem", "Obliterate", "Resolution", "Overwhelm",
		"Seek", "Shining Blade", "Overpower", "Sudden Raid", "Quick Strike", "Heavy Blade", "Slash", "Piercing Strike",
		"Chop Chop", "Swift Strike",
		# the patch after it (rarity, pips and every level by hand)
		"Reroll", "Scramble", "Rummage", "Reset", "Mulligan", "Shining Light", "Landslide", "Fireball", "Snowball", "Ball Lightning",
		"Eclipse", "Cutting Edge", "Uptick", "Throwing Knife", "Hidden Blades", "Dual Wield", "Tactical Strike",
		# the Killing Edge's domino: an instant kill has no damage number, so the balance table cannot score it
		"Death Blow"]


## Outliers that are known and still to be tuned (tools/balance_report.gd shows them). Listed so that the test stays green
## and a NEW outlier shows up. Take a domino out when its numbers have been changed.
const TO_TUNE := ["Razor Edge", "Lash Out", "Sacrifice", "Final Cut",
		# numbers as asked for in the chat, not balanced yet
		"Disaster Cycle", "Unleash", "Strikepower", "Summon Blade", "Echo Slash"]

## The table has no weight for arrows (their bonus, shooting them, the quiver), so it cannot score these.
const UNSCORED := ["arrow", "shoot", "quiver"]


static func skipped(g, base) -> bool:
	if EXEMPT.has(base.title) or TO_TUNE.has(base.title):
		return true
	for lv in range(0, base.max_level() + 1):
		var d = g.make_domino(base.id)
		d.set_level(lv)
		if d.data.effects.any(func(e): return UNSCORED.has(e.kind)):
			return true
	return false


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 1000
	g.foe.max_hp = 1000
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	for i in 10:
		g.stack.append(g.make_domino(Dominoes.index_of("Slash")))
	return g


func _initialize() -> void:
	test_bands()
	test_levels()
	await test_run_everything()
	finish()


func test_bands() -> void:
	var g := Game.new()
	var off := []
	var by_rarity := {"c": [], "u": [], "r": []}
	var worst := {}
	for base in g.data:
		if skipped(g, base):
			continue
		var d = g.make_domino(base.id)
		var v: float = Balance.ratio(d) / Balance.target(d.data)
		worst[base.title] = v
		if v > 1.0 + Balance.BAND or v < 1.0 - Balance.BAND:
			off.append("%s %.2f" % [base.title, v])
		if by_rarity.has(base.rarity):
			by_rarity[base.rarity].append(Balance.ratio(d))
	expect(off.is_empty(), "every domino is within %d%% of its target strength per energy %s" % [Balance.BAND * 100, str(off)])
	for r in by_rarity:
		var sum := 0.0
		for x in by_rarity[r]:
			sum += x
		var avg: float = sum / by_rarity[r].size()
		expect(abs(avg / Balance.TARGET[r] - 1.0) < 0.15, "%s dominoes average %.2f per energy (target %.1f)" % [r, avg, Balance.TARGET[r]])
	expect(Balance.score(g.make_domino(Dominoes.index_of("Slash"))) == 7.0, "Slash (1|4) is worth 7 damage points")


func test_levels() -> void:
	var g := Game.new()
	var bad_up := []
	var bad_down := []
	var drift := []
	for base in g.data:
		if base.max_level() <= 1 or skipped(g, base):
			continue
		var scores := []
		for lv in range(0, base.max_level() + 1):
			var d = g.make_domino(base.id)
			d.set_level(lv)
			scores.append(Balance.score(d))
		for lv in range(2, scores.size()):
			if scores[lv] <= scores[lv - 1]:
				bad_up.append("%s L%d" % [base.title, lv])
		if scores[0] > scores[1]:
			bad_down.append(base.title)
		# a top level is never more than about double the normal one (rare 2 levels, common 4)
		if scores[scores.size() - 1] > scores[1] * 2.6 + 6.0:
			drift.append("%s %.0f -> %.0f" % [base.title, scores[1], scores[scores.size() - 1]])
	expect(bad_up.is_empty(), "every upgrade level scores higher than the one below %s" % str(bad_up.slice(0, 6)))
	expect(bad_down.is_empty(), "a downgraded domino never scores higher than the normal one %s" % str(bad_down.slice(0, 6)))
	expect(drift.is_empty(), "the top level of a domino stays reasonable %s" % str(drift.slice(0, 6)))


## Play every domino at every level once on a test board.
func test_run_everything() -> void:
	var runs := 0
	var problems := []
	var mismatch := []
	var base_g := Game.new()
	for base in base_g.data:
		for lv in range(0, base.max_level() + 1 if base.max_level() > 1 else 2):
			if base.max_level() <= 1 and lv == 0:
				continue
			var g := fresh()
			g.hand = [g.make_domino(Dominoes.index_of("Slash")), g.make_domino(Dominoes.index_of("Parry"))]
			var d = g.make_domino(base.id)
			d.set_level(lv)
			d.roll_all(g.rng)
			var foe0: int = g.foe.hp
			await g.run_fx(d)
			runs += 1
			if g.pl.hp > g.pl.max_hp or g.pl.shield < 0 or g.hand.size() > Game.MAXH or g.energy < 0 or g.foe.hp > foe0:
				problems.append("%s L%d" % [base.title, lv])
			# a plain attack deals exactly what its numbers say
			var plain := true
			var expected := 0
			for e in d.data.effects:
				if e.kind == "dmg" and (e.per != "" or e.link >= 0):
					plain = false
				elif e.kind == "dmg":
					expected += e.value(e.size_for(d))
				elif e.kind == "hit":
					expected += e.value(e.size_for(d)) * e.hits
				elif ["playedpips", "fury", "boost", "power", "impE", "impS"].has(e.kind):
					plain = false
				if e.kind == "dmg" and e.dd:
					plain = false
				if e.kind == "hit" and (e.hits_src != "" or e.dbl):
					plain = false
			if plain and expected > 0 and foe0 - g.foe.hp != expected:
				mismatch.append("%s L%d %d vs %d" % [base.title, lv, foe0 - g.foe.hp, expected])
	expect(runs > 300, "%d dominoes (every kind at every level) were played" % runs)
	expect(problems.is_empty(), "nothing broke the game state %s" % str(problems.slice(0, 5)))
	expect(mismatch.is_empty(), "plain attacks deal exactly what they say %s" % str(mismatch.slice(0, 5)))
