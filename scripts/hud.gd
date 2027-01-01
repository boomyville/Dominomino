extends Control
## The whole on-screen interface, built from containers in scenes/hud.tscn:
##   corners      enemy tag + its lives + domino info (top left), your tag + lives + energy (top right), hint (bottom left)
##   bottom bar   stats, OK / Cancel, End turn and Reset
##   tray         the hand: one DominoView per domino
##   tags         HP / shield / status / intent over each character
##   floats       numbers that float up and fade
##   fly layer    dominoes flying into the hand (draw, added) or off the screen (discard)
##   windows      pick window and game over window
##   modal layer  settings, domino stack, inventory and the screen between battles (blocks the game below)
## main.gd tells it what to show with refresh(); it tells main.gd what the player did with signals.

signal watch_requested(saved: Dictionary)
signal sandbox_requested
signal versus_requested(cfg: Dictionary)
signal end_turn_pressed
signal ok_pressed
signal cancel_pressed
signal new_game_pressed
signal title_new_game_pressed
signal character_chosen(id: String, seed_value: int)
signal title_load_game_pressed
signal quit_pressed
signal menu_pressed
signal recentre_pressed
signal end_battle_pressed
signal debug_add_to_hand(type_id: int, level: int)
signal restart_battle_pressed
signal rewind_turn_pressed
signal hint_chosen(steps: Array)
signal rotate_pressed
signal domino_tapped(view)
signal domino_drag_started(view)
signal domino_drag_moved(view, pos)
signal domino_drag_released(view, pos)
signal domino_rotate_requested(view)

const FpsLabel = preload("res://scripts/fps_label.gd")
const DominoViewScene = preload("res://scenes/domino_view.tscn")
const FloatingText = preload("res://scripts/floating_text.gd")
const StatusPopup = preload("res://scripts/status_popup.gd")
const DominoText = preload("res://scripts/domino_text.gd")
const Icons = preload("res://scripts/icons.gd")
const Settings = preload("res://scripts/settings.gd")
const DominoCreator = preload("res://scripts/domino_creator.gd")
const DominoChat = preload("res://scripts/domino_chat.gd")
const AnimStudio = preload("res://scripts/anim_studio.gd")
const FxViewer = preload("res://scripts/fx_viewer.gd")
const GameMusic = preload("res://scripts/music/game_music.gd")
const MusicStudio = preload("res://scripts/music/music_studio.gd")
const SoundStudio = preload("res://scripts/sfx/sound_studio.gd")
const RelicCreator = preload("res://scripts/relic_creator.gd")
const EnemyCreator = preload("res://scripts/enemy_creator.gd")
const EventEditor = preload("res://scripts/event_editor.gd")
const FlyingDomino = preload("res://scripts/flying_domino.gd")
const EnergyBadge = preload("res://scripts/energy_badge.gd")
const LivesView = preload("res://scripts/lives_view.gd")
const StatusCards = preload("res://scripts/status_cards.gd")
const ToastStack = preload("res://scripts/toast_stack.gd")
const UiThemes = preload("res://scripts/ui_themes.gd")
const POPUP_DROP := 30.0       # popups start this far below the point above a character's head
const POPUP_MIN_Y := 64.0      # a popup never starts higher on the screen than this (an enemy's head can be at the top edge)
const POPUP_GAP := 0.8         # the next popup over a character starts when the one before it is this far through its life
const CORNER := 8.0            # the tags, lives and energy sit this far from the corners of the screen
const DominoArt = preload("res://scripts/domino_art.gd")
const FLIGHT_SEC := 0.5        # one flight at medium speed (the setting scales it)
const STAGGER_SEC := 0.08      # dominoes that arrive together leave this far apart
const HAND_PEEK := 40.0        # how much of the tray stays on screen while it is lowered (let go there to put the domino back)
# The slanted hand (_layout_hand): a domino is SLANT_W x zoom wide; neighbours stand a tile width apart while that fits,
# else closer, with SLANT_GAP_MAX .. SLANT_GAP_MIN px (measured across) of table between them.
const SLANT_W := 48.0
const SLANT_GAP_MAX := 8.0
const SLANT_GAP_MIN := 2.0
const HAND_EDGE := 2.0         # kept free at each side of the screen
const HAND_SLIDE_SEC := 0.15   # lowering / raising the tray at medium speed
const INFO_GAP := 12.0         # between a domino of the hand and its card
const TAG_FADE := 0.3          # tags are this opaque while a domino is selected

@onready var hint_l: Label = %HintLabel
@onready var restart_b = %RestartButton
@onready var rewind_b = %RewindButton
@onready var hint_window = %HintWindow
@onready var victory_window = %VictoryWindow
@onready var shop_window = %ShopWindow
@onready var info_window = %InfoWindow
@onready var settings_b = %SettingsButton
@onready var info_b = %InfoButton
@onready var recentre_b = %RecentreButton
@onready var log_window = %BattleLogWindow
@onready var title_screen = %TitleScreen
const CharacterSelect = preload("res://scripts/character_select.gd")
var character_select
var _select_seed := -1
@onready var library_window = %LibraryWindow
@onready var sim_window = %SimWindow
@onready var upgrade_window = %UpgradeWindow
@onready var fly_layer: Control = %FlyLayer
@onready var modal_layer: Control = %ModalLayer
@onready var dim: ColorRect = %Dim
@onready var settings_window = %SettingsWindow
@onready var stack_window = %StackWindow
@onready var inventory_window = %InventoryWindow
@onready var intermission_window = %IntermissionWindow
@onready var map_window = %MapWindow
@onready var event_window = %EventWindow
@onready var actions: HBoxContainer = %Actions
@onready var bottom_box: Control = $Layout/BottomMargin   # the bar of buttons above the tray: it rides on top of the tray
var rotate_b: Button = null
var status_cards := StatusCards.new()
var _cards_tag: Control = null       # the tag whose status cards are open
var _pop_foe = null                  # the enemy the status flashes are about
var _eat_release := false            # the click that opened the cards is not for the board
var _status_queue: Array = []   # [{who, icon, text, plain}] popups waiting for their turn (queue_status, queue_text)
var _status_next := {}          # who -> the time (ms) the next one may pop up
var _info_index := -1          # the domino of the hand the card is about
var _tray_zoom := 2.0         # how big the hand's dominoes are drawn (the dragged one follows suit)
@onready var cancel_b: Button = %CancelButton
@onready var ok_b: Button = %OkButton
@onready var end_b: Button = %EndTurnButton
@onready var tray: PanelContainer = %Tray
@onready var hand_box: HBoxContainer = %Hand
@onready var enemy_tag = %EnemyTag
@onready var player_tag = %PlayerTag
@onready var floats: Control = %Floats
@onready var pick_window = %PickWindow
var _hover := -1        # the hand tile the pointer is over (-1 = none)
@onready var reward_window = %RewardWindow
@onready var game_over = %GameOver
@onready var flash_rect: ColorRect = %FlashRect
@onready var ghost = %Ghost

