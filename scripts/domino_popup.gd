extends PanelContainer
## A small floating card of one domino (the info panel in a frame), for the dominoes a weapon adds: the info panel shows
## it when the pointer is over the name of the domino (a mouse) or when the name is clicked (a touch screen: a second
## click on the same name, or a click anywhere else, closes it). One popup lives in the root of the scene tree.

const InfoScene = preload("res://scenes/domino_info.tscn")

var info = null
var key := ""                 # the link it was opened for ("domino:Name:level")
var closed_key := ""          # the link a click outside closed, and when (msec): the tap that closes it must not open it again
var closed_at := -1000
var _opened_by_hover := false


func _ready() -> void:
	name = "DominoPopup"
	z_index = 200
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	info = InfoScene.instantiate()
	info.links_open_popup = false          # no popups inside the popup
	add_child(info)


## The popup of the shared instance (made on first use).
static func of(tree: SceneTree):
	var p = tree.root.get_node_or_null("DominoPopup")
	if p == null:
		p = load("res://scripts/domino_popup.gd").new()
		tree.root.add_child(p)
	return p


## Show the domino named in the link, next to the pointer. link is "domino:Name:level".
func open(game, link: String, at: Vector2, by_hover: bool) -> bool:
	var parts := link.split(":")
	if parts.size() < 3 or parts[0] != "domino":
		return false
	var d = game.make_named(parts[1])
	if d == null:
		return false
	d.set_level(int(parts[2]))
	key = link
	_opened_by_hover = by_hover
	info.show_domino(game, d)
	visible = true
	reset_size()
	var vp := get_viewport_rect().size
	global_position = Vector2(clampf(at.x + 14.0, 0.0, maxf(0.0, vp.x - size.x)), clampf(at.y + 14.0, 0.0, maxf(0.0, vp.y - size.y)))
	return true


func close() -> void:
	visible = false
	key = ""


## A click that is not on the popup closes it.
func _input(event: InputEvent) -> void:
	if visible and not _opened_by_hover and event is InputEventMouseButton and event.pressed and not get_global_rect().has_point(event.position):
		closed_key = key
		closed_at = Time.get_ticks_msec()
		close()
