extends "res://tests/harness.gd"
## Burn, Poison, Paralysis, Vigour, Frozen, Enhance and Chaotic. Run:
##   godot --headless -s tests/test_statuses.gd

const Game = preload("res://scripts/game.gd")
const Foe = preload("res://scripts/foe.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const Effect = preload("res://scripts/effects/effect.gd")
const StatusEffect = preload("res://scripts/effects/effect_status.gd")
const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const Combatant = preload("res://scripts/combatant.gd")
const DominoSchema = preload("res://scripts/domino_schema.gd")


func fresh() -> Game:
	var g := Game.new()
	g.foe = Foe.new(1)
	g.foe.hp = 500
	g.foe.max_hp = 500
	g.foe.intent = []
	g.hand = []
	g.stack = []
	g.discard = []
	g.pl.hp = 50
	g.pl.max_hp = 50
	g.pl.shield = 0
	return g


func _initialize() -> void:
	var g := fresh()
	# Burn: damage (blockable) after each attack, then 1 less; also 1 less each turn
	g.pl.add("burn", 3)
	g.pl.shield = 1
	DamageCmd.finish_attack(g, g.pl)
	expect(g.pl.hp == 48 and g.pl.shield == 0 and g.pl.value("burn") == 2, "Burn 3 deals 3, shield blocks 1, drops to 2: hp %d burn %d" % [g.pl.hp, g.pl.value("burn")])
	g.dispatch("on_turn_end")
	expect(g.pl.value("burn") == 1, "Burn decays each turn")
	DamageCmd.finish_attack(g, g.foe)
	expect(g.pl.hp == 48, "only the owner's attacks trigger Burn")
	# Poison: unblockable at end of turn
	g.pl.shield = 10
	g.pl.add("poison", 4)
	g.dispatch("on_turn_end")
	expect(g.pl.hp == 44 and g.pl.shield == 10 and g.pl.value("poison") == 3, "Poison ignores shield and decays")
	# Paralysis / Vigour
	g.energy = 6
	g.pl.add("paralysis", 2)
	g.dispatch("on_turn_start")
	expect(g.energy == 4 and g.pl.value("paralysis") == 1, "Paralysis removes energy")
	g.pl.add("vigour", 2)
	g.dispatch("on_turn_start")
	expect(g.energy == 5 and g.pl.value("vigour") == 1 and g.pl.value("paralysis") == 0, "Vigour adds energy (6-... : %d)" % g.energy)
	# Frozen
	expect(g.can_rotate(), "can rotate")
	g.pl.add("frozen", 1)
	expect(not g.can_rotate(), "Frozen: cannot rotate")
	g.dispatch("on_turn_end")
	expect(g.can_rotate(), "Frozen wears off")
	# Enhance: raises effect numbers, drawbacks not, used up on play
	var e = StatusEffect.new()
	e.setup({"k": "fury", "m": "K", "b": 2})
	var sh = load("res://scripts/effects/effect_shield.gd").new()
	sh.setup({"k": "shield", "m": "K", "b": 3})
	var sd = load("res://scripts/effects/effect_self_damage.gd").new()
	sd.setup({"k": "selfdmg", "m": "K", "b": 3})
	g.pl.add("enhance", 2)
	var ctx := {}
	for m in g.pl.models():
		m.on_domino_played(g, ctx)
	expect(ctx.get("enhance", 0) == 2 and g.pl.value("enhance") == 0, "Enhance is put in the play and used up")
	Effect.enhance = 2
	expect(e.value(0) == 4 and sh.value(0) == 5 and sd.value(0) == 3, "numbers +2, drawbacks not")
	Effect.enhance = 0
	expect(sh.value(0) == 3, "and back to normal")
	# Chaotic
	var d = g.make_domino(Dominoes.index_of("Slash"))
	g.pl.add("chaotic", 1)
	g.dispatch("after_card_drawn", {"card": d})
	expect(d.has_volatile(), "a drawn domino is volatile under Chaotic")
	expect(g.pl.status_lines().has("Chaotic"), "Chaotic shows: %s" % str(g.pl.status_lines()))
	expect(not g.pl.statuses["chaotic"].numbered(), "Chaotic has no number")
	# names in the schema / condition
	expect(DominoSchema.condition_id("have_at_least_1_condition_poison") == "s:p:ge:1:poison", "status conditions know the new statuses")
	expect(StatusEffect.knows("burnE") and StatusEffect.knows("chaotic"), "effect kinds registered")
	finish()
