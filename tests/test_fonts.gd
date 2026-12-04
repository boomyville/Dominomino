extends SceneTree
## Checks the shared UI font roles. Run:
##   godot --headless -s tests/test_fonts.gd

var fails := 0
var checks := 0
const DominoText = preload("res://scripts/domino_text.gd")


func expect(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func _initialize() -> void:
	var theme: Theme = load("res://themes/main_theme.tres")
	expect(theme.default_font.resource_path == "res://fonts/MicroWhite.fnt",
			"body text uses MicroWhite")
	expect(theme.get_font("normal_font", "RichTextLabel").resource_path == "res://fonts/MicroWhite.fnt",
			"rich descriptions use the white Micro atlas")
	var atlas := Image.load_from_file("res://fonts/MicroWhite.png")
	var atlas_is_white := atlas != null
	if atlas_is_white:
		for y in range(atlas.get_height()):
			for x in range(atlas.get_width()):
				var pixel := atlas.get_pixel(x, y)
				if pixel.a > 0.0 and (pixel.r < 1.0 or pixel.g < 1.0 or pixel.b < 1.0):
					atlas_is_white = false
					break
			if not atlas_is_white:
				break
	expect(atlas_is_white, "white Micro atlas supports theme tinting")
	expect(theme.get_font("font", "CounterText").resource_path == "res://fonts/Nano.fnt",
			"counter role uses Nano")
	expect(theme.get_font("font", "HeadingText").resource_path == "res://fonts/White.fnt",
			"heading role uses White")
	expect(theme.get_color("font_color", "Label") == Color.WHITE,
			"regular text is white")
	expect(theme.get_color("font_color", "Button") == Color.WHITE,
			"button text is white")
	expect(theme.get_color("font_disabled_color", "Button") == Color.WHITE,
			"disabled button text is white")
	expect(theme.get_color("font_hover_color", "Button") == Color.WHITE,
			"hovered button text is white")
	expect(theme.get_color("font_color", "ProgressBar") == Color.WHITE,
			"progress text is white")
	expect(theme.get_color("default_color", "RichTextLabel") == Color.WHITE,
			"descriptions are white")
	expect(theme.get_color("font_color", "CounterText") == Color.WHITE,
			"counter text is white")
	expect(theme.get_color("font_color", "HeadingText") == Color.WHITE,
			"heading text is white")
	expect(theme.get_color("font_color", "DisplayHeading") == Color.WHITE,
			"display headings are white")
	expect(theme.get_color("font_color", "SmallHeadingText") == Color.WHITE,
			"small headings are white")

	var glossary := RichTextLabel.new()
	DominoText.fill_status(glossary, "boost")
	expect(glossary.get_theme_font("normal_font").resource_path == "res://fonts/Nano.fnt",
			"glossary descriptions use Nano")
	expect(glossary.get_theme_font("bold_font").resource_path == "res://fonts/Nano.fnt",
			"glossary names use Nano")
	glossary.free()

	var font_roles: Node = root.get_node("FontRoles")
	var counter := Label.new()
	counter.theme_type_variation = &"CounterText"
	root.add_child(counter)
	font_roles.call("_apply_font_role", counter)
	expect(counter.get_theme_font("font").resource_path == "res://fonts/Nano.fnt",
			"counter controls use Nano")
	expect(counter.get_theme_font_size("font_size") == 11,
			"counter controls use compact size")
	expect(counter.get_theme_color("font_color") == theme.get_color("font_color", "CounterText"),
			"counter controls use their role color")

	var heading := Label.new()
	heading.theme_type_variation = &"HeadingText"
	root.add_child(heading)
	font_roles.call("_apply_font_role", heading)
	expect(heading.get_theme_font("font").resource_path == "res://fonts/White.fnt",
			"heading controls use White")
	expect(heading.get_theme_font_size("font_size") == 20,
			"heading controls use heading size")

	var custom_size := Label.new()
	custom_size.theme_type_variation = &"HeadingText"
	custom_size.add_theme_font_size_override("font_size", 18)
	custom_size.add_theme_color_override("font_color", Color(0.7, 0.2, 0.2, 1))
	root.add_child(custom_size)
	font_roles.call("_apply_font_role", custom_size)
	expect(custom_size.get_theme_font_size("font_size") == 18,
			"explicit font sizes remain unchanged")
	expect(custom_size.get_theme_color("font_color") == Color(0.7, 0.2, 0.2, 1),
			"explicit font colors remain unchanged")

	print("CHECKS: ", checks, "  FAILURES: ", fails)
	counter.free()
	heading.free()
	custom_size.free()
	quit(fails)
