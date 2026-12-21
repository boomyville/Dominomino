extends PanelContainer
## The map screen (scenes/map_window.tscn): the RunMap of the act (game.map, see run_map.gd) drawn LANDSCAPE, left to right.
## You are shown it between nodes: at the start of a run, after the screen that follows a victory, and after a shop.
## The nodes you can go to are ringed in gold and pulse; click one and ask() returns its id. The node you are on is ringed in
## blue, the ones you have been to are faded, the rest are dark. The lines you walked are bright.
## Show domino stack and Inventory are here too (you equip what you bought before you move on).
## A new kind of node needs nothing here: its icon (images/map_icons/<icon>.png) and name come from RunMap.TYPES.

signal chosen(id)
signal stack_pressed
signal inventory_pressed

const RunMap = preload("res://scripts/run_map.gd")
const ScrollPager = preload("res://scripts/scroll_pager.gd")

const COL_W := 92.0          # distance between two columns
const ROW_H := 62.0          # distance between two lanes
const MARGIN_X := 44.0
const MARGIN_Y := 34.0
const ICON := 32.0           # the pictures are 32 x 32
const RING := 40.0           # the square drawn round a node (a little more than the picture)

const COL_DIM := Color(0.36, 0.38, 0.44)     # a line or ring you cannot use
const COL_WALKED := Color(0.91, 0.93, 0.96)      # the way you came
const COL_NEXT := Color(0.98, 0.82, 0.32)        # where you can go
const COL_HERE := Color(0.45, 0.8, 1.0)          # where you are

@onready var title_l: Label = %Title
@onready var info_l: Label = %Info
@onready var scroll: ScrollContainer = %Scroll
@onready var legend: HBoxContainer = %Legend
@onready var stack_b: Button = %StackButton
@onready var inv_b: Button = %InventoryButton
@onready var reroll_b: Button = %RerollButton           # debug: the nodes after the one you are on at random again
@onready var all_battles_b: Button = %AllBattlesButton   # debug: every node after the one you are on is a battle ...
@onready var all_shops_b: Button = %AllShopsButton       # ... a shop ...
@onready var all_events_b: Button = %AllEventsButton     # ... or an event

var _game = null
var canvas: Control = null
var buttons := {}            # node id -> its TextureButton
var _textures := {}          # type -> Texture2D (or null: a plain square is drawn)


class Canvas extends Control:
	## Draws the lines and rings under the node buttons.
	var win = null
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		if win == null or win._game == null:
			return
		var m = win._game.map
		var walked := {}
		for i in range(1, m.visited.size()):
			walked["%d>%d" % [m.visited[i - 1], m.visited[i]]] = true
		var next: Array = m.available()
		var pulse := 0.65 + 0.35 * sin(t * 4.0)
		for n in m.nodes:
			for to_id in n.next:
				var col: Color = win.COL_DIM
				var w := 2.0
				if walked.has("%d>%d" % [n.id, to_id]):
					col = win.COL_WALKED
					w = 3.0
				elif n.id == m.current and next.has(to_id):
					col = win.COL_NEXT
					w = 3.0
				draw_line(win.center_of(n.id), win.center_of(to_id), col, w)
		for n in m.nodes:
			var c: Vector2 = win.center_of(n.id)
			var ring := Rect2(c - Vector2(win.RING, win.RING) / 2.0, Vector2(win.RING, win.RING))
			if n.id == m.current:
				draw_rect(ring, win.COL_HERE, false, 3.0)
			elif next.has(n.id):
				draw_rect(ring, Color(win.COL_NEXT, pulse), false, 3.0)
			elif m.visited.has(n.id):
				draw_rect(ring, Color(win.COL_WALKED, 0.5), false, 2.0)


func _ready() -> void:
	visible = false
	canvas = Canvas.new()
	canvas.win = self
	canvas.set_process(false)       # it only animates (the pulse) while the map is asked for
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(canvas)
	ScrollPager.attach(scroll)
	stack_b.pressed.connect(func(): stack_pressed.emit())
	inv_b.pressed.connect(func(): inventory_pressed.emit())
	reroll_b.pressed.connect(_debug_reroll)
	all_battles_b.pressed.connect(_debug_all.bind(RunMap.BATTLE))
	all_shops_b.pressed.connect(_debug_all.bind(RunMap.SHOP))
	all_events_b.pressed.connect(_debug_all.bind(RunMap.EVENT))