var energy_badge: Control = null     # your energy as a number in a circle, under your tag (top right)
var lives_view: Control = null       # your lives as hearts, under your tag (top right)
var foe_lives_view: Control = null   # the enemy's lives as hearts, under the enemy tag (top left)
var _anchor_c := Vector2.ZERO        # just above each character's head: where its floating numbers start
var _anchor_p := Vector2.ZERO
var dot_tex: Texture2D = null       # the 2x2 pip image, set by main.gd
var views: Array = []                # the DominoViews in the tray, in hand order
var last_play := 0
var toast_stack: Control = null     # short messages above the hint line (toast_stack.gd)
var _hint_tween: Tween = null
var _hint := ""                   # what the hint line says: what to do next
var _info := ""                   # what the tile or marked domino under the pointer does (main.gd): said in place of the hint
var flash_t0 := -100000
var _game = null
var intro := false                   # the opening of a battle is playing (main.gd battle_intro): the battle's parts are hidden
var _banner: PanelContainer = null   # the message of that opening
var _pending := false
var _last_st := {}
var _tray_drop := 0.0:                # how far (px) the tray is below its place right now
	set(v):
		_tray_drop = v
		_place_tray()
var _tray_lowered := false            # where the tray is heading
var _tray_tween: Tween = null
var _left_hand := false               # the dragged domino has been above the tray
var _next_caps := 0
var _entering: Array = []            # [{d, from}] dominoes that just went into the hand, waiting for refresh()
var _anim_locked := {}               # Domino -> true while its flying copy is arriving (its slot is locked)
var _flying := {}                    # Domino -> its FlyingDomino


func _ready() -> void:
	var music := GameMusic.new()
	music.hud = self
	add_child(music)
	Settings.load_settings()
	Settings.apply_display(true)
	# the container puts the tray back in its place whenever it sorts, so the drop is applied again after that
	tray.get_parent().sort_children.connect(_place_tray)
	energy_badge = EnergyBadge.new()
	lives_view = LivesView.new()
	foe_lives_view = LivesView.new()
	for c in [energy_badge, lives_view, foe_lives_view]:
		enemy_tag.get_parent().add_child(c)
	add_child(status_cards)
	move_child(status_cards, floats.get_index())
	add_child(FpsLabel.new())
	toast_stack = ToastStack.new()
	add_child(toast_stack)
	move_child(toast_stack, floats.get_index() + 1)    # above the board and the tags, below the windows
	# the statuses stand under their tag, not inside its box (_place_under_tags)
	for tag in [enemy_tag, player_tag]:
		tag.status.get_parent().remove_child(tag.status)
		tag.get_parent().add_child(tag.status)
	info_window.set_compact()
	_apply_ui_theme()
	settings_b.pressed.connect(open_settings)
	restart_b.pressed.connect(func(): restart_battle_pressed.emit())
	rewind_b.pressed.connect(func(): rewind_turn_pressed.emit())
	shop_window.closed.connect(_on_shop_closed)
	info_b.pressed.connect(func(): open_info("draw"))
	stack_window.tabs.picked.connect(open_info)
	inventory_window.tabs.picked.connect(open_info)
	hint_window.info_tabs.picked.connect(open_info)
	hint_window.show_pressed.connect(func(steps: Array): hint_chosen.emit(steps))
	recentre_b.pressed.connect(func(): recentre_pressed.emit())
	settings_window.end_battle_pressed.connect(func():
		settings_window.close()
		end_battle_pressed.emit())
	settings_window.log_pressed.connect(open_battle_log)
	settings_window.debug_add_pressed.connect(func(type_id: int, level: int):
		settings_window.close()
		debug_add_to_hand.emit(type_id, level))
	settings_window.create_domino_pressed.connect(func():
		settings_window.close()
		DominoCreator.of(get_tree()).open(_game))
	settings_window.reset_pressed.connect(func():
		settings_window.close()
		new_game_pressed.emit())
	settings_window.menu_pressed.connect(func():
		settings_window.close()
		menu_pressed.emit())
	log_window.closed.connect(_sync_modal)
	title_screen.new_game_pressed.connect(func(): title_new_game_pressed.emit())
	character_select = CharacterSelect.new()
	title_screen.get_parent().add_child(character_select)
	character_select.chosen.connect(func(id: String): character_chosen.emit(id, _select_seed))
	title_screen.load_game_pressed.connect(func(): title_load_game_pressed.emit())
	title_screen.quit_pressed.connect(func(): quit_pressed.emit())
	title_screen.settings_pressed.connect(open_settings)
	title_screen.create_domino_pressed.connect(func(): DominoCreator.of(get_tree()).open(_game))
	title_screen.domino_chat_pressed.connect(func(): DominoChat.open_over(get_tree(), _game))
	title_screen.library_pressed.connect(open_library)
	title_screen.simulator_pressed.connect(open_simulator)
	title_screen.battle_sandbox_pressed.connect(func(): sandbox_requested.emit())
	title_screen.anim_studio_pressed.connect(func(): AnimStudio.open_over(get_tree()))
	title_screen.fx_viewer_pressed.connect(func(): FxViewer.open_over(get_tree()))
	title_screen.music_studio_pressed.connect(func(): MusicStudio.open_over(get_tree()))
	title_screen.sound_studio_pressed.connect(func(): SoundStudio.open_over(get_tree()))
	title_screen.enemy_creator_pressed.connect(func(): EnemyCreator.open_over(get_tree()))
	title_screen.relic_creator_pressed.connect(func(): RelicCreator.open_over(get_tree()))
	title_screen.event_editor_pressed.connect(func(): EventEditor.open_over(get_tree()))
	library_window.closed.connect(_sync_modal)
	sim_window.closed.connect(_sync_modal)
	sim_window.watch_requested.connect(func(saved):
		sim_window.close()
		watch_requested.emit(saved))
	sim_window.versus_requested.connect(func(cfg):
		sim_window.close()
		versus_requested.emit(cfg))
	upgrade_window.closed.connect(_sync_modal)
	settings_window.changed.connect(_on_settings_changed)
	for w in [settings_window, stack_window, inventory_window, hint_window]:
		w.closed.connect(_sync_modal)
	intermission_window.stack_pressed.connect(func(): open_stack(_game, false))
	intermission_window.inventory_pressed.connect(func(): open_inventory(_game))
	map_window.stack_pressed.connect(func(): open_stack(_game, false))
	map_window.inventory_pressed.connect(func(): open_inventory(_game))
	# A selected domino gets a Rotate button, on every device (clicking / tapping the domino again does the same, but a
	# finger is not always read as a tap). It lives in the OK / Cancel bar, which shows OK / Cancel for a domino on the board instead.
	rotate_b = Button.new()
	rotate_b.text = "Rotate"
	rotate_b.custom_minimum_size = Vector2(110, 30)
	rotate_b.focus_mode = Control.FOCUS_NONE
	rotate_b.pressed.connect(func(): rotate_pressed.emit())
	actions.add_child(rotate_b)
	actions.move_child(rotate_b, 0)
	cancel_b.pressed.connect(func(): cancel_pressed.emit())
	ok_b.pressed.connect(func(): ok_pressed.emit())
	end_b.pressed.connect(func(): end_turn_pressed.emit())
	game_over.new_game_pressed.connect(func(): new_game_pressed.emit())
	ghost.visible = false
	last_play = Time.get_ticks_msec()


