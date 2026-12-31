extends Node
## The game's themes. Each slot holds a copy of a song picked in the Music studio. Run from the editor they are written to
## res://data/music (commit them, they ship with the game); in an exported game to user://music, which wins over res://.

const Song = preload("res://scripts/music/song.gd")
const MusicPlayer = preload("res://scripts/music/music_player.gd")
const SLOTS := {"title": "Title screen", "battle": "Battle", "shop": "Shop"}

var hud: Node
var player := MusicPlayer.new()
var slot := ""


static func dir() -> String:
	return "res://data/music" if OS.has_feature("editor") else "user://music"


static func path_of(name: String) -> String:
	var mine := "user://music/%s.json" % name
	return mine if FileAccess.file_exists(mine) else "res://data/music/%s.json" % name


static func assign(name: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir())
	var file := FileAccess.open("%s/%s.json" % [dir(), name], FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	return true


static func clear(name: String) -> void:
	DirAccess.remove_absolute("%s/%s.json" % [dir(), name])


func _ready() -> void:
	add_child(player)
	for v in player._voices:
		v[0].bus = "Music"     # Settings > General > Music


## Which theme belongs to what is on screen ("" = silence, also while the Music studio is open).
func wanted() -> String:
	if not get_tree().get_nodes_in_group("music_studio").is_empty():
		return ""
	if hud.title_screen.visible:
		return "title"
	if hud.shop_window.visible:
		return "shop"
	return "battle" if hud._game != null and hud._game.in_battle else ""


func _process(_delta: float) -> void:
	var now := wanted()
	if now == slot:
		return
	slot = now
	player.stop()
	if now == "" or not FileAccess.file_exists(path_of(now)):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path_of(now)))
	if data is Dictionary:
		player.song.from_dict(data)
		player.play()
