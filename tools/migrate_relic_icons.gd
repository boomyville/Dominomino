extends SceneTree
## Moves artifact and weapon PNGs (and their .import files) from img/icons/ to img/relics/, where they now belong.
## Helper icons stay in img/icons/. Files that are already in img/relics/ are left alone. Run from the project folder:
##   godot --headless -s tools/migrate_relic_icons.gd
const Icons = preload("res://scripts/icons.gd")
const Relics = preload("res://scripts/relics/relics.gd")


func _initialize() -> void:
	var from_dir := ProjectSettings.globalize_path(Icons.DIR)
	var to_dir := ProjectSettings.globalize_path(Icons.RELIC_DIR)
	DirAccess.make_dir_recursive_absolute(to_dir)
	var moved := 0
	for r in Relics.build() + Relics.build_weapons():
		var file := Icons.slug(r.title) + ".png"
		if not FileAccess.file_exists(from_dir + file) or FileAccess.file_exists(to_dir + file):
			continue
		DirAccess.rename_absolute(from_dir + file, to_dir + file)
		if FileAccess.file_exists(from_dir + file + ".import"):
			DirAccess.remove_absolute(from_dir + file + ".import")      # Godot rewrites it in the new folder
		moved += 1
	print("moved ", moved, " artifact / weapon icons to ", to_dir, " (open the project once so Godot imports them)")
	quit()