## Show the current game. st = {sel, pending, drag_index, pending_index}.
func refresh(game, st: Dictionary) -> void:
	_game = game
	_last_st = st
	_pending = st.pending
	energy_badge.set_value(game.energy)
	lives_view.set_lives(game.lives)
	foe_lives_view.set_lives(game.foe.lives)
	restart_b.disabled = game.busy != 0 and not game.ended
	rewind_b.visible = game.has_rewind()
	rewind_b.disabled = not game.can_rewind_turn() or st.pending
	if game.busy == 2:
		_hint = "Resolving effects"
		if game.play_queue.size() > 1:
			_hint += " (%d waiting)" % (game.play_queue.size() - 1)
		if game.end_turn_requested:
			_hint += ", then your turn ends"
		elif game.can_queue():
			_hint += ": you can play on"
	elif game.busy == 3:
		_hint = "Victory!"
	elif game.busy != 0:
		_hint = "Computer turn"
	elif st.pending:
		_hint = "Tap the domino or press OK to place it"
	elif st.get("kb_hint", "") != "":
		_hint = st.kb_hint
	elif st.drag_index >= 0:
		_hint = "Right-click or second finger to rotate"
	elif st.sel >= 0:
		_hint = "Tap it again to rotate, or drag it onto the board." if DisplayServer.is_touchscreen_available() else "Tap to rotate. Drag onto the board."
	elif not game.ended and not game.playable_any():
		_hint = "No playable dominoes: end your turn"
	else:
		_hint = "Select a domino"
	_set_hint_text(_shown_hint())
	_sync_battle_visible(game)
	if intro:
		return                    # (dominoes drawn for the first hand wait, and fly in when the opening is over)
	if st.drag_index < 0:
		_left_hand = false
	set_hand_lowered(game.in_battle and (st.drag_index >= 0 or st.get("keep_hand_low", false)))
	if not game.in_battle:
		_sync_tray(game, st)      # (the hand is empty: this takes the tiles away)
		return
	_sync_info(game, st)
	var can_rotate: bool = not st.pending and st.sel >= 0 and st.drag_index < 0 and game.can_queue()
	actions.visible = st.pending or can_rotate
	rotate_b.visible = can_rotate
	cancel_b.visible = st.pending
	ok_b.visible = st.pending
	end_b.disabled = not game.can_queue() or st.pending
	_sync_tray(game, st)
	update_tags(game, st)


## The parts of the screen that only make sense in a battle are hidden while none is going (title screen, boons, rewards,
## the shop, the screen between battles). Lives and the settings button stay.
func _sync_battle_visible(game) -> void:
	var on: bool = game.in_battle and not intro
	settings_b.visible = not intro
	toast_stack.visible = not intro
	for c in [hint_l, info_b, energy_badge, end_b, tray, restart_b, enemy_tag, player_tag, foe_lives_view]:
		c.visible = on
	if not on:
		actions.visible = false
		rewind_b.visible = false
		recentre_b.visible = false
		info_window.visible = false
		ghost.visible = false
		close_status_cards()


## A message in a box across the lower part of the screen (the opening of a battle).
func show_banner(text: String) -> void:
	hide_banner()
	_banner = PanelContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_child(label)
	add_child(_banner)
	var vp := get_viewport_rect().size
	_banner.size = Vector2(vp.x * 0.6, 56.0)
	_banner.position = Vector2(vp.x * 0.2, vp.y - 96.0).round()


func hide_banner() -> void:
	if _banner != null:
		_banner.queue_free()
		_banner = null


## The info panel shows the domino the pointer is over, else the selected one.
func _sync_info(game, st: Dictionary) -> void:
	var idx: int = _hover if _hover >= 0 and st.drag_index < 0 else st.sel
	# (not while a domino is dragged or waits on the board: the card would be in the way)
	var show_info: bool = idx >= 0 and idx < game.hand.size() and not game.ended and game.can_queue() \
			and st.drag_index < 0 and not st.pending
	info_window.visible = show_info
	_info_index = idx if show_info else -1
	if show_info:
		info_window.show_domino(game, game.hand[idx], idx)
		_place_info()


## The domino card stands on its domino, its keyword cards above it, and stays on the screen.
func _place_info() -> void:
	if not info_window.visible or _info_index < 0 or _info_index >= views.size():
		return
	info_window.reset_size()      # (as small as the card is now)
	var domino: Rect2 = views[_info_index].get_global_rect()
	var vp := get_viewport_rect().size
	var x := clampf(domino.get_center().x - info_window.size.x / 2.0, CORNER, vp.x - info_window.size.x - CORNER)
	info_window.global_position = Vector2(x, maxf(domino.position.y - info_window.size.y - INFO_GAP, CORNER)).round()


func _hover_view(v) -> void:
	_hover = views.find(v)
	if _game != null:
		_sync_info(_game, _last_st)


func _unhover_view(v) -> void:
	if views.find(v) == _hover:
		_hover = -1
		if _game != null:
			_sync_info(_game, _last_st)


