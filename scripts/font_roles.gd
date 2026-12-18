extends Node

const UiThemes = preload("res://scripts/ui_themes.gd")


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is Control and not (node as Control).theme_type_variation.is_empty():
		call_deferred("_apply_font_role", node)


func _apply_font_role(node: Node) -> void:
	if not node is Control:
		return
	var control: Control = node
	var role := control.theme_type_variation
	if role.is_empty():
		return
	var FONT_THEME: Theme = UiThemes.build()
	if not FONT_THEME.has_font("font", role):
		push_error("Font role '%s' has no font in main_theme.tres" % role)
		return
	if not control.has_theme_font_override("font"):
		control.add_theme_font_override("font", FONT_THEME.get_font("font", role))
	if FONT_THEME.has_font_size("font_size", role) and not control.has_theme_font_size_override("font_size"):
		control.add_theme_font_size_override("font_size", FONT_THEME.get_font_size("font_size", role))
	# a colour set by a scene or a script stays; the one this function set follows the theme (restyle_all)
	if FONT_THEME.has_color("font_color", role) and (not control.has_theme_color_override("font_color") or control.has_meta("role_color")):
		control.add_theme_color_override("font_color", FONT_THEME.get_color("font_color", role))
		control.set_meta("role_color", true)


## The theme was changed: every control with a text role takes the new colour.
func restyle_all(from: Node) -> void:
	if from is Control and not (from as Control).theme_type_variation.is_empty() and (from as Control).has_meta("role_color"):
		_apply_font_role(from)
	for c in from.get_children():
		restyle_all(c)
