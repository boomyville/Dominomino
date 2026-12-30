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
	expect(UiThemes.ORDER == ["felt", "walnut"] and UiThemes.SKIN_ORDER == ["walnut", "regal"], "two colour schemes and two borders")
	for id in UiThemes.ORDER:
		expect(UiThemes.NAMES.has(id) and UiThemes.PALETTES.has(id), "%s has a name and a palette" % id)
		var missing := []
		for k in NEEDED:
			if not UiThemes.PALETTES[id].has(k):
				missing.append(k)
		expect(missing.is_empty(), "%s palette has every key %s" % [id, missing])
	for sk in UiThemes.SKIN_ORDER:
		expect(UiThemes.SKIN_NAMES.has(sk) and UiThemes.SKINS.has(sk), "%s skin has a name and a row" % sk)
		expect(UiThemes._skin_source(sk) != null, "%s skin PNG can be read" % sk)
		var small: Image = UiThemes._sheet(UiThemes.SKINS[sk].control)
		expect(small != null and small.get_width() >= 2 * UiThemes.CONTROL_MARGIN + 1, "%s small sheet can be read" % sk)
		expect(UiThemes.build("felt", sk).get_icon("checked", "CheckBox").get_width() == 16, "%s: check boxes are made from it" % sk)
		for id in UiThemes.ORDER:
			var t := UiThemes.build(id, sk)
			expect(t.get_stylebox("normal", "Button") is StyleBoxTexture, "%s + %s: buttons have the border art" % [id, sk])
			expect(t.get_stylebox("panel", "WindowPanel") is StyleBoxTexture and t.get_stylebox("panel", "PanelContainer") is StyleBoxTexture, "%s + %s: windows and panels have it" % [id, sk])
			expect(t.has_font("font", "HeadingText") and t.has_font_size("font_size", "HeadingText"), "%s + %s keeps the fonts and text roles" % [id, sk])
			# every transparent pixel of the frame is filled: no hole in a window
			var tex: Texture2D = UiThemes._skin_texture(sk, id, false, UiThemes.PALETTES[id].panel)
			var img := tex.get_image()
			var holes := 0
			for y in img.get_height():
				for x in img.get_width():
					if img.get_pixel(x, y).a < 1.0:
						holes += 1
			expect(holes == 0, "%s + %s: the window frame is closed (%d holes)" % [id, sk, holes])
	expect(UiThemes.build("felt", "regal") != UiThemes.build("felt", "walnut"), "borders are different Themes")
	expect(UiThemes.build("walnut", "walnut") != UiThemes.build("felt", "walnut"), "colours are different Themes")
	expect(UiThemes.build("nonsense", "nonsense") == UiThemes.build(UiThemes.active, UiThemes.active_skin), "unknown ids fall back to the ones in use")
	# the colour swap: the walnut skin keeps its own colours on walnut, and takes the ramp on felt
	var a: Image = UiThemes._skin_texture("walnut", "walnut", false, Color.BLACK).get_image()
	var b: Image = UiThemes._skin_texture("walnut", "felt", false, Color.BLACK).get_image()
	expect(a.get_pixel(1, 40) == UiThemes._skin_source("walnut").get_pixel(97, 40) and a.get_pixel(1, 40) != b.get_pixel(1, 40), "the walnut skin is colour swapped for felt only")
	var before := Settings.ui_theme
	Settings.set_ui_theme("nonsense")
	Settings.set_ui_skin("nonsense")
	expect(Settings.ui_theme == before and Settings.ui_skin == UiThemes.active_skin, "unknown ids are ignored")
	Settings.set_ui_theme("walnut")
	Settings.set_ui_skin("regal")
	expect(Settings.ui_theme == "walnut" and UiThemes.active == "walnut" and Settings.ui_skin == "regal" and UiThemes.active_skin == "regal", "the setters change them")
	Settings.ui_theme = "felt"
	Settings.ui_skin = "walnut"
	Settings.load_settings()
	expect(Settings.ui_theme == "walnut" and Settings.ui_skin == "regal", "both are saved and loaded")
	Settings.set_ui_theme("felt")
	Settings.set_ui_skin("walnut")


func test_hud() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	var hud = main.hud
	expect(hud.theme == UiThemes.build("felt", "walnut"), "the HUD starts with the saved look")
	Settings.set_ui_theme("walnut")
	hud.settings_window.changed.emit()
	expect(hud.theme == UiThemes.build("walnut", "walnut"), "changing the colours puts them on the HUD")
	Settings.set_ui_skin("regal")
	hud.settings_window.changed.emit()
	expect(hud.theme == UiThemes.build("walnut", "regal"), "changing the border puts it on the HUD")
	var p: Dictionary = UiThemes.pal("walnut")
	expect(hud.dim.color == p.dim, "the dim behind the windows follows the colours")
	var round_b = null
	for b in hud.find_children("*", "Button", true, false):
		if b.has_method("restyle"):
			round_b = b
			break
	expect(round_b != null and (round_b.get_theme_stylebox("normal") as StyleBoxFlat).border_color == p.border, "round buttons follow the colours")
	expect(hud.settings_window.theme_type_variation == &"WindowPanel", "windows ask for the window frame")
	hud.settings_window.open(null, false)
	expect(hud.settings_window._theme_buttons["walnut"].button_pressed and hud.settings_window._skin_buttons["regal"].button_pressed, "the Settings window shows what is in use")
	hud.settings_window._on_theme("felt")
	hud.settings_window._on_skin("walnut")
	expect(hud.theme == UiThemes.build("felt", "walnut") and Settings.ui_theme == "felt" and Settings.ui_skin == "walnut", "pressing the buttons switches at once")