## How big the dominoes of the hand are drawn: as big as on the board (2), smaller when the hand is so long that they
## would not fit in the width of the screen. The slanted hand never shrinks: its dominoes move together instead (_layout_hand; the hand holds at most Game.MAXH).
func hand_zoom(count: int) -> float:
	if Settings.slant_hand:
		return 2.0
	var avail := get_viewport_rect().size.x - 48.0
	return clampf((avail / maxf(count, 1.0) - 8.0) / 48.0, 1.0, 2.0)


## The centre of a hand tile's domino, on the screen.
func _tile_center(v) -> Vector2:
	return v.global_position + v.domino_center()


## How far apart (between their middles) two slanted dominoes must be so that they just touch: a has angle ang_a and
## stands to the left of b.
static func slant_touch(ang_a: float, ang_b: float, zoom: float) -> float:
	var a := DominoArt.outline_points(Vector2.ZERO, ang_a, zoom, true)
	var b := DominoArt.outline_points(Vector2.ZERO, ang_b, zoom, true)
	var need := 0.0
	for p in a + b:
		var ra := _span_at(a, p.y)
		var rb := _span_at(b, p.y)
		if ra.x <= ra.y and rb.x <= rb.y:
			need = maxf(need, ra.y - rb.x)
	return need


## The leftmost (x) and rightmost (y) point of a convex polygon at height y; x > y when it does not reach that height.
static func _span_at(pts: PackedVector2Array, y: float) -> Vector2:
	var span := Vector2(INF, -INF)
	for i in pts.size():
		var p := pts[i]
		var q := pts[(i + 1) % pts.size()]
		if y < minf(p.y, q.y) or y > maxf(p.y, q.y):
			continue
		var xs := [p.x, q.x] if is_equal_approx(p.y, q.y) else [lerpf(p.x, q.x, (y - p.y) / (q.y - p.y))]
		for x in xs:
			span = Vector2(minf(span.x, x), maxf(span.y, x))
	return span


## Park the slanted dominoes of the hand. While they all fit a whole tile apart nothing changes. A longer hand moves them
## together, each pair by its own shape (a domino turned the other way needs more room), at full size. If even the smallest
## gap does not fit (a full hand with several dominoes turned the other way) every pair gives up the same few pixels.
func _layout_hand(game) -> void:
	var n: int = game.hand.size()
	if not Settings.slant_hand or n == 0:
		for v in views:
			v.set_slot(0.0, 0.0, 0.0, false)
		return
	var zoom: float = views[0].zoom
	var tile := 48.0 * zoom + 8.0
	var half := SLANT_W * zoom / 2.0
	var avail := get_viewport_rect().size.x - HAND_EDGE * 2.0
	var pitch: Array = []          # between the middles of domino i and i + 1
	if half * 2.0 + (n - 1) * tile <= avail:
		for i in n - 1:
			pitch.append(tile)
	else:
		var need: Array = []
		var total := half * 2.0
		for i in n - 1:
			need.append(slant_touch(game.hand[i].ang, game.hand[i + 1].ang, zoom))
			total += need[i]
		var gap := clampf((avail - total) / (n - 1), SLANT_GAP_MIN, SLANT_GAP_MAX)
		var over := 0.0
		for i in n - 1:
			pitch.append(need[i] + gap)
			total += gap
		over = maxf(total - avail, 0.0)
		for i in n - 1:
			pitch[i] = floorf(pitch[i] - over / (n - 1))
	for i in n:
		var before: float = pitch[i - 1] if i > 0 else tile
		var after: float = pitch[i] if i < n - 1 else tile
		var left := before / 2.0 if i > 0 else half
		var right := after / 2.0 if i < n - 1 else half
		var room := minf(before, after) - 4.0
		var is_crowded := minf(before, after) < tile
		views[i].set_slot(left + right, left, minf(room, tile), is_crowded)


func _sync_tray(game, st: Dictionary) -> void:
	while views.size() < game.hand.size():
		var v = DominoViewScene.instantiate()
		v.dot_tex = dot_tex
		hand_box.add_child(v)
		v.tapped.connect(func(view): domino_tapped.emit(view))
		v.drag_started.connect(func(view): domino_drag_started.emit(view))
		v.drag_moved.connect(func(view, pos): domino_drag_moved.emit(view, pos))
		v.drag_released.connect(func(view, pos): domino_drag_released.emit(view, pos))
		v.rotate_requested.connect(func(view): domino_rotate_requested.emit(view))
		v.mouse_entered.connect(_hover_view.bind(v))
		v.mouse_exited.connect(_unhover_view.bind(v))
		views.append(v)
	while views.size() > game.hand.size():
		var gone = views.pop_back()
		hand_box.remove_child(gone)
		gone.queue_free()
	_start_entries(game)
	var zoom := hand_zoom(game.hand.size())
	_tray_zoom = zoom
	for v in views:
		v.zoom = zoom
	_layout_hand(game)
	for i in game.hand.size():
		var locked: bool = _anim_locked.has(game.hand[i])
		# worked out for flying dominoes too: they show nothing until they land, then the outline is already there
		var can: bool = game.can_queue() and not st.pending and game.can_play(i)
		var hide_it: bool = i == st.drag_index or i == st.pending_index
		views[i].update_view(game.hand[i], i, i == st.sel and not locked, can, game.caps(i), hide_it, locked, can and game.can_play_free(i))


# ---- dominoes flying in and out -------------------------------------------

## game.gd says a domino went into the hand (source "stack" or "top"). It starts flying at the next
## refresh(), when its slot in the tray exists.
func queue_entry(d, source: String) -> void:
	_entering.append({"d": d, "from": source})


## Start a flight for every queued domino whose slot exists. Its slot is locked until it lands.
func _start_entries(game) -> void:
	var scale := Settings.speed_scale()
	var n := 0
	for e in _entering:
		var i: int = game.hand.find(e.d)
		if i < 0 or i >= views.size() or scale <= 0.0:
			continue
		_launch_arrival(e.d, e.from, n * STAGGER_SEC * scale, scale)
		n += 1
	_entering.clear()


func _launch_arrival(d, source: String, delay: float, scale: float) -> void:
	var f = FlyingDomino.new()
	f.zoom = hand_zoom(views.size())
	f.setup(d, dot_tex)
	fly_layer.add_child(f)
	_anim_locked[d] = true
	_flying[d] = f
	var from_fn: Callable
	var arc := 56.0
	var dur := FLIGHT_SEC
	if source == "stack":
		from_fn = func(): return _center_of(info_b)
	else:
		# from above the screen, a little to one side of the slot
		var side := randf_range(-70.0, 70.0)
		from_fn = func(): return Vector2(_center_of(tray).x + side, -40.0)
		arc = 24.0
		dur = FLIGHT_SEC * 1.3
	f.arrive(from_fn, _slot_center.bind(d), dur * scale, delay, arc)
	f.finished.connect(_on_flyer_finished.bind(d))


