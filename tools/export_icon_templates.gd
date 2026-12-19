extends SceneTree
## Writes the built-in pictures as PNGs you can paint over (black on transparent). Existing files are never
## overwritten. Run from the project folder:
##   godot --headless -s tools/export_icon_templates.gd
## HELPER icons (damage, shield, heal, first ...) go to the folder Icons.folder_for() picks (images/effect_icons/,
## indicator_icons/ or element_icons/) as <name>.png at Icons.SIZE (16x16).
## ARTIFACT icons go to images/artifact_icons/<relic name>.png and WEAPON icons to images/weapon_icons/<weapon name>.png
## at Icons.RELIC_SIZE (32x32). An artifact or weapon that already has a PNG in either folder is skipped.
const Icons = preload("res://scripts/icons.gd")
const Relics = preload("res://scripts/relics/relics.gd")


func _initialize() -> void:
	for dir in Icons.ICON_DIRS + Icons.RELIC_DIRS:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var helpers := 0
	for icon_name in Icons.all_names():
		if Icons.custom_texture(icon_name) != null:
			continue
		var path: String = ProjectSettings.globalize_path(Icons.folder_for(icon_name)) + icon_name + ".png"
		if FileAccess.file_exists(path):
			continue
		Icons.texture(icon_name).get_image().save_png(path)
		helpers += 1
	var relics := 0
	for r in Relics.build():
		relics += _export_relic(r, Icons.ARTIFACT_DIR)
	for r in Relics.build_weapons():
		relics += _export_relic(r, Icons.WEAPON_DIR)
	print("wrote ", helpers, " helper icons (", Icons.SIZE, "x", Icons.SIZE, ") to the icon folders in ", Icons.ROOT)
	print("wrote ", relics, " artifact / weapon icons (", Icons.RELIC_SIZE, "x", Icons.RELIC_SIZE, ") to ", Icons.ARTIFACT_DIR, " and ", Icons.WEAPON_DIR)
	quit()


## Writes one relic template into dir unless the relic already has a picture; returns 1 when it wrote one.
func _export_relic(r, dir: String) -> int:
	if Icons.relic_png(Icons.slug(r.title)) != null:
		return 0
	var path := ProjectSettings.globalize_path(dir) + Icons.slug(r.title) + ".png"
	if FileAccess.file_exists(path):
		return 0
	Icons.relic_texture(r).get_image().save_png(path)
	return 1
