extends "res://tests/harness.gd"
## Rewards, shops and the intro come from the seed and the place, not from how the last battle was played; the title
## screen takes a seed. Run: godot --headless -s tests/test_seed.gd

const Game = preload("res://scripts/game.gd")


func ids(a: Array) -> String:
	var out := []
	for d in a:
		out.append("%s %s" % [d.data.title, d.pips_text()])
	return ",".join(out)


func _initialize() -> void:
	var a := Game.new()
	a.new_game(4242, false)
	var b := Game.new()
	b.new_game(4242, false)
	b.rng.randi()          # a different battle played: the stream is somewhere else
	for i in 37:
		b.rng.randf()
	a.battle_no = 3
	b.battle_no = 3
	var ra := ids(a._begin_reward())
	var rb := ids(b._begin_reward())
	expect(ra == rb and ra != "", "the reward of a victory is the same for the same seed (%s)" % ra)
	expect(a.artifact_offered == b.artifact_offered, "and so is the artifact chance")

	for i in 11:
		b.rng.randi()
	a.reseed("shop", 5)
	b.reseed("shop", 5)
	a.shop = a.generate_shop()
	b.shop = b.generate_shop()
	expect(str(a.shop.size()) == str(b.shop.size()) and a.shop.size() > 0, "a shop stocks something")
	var sa := ""
	var sb := ""
	for it in a.shop:
		sa += str(it.get("name", it.get("price", ""))) + ";"
	for it in b.shop:
		sb += str(it.get("name", it.get("price", ""))) + ";"
	expect(sa == sb, "the shop is the same for the same seed")

	a.reseed("intro")
	b.rng.randi()
	b.reseed("intro")
	expect(a.rng.randi() == b.rng.randi(), "the intro starts from the seed")
	a.reseed("shop", 5)
	b.reseed("shop", 6)
	expect(a.rng.randi() != b.rng.randi(), "another place, another stream")
	var c := Game.new()
	c.new_game(4243, false)
	c.reseed("shop", 5)
	var d := Game.new()
	d.new_game(4242, false)
	d.reseed("shop", 5)
	expect(c.rng.randi() != d.rng.randi(), "another seed, another stream")

	# the title screen
	var t = load("res://scripts/title_screen.gd").new()
	root.add_child(t)
	await process_frame
	expect(t.chosen_seed() == -1, "an empty seed box picks a random seed")
	t.seed_edit.text = "12345"
	expect(t.chosen_seed() == 12345, "a number is the seed")
	t.seed_edit.text = " hello "
	var s1: int = t.chosen_seed()
	t.seed_edit.text = "hello"
	expect(s1 >= 0 and s1 == t.chosen_seed(), "text becomes the same seed every time")
	finish()
