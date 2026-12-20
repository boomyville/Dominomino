extends "res://scripts/effects/effect.gd"
## Make dominoes and put them in your hand, or shuffle them into your draw pile ("w": "stack"). "d" is the domino's name and b
## how many. They are created dominoes: they belong to this battle only (Hidden Blades makes Throwing Knives). "lv" is their level
## (Throwing Knife++ is level 3) and "txe" makes each one ephemeral on top of what its kind is (Reroll's top level).

var domino_name := ""
var level := 1
var made_ephemeral := false
var to_stack := false


func setup(row: Dictionary) -> void:
	super.setup(row)
	domino_name = row.get("d", "")
	level = maxi(1, int(row.get("lv", 1)))
	made_ephemeral = bool(row.get("txe", false))
	to_stack = str(row.get("w", "hand")) == "stack"


func _plus() -> String:
	return "+".repeat(level - 1) if level > 1 else ""


func text(_game, s: int) -> String:
	var n := value(s)
	var what := "%s%s%s" % [domino_name, _plus(), "" if n == 1 else "s"] if n != 1 else domino_name + _plus()
	var tag := "a temporary" if n == 1 else "%d temporary" % n
	if made_ephemeral:
		tag += " ephemeral"
	return "Shuffle %s %s into your draw pile" % [tag, what] if to_stack else "Add %s %s to your hand" % [tag, what]


func icon() -> String:
	return "draw"


func apply(game, _domino, s: int) -> void:
	for i in value(s):
		var d = game.make_named(domino_name)
		if level > 1:
			d.set_level(level)
		d.origin = "created"
		d.extra_ephemeral = made_ephemeral
		d.roll_all(game.rng)
		if to_stack:
			game.stack.insert(game.rng.randi() % (game.stack.size() + 1), d)
			game._cache.clear()
			game.ui.float_text("p", "Shuffled into the draw pile")
			game.ui.refresh()
			await game.ui.pause(0.15)
			continue
		if not game.add_to_hand(d, "top"):
			break
		game.ui.refresh()
		await game.ui.pause(0.2)