## Show the map and wait for a node to be chosen. Returns its id.
func ask(game) -> int:
	show_map(game)
	visible = true
	canvas.set_process(true)
	var id: int = await chosen
	canvas.set_process(false)
	visible = false
	return id


## Build (or rebuild) everything from game.map.
func show_map(game) -> void:
	_game = game
	var m = game.map
	title_l.text = "ACT %d: CHOOSE YOUR PATH" % m.act
	var pl = game.pl
	info_l.text = "Floor %d of %d     HP %d / %d     Lives x%d     Gems %d" % [
			m.floor_no(), RunMap.COLS, pl.hp, pl.max_hp, game.lives, game.gems]
	for c in canvas.get_children():
		canvas.remove_child(c)
		c.queue_free()
	buttons.clear()
	canvas.custom_minimum_size = Vector2(MARGIN_X * 2.0 + (RunMap.COLS - 1) * COL_W, MARGIN_Y * 2.0 + (RunMap.LANES - 1) * ROW_H)
	var avail: Array = m.available()
	for n in m.nodes:
		var b := TextureButton.new()
		b.texture_normal = _texture(n.type)
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_SCALE
		b.custom_minimum_size = Vector2(ICON, ICON)
		b.size = Vector2(ICON, ICON)
		b.position = center_of(n.id) - Vector2(ICON, ICON) / 2.0
		var can: bool = avail.has(n.id)
		b.modulate = Color.WHITE if (can or n.id == m.current) else (Color(1, 1, 1, 0.45) if m.visited.has(n.id) else Color(0.55, 0.57, 0.63, 0.9))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW
		var kind: Dictionary = RunMap.TYPES[n.type]
		b.tooltip_text = "%s\n%s%s" % [kind.title, kind.text, "\nClick to go here." if can else ""]
		b.pressed.connect(_on_node_pressed.bind(n.id))
		canvas.add_child(b)
		buttons[n.id] = b
	_fill_legend()
	canvas.queue_redraw()
	call_deferred("_scroll_to_here")


## Debug: make the rest of the map again at random. The nodes you have been to and the one you are on stay.
func _debug_reroll() -> void:
	if _game == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_game.map.reroll_future(rng)
	show_map(_game)


## Debug: every node after the one you are on becomes this kind.
func _debug_all(type: String) -> void:
	if _game == null:
		return
	_game.map.set_future_type(type)
	show_map(_game)


## The middle of a node on the canvas: its column left to right, its lane top to bottom.
func center_of(id: int) -> Vector2:
	var n: Dictionary = _game.map.nodes[id]
	return Vector2(MARGIN_X + n.col * COL_W, MARGIN_Y + n.row * ROW_H)


func _on_node_pressed(id: int) -> void:
	if _game != null and _game.map.can_go(id):
		chosen.emit(id)


func _texture(type: String):
	if not _textures.has(type):
		var path: String = "res://images/map_icons/%s.png" % RunMap.TYPES[type].icon
		var tex = null
		if ResourceLoader.exists(path):
			tex = load(path)
		_textures[type] = tex if tex is Texture2D else null
	return _textures[type]


## One small picture and name for every kind of node, so you can tell them apart.
func _fill_legend() -> void:
	for c in legend.get_children():
		legend.remove_child(c)
		c.queue_free()
	for type in RunMap.TYPES:
		var pic := TextureRect.new()
		pic.texture = _texture(type)
		pic.custom_minimum_size = Vector2(24, 24)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		legend.add_child(pic)
		var l := Label.new()
		l.text = RunMap.TYPES[type].title
		legend.add_child(l)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(14, 0)
		legend.add_child(gap)


## A map wider than the window scrolls: bring the node you are on (or the first column) into view.
func _scroll_to_here() -> void:
	if _game == null or scroll == null:
		return
	var m = _game.map
	var x: float = MARGIN_X if m.current < 0 else center_of(m.current).x
	scroll.scroll_horizontal = maxi(0, int(x - scroll.size.x / 2.0))
