extends SceneTree
## Writes the built-in pictures as PNGs you can paint over (black on transparent). Existing files are never
## overwritten. Run from the project folder:
##   godot --headless -s tools/export_icon_templates.gd
## HELPER icons (damage, shield, heal, first ...) go to img/icons/<n>.png at Icons.SIZE (16x16).
## ARTIFACT and WEAPON icons go to img/relics/<relic name>.png at Icons.RELIC_SIZE (32x32).
## An artifact that already has a PNG in img/relics/ or in img/icons/ is skipped
## (tools/migrate_relic_icons.gd moves the old ones from img/icons/ to img/relics/).
const Icons = preload("res://scripts/icons.gd")
const Relics = preload("res://scripts/relics/relics.gd")


func _initialize() -> void:
	var icon_dir := ProjectSettings.globalize_path(Icons.DIR)
	var relic_dir := ProjectSettings.globalize_path(Icons.RELIC_DIR)
	DirAccess.make_dir_recursive_absolute(icon_dir)
	DirAccess.make_dir_recursive_absolute(relic_dir)
	var helpers := 0
	for icon_name in Icons.all_names():
		var path: String = icon_dir + icon_name + ".png"
		if FileAccess.file_exists(path):
			continue
		Icons.texture(icon_name).get_image().save_png(path)
		helpers += 1
	var relics := 0
	for r in Relics.build() + Relics.build_weapons():
		var file := Icons.slug(r.title) + ".png"
		if FileAccess.file_exists(relic_dir + file) or FileAccess.file_exists(icon_dir + file):
			continue
		Icons.relic_texture(r).get_image().save_png(relic_dir + file)
		relics += 1
	print("wrote ", helpers, " helper icons (", Icons.SIZE, "x", Icons.SIZE, ") to ", icon_dir)
	print("wrote ", relics, " artifact / weapon icons (", Icons.RELIC_SIZE, "x", Icons.RELIC_SIZE, ") to ", relic_dir)
	quit()
