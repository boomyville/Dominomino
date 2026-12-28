extends "res://tests/harness.gd"
## The hand's labels: two-word names on two lines, no badges on the picture, and an
## ephemeral domino's picture pulses.
##   godot --headless -s tests/test_hand_labels.gd

const Settings = preload("res://scripts/settings.gd")
const DominoArt = preload("res://scripts/domino_art.gd")
const DominoView = preload("res://scripts/domino_view.gd")


func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.4).timeout
	Settings.anim_speed = "medium"
	Settings.show_domino_names = true
	var g = main.game
	main.hud.hide_title()
	g.start_battle()
	main._refresh_ui()
	await create_timer(0.3).timeout
	var v = main.hud.views[0]
	var font: Font = v.get_theme_font("font", "CounterText")
	expect(DominoView.name_lines("Momentum Strike", font, 200.0) == ["Momentum", "Strike"], "two words take two lines even with room")
	expect(DominoView.name_lines("Slash+", font, 200.0) == ["Slash+"], "one word stays on one")

	var d = g.hand[0]
	d.pin = "top"
	d.upgrade()
	expect(d.display_name().ends_with("+") and not DominoArt.sides(d).has("tag"), "the name says +, the picture has no badge")
	var cream := Color(1, 1, 1)
	var seen := [DominoArt.name_color(d, cream)]
	d.upgrade()
	seen.append(DominoArt.name_color(d, cream))
	d.upgrade()
	seen.append(DominoArt.name_color(d, cream))
	for k in ["+", "++", "+++"]:
		expect(seen[["+", "++", "+++"].find(k)] == DominoArt.LEVEL_DARK[k] or d.max_level() < 4, "the name's colour goes by level: " + k)
	d.set_level(1)
	expect(DominoArt.name_color(d, cream) == cream, "level 1 keeps the normal colour")
	d.upgrade()
	d.extra_ephemeral = true
	main._refresh_ui()
	await process_frame
	expect(v.ephemeral and v.is_processing() and v.outline.style.get("hollow", v.outline.style == {}), "an ephemeral domino pulses, its outline is hollow")
	expect(is_equal_approx(DominoView.fade_alpha(0), 1.0) and is_equal_approx(DominoView.fade_alpha(900), 0.6), "between full and 60%")
	expect(v.self_modulate.a == 1.0, "the name and icons stay solid")
	Settings.anim_speed = "instant"
	expect(is_equal_approx(DominoView.fade_alpha(0), 0.6), "animations off: it stays faded")
	d.extra_ephemeral = false
	main._refresh_ui()
	await process_frame
	expect(v.ephemeral == d.data.ephemeral and v.is_processing() == d.data.ephemeral, "and stops when it is not ephemeral")
	finish()
