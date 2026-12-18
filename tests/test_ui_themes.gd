extends "res://tests/harness.gd"
## Tests for the UI themes (scripts/ui_themes.gd): every theme builds, the setting is saved and unknown ids are ignored,
## and the HUD puts the chosen theme on itself and on the round buttons. Run:
##   godot --headless -s tests/test_ui_themes.gd

const Settings = preload("res://scripts/settings.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")

const NEEDED := ["bg", "hover", "press", "dis", "panel", "field", "border", "border_hi", "border_press", "border_dis", "text", "text_press",
		"text_dis", "heading", "fill", "bar_bg", "clear", "dim", "hint_bg", "hint_bar", "hint_text", "toast_info", "toast_warn", "radius", "bw", "pad", "shadow"]


func _initialize() -> void:
	test_palettes()
	await test_hud()
	finish()


func test_palettes() -> void:
	expect(UiThemes.ORDER.size() >= 4 and UiThemes.ORDER[0] == "classic", "classic first, and at least 3 more themes")
	for id in UiThemes.ORDER:
		expect(UiThemes.NAMES.has(id) and UiThemes.PALETTES.has(id), "%s has a name and a palette" % id)
		var missing := []
		for k in NEEDED:
			if not UiThemes.PALETTES[id].has(k):
				missing.append(k)
		expect(missing.is_empty(), "%s palette has every key %s" % [id, missing])
		var t := UiThemes.build(id)
		expect(t.has_stylebox("normal", "Button") and t.has_stylebox("panel", "PanelContainer"), "%s builds a theme with buttons and panels" % id)
		expect(t.has_font("font", "HeadingText") and t.has_font_size("font_size", "HeadingText"), "%s keeps the fonts and text roles" % id)
	expect(UiThemes.build("ebony") != UiThemes.build("classic"), "themes are different objects")
	expect(UiThemes.build("nonsense") == UiThemes.build(UiThemes.active), "an unknown id falls back to the active theme")
	var before := Settings.ui_theme
	Settings.set_ui_theme("nonsense")
	expect(Settings.ui_theme == before, "an unknown theme id is ignored")
	Settings.set_ui_theme("walnut")
	expect(Settings.ui_theme == "walnut" and UiThemes.active == "walnut", "set_ui_theme changes it")
	Settings.ui_theme = "classic"
	Settings.load_settings()
	expect(Settings.ui_theme == "walnut", "the theme is saved and loaded")
	Settings.set_ui_theme("classic")


func test_hud() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var hud = main.hud
	expect(hud.theme == UiThemes.build("classic"), "the HUD starts with the saved theme")
	Settings.set_ui_theme("ebony")
	hud.settings_window.changed.emit()
	expect(hud.theme == UiThemes.build("ebony"), "changing the theme puts it on the HUD")
	var p: Dictionary = UiThemes.pal("ebony")
	expect(hud.dim.color == p.dim, "the dim behind the windows follows the theme")
	var round_b = null
	for b in hud.find_children("*", "Button", true, false):
		if b.has_method("restyle"):
			round_b = b
			break
	expect(round_b != null and (round_b.get_theme_stylebox("normal") as StyleBoxFlat).border_color == p.border, "round buttons follow the theme")
	hud.settings_window.open(null, false)
	expect(hud.settings_window._theme_buttons["ebony"].button_pressed, "the Settings window shows the theme in use")
	hud.settings_window._on_theme("felt")
	expect(hud.theme == UiThemes.build("felt") and Settings.ui_theme == "felt", "pressing a theme button switches at once")
	Settings.set_ui_theme("classic")
	hud.settings_window.changed.emit()
	expect(hud.theme == UiThemes.build("classic"), "and back to classic")
