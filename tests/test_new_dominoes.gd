extends "res://tests/harness.gd"
## Unleash, Strikepower, Summon Blade, Robust Conviction, Boiling Point and friends.

const Game = preload("res://scripts/game.gd")
const Schema = preload("res://scripts/domino_schema.gd")
const FxCursor = preload("res://scripts/anim/fx_cursor.gd")
const NAMES := ["Infernal Blade", "Disaster Cycle", "Echo Slash", "Brutal Force", "Unleash", "Strikepower", "Summon Blade",
		"Boiling Point", "Tenacity", "Robust Conviction"]


func _initialize() -> void:
	var rows = JSON.parse_string(FileAccess.get_file_as_string("res://data/dominoes.json"))
	for r in rows:
		if r.name in NAMES:
			var wrong: Array = Schema.validate(Schema.parse_text(JSON.stringify(r)).row)
			expect(wrong.is_empty(), "%s is valid %s" % [r.name, wrong])
	var g := Game.new()
	g.start_battle()
	g.foe.hp = 100
	g.foe.max_hp = 100
	g.foe.shield = 0
	var d = await _play(g, "Unleash", ["Strike", "Defend"])
	expect(g.hand.any(func(x): return x.made_free and x.type() == "attack"), "Unleash frees the attack")
	expect(not d.made_free and not g.hand[0].copy().made_free, "neither itself nor a copy is free")
	await _play(g, "Strikepower", [])
	expect(g.pl.value("strikepower") > 0, "Strikepower is gained")
	g.strike_played = true
	var with: int = preload("res://scripts/cmd/damage_cmd.gd").attack_value(g, g.pl, g.foe, 6)
	g.strike_played = false
	expect(with == 6 + g.pl.value("strikepower"), "Strikes hit harder (%d)" % with)
	expect(preload("res://scripts/cmd/damage_cmd.gd").attack_value(g, g.pl, g.foe, 6) == 6, "others do not")
	await _play(g, "Boiling Point", [])
	expect(g.pl.value("fury") > 0 and g.foe.value("fury") > 0, "Fury on both sides")
	g.discard.clear()
	g.discard.append(g.make_named("Strike"))
	await _play(g, "Summon Blade", [])
	expect(g.discard.is_empty(), "Summon Blade takes the attack back")
	await _play(g, "Robust Conviction", ["Strike"])
	expect(g.pl.shield > 0, "Robust Conviction shields and downticks without a crash")
	g.pl.add("overdrive", 2)
	var before: int = g.energy
	for s in [1, 2]:
		g.pl.statuses["overdrive"].on_turn_start(g, {})
	expect(g.energy == before + 4 and g.pl.value("overdrive") == 2, "Overdrive gives energy every turn and stays")
	finish()


func _play(g, name: String, hand: Array):
	g.hand.clear()
	for n in hand:
		g.hand.append(g.make_named(n))
	var d = g.make_named(name)
	g.play_vars = {"last": 0}
	await FxCursor.new(g, d).run_rest()
	return d