func _center_of(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


## The view that shows this domino (as of the last refresh), or null.
func view_for(d):
	for v in views:
		if v.domino == d:
			return v
	return null


## Where the domino's flat picture sits in its slot (the flyer lands there), or null if it has no slot.
func _slot_center(d):
	var v = view_for(d)
	if v == null or not v.is_inside_tree():
		return null
	return _tile_center(v)


func _on_flyer_finished(_landed: bool, d) -> void:
	_anim_locked.erase(d)
	_flying.erase(d)
	var v = view_for(d)
	if v != null:
		v.set_locked(false)


## A domino was discarded: it flies off the screen. Its slot disappears at the next refresh().
func fling(d) -> void:
	var scale := Settings.speed_scale()
	var vp := get_viewport_rect().size
	var v = view_for(d)
	if v != null:
		v.set_locked(true)
	if scale <= 0.0:
		if _flying.has(d):
			_flying[d].queue_free()
			_on_flyer_finished(false, d)
		return
	var from := _center_of(tray)
	if v != null:
		from = _tile_center(v)
	var dir := 1.0 if from.x >= vp.x / 2.0 else -1.0
	var to := Vector2(vp.x / 2.0 + dir * vp.x * 0.75, -140.0)
	var f
	if _flying.has(d):
		f = _flying[d]            # it never landed: send it away from where it is now
		f.finished.disconnect(_on_flyer_finished.bind(d))
		_flying.erase(d)
		_anim_locked.erase(d)
	else:
		f = FlyingDomino.new()
		f.zoom = hand_zoom(views.size())
		f.setup(d, dot_tex)
		fly_layer.add_child(f)
	f.fling(from, to, FLIGHT_SEC * 1.1 * scale, 70.0, dir * TAU * 1.2)


## Stop every flight (new game, rewind): the dominoes just appear where they belong.
func cancel_animations() -> void:
	for c in fly_layer.get_children():
		c.queue_free()
	_anim_locked.clear()
	_flying.clear()
	_entering.clear()
	for v in views:
		v.set_locked(false)


## The HP / shield / status / intent boxes. While a domino is selected they fade to TAG_FADE so the
## board shows through, the enemy's HP bar marks the HP the domino would take, and (always) your
## HP bar marks the HP the enemy's planned attacks would take.
func update_tags(game, st: Dictionary = {}) -> void:
	var foe = game.foe
	var pl = game.pl
	var idx: int = st.get("sel", -1)
	if idx < 0:
		idx = st.get("pending_index", -1)
	var picking: bool = idx >= 0 and idx < game.hand.size() and not game.ended and game.busy == 0
	var fade := TAG_FADE if picking else 1.0
	for tag in [enemy_tag, player_tag]:
		tag.modulate.a = fade
		tag.status.modulate.a = fade

	var foe_loss := 0
	var foe_note := ""
	if picking:
		var move: Dictionary = st.get("move", {})
		var pv: Dictionary = game.preview_player_attack(idx, move if idx == st.get("pending_index", -1) else {})
		foe_loss = pv.hp
		if pv.attack and pv.hp == 0:
			foe_note = "(blocked)" if pv.absorbed > 0 else "(no damage)"
	var show_taken: bool = Settings.show_damage_taken
	var plan: Dictionary = game.preview_intents(show_taken)
	var pl_loss: int = plan.loss if show_taken else 0
	var pl_note := "(blocked)" if show_taken and plan.attacks > 0 and plan.loss == 0 and plan.absorbed > 0 else ""

	var foe_status: Array = [{"id": "shield", "k": "shield", "text": "Shield %d" % foe.shield, "name": "Shield", "num": str(foe.shield)}] + foe.status_entries()
	if foe != _pop_foe or not game.in_battle:
		_pop_foe = foe
		enemy_tag.reset_pops()
		player_tag.reset_pops()
	enemy_tag.show_combatant(foe.hp, foe.max_hp, foe_status, plan.entries, foe_loss, foe_note)
	enemy_tag.tint_hp(enemy_tag.HP_SHIELDED if foe.shield > 0 else enemy_tag.HP_PLAIN)
	var pl_status: Array = [{"id": "shield", "k": "shield", "text": "Shield %d/%d" % [pl.shield, pl.max_shield], "name": "Shield",
			"num": "%d/%d" % [pl.shield, pl.max_shield]}] + pl.status_entries()
	player_tag.show_combatant(pl.hp, pl.max_hp, pl_status, [], pl_loss, pl_note)
	var coming: Color = player_tag.HP_SAFE
	if pl_loss > 0:
		coming = player_tag.HP_HURT if plan.absorbed > 0 else player_tag.HP_OPEN
	player_tag.tint_hp(coming if show_taken else Color.WHITE)     # (the setting is off: what is coming is not told)
	if _cards_tag != null:
		status_cards.show_entries(_cards_tag.card_entries())


## The enemy tag is in the top left corner with its lives (hearts) under it and the info card under those. Your tag is in the
## top right corner with your lives under it and your energy under those. The anchors are just above the characters' heads:
## floating numbers start there.
func place_tags(enemy_anchor: Vector2, player_anchor: Vector2) -> void:
	_anchor_c = enemy_anchor
	_anchor_p = player_anchor
	var vp := get_viewport_rect().size
	enemy_tag.position = Vector2(CORNER, CORNER)
	player_tag.position = Vector2(vp.x - player_tag.size.x - CORNER, CORNER)
	_place_under_tags()


## Under each tag: its statuses, then its lives (yours then your energy). The info card goes under the enemy's lives.
func _place_under_tags() -> void:
	var vp := get_viewport_rect().size
	var y := {}
	for tag in [enemy_tag, player_tag]:
		var row: Control = tag.status
		row.visible = tag.visible
		row.size = row.get_combined_minimum_size()
		var under: float = tag.position.y + tag.size.y + 4.0 if tag.visible else CORNER
		var x: float = CORNER + 4.0 if tag == enemy_tag else vp.x - row.size.x - CORNER - 4.0
		row.position = Vector2(x, under)
		y[tag] = under + row.size.y + 4.0 if tag.visible and row.get_child_count() > 0 else under
	foe_lives_view.position = Vector2(CORNER, y[enemy_tag])
	lives_view.position = Vector2(vp.x - lives_view.size.x - CORNER, y[player_tag])
	energy_badge.position = Vector2(vp.x - energy_badge.size.x - CORNER, lives_view.position.y + lives_view.size.y + 4.0)
	# many statuses push the energy down to the column of round buttons: it steps left of them
	var column: Rect2 = settings_b.get_parent().get_global_rect()
	if settings_b.visible and energy_badge.position.y + energy_badge.size.y > column.position.y:
		energy_badge.position.x = column.position.x - energy_badge.size.x - 6.0
	_place_info()


## A click on a tag opens the cards of its statuses (again: closes them); a click anywhere else closes them. While a domino
## is selected the tags are faded and belong to the board.
func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not event.pressed:
		if _eat_release:
			_eat_release = false
			get_viewport().set_input_as_handled()
		return
	_eat_release = false
	var at: Vector2 = event.position
	if status_cards.visible and status_cards.get_global_rect().has_point(at):
		return
	var tag: Control = null
	if not _window_open() and _last_st.get("sel", -1) < 0 and not _pending:
		for t in [enemy_tag, player_tag]:
			if t.is_visible_in_tree() and (t.get_global_rect().has_point(at) or t.status.get_global_rect().has_point(at)):
				tag = t
	if tag == null or tag == _cards_tag:
		close_status_cards()
	else:
		_open_status_cards(tag)
	if tag != null:
		_eat_release = true
		get_viewport().set_input_as_handled()


func _window_open() -> bool:
	return modal_layer.visible or title_screen.visible or game_over.visible or reward_window.visible \
			or pick_window.visible or event_window.visible


func _open_status_cards(tag: Control) -> void:
	_cards_tag = tag
	status_cards.visible = false
	status_cards.show_entries(tag.card_entries())
	info_window.visible = false
	_place_status_cards()


func close_status_cards() -> void:
	_cards_tag = null
	status_cards.visible = false


## Under the tag, on its side of the screen.
func _place_status_cards() -> void:
	status_cards.fit()
	var x := CORNER
	if _cards_tag == player_tag:
		x = get_viewport_rect().size.x - status_cards.size.x - CORNER
	var row: Control = _cards_tag.status
	var y: float = row.position.y + row.size.y + 4.0
	# (a lot of cards: up over the tag rather than off the bottom of the screen)
	status_cards.position = Vector2(x, maxf(minf(y, get_viewport_rect().size.y - status_cards.size.y - CORNER), CORNER))


## Just above a character's head ("c" enemy, "p" player): where its floating numbers start.
func tag_top(who: String) -> Vector2:
	return _anchor_c if who == "c" else _anchor_p


## Where a popup over a character starts: POPUP_DROP below the point above its head (plus extra), but not off the top of the
## screen.
func popup_at(who: String, extra: float = 0.0) -> Vector2:
	var top: Vector2 = tag_top(who)
	return Vector2(top.x, maxf(top.y + POPUP_DROP + extra, POPUP_MIN_Y))


## A popup follows the character's spot in the world: when the camera pans, it goes with the character, not with the screen.
func _track(f: Node, who: String) -> void:
	f.track(func() -> Vector2: return tag_top(who))


func spawn_float(text: String, pos: Vector2, who: String = "") -> void:
	var f := FloatingText.new()
	floats.add_child(f)
	f.start(text, pos)
	if who != "":
		_track(f, who)


## A damage (kind "damage", red) or healing ("heal", green) number over a character, in the big font: it pops up and is lobbed
## away from the other character, fading as it goes.
func spawn_number(who: String, text: String, kind: String) -> void:
	var top: Vector2 = tag_top(who)
	var other: Vector2 = tag_top("p" if who == "c" else "c")
	var away := signf(top.x - other.x)
	if away == 0.0:
		away = 1.0 if who == "p" else -1.0
	var f := FloatingText.new()
	floats.add_child(f)
	f.start_number(text, popup_at(who, -4.0), FloatingText.HEAL_TINT if kind == "heal" else FloatingText.DAMAGE_TINT, away)
	_track(f, who)


## What a character gained (an icon and text) waits in its queue: the popups come one at a time, the next when the one before is
## mostly gone (a long queue speeds up). Each character has its own queue.
func queue_status(who: String, icon_kind: String, text: String) -> void:
	_status_queue.append({"who": who, "icon": icon_kind, "text": text, "plain": false})


## A plain word over a character ("Blocked", "Garbage on your stack") waits in the same queue.
func queue_text(who: String, text: String) -> void:
	_status_queue.append({"who": who, "icon": "", "text": text, "plain": true})


func _show_statuses(now: int) -> void:
	if _status_queue.is_empty():
		return
	var speed: float = Settings.speed_scale()
	var shown := {}
	for item in _status_queue.duplicate():
		var who: String = item.who
		if shown.has(who) or now < int(_status_next.get(who, 0)):
			continue
		shown[who] = true
		_status_queue.erase(item)
		var waiting := 0
		for o in _status_queue:
			if o.who == who:
				waiting += 1
		var life: float = (1100.0 if item.plain else 1300.0) * clampf(speed, 0.5, 1.75)
		var gap := life * POPUP_GAP / (1.0 + 0.3 * float(maxi(waiting - 1, 0)))
		_status_next[who] = now + (int(gap) if speed > 0.0 else 0)       # instant: all at once
		var at := popup_at(who, -14.0)
		if item.plain:
			spawn_float(item.text, at, who)
		else:
			var f := StatusPopup.new()
			floats.add_child(f)
			f.start(item.icon, item.text, at)
			_track(f, who)


## The hint line is what to do next, on a dark strip with a gold bar so it does not look like a passing message.
func _style_hint() -> void:
	hint_l.add_theme_stylebox_override("normal", UiThemes.hint_style())
	hint_l.add_theme_color_override("font_color", UiThemes.pal().hint_text)
	hint_l.add_theme_font_size_override("font_size", 17)


var _applied_theme := ""

## Put the colours and the border of Settings.ui_theme / ui_skin (ui_themes.gd) on the whole HUD: its Theme (every window is inside it), the tray, the hint line,
## the round buttons, the toasts, the title screen and the colour behind the board. Does nothing when it is on already.
func _apply_ui_theme() -> void:
	var key := Settings.ui_theme + "/" + Settings.ui_skin
	if _applied_theme == key:
		return
	_applied_theme = key
	UiThemes.active = Settings.ui_theme
	UiThemes.active_skin = Settings.ui_skin
	theme = UiThemes.build()
	tray.add_theme_stylebox_override("panel", UiThemes.tray_style())
	_style_hint()
	for b in find_children("*", "Button", true, false):
		if b.has_method("restyle"):
			b.restyle()
	toast_stack.restyle()
	title_screen.restyle()
	dim.color = UiThemes.pal().dim
	RenderingServer.set_default_clear_color(UiThemes.pal().clear)
	var roles = get_node_or_null("/root/FontRoles")
	if roles != null:
		roles.restyle_all(get_tree().root)


## What the hint line says now: the tile info while there is one (and nothing is going on), else what to do next.
func _shown_hint() -> String:
	if _info != "" and _game != null and _game.in_battle and _game.busy == 0:
		return _info
	return _hint


## main.gd tells what the effect tile / conditional tile / marked domino under the pointer does ("" = none).
func set_tile_info(text: String) -> void:
	if text == _info:
		return
	_info = text
	if _game != null:
		_set_hint_text(_shown_hint())


## Change the hint line; a new text lights up for a moment.
func _set_hint_text(text: String) -> void:
	if hint_l.text == text:
		return
	var first := hint_l.text == ""
	hint_l.text = text
	if first:
		return
	if _hint_tween != null:
		_hint_tween.kill()
	hint_l.modulate = Color(1.6, 1.6, 1.3)
	_hint_tween = create_tween()
	_hint_tween.tween_property(hint_l, "modulate", Color.WHITE, 0.4)


## A short message in the stack above the hint line. kind: "info" (blue), "warn" (something was refused), "alert" (stays longer).
func toast(text: String, kind: String = "info") -> void:
	toast_stack.push(text, kind)


## The toasts stand on top of the hint line, wherever the button bar is (it goes down with the tray).
func _place_toasts() -> void:
	var origin := Vector2(CORNER, get_viewport_rect().size.y - 90.0)
	if hint_l.is_visible_in_tree():
		origin = hint_l.global_position - global_position + Vector2(0.0, -6.0)
	toast_stack.position = origin


func flash() -> void:
	flash_t0 = Time.get_ticks_msec()


func note_play() -> void:
	last_play = Time.get_ticks_msec()


## Ask the player to choose (see options.gd): the reward window for spec.window "reward", else the pick window.
func choose(game, spec: Dictionary) -> Array:
	var w = reward_window if str(spec.get("window", "pick")) == "reward" else pick_window
	var r: Array = await w.ask_spec(game, spec)
	return r


func pick(game, title: String, sub: String, list: Array, skip: String = "", change: String = "") -> int:
	var r: int = await pick_window.ask(game, title, sub, list, skip, change)
	return r


## Choose several dominoes (min_count to max_count): cards or rows to tick, the card now and after the change next to them.
## Returns the indexes ticked, [] for Skip (there is a Skip button only when min_count is 0).
func pick_many(game, title: String, sub: String, list: Array, max_count: int, change: String = "", min_count: int = 0) -> Array:
	var r: Array = await pick_window.ask_many(game, title, sub, list, max_count, change, min_count)
	return r


## The REWARD window: one card per slot (see rewards.gd). Returns the slot taken, or -1 for Skip.
func reward(game, title: String, sub: String, list: Array, skip: String = "") -> int:
	var r: int = await reward_window.ask(game, title, sub, list, skip)
	return r


## ---- modal windows ------------------------------------------------------

## The title screen covers everything until a run starts. has_save enables Load game.
func show_title(has_save: bool) -> void:
	title_screen.set_has_save(has_save)
	title_screen.visible = true


## The seed typed on the title screen (-1: none, pick a random one).
## "New game": pick a class first. seed_value goes with the pick.
func open_character_select(seed_value: int) -> void:
	_select_seed = seed_value
	character_select.get_parent().move_child(character_select, -1)      # over the title and game over screens
	character_select.open()


func title_seed() -> int:
	return title_screen.chosen_seed()


func hide_title() -> void:
	title_screen.visible = false


## Show which dominoes (or weapons) were just upgraded and wait for OK.
func show_upgrades(items: Array, heading: String = "UPGRADED") -> void:
	upgrade_window.open(_game, items, heading)
	_sync_modal()
	await upgrade_window.closed


func open_library() -> void:
	library_window.open(_game)
	_sync_modal()


## The simulator (scripts/sim/): the computer plays gauntlets of battles, shops and events and ranks the dominoes.
func open_simulator() -> void:
	sim_window.open(_game)
	_sync_modal()


func open_settings() -> void:
	settings_window.open(_game, not title_screen.visible)
	_sync_modal()


## The whole battle log (from the Settings window).
func open_battle_log() -> void:
	if _game == null:
		return
	settings_window.close()
	log_window.open(_game)
	_sync_modal()


## A line of the battle log shows as a toast (the whole log is in the log window).
func show_action(text: String) -> void:
	toast(text)


## The round button that brings the board back appears only while it is off centre.
func set_recentre_visible(on: bool) -> void:
	recentre_b.visible = on


func open_shop(game) -> void:
	if game == null:
		return
	shop_window.open(game)
	_sync_modal()


func _on_shop_closed() -> void:
	_sync_modal()


## A shop node of the map: the shop window is open until you leave it (Game then notes what you left in the library).
func shop(game) -> void:
	_game = game
	open_shop(game)
	await shop_window.closed
	_sync_modal()


## The victory screen (damage dealt, HP lost, gems). Waits for Continue.
func victory(game, summary: Dictionary) -> void:
	_game = game
	victory_window.ask(game, summary)
	_sync_modal()
	await victory_window.continue_pressed
	_sync_modal()


## in_battle: false shows the whole collection at full opacity (between battles).
func open_stack(game, in_battle: bool) -> void:
	if game == null:
		return
	stack_window.tabs.visible = false
	stack_window.open(game, in_battle)
	_sync_modal()


## The discard pile, nothing else (the latest discarded first).
func open_discard(game) -> void:
	if game == null:
		return
	stack_window.tabs.visible = false
	stack_window.open_discard(game)
	_sync_modal()


## The best ways to play this turn (only while the game waits for you).
func open_hint(game) -> void:
	if game == null or not game.in_battle or game.busy != 0 or game.ended:
		return
	hint_window.info_tabs.visible = false
	hint_window.open(game)
	_sync_modal()


## read_only: during a battle you can look at your equipment but not change it (the screen between battles can).
func open_inventory(game, read_only: bool = false) -> void:
	if game == null:
		return
	inventory_window.tabs.visible = false
	inventory_window.open(game, read_only)
	_sync_modal()


## The Info window of a battle: draw pile, discard pile, hint and inventory as tabs (tab: see info_tabs.gd).
func open_info(tab: String) -> void:
	var game = _game
	if game == null:
		return
	var hint_ok: bool = game.in_battle and game.busy == 0 and not game.ended and not _pending
	if tab == "hint" and not hint_ok:
		return
	for w in [stack_window, inventory_window, hint_window]:
		if w.visible:
			w.close()
	var tabs: Control = stack_window.tabs
	match tab:
		"draw":
			open_stack(game, true)
		"discard":
			open_discard(game)
		"hint":
			open_hint(game)
			tabs = hint_window.info_tabs
		"inventory":
			open_inventory(game, true)
			tabs = inventory_window.tabs
	tabs.show_tab(tab, game.stack.size(), game.discard.size(), hint_ok)


## The screen between battles. Waits until Next battle is pressed.
func intermission(game) -> void:
	_game = game
	intermission_window.ask(game)
	_sync_modal()
	await intermission_window.next_pressed
	_sync_modal()


## An event node: the event screen (game.event). Returns the index of the option taken. The screen stays open for the rewards
## of the option (their windows open over it); event_end() closes it. It sits BELOW the Windows node in hud.tscn (pick, reward
## and game over windows), not in the modal layer: the windows a reward opens must be drawn and clickable over the event.
func event(game, first: bool = true) -> int:
	_game = game
	var c: int = await event_window.ask(game, first)
	return c


## What happened, in the dialogue box, with Continue.
func event_say(_game_ref, text: String) -> void:
	await event_window.say(text)


func event_end(_game_ref) -> void:
	event_window.close()


## The map (game.map): you choose the next node. Returns its id.
func choose_node(game) -> int:
	_game = game
	map_window.visible = true          # (ask() shows it too: this is so the modal layer is right at once)
	_sync_modal()
	var id: int = await map_window.ask(game)
	_sync_modal()
	return id


## The modal layer is only there (and only blocks the game under it) while a window is open.
func _sync_modal() -> void:
	var any: bool = settings_window.visible or stack_window.visible or inventory_window.visible \
			or intermission_window.visible or map_window.visible or victory_window.visible or shop_window.visible or library_window.visible or sim_window.visible or upgrade_window.visible or log_window.visible or hint_window.visible
	modal_layer.visible = any
	dim.visible = not (intermission_window.visible or map_window.visible)


func _on_settings_changed() -> void:
	_apply_ui_theme()
	if _game != null:
		refresh(_game, _last_st)
	stack_window.refresh_info()


func show_game_over(rows: Array) -> void:
	game_over.show_stats(rows)


func hide_game_over() -> void:
	game_over.visible = false


## The domino that follows the pointer while it is dragged off the board (over the tray).
func set_ghost(show_it: bool, d, pos: Vector2) -> void:
	ghost.visible = show_it
	if show_it:
		ghost.dot_tex = dot_tex
		ghost.in_hand = true
		ghost.zoom = _tray_zoom                # as big as it is in the hand
		ghost.size = ghost.custom_minimum_size
		ghost.set_domino(d.a, d.b, d.ang, true, DominoArt.sides(d))
		# (a flat domino of zoom 1 is drawn 8px below the middle of its box, to leave room for the level tag)
		ghost.position = pos - ghost.size / 2.0 - (Vector2(0, 8) if ghost.zoom == 1.0 else Vector2.ZERO)


## Slide the tray (and the hand in it) down out of the way, or back up.
func set_hand_lowered(low: bool) -> void:
	if low == _tray_lowered:
		return
	_tray_lowered = low
	if _tray_tween != null:
		_tray_tween.kill()
		_tray_tween = null
	var to := maxf(tray.size.y - HAND_PEEK, 0.0) if low else 0.0
	var sec: float = HAND_SLIDE_SEC * Settings.speed_scale()
	if sec <= 0.0:
		_tray_drop = to
		return
	_tray_tween = create_tween()
	_tray_tween.tween_property(self, "_tray_drop", to, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## The tray is the last thing in the layout: its place is at the bottom.
func _place_tray() -> void:
	tray.position.y = tray_home_top() + _tray_drop
	# the bar of buttons (settings, end turn, hand ...) goes down with the tray and stays on top of it
	bottom_box.position.y = tray_home_top() - bottom_box.size.y + _tray_drop


## Where the tray starts when it is up.
func tray_home_top() -> float:
	return tray.get_parent().size.y - tray.size.y


## Is a domino dragged to pos over the board? A drag starts inside the hand, so at first everything from the top of the raised
## tray down still counts as the hand. Once the domino has been above that, the uncovered board takes it too, down to the
## strip of the lowered tray.
func drag_over_board(pos: Vector2) -> bool:
	if pos.y < tray_home_top():
		_left_hand = true
		return true
	return _left_hand and pos.y < tray_home_top() + maxf(tray.size.y - HAND_PEEK, 0.0)


## The numbers under the hand's dominoes follow the game (Desperate Attack counts the hand, Vengeance the HP you lost ...), so they
## are read again a few times a second, not only when main.gd refreshes.
func _sync_hand_numbers(now: int) -> void:
	if _game == null or not _game.in_battle or now < _next_caps:
		return
	_next_caps = now + 100
	if views.size() != _game.hand.size():
		return
	for i in views.size():
		if views[i].domino == _game.hand[i]:
			views[i].set_chips(_game.caps(i))


func _process(delta: float) -> void:
	_place_info()      # (the hand moves, and the text takes a frame to find its height)
	if _game != null and not title_screen.visible and not game_over.visible and not character_select.visible:
		_game.play_time += delta
	var now := Time.get_ticks_msec()
	_sync_hand_numbers(now)
	_place_under_tags()        # (the statuses change size when the tags are filled)
	if _cards_tag != null:
		if _window_open():
			close_status_cards()
		else:
			_place_status_cards()
	if not intro:
		_show_statuses(now)        # (popups queued at the start of the battle wait for the opening)
	if _game != null:
		var stuck: bool = _game.busy == 0 and not _game.ended and not _pending and not _game.playable_any()
		end_b.modulate = Color(0.35, 0.35, 0.35) if (stuck and int(now / 350.0) % 2 == 0) else Color.WHITE
	_place_toasts()
	var fa := now - flash_t0
	flash_rect.color.a = 0.45 if (fa < 1050 and int(fa / 175.0) % 2 == 0) else 0.0
