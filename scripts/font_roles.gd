extends Node

const FONT_THEME: Theme = preload("res://themes/main_theme.tres")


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
	if not FONT_THEME.has_font("font", role):
		push_error("Font role '%s' has no font in main_theme.tres" % role)
		return
	if not control.has_theme_font_override("font"):
		control.add_theme_font_override("font", FONT_THEME.get_font("font", role))
	if FONT_THEME.has_font_size("font_size", role) and not control.has_theme_font_size_override("font_size"):
		control.add_theme_font_size_override("font_size", FONT_THEME.get_font_size("font_size", role))
	if FONT_THEME.has_color("font_color", role) and not control.has_theme_color_override("font_color"):
		control.add_theme_color_override("font_color", FONT_THEME.get_color("font_color", role))
