extends "res://tests/harness.gd"
## The animation studio's effect browser (scripts/fx_gallery.gd): who uses which effect, picking one, and the step settings.
##   godot --headless -s tests/test_fx_gallery.gd

const FxGallery = preload("res://scripts/fx_gallery.gd")
const Actions = preload("res://scripts/anim/actions.gd")


func _initialize() -> void:
	await process_frame
	var use := FxGallery.usage_of([
		{"name": "A", "animation": ["slash", ["fx", "Hit1"], ["fx", "", {"tint": "red"}]], "animation_fast": [["fx", "Hit1"]]},
		{"name": "B", "animation": [["fx", "Hit1", {"wait": 8}]]}, {"name": "C"}])
	expect(use == {"Hit1": ["A", "B"]}, "usage lists each domino once, and a tint alone is no effect")
	expect(FxGallery.used_text([]) == "Not used yet.", "an unused effect says so")

	var tmp := "user://test_fx.tres"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("animations = [{\n\"loop\": false,\n\"name\": &\"play\",\n\"speed\": 15.0\n}]\n")
	f.close()
	expect(FxGallery.save_speed(tmp, 24) == "" and "\"speed\": 24.0\n}]" in FileAccess.get_file_as_string(tmp),
			"saving the speed changes that line")
	DirAccess.remove_absolute(tmp)

	# the effect Slash plays is picked in the studio, so it is read, not written here
	var mine := ""
	var all := FxGallery.usage_of(preload("res://scripts/dominoes.gd").CATALOGUE)
	for fx in all:
		if all[fx].has("Slash"):
			mine = fx
	var other := ""
	for fx in FxGallery.effects():
		if not all.has(fx) and not ("Slash" in fx):
			other = fx
			break
	expect(mine != "" and other != "", "Slash has an effect, and there is an unused one to try")

	var studio = load("res://scripts/anim_studio.gd").open_over(self)
	await process_frame
	var g = studio.gallery
	studio.browse_effects()
	await process_frame
	expect(g.visible and g.tiles.size() == FxGallery.effects().size() and g.tiles.size() > 50, "every effect has a tile")
	expect(g.usage.get(mine, []).has("Slash"), "Slash is listed for its effect")
	g.filter_o.select(1)
	g._filter()
	expect(not g.tiles[mine].visible and g.tiles[other].visible, "\"Not used yet\" hides the used ones")
	g.filter_o.select(0)
	g.search_e.text = "Slash"
	g._filter()
	expect(g.tiles[mine].visible and not g.tiles[other].visible, "a domino's name finds its effect")
	g.select(mine)
	expect("Slash" in g.used_l.text and "frames" in g.info_l.text, "the side shows who uses it")

	# Slash has an fx step: selected, it is replaced and keeps its settings
	studio.use_template("")                # its template as steps of its own, to edit them
	var names := func(): return studio.steps.map(func(s): return Actions.step_name(s))
	var at: int = names.call().find("fx")
	var count: int = studio.steps.size()
	studio.list.select(at)
	studio.use_effect(other)
	expect(studio.steps.size() == count and Actions.step_arg(studio.steps[at]) == other
			and Actions.step_opts(studio.steps[at]).get("wait") == "50%", "the selected effect step is replaced, its wait stays")
	expect("Not used" in studio.used_l.text, "the studio says whether it is used")

	studio.at_o.select(1)
	studio.off_x.value = 3
	studio.off_y.value = -5
	studio.flip_c.button_pressed = true
	studio.replace_step()
	var o: Dictionary = Actions.step_opts(studio.steps[at])
	expect(o.get("at") == "top" and o.get("offset") == [3, -5] and o.get("flip") == true, "spot, offset and flip go into the step")
	studio.at_o.select(0)
	studio._show_step(at)
	expect(studio.at_o.selected == 1 and studio.off_y.value == -5 and studio.flip_c.button_pressed, "and are read back")

	# with nothing selected a new step goes before the damage
	studio.steps = ["slash", "damage_enemy"]
	studio._fill(-1)
	studio.use_effect(other)
	expect(names.call() == ["slash", "fx", "damage_enemy"], "a new effect goes before the damage")
	studio.close()
	finish()
