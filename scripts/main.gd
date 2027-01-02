extends Node2D
## Dominomino: Godot 4 port of the web game (index.html).
## This script draws the isometric board (dominoes, characters, highlights) and handles the board
## side of the input. Everything else on screen lives in scenes/hud.tscn (scripts/hud.gd).
## The rules and turn flow live in game.gd, which calls the hooks below (refresh, pause, pick, ...).
## Images (all optional, placeholders are drawn if missing):
##   res://images/board_tiles/isometric_tile.png  32x16, 2:1 isometric diamond
##   res://images/battler_sprites/player_still.png, enemy.png
##   res://images/board_tiles/domino_dot.png      2x2 black pixel

const Enemies = preload("res://scripts/enemies.gd")
const Game = preload("res://scripts/game.gd")
const DominoArt = preload("res://scripts/domino_art.gd")
const Marks = preload("res://scripts/marks.gd")
const HudScene = preload("res://scenes/hud.tscn")
const Settings = preload("res://scripts/settings.gd")
const Special = preload("res://scripts/special_tiles.gd")
const TileFx = preload("res://scripts/tile_fx.gd")
const DominoOutline = preload("res://scripts/domino_outline.gd")
const SaveGame = preload("res://scripts/save_game.gd")
const Library = preload("res://scripts/library.gd")
const Choreographer = preload("res://scripts/anim/choreographer.gd")
const DeathLayer = preload("res://scripts/anim/death_layer.gd")
const BoardReveal = preload("res://scripts/anim/board_reveal.gd")

const VIEW := Vector2(960, 540)
## The board is drawn in its own coordinates (tiles 32 x 16) and this node is scaled by ZOOM, so every tile is 64 x 32 on
## screen. The board is moved by `position`: BOARD_CENTRE is where the middle of the board sits. The board is bigger than the
## screen, so it can be dragged (an empty part of the screen) up to PAN_LIMIT pixels away. recentre() brings it back: a
## double click, the round button, or (Settings.camera_recentre) when a domino is played or a turn starts.
const ZOOM := 2.0
const BOARD_CENTRE := Vector2(450.0, 228.0)      # where the middle of the board is on the screen
const PAN_LIMIT := Vector2(260.0, 200.0)
const ORIGIN := Vector2(256.0, 0.0)   # top vertex of the board diamond, in board coordinates (16 tiles * 16 = 256)
const HW := 16.0                   # half tile width  (tile is 32x16)
const HH := 8.0                    # half tile height
const THICK := 5.0                 # thickness of the domino being placed
const PLACED_THICK := 3.0
const LIFT := 8.0                  # height while dragging
const PEND_LIFT := 4.0             # height while waiting for OK
const FINGER := 28.0               # aim this many px above the pointer so a finger does not hide the domino
const FONT_SIZE := 14
## Settings.pan_on_action: the camera pans so a character's middle is at FOCUS_SCREEN (as far as PAN_LIMIT allows) while an action
## is played and pans back afterwards.
const FOCUS_SCREEN := Vector2(480.0, 251.0)
const FOCUS_SEC := 0.25
## The opening of a battle (battle_intro), in seconds at medium speed.
const INTRO_SLIDE_SEC := 0.9       # the battlers walk on
const INTRO_MESSAGE_SEC := 1.0     # "... appeared!" on its own
const INTRO_FLOOR_SEC := 0.85      # their coloured squares flash in, before the rest of the board
const INTRO_HIT := 0.3             # how far into that the closing outline lands and the square flashes
const INTRO_MARGIN := 48.0         # how far past the edge of the screen a battler starts (board pixels)
## The squares a battler stands on (dominoes cannot go there).
const FOOTPRINT_COLORS := {"p": Color(0.25, 0.5, 1.0), "c": Color(0.95, 0.25, 0.2)}
const Recorder = preload("res://scripts/replay/recorder.gd")
const Keyboard = preload("res://scripts/keyboard.gd")
const Keybinds = preload("res://scripts/keybinds.gd")
const Dominoes = preload("res://scripts/dominoes.gd")
const BattleSandbox = preload("res://scripts/battle_sandbox.gd")
const SandboxBar = preload("res://scripts/sandbox_bar.gd")
const DominoBench = preload("res://scripts/domino_bench.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Icons = preload("res://scripts/icons.gd")
const RelicSchema = preload("res://scripts/relics/relic_schema.gd")
const TRY_ENEMY := "_try"     # the unsaved enemy of the Enemy creator's "Try it", in Enemies.LIST while it is fought

var game
var versus = null          # replay/versus.gd while you play against the AI
var sandbox_bar = null     # sandbox_bar.gd while a battle sandbox fight is on the screen
var _library_was := true
var _sandbox_back := Callable()      # where leaving the sandbox goes, when not to its setup window (a creator)
var _sandbox_cleanup := Callable()   # takes the unsaved thing being tried out again
var hud
var tile_tex: Texture2D
var player_tex: Texture2D
var enemy_tex: Texture2D
var dot_tex: Texture2D
var font: Font
var time_scale := 1.0      # tests speed the waits up
var run_active := false    # a run is going (New game or Load game was pressed): only then is it saved

var sel := -1              # selected hand index
var keyboard               # keyboard.gd
var drag = null            # {i, x, y, rot, a, b, on}
var pending = null         # dropped on the board, waiting for OK / Cancel
var pdrag = null           # pointer is down on the pending domino
var chor                   # the Choreographer: plays the characters' action sequences (scripts/anim/)
var death_layer            # draws the enemy through its death shader (scripts/anim/death_layer.gd)
var _seen_hand: Array = []       # the hand as of the last refresh (see _follow_hand)
var last_full := -100000
var pan := Vector2.ZERO          # how far the board was dragged from its place (screen px)
var panning = null               # {start, pan0} while an empty part of the screen is dragged
var recentre_tween = null
var _focus_who := "c"            # whom the camera is zoomed in on
var _focus_t := 0.0              # 0 the board at rest, 1 panned to _focus_who
var _focus_tween = null
var _camera_saved = null          # [whom, how far] the camera was at before an animation's camera_target
var _focus_cell := Vector2.ZERO  # the square the camera looks at while _focus_who is "cell" (a new effect tile appearing)
var picked_cell = null           # the square that was clicked (tapped) while inspecting: it gets an outline
var cell_outline := DominoOutline.new()
var _tap = null                  # {pos, cell} of a press that may turn out to be a tap on a square
var tile_info := ""              # what the tile or marked domino under the pointer (or clicked, or under the dragged domino) does: the hint line says it
var shown_special := Vector2(-1, -1)   # an effect tile that is dropping in right now (drawn bigger for a moment)
var intro := false               # the opening of a battle is playing: the board is hidden
var intro_floor := false         # ... the battlers have arrived, so their coloured squares show
var _floor_t0 := 0               # when they started to (Time.get_ticks_msec)
var reveal = null                # ... the board is growing out of those squares (board_reveal.gd)
var _reveal_t0 := 0              # when it started (Time.get_ticks_msec)
var _reveal_scale := 1.0
var _focus_depth := 0            # actions inside actions (Dual Wield): only the outer one moves the camera


func _ready() -> void:
	randomize()
	scale = Vector2(ZOOM, ZOOM)
	_place_board()
	# the filter comes from the window (Settings.apply_display): nearest, or linear when the picture is stretched smoothly
	cell_outline.show_behind_parent = false
	cell_outline.visible = false
	add_child(cell_outline)
	tile_tex = _tex("res://images/board_tiles/isometric_tile.png")
	player_tex = _tex("res://images/battler_sprites/player_still.png")
	enemy_tex = _tex("res://images/battler_sprites/enemy_still.png")
	dot_tex = _tex("res://images/board_tiles/domino_dot.png")
	chor = Choreographer.new()
	chor.host = self
	add_child(chor)
	chor.setup(player_tex, enemy_tex)
	death_layer = DeathLayer.new()
	add_child(death_layer)
	game = Game.new()
	game.ui = self
	game.leave_battle()      # the title screen shows no battle: the first one starts with New game or Load game
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScene.instantiate()
	hud.dot_tex = dot_tex
	layer.add_child(hud)
	font = hud.get_theme_font("font", "CounterText")
	hud.ok_pressed.connect(_commit_pending)
	hud.cancel_pressed.connect(_on_cancel_pressed)
	hud.end_turn_pressed.connect(_on_end_pressed)
	hud.new_game_pressed.connect(_on_new_game)
	hud.restart_battle_pressed.connect(_on_restart_battle)
	hud.rewind_turn_pressed.connect(_on_rewind_turn)
	hud.hint_chosen.connect(show_hint)
	hud.recentre_pressed.connect(recentre)
	hud.end_battle_pressed.connect(func():
		_record({"t": "debug_win"})
		game.debug_end_battle())
	hud.debug_add_to_hand.connect(func(type_id: int, level: int):
		_record({"t": "debug_add", "type": type_id, "level": level})
		game.debug_add_to_hand(type_id, level))
	hud.domino_tapped.connect(_on_domino_tapped)
	hud.rotate_pressed.connect(_on_rotate_button)
	hud.domino_drag_started.connect(_on_drag_started)
	hud.domino_drag_moved.connect(_on_drag_moved)
	hud.domino_drag_released.connect(_on_drag_released)
	hud.domino_rotate_requested.connect(_on_rotate_requested)
	hud.title_new_game_pressed.connect(func(): hud.open_character_select(hud.title_seed()))
	hud.character_chosen.connect(func(id: String, seed_value: int): _start_new_run(seed_value, id))
	hud.title_load_game_pressed.connect(_load_run)
	hud.quit_pressed.connect(func(): get_tree().quit())
	hud.menu_pressed.connect(_open_menu)
	hud.sandbox_requested.connect(open_sandbox)
	hud.watch_requested.connect(watch_run)
	hud.versus_requested.connect(play_versus)
	get_viewport().size_changed.connect(_place_board)
	keyboard = Keyboard.new()
	keyboard.main = self
	add_child(keyboard)
	_refresh_ui()
	hud.show_title(SaveGame.exists())      # the game starts at the title screen (the run begins with New game or Load game)


## How far the middle of the screen is from where it is on a 960 x 540 one (1x Scalable shows more).
func _extra() -> Vector2:
	return ((get_viewport_rect().size - VIEW) / 2.0).round()


## Put the board at its place plus whatever it was dragged.
func _place_board() -> void:
	var middle := Vector2(ORIGIN.x, ORIGIN.y + Game.N * HH)       # the middle of the board, in board coordinates
	var extra := _extra()
	var rest := BOARD_CENTRE + extra - middle * ZOOM + pan
	if _focus_t <= 0.0:
		position = rest
		return
	var off := (FOCUS_SCREEN + extra - _focus_point() * ZOOM) - rest      # what it takes to put the character at FOCUS_SCREEN
	position = rest + off.clamp(-PAN_LIMIT, PAN_LIMIT) * _focus_t


## Pan to a character (t = 1) or back to the board at rest (t = 0), and wait until it is done. Instant animation speed jumps.
func _focus_to(who: String, t: float) -> void:
	if _focus_tween != null:
		_focus_tween.kill()
		_focus_tween = null
	if t > 0.0:
		_focus_who = who
	var sec := FOCUS_SEC * Settings.speed_scale() * time_scale
	if sec <= 0.0:
		_focus_t = t
		_place_board()
		return
	_focus_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_method(_set_focus, _focus_t, t, sec)
	await get_tree().create_timer(sec).timeout


## A sequence's camera_target / camera_reset (scripts/anim/): pan to a character whatever Settings.pan_on_action says, and
## back to where the camera was.
func camera_to(who: String) -> void:
	if _camera_saved == null:
		_camera_saved = [_focus_who, _focus_t]
	if _focus_t > 0.0 and _focus_who != who:
		await _focus_to(_focus_who, 0.0)
	await _focus_to(who, 1.0)


func camera_reset(at_once: bool = false) -> void:
	if _camera_saved == null:
		return
	var was: Array = _camera_saved
	_camera_saved = null
	if at_once:
		if _focus_tween != null:
			_focus_tween.kill()
			_focus_tween = null
		_focus_who = was[0]
		_set_focus(was[1])
		return
	if was[1] > 0.0 and _focus_who != was[0]:
		await _focus_to(_focus_who, 0.0)
	await _focus_to(was[0] if was[1] > 0.0 else _focus_who, was[1])


## The opening of a battle (called by the game): on an empty screen your battler walks in from the right and the enemy from
## the left, a message names the enemy, their squares light up and then the board appears. Instant animation speed or the
## "Skip the battle intro" setting skips it.
func battle_intro() -> void:
	_drop_selection()          # nothing stays picked from before, also when the opening is skipped
	var scale_by := Settings.speed_scale() * time_scale
	if scale_by <= 0.0 or Settings.skip_battle_intro:
		return
	recentre(false)
	intro = true
	intro_floor = false
	hud.intro = true
	_refresh_ui()
	# from just past the right edge (you) and the left edge (the enemy) to where they stand
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for who in Game.CH:
		var at: float = to_global(char_center(who)).x
		var from := (get_viewport_rect().size.x - at) / ZOOM + INTRO_MARGIN if who == "p" else -at / ZOOM - INTRO_MARGIN
		chor.actors[who].offset = Vector2(from, 0.0)
		tw.tween_property(chor.actors[who], "offset", Vector2.ZERO, INTRO_SLIDE_SEC * scale_by)
	await tw.finished
	hud.show_banner("%s appeared!" % game.foe.title)
	await pause(INTRO_MESSAGE_SEC)
	intro_floor = true
	_floor_t0 = Time.get_ticks_msec()
	_reveal_scale = scale_by
	await pause(INTRO_FLOOR_SEC)
	if not intro:
		return           # (left while it was playing)
	hud.hide_banner()
	reveal = BoardReveal.new(Game.N, Game.CH, Game.CHAR_SIZE, game.tiles.keys(), game.specials.keys(),
			hash("reveal:%d:%d" % [game.seed_value, game.battle_no]))
	_reveal_t0 = Time.get_ticks_msec()
	await pause(reveal.total)
	_end_intro()


## The board and the rest of the screen come back.
func _end_intro() -> void:
	intro = false
	intro_floor = false
	reveal = null
	hud.intro = false
	hud.hide_banner()
	_refresh_ui()


## The point the camera pans to: the middle of a character, or of a square.
func _focus_point() -> Vector2:
	if _focus_who == "cell":
		return _P(_focus_cell.x + 0.5, _focus_cell.y + 0.5)
	return char_center(_focus_who)


## An effect tile is about to appear (called by the game): pan to its square, put it there, and return to the middle.
func spawn_special(cell: Vector2, kind: String) -> void:
	_focus_cell = cell
	pan = Vector2.ZERO
	await _focus_to("cell", 1.0)
	await pause(0.4)
	game.specials[cell] = kind
	queue_redraw()
	await pause(0.9)
	await _focus_to("cell", 0.0)
	game.specials.erase(cell)         # the game puts it down for good once this returns
	queue_redraw()


func _set_focus(v: float) -> void:
	_focus_t = v
	_place_board()


## Move the board back to its place (smoothly, unless animation speed is instant or animate is false).
func recentre(animate: bool = true) -> void:
	panning = null
	if recentre_tween != null:
		recentre_tween.kill()
		recentre_tween = null
	if pan == Vector2.ZERO:
		return
	if not animate or Settings.speed_scale() == 0.0:
		pan = Vector2.ZERO
		_place_board()
		return
	recentre_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	recentre_tween.tween_method(func(v: Vector2): pan = v; _place_board(), pan, Vector2.ZERO, 0.3 * Settings.speed_scale())


## The game says a domino is being played (kind "play") or a turn starts (kind "turn").
func camera_event(kind: String) -> void:
	if Settings.camera_recentre == kind:
		recentre()


## A line of the battle log: it shows at the top of the screen for a moment.
func log_added(entry: Dictionary) -> void:
	hud.show_action(entry.text)


func _tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t = load(path)
		if t is Texture2D:
			return t
	return null


# ---- hooks called by game.gd ----------------------------------------------

func refresh() -> void:
	_refresh_ui()


## The animation speed setting scales every wait (medium = as written, instant = just a frame).
func pause(sec: float) -> void:
	var t := sec * time_scale * Settings.speed_scale()
	if t <= 0.0:
		await get_tree().process_frame
	else:
		await get_tree().create_timer(t).timeout


const Options = preload("res://scripts/options.gd")


## Ask the player to choose (see options.gd). Returns the indexes chosen, [] for none.
func choose(spec: Dictionary) -> Array:
	var player = game
	var r: Array = await hud.choose(game, spec)
	if player.recorder != null:
		player.recorder.add({"t": "choose", "pick": r.duplicate()})
	return r


## Show the dominoes in list and wait until one is chosen. Returns its index, or -1 for skip.
func pick(title: String, sub: String, list: Array, skip: String = "") -> int:
	var r: int = await Options.single(self, title, sub, list, skip)
	return r


## pick for a domino about to change ("upgrade", "downgrade", "uptick"): the card of the domino now and after.
func pick_change(title: String, sub: String, list: Array, skip: String = "", change: String = "") -> int:
	var r: int = await Options.single(self, title, sub, list, skip, change)
	return r


## Choose several of the dominoes in list, from min_count to max_count (Ascendency, events). Returns the indexes, [] for none.
func pick_many(title: String, sub: String, list: Array, max_count: int, change: String = "", min_count: int = 0) -> Array:
	var r: Array = await Options.many(self, title, sub, list, min_count, max_count, change)
	return r


## The REWARD window (see rewards.gd): the slots as cards, the player takes one. Returns its index, or -1 for skip.
func reward(title: String, sub: String, list: Array, skip: String = "") -> int:
	var r: int = await Options.single(self, title, sub, list, skip, "", "reward")
	return r


## The victory screen after a battle. Waits for Continue.
func victory(game_ref, summary: Dictionary) -> void:
	await hud.victory(game_ref, summary)


## The screen between battles (stack, inventory, Choose path). Waits for Choose path.
func intermission(game_ref) -> void:
	await hud.intermission(game_ref)


## The map between nodes: returns the id of the node the player chose. (A shop node opens the shop and waits for Leave.)
func choose_node(game_ref) -> int:
	var id: int = await hud.choose_node(game_ref)
	if game_ref.recorder != null:
		game_ref.recorder.add({"t": "node", "id": id})
	return id


func shop(game_ref) -> void:
	await hud.shop(game_ref)
	if game_ref.recorder != null:
		game_ref.recorder.add({"t": "shop_end"})


## An event: returns the index of the option the player took (the event screen stays open for its rewards: event_end closes it).
func event(game_ref, first: bool = true) -> int:
	var c: int = await hud.event(game_ref, first)
	if game_ref.recorder != null:
		game_ref.recorder.add({"t": "event", "option": c})
	return c


func event_say(game_ref, text: String) -> void:
	await hud.event_say(game_ref, text)


func event_end(game_ref) -> void:
	hud.event_end(game_ref)


func float_text(who: String, text: String) -> void:
	hud.queue_text(who, text)         # one at a time over each character, see hud.queue_status


## A damage ("damage") or healing ("heal") number: text is what float_text would show ("-9", "-9 HP", "+4 HP"). The real UI shows
## just the number, in the big font, tinted and lobbed away from the other character (hud.spawn_number).
func float_number(who: String, text: String, kind: String) -> void:
	hud.spawn_number(who, text.replace(" HP", ""), kind)


## A status a character gained or lost (icon_kind is its icon): the popups come one at a time (hud.queue_status).
func float_status(who: String, icon_kind: String, text: String) -> void:
	hud.queue_status(who, icon_kind, text)


func toast(text: String, kind: String = "info") -> void:
	hud.toast(text, kind)


## The hand holds at most 12: extra draws are skipped and this message flashes briefly.
func hand_full() -> void:
	var now := Time.get_ticks_msec()
	if now - last_full < 900:
		return
	last_full = now
	hud.toast("Hand size is maxed", "warn")


func flash() -> void:
	hud.flash()


## (A character used to bump toward the other when a domino was played. Now the action sequences move it, see choreograph().)
func swing(_who: String) -> void:
	pass


## A domino is played: its action sequence (scripts/anim/actions.gd) plays and its effects happen at the steps that ask for them.
## Returns when it is over, and game.gd then starts the next domino in its play queue.
func choreograph(d, cursor) -> void:
	var zoom: bool = Settings.pan_on_action and _focus_depth == 0
	if zoom:
		_focus_depth += 1
		await _focus_to("c" if d.data.targets_enemy() else "p", 1.0)
	await chor.play_domino(d, cursor)
	if zoom:
		_focus_depth -= 1          # (before the wait: a value read after an await can be stale, see docs/architecture.md)
		await _focus_to("c", 0.0)


## One of the enemy's planned actions: its action sequence plays around act, the Callable that does it.
func foe_act(it: Dictionary, act: Callable) -> void:
	var zoom: bool = Settings.pan_on_action and _focus_depth == 0
	if zoom:
		_focus_depth += 1
		await _focus_to("p" if str(it.k) in ["atk", "lifeatk"] or (str(it.k).ends_with("E")) else "c", 1.0)     # its attack: on you; its skill: on itself
	var idx: int = Dominoes.index_of(str(it.get("name", "")))
	await chor.play_foe(it, act, game.data[idx] if idx >= 0 else null)
	if zoom:
		_focus_depth -= 1          # (before the wait: a value read after an await can be stale, see docs/architecture.md)
		await _focus_to("c", 0.0)


## The enemy was defeated: its death plays (a shader, scripts/anim/death_fx.gd) before the victory screen. Returns false when
## nothing played (animation speed Instant, or no death shader to play).
func foe_died(type: String) -> bool:
	var sc: float = chor.scale_now()
	if sc <= 0.0 or death_layer == null:
		return false
	# dust and smoke go away from the player, a little up
	var away: Vector2 = (char_center("c") - char_center("p")).normalized() + Vector2(0.0, -0.6)
	var played: bool = await death_layer.play(chor.actors.c, type, sc, away.normalized())
	return played


## A character was hit (called once per hit): it plays its damage pose.
func hit_taken(who: String, _taken: int, _absorbed: int) -> void:
	chor.react(who, "damage")


## The wait between the hits of a multi-hit domino: the strike pose plays again.
func hit_beat(more: bool) -> void:
	await chor.hit_beat(more)


func fresh(_index: int) -> void:
	pass


## Which dominoes were upgraded (a boon, a random upgrade from the shop): a window with each of them, and OK.
func show_upgrades(items: Array, heading: String = "UPGRADED") -> void:
	await hud.show_upgrades(items, heading)


## The start of a turn, or the end of the run: write the save (and the library numbers) if a run is going.
func autosave_point() -> void:
	if run_active and game.in_battle and not game.sandbox:      # (a save is the start of a turn: between battles there is none)
		SaveGame.write(game)
		Library.flush()
		if game.recorder != null:
			game.recorder.save()
	if versus != null:
		versus.turn_started(game)


## New game: set the run up, then the boon and the starting rewards, then the first battle.
func _start_new_run(seed_value: int = -1, character: String = "swordmaster") -> void:
	if versus != null:
		versus.close()
	hud.hide_title()
	hud.cancel_animations()
	run_active = false
	if game.recorder != null and not game.recorder.entries.is_empty():
		game.recorder.save()          # the run you leave behind stays watchable
	game = Game.new()                 # (a fresh one: a seed and the decisions must give the same run again)
	game.ui = self
	game.recorder = Recorder.new()
	game.character = character
	game.recorder.character = character
	game.new_game(seed_value, false)
	game.recorder.seed_value = game.seed_value
	game.leave_battle()      # (the boon and the starting rewards come before the first battle)
	_clear_input()
	_refresh_ui()
	await game.run_intro()
	run_active = true
	_refresh_ui()
	autosave_point()
	game.stuck_check()


## Load game: back to the start of the saved turn.
func _load_run() -> void:
	hud.cancel_animations()
	var left = game.recorder          # the run you are leaving: loading must not write into its record
	game.recorder = null
	var saved_text := FileAccess.get_file_as_string(SaveGame.path) if SaveGame.exists() else ""
	if not SaveGame.read_into(game):
		game.recorder = left
		hud.toast("There is no saved game", "warn")
		return
	game.recorder = Recorder.load_for(game.seed_value)
	_record({"t": "load", "save": saved_text})       # loading does not restore everything exactly: the replay loads here too
	hud.hide_title()
	run_active = true
	_clear_input()
	_refresh_ui()
	game.stuck_check()


## Watch a saved run (SimFiles.run_to_dict) on this screen; on exit, back to the simulator it was opened from.
func watch_run(saved: Dictionary) -> void:
	var under_title: bool = hud.title_screen.visible
	var replay = load("res://scripts/replay/replay.gd").new()       # (load: it uses scripts that use main's)
	add_child(replay)
	replay.closed.connect(func():
		if under_title:
			hud.show_title(SaveGame.exists())
		hud.open_simulator())
	replay.start(self, saved)


## Play a gauntlet yourself and compare each turn with the AI (replay/versus.gd); on leaving, back to the simulator.
func play_versus(cfg: Dictionary) -> void:
	var under_title: bool = hud.title_screen.visible
	versus = load("res://scripts/replay/versus.gd").new()
	add_child(versus)
	versus.closed.connect(func():
		versus = null
		if under_title:
			hud.show_title(SaveGame.exists())
		hud.open_simulator())
	versus.start(self, cfg)


func _record(e: Dictionary) -> void:
	if game.recorder != null:
		game.recorder.add(e)


## Developer > Battle sandbox: the setup window over the title screen.
func open_sandbox() -> void:
	if get_tree().root.find_child(BattleSandbox.NAME, true, false) != null:
		return
	var window := BattleSandbox.open_over(get_tree())
	window.start_requested.connect(func(s):
		window.close()
		_drop_try()
		start_sandbox(s))


## "Try it" of the Domino creator: fight with the domino as it is on screen. Leaving goes back to the creator.
func try_domino(row: Dictionary, level: int, creator) -> void:
	_drop_try()
	var title: String = DominoBench.register_draft(row)      # (into the catalogue of this process only)
	_sandbox_cleanup = func(): DominoBench.unregister_draft(title)
	_sandbox_back = func():
		if is_instance_valid(creator):
			creator.visible = true
			creator.holder.visible = true
	creator.visible = false
	start_sandbox(BattleSandbox.setup_for_domino(title, level, DominoBench.character_for(row.get("categories", []))))


## "Try it" of the Enemy creator: fight the enemy as it is on screen.
func try_enemy(def: Dictionary, creator) -> void:
	_drop_try()
	Enemies.LIST[TRY_ENEMY] = def.duplicate(true)
	_sandbox_cleanup = func(): Enemies.LIST.erase(TRY_ENEMY)
	_sandbox_back = func():
		if is_instance_valid(creator):
			creator.get_parent().visible = true
	creator.get_parent().visible = false
	var setup := BattleSandbox.load_setup()
	setup.enemy = TRY_ENEMY
	setup.enemy_hp = 0
	start_sandbox(setup)


## "Try it" of the Artifact creator: fight with the artifact or weapon as it is on screen (row: relics.json keys).
func try_relic(row: Dictionary, weapon: bool, creator) -> void:
	_drop_try()
	var short := RelicSchema.to_row(row, weapon)
	var id := Icons.slug(short.n)
	var artifacts: Array = Relics.TABLE
	var weapons: Array = Relics.WEAPONS
	var list: Array = (weapons if weapon else artifacts).duplicate()
	var at := list.map(func(r): return Icons.slug(r.n)).find(id)
	if at < 0:
		list.append(short)
	else:
		list[at] = short
	if weapon:
		Relics.WEAPONS = list
	else:
		Relics.TABLE = list
	_sandbox_cleanup = func():
		Relics.TABLE = artifacts
		Relics.WEAPONS = weapons
	_sandbox_back = func():
		if is_instance_valid(creator):
			creator.get_parent().visible = true
	creator.get_parent().visible = false
	start_sandbox(BattleSandbox.setup_for_relic(id, weapon))


## Forget the last thing tried: it leaves the catalogue, and leaving the sandbox goes to the setup window again.
func _drop_try() -> void:
	if _sandbox_cleanup.is_valid():
		_sandbox_cleanup.call()
	_sandbox_cleanup = Callable()
	_sandbox_back = Callable()


## Fight the setup's battle. Your run is not touched: this is another Game that is never saved.
func start_sandbox(setup: Dictionary) -> void:
	if versus != null:
		versus.close()
	if run_active and not game.sandbox:
		autosave_point()              # (tried from Settings in a battle: Load game brings you back to it)
	for window in [hud.settings_window, hud.library_window]:
		if window.visible:
			window.close()
	hud.hide_title()
	if game.recorder != null and not game.recorder.entries.is_empty():
		game.recorder.save()          # the run you leave behind stays watchable
	if sandbox_bar == null:
		_library_was = Library.recording
		sandbox_bar = SandboxBar.new()
		sandbox_bar.restart_pressed.connect(_on_restart_battle)
		sandbox_bar.setup_pressed.connect(_leave_sandbox)
		hud.add_child(sandbox_bar)
		hud.move_child(sandbox_bar, hud.toast_stack.get_index() + 1)     # above the board, under the windows
	sandbox_bar.name_back(_sandbox_back.is_valid())
	Library.recording = false
	run_active = false
	_clear_input()
	var fight = Game.new()
	game = fight
	game.ui = self
	await BattleSandbox.begin(game, setup)      # (the run's own opening: intro, then the hand flies in)
	if game != fight:
		return
	_refresh_ui()
	game.stuck_check()


## Back from a sandbox fight to its setup window.
func _leave_sandbox() -> void:
	if game.busy != 0 and not game.ended:
		return
	_clear_input()
	Library.recording = _library_was
	sandbox_bar.queue_free()
	sandbox_bar = null
	var back := _sandbox_back
	_drop_try()
	game = Game.new()
	game.ui = self
	game.leave_battle()
	_refresh_ui()
	hud.show_title(SaveGame.exists())
	if back.is_valid():
		back.call()
	else:
		open_sandbox()


## Menu button: save and go back to the title screen.
func _open_menu() -> void:
	if game.busy != 0 and not game.ended:
		return
	if versus != null:
		versus.close()
		return
	if game.sandbox:
		_leave_sandbox()
		return
	autosave_point()
	hud.show_title(SaveGame.exists())


## A domino went into the hand: it flies in from the Stack button ("stack") or the top of the screen.
func card_entered(d, source: String) -> void:
	hud.queue_entry(d, source)


## A domino was discarded: it is flung off the screen.
func card_discarded(d) -> void:
	hud.fling(d)


func note_play() -> void:
	hud.note_play()


func finished() -> void:
	if game.recorder != null:
		game.recorder.save()
	_refresh_ui()


# ---- showing the game in the HUD ------------------------------------------

func _refresh_ui() -> void:
	chor.set_enemy(game.foe.title, str(Enemies.by_id(game.foe.id).get("sprite", "")))
	if death_layer.active and game.in_battle and game.foe.hp > 0:
		death_layer.clear()          # a new enemy: it is drawn again
	_follow_hand()
	if sel >= game.hand.size():
		sel = -1
	_sync_hint()
	hud.refresh(game, {
		"sel": sel,
		"pending": pending != null,
		"drag_index": drag.i if drag != null else -1,
		"kb_hint": _kb_hint() if drag != null and drag.has("kb") else "",
		"pending_index": pending.i if pending != null else -1,
		"keep_hand_low": _pending_behind_hand(),
		"move": pending if pending != null else {},
	})
	if sandbox_bar != null:
		sandbox_bar.update(game, intro)
	if game.ended and not game.sandbox:
		hud.show_game_over(_stats_rows())
	else:
		hud.hide_game_over()


## The hint line while the keyboard has a domino on the board.
func _kb_hint() -> String:
	return "%s move, %s rotates, %s places, %s cancels" % ["D-pad / stick" if Keybinds.using_pad else "Arrows", Keybinds.label("rotate"), Keybinds.label("confirm"), Keybinds.label("cancel")]


## A domino waiting for OK where the raised hand would cover it: the hand stays down until OK or Cancel.
func _pending_behind_hand() -> bool:
	if pending == null:
		return false
	var d := Game.dims(pending.rot)
	var middle := to_global(_P(pending.x + d.x / 2.0, pending.y + d.y / 2.0, PEND_LIFT))
	return middle.y > hud.tray_home_top()


## Effects that are still resolving can add dominoes to the hand or take them out while the player is choosing one. The
## selection, the domino being dragged and the one waiting for OK follow their domino to its new place in the hand, and are
## dropped if it is gone.
func _follow_hand() -> void:
	var cur: Array = game.hand
	var same := _seen_hand.size() == cur.size()
	if same:
		for k in cur.size():
			if _seen_hand[k] != cur[k]:
				same = false
				break
	if not same:
		sel = _moved(sel)
		if drag != null:
			var di := _moved(drag.i)
			if di < 0:
				drag = null
				hud.set_ghost(false, null, Vector2.ZERO)
			else:
				drag.i = di
		if pending != null:
			var pi := _moved(pending.i)
			if pi < 0:
				pending = null
				pdrag = null
			else:
				pending.i = pi
	_seen_hand = cur.duplicate()


## Where the domino that stood at index i in the last seen hand is now (-1 if it is gone, or there was none).
func _moved(i: int) -> int:
	if i < 0 or i >= _seen_hand.size():
		return -1
	return game.hand.find(_seen_hand[i])


func _stats_rows() -> Array:
	var s: Dictionary = game.stats
	var board_pips := 0
	for p in game.placed:
		board_pips += maxi(p.a, 0) + maxi(p.b, 0)
	var hand_pips := 0
	for d in game.hand:
		hand_pips += d.total()
	var sec := int((s.t1 - s.t0) / 1000.0)
	var eff := int(round(100.0 * s.spent / maxi(1, s.spent + s.wasted)))
	return [
		["Result", game.reason], ["Battles won", s.battles], ["Turns", s.turn],
		["Time", "%d:%02d" % [sec / 60, sec % 60]], ["Lives lost", s.lost],
		["Your dominoes", s.played], ["Computer dominoes", s.cpu],
		["Damage dealt", s.dealt], ["Damage taken", s.taken], ["Damage blocked", s.absorbed],
		["Shield gained", s.shield], ["HP healed", s.healed], ["Dominoes drawn", s.drawn],
		["Dominoes rerolled", s.rerolls], ["Self damage", s.selfdmg], ["Dominoes owned", game.collection.size()], ["Artifacts", game.relics.size() + game.stored_relics.size()],
		["Pips you played", s.pips], ["Pips left in hand", hand_pips], ["Pips on board", board_pips],
		["Energy spent", s.spent], ["Energy wasted", s.wasted], ["Energy efficiency", "%d%%" % eff],
		["Free plays", s.free], ["Doubles played", s.doubles], ["Costliest play", s.max_cost],
	]


# ---- the hint on the board ------------------------------------------------
# "Show on board" in the hint window: every step of the plan is outlined and numbered, and the next one is set down
# ready for OK. It follows what you do, and is dropped as soon as you play something else or the turn ends.

var hint = null        # {steps, turn, battle, offered}: the steps still to play (see solver/search.gd play())


func show_hint(steps: Array) -> void:
	sel = -1
	drag = null
	pending = null
	pdrag = null
	hint = {"steps": steps.duplicate(true), "turn": game.history.turn, "battle": game.battle_no, "offered": false}
	_refresh_ui()


## The hand index of the domino of a step, -1 when it is not there (yet).
func _hint_index(step: Dictionary) -> int:
	for i in game.hand.size():
		var d = game.hand[i]
		var same: bool = d == step.real if step.real != null else d.data.title == step.title
		if same and d.a == step.a and d.b == step.b:
			return i
	return -1


func _sync_hint() -> void:
	if hint == null:
		return
	if not game.in_battle or game.ended or hint.turn != game.history.turn or hint.battle != game.battle_no:
		hint = null
		return
	while not hint.steps.is_empty():
		var m: Dictionary = hint.steps[0].m
		var there := false
		for p in game.placed:
			if p.owner == "p" and p.x == m.x and p.y == m.y and p.rot == m.rot and p.a == m.a and p.b == m.b:
				there = true
		if not there:
			break
		hint.steps.pop_front()
		hint.offered = false
	if hint.steps.is_empty():
		hint = null
		return
	if game.busy != 0 or pending != null or drag != null or hint.offered:
		return
	var step: Dictionary = hint.steps[0]
	var i := _hint_index(step)
	if i < 0:
		hint = null        # you played something else
		return
	var move: Dictionary = step.m.duplicate()
	move.i = i
	if not game.check_p(move).ok:
		hint = null
		return
	pending = move
	hint.offered = true
	sel = -1
	if not step.choices.is_empty():
		toast("Hint: choose %s" % ", ".join(step.choices))


## The steps still to play, lying flat on the board as pale dominoes, numbered in order.
## The hint's dominoes that are still to be shown, numbered in play order.
func _hint_items() -> Array:
	var out: Array = []
	if hint == null or game.busy != 0:
		return out
	for k in hint.steps.size():
		var m: Dictionary = hint.steps[k].m
		if pending != null and pending.x == m.x and pending.y == m.y and pending.rot == m.rot:
			continue          # this one is set down, waiting for OK
		var it := m.duplicate()
		it["hint"] = k + 1
		out.append(it)
	return out


## One hint domino, drawn in its turn in draw_order() so dominoes in front of it cover it.
func _draw_hint(m: Dictionary) -> void:
	_draw_iso(m, 0.0, 2.0, "hint")
	var d := Game.dims(m.rot)
	var at := _P(m.x + d.x / 2.0, m.y + d.y / 2.0, 2.0) + Vector2(-3, 4)      # the step number, on the divider
	draw_string_outline(font, at, str(m.hint), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 4, Color.BLACK)
	draw_string(font, at, str(m.hint), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.WHITE)


# ---- buttons and the hand -------------------------------------------------

func _on_cancel_pressed() -> void:
	hint = null
	pending = null
	_refresh_ui()


## Right click with nothing being dragged: the selection and a domino waiting for OK are cancelled.
func _deselect() -> void:
	if sel < 0 and pending == null:
		return
	sel = -1
	pending = null
	pdrag = null
	_refresh_ui()


func _commit_pending() -> void:
	if pending == null:
		return
	var m: Dictionary = pending
	var res: Dictionary = game.check_p(m)
	if not res.ok:
		hud.toast(res.why, "warn")
		return
	pending = null
	sel = -1
	if game.recorder != null and game.can_queue():
		# q: played while the one before was still resolving
		game.recorder.add({"t": "play", "m": m.duplicate(), "key": "%s|%d" % [game.hand[m.i].data.title, game.hand[m.i].level()], "q": game.busy == 2})
	game.play_domino(m)


func _on_end_pressed() -> void:
	if pending != null:
		return
	sel = -1
	drag = null
	if not game.ended and (game.busy == 0 or (game.busy == 2 and not game.end_turn_requested)):
		_record({"t": "end", "q": game.busy == 2})
	game.end_turn()


func _on_new_game() -> void:
	if game.sandbox:
		_on_restart_battle()      # (New game in Settings: the sandbox fight again)
		return
	hud.open_character_select(-1)      # (from the game over screen or Settings)


## Nothing is selected: no domino of the hand or on the board, and no picked square (with its hint line).
func _drop_selection() -> void:
	sel = -1
	drag = null
	pending = null
	pdrag = null
	picked_cell = null
	_tap = null
	_set_tile_info("")
	hud.set_ghost(false, null, Vector2.ZERO)


## Forget any half-made move (selection, drag, placed-but-not-confirmed domino).
func _clear_input() -> void:
	hud.cancel_animations()
	hint = null
	_drop_selection()
	chor.reset()
	death_layer.clear()
	if intro:
		_end_intro()


func _on_restart_battle() -> void:
	_record({"t": "restart"})          # (before: restarting saves the game)
	if not game.restart_battle():
		if game.recorder != null:
			game.recorder.pop()
	else:
		_clear_input()
		# the battle opens again, as it did the first time: the hand flies back in once the board is there
		var restarted = game
		for d in restarted.hand:
			hud.queue_entry(d, "stack")
		restarted.busy = 1             # nothing can be played until the opening is over
		await battle_intro()
		restarted.busy = 0
		_refresh_ui()
		restarted.stuck_check()


func _on_rewind_turn() -> void:
	if pending == null and game.restart_turn():
		_record({"t": "rewind"})
		_clear_input()
		_refresh_ui()


func _can_play_now() -> bool:
	return game.can_queue() and pending == null


## Tap a domino in the hand: the first tap selects it, tapping the selected one turns it.
func _on_domino_tapped(view) -> void:
	if not _can_play_now():
		return
	if drag != null and drag.has("kb"):
		drag = null          # the mouse takes over from the keyboard cursor
	_set_tile_info("")
	if sel == view.index:
		if game.can_rotate():
			game.hand[view.index].ang += 90
	else:
		sel = view.index
	_refresh_ui()


## The Rotate button (touch screens): turns the selected domino.
func _on_rotate_button() -> void:
	if not _can_play_now() or sel < 0 or sel >= game.hand.size() or not game.can_rotate():
		return
	game.hand[sel].ang += 90
	_refresh_ui()


func _on_drag_started(view) -> void:
	if not _can_play_now():
		return
	_set_tile_info("")
	sel = view.index
	var d = game.hand[sel]
	drag = {"i": sel, "x": 0, "y": 0, "rot": posmod(int(d.ang / 90.0), 4), "a": d.a, "b": d.b, "on": false}
	_refresh_ui()


func _on_drag_moved(_view, pos: Vector2) -> void:
	if drag != null:
		_update_drag(pos)


func _on_drag_released(_view, pos: Vector2) -> void:
	# A drag never turns the domino: it is dropped on the board, or let go over the hand (which just puts it back).
	if drag != null:
		_update_drag(pos)
		_drop()


func _on_rotate_requested(_view) -> void:
	if drag != null:
		_rotate_drag()


func _update_drag(pos: Vector2) -> void:
	drag.on = hud.drag_over_board(pos)
	if drag.on:
		var g := _to_grid(to_local(Vector2(pos.x, pos.y - FINGER)))
		var d := Game.dims(drag.rot)
		drag.x = int(round(g.x - d.x / 2.0))
		drag.y = int(round(g.y - d.y / 2.0))
		Game.clamp_m(drag)
	_set_tile_info(_info_under(drag) if drag.on else "")
	# off the board the domino follows the pointer over the tray
	hud.set_ghost(not drag.on, game.hand[drag.i], pos)


func _rotate_drag() -> void:
	if not game.can_rotate():
		return
	drag.rot = (drag.rot + 1) % 4
	game.hand[drag.i].ang += 90
	_update_drag(get_viewport().get_mouse_position())


func _drop() -> void:
	var d: Dictionary = drag
	drag = null
	_set_tile_info("")
	hud.set_ghost(false, null, Vector2.ZERO)
	if d.on:
		var res: Dictionary = game.check_p(d)
		if res.ok:
			pending = {"x": d.x, "y": d.y, "rot": d.rot, "a": d.a, "b": d.b, "i": d.i}
		else:
			hud.toast(res.why, "warn")
	_refresh_ui()


# ---- input on the board ---------------------------------------------------
# The pending domino can be tapped (to place it) or dragged to another spot.
# Mouse and touch both arrive as mouse events (touch emulation is on by default).

func _input(event: InputEvent) -> void:
	if not OS.has_feature("web"):
		return

	if event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed \
			and drag != null and not drag.has("kb"):
		_drop()

func _unhandled_input(event: InputEvent) -> void:
	if not game.in_battle or not game.can_queue():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		# the middle button always drags the board, whatever is selected
		panning = {"start": event.position, "pan0": pan} if event.pressed else null
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if drag == null:             # (a right click while a domino is dragged turns it: the tile of the hand does that)
			_deselect()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.double_click:
			recentre()                  # a double click brings the board back
			return
		if event.pressed:
			var nothing_selected: bool = sel < 0 and drag == null and pending == null
			_press(event.position)
			if nothing_selected:
				panning = {"start": event.position, "pan0": pan}      # nothing selected: dragging moves the board
		else:
			panning = null
			_release()
	elif event is InputEventMouseMotion:
		if drag == null:
			_set_tile_info(_info_at(event.position))
		if panning != null:
			if recentre_tween != null:
				recentre_tween.kill()
				recentre_tween = null
			pan = (panning.pan0 + event.position - panning.start).clamp(-PAN_LIMIT, PAN_LIMIT)
			_place_board()
		_motion(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed and event.index >= 1 and drag != null:
			_rotate_drag()      # second finger rotates the domino being dragged


## What the square does, in words: the mark of the domino on it ("Burned 3: ..."), else its effect tile ("Draw tile: Draw 1
## domino"), else its condition ("Green tile: skills only"). "" for a plain square.
func _cell_info(cell: Vector2) -> String:
	if not game.in_battle:
		return ""
	if game.occ.has(cell):
		var pm: Dictionary = game.placed_mark(int(game.occ[cell].id))
		return Marks.tooltip(pm.k, pm.n)
	if game.specials.has(cell):
		return Special.tooltip(game.specials[cell], game.special_n(cell, game.specials[cell]))
	return game.condition_text(cell)


## The same for the square under a screen position.
func _info_at(pos: Vector2) -> String:
	var g := _to_grid(to_local(pos))
	return _cell_info(Vector2(floor(g.x), floor(g.y)))


## The first square under a domino (placed at m) that has something to say.
func _info_under(m: Dictionary) -> String:
	var d := Game.dims(m.rot)
	for dx in int(d.x):
		for dy in int(d.y):
			var t := _cell_info(Vector2(m.x + dx, m.y + dy))
			if t != "":
				return t
	return ""


func _set_tile_info(text: String) -> void:
	if text == tile_info:
		return
	tile_info = text
	hud.set_tile_info(text)


## An effect tile (special_tiles.gd) or the bonus of a conditional tile: its animation, or rising dots. Drawn in turn in
## draw_order(), so that dominoes in front cover it.
func _draw_special(cell: Vector2, alpha: float = 1.0) -> void:
	var kind := ""
	var color := Color.WHITE
	if game.specials.has(cell):
		kind = game.specials[cell]
		color = Special.KINDS[kind].color
	else:
		var fx: Dictionary = Special.BONUS_FX[game.tiles[cell]]
		kind = fx.kind
		color = fx.color
	TileFx.draw(self, kind, _P(cell.x + 0.5, cell.y + 0.5), color,
			Time.get_ticks_msec() / 1000.0, int(cell.x) * 31 + int(cell.y), alpha)


func _to_grid(p: Vector2) -> Vector2:
	var u := (p.x - ORIGIN.x) / HW
	var v := (p.y - ORIGIN.y) / HH
	return Vector2((u + v) / 2.0, (v - u) / 2.0)


func _P(gx: float, gy: float, z := 0.0) -> Vector2:
	return Vector2(round(ORIGIN.x + (gx - gy) * HW), round(ORIGIN.y + (gx + gy) * HH - z))


func _hit_pending(pos: Vector2) -> bool:         # pos: where the pointer is on the screen
	var d := Game.dims(pending.rot)
	for z in [0.0, PEND_LIFT + THICK]:
		var g := _to_grid(to_local(pos) + Vector2(0, z))
		if g.x >= pending.x and g.x < pending.x + d.x and g.y >= pending.y and g.y < pending.y + d.y:
			return true
	return false


func _press(pos: Vector2) -> void:
	if drag != null and drag.has("kb") and not hud.tray.get_global_rect().has_point(pos):
		drag = null                 # a click drops the keyboard cursor
		sel = -1
		_refresh_ui()
	if sel < 0 and drag == null and pending == null:
		_set_tile_info(_info_at(pos))        # inspecting: a click (a tap) on a tile says what it does
		var g := _to_grid(to_local(pos))
		_tap = {"pos": pos, "cell": Vector2(floor(g.x), floor(g.y))}
	if pending != null and _hit_pending(pos):
		pdrag = {"start": pos, "g0": _to_grid(to_local(pos)), "x": pending.x, "y": pending.y, "moved": false}
	elif sel >= 0 and not hud.tray.get_global_rect().has_point(pos):
		sel = -1                  # a click anywhere but the hand deselects
		_refresh_ui()


func _motion(pos: Vector2) -> void:
	if _tap != null and pos.distance_to(_tap.pos) > 8:
		_tap = null               # a drag of the board, not a tap
	if pdrag != null:
		if pos.distance_to(pdrag.start) > 6:
			pdrag.moved = true
		if pdrag.moved:
			var g := _to_grid(to_local(pos))
			pending.x = pdrag.x + int(round(g.x - pdrag.g0.x))
			pending.y = pdrag.y + int(round(g.y - pdrag.g0.y))
			Game.clamp_m(pending)


func _release() -> void:
	if _tap != null:
		var c: Vector2 = _tap.cell
		var on_board: bool = c.x >= 0 and c.y >= 0 and c.x < Game.N and c.y < Game.N
		picked_cell = c if on_board and c != picked_cell else null       # a second tap takes the outline off
		_tap = null
	if pdrag != null:
		var tap: bool = not pdrag.moved
		pdrag = null
		if tap:
			_commit_pending()


# ---- per frame ------------------------------------------------------------

## The outline round the picked square: the same glow as a playable domino. It goes as soon as a domino is in play.
func _show_picked() -> void:
	if not game.in_battle or sel >= 0 or drag != null or pending != null:
		picked_cell = null
	if picked_cell == null:
		cell_outline.show_outline(PackedVector2Array(), {})
		return
	var c: Vector2 = picked_cell
	var style: Dictionary = DominoOutline.PLAYABLE.duplicate()
	style.width /= scale.x          # the board is zoomed: keep the line as thick as the one round a domino
	style.glow /= scale.x
	style["hollow"] = true
	cell_outline.show_outline(PackedVector2Array([_P(c.x, c.y), _P(c.x + 1, c.y), _P(c.x + 1, c.y + 1), _P(c.x, c.y + 1)]), style)


func _process(_delta: float) -> void:
	_show_picked()
	# the tags follow the characters
	var anchors := {}
	for who in ["c", "p"]:
		var c := char_center(who)
		anchors[who] = Vector2(c.x, c.y + chor.actors[who].sprite.shift.y - _char_height(who) - 6)
	hud.place_tags(to_global(anchors.c), to_global(anchors.p))
	hud.set_recentre_visible(game.in_battle and pan.length() > 8.0)
	queue_redraw()


func char_center(who: String) -> Vector2:
	var o: Vector2 = Game.CH[who]
	return _P(o.x + Game.CHAR_SIZE / 2.0, o.y + Game.CHAR_SIZE / 2.0)


func _char_height(who: String) -> float:
	var a = chor.actors[who]
	return float(a.sprite.height)


# ---- drawing --------------------------------------------------------------

func _draw() -> void:
	if not game.in_battle:
		return          # no battle: no board, no characters
	if intro:           # the opening: only the battlers, and their squares once they have arrived
		if reveal != null:
			_draw_reveal((Time.get_ticks_msec() - _reveal_t0) / 1000.0 / _reveal_scale)
		if intro_floor:
			_draw_footprints(clampf((Time.get_ticks_msec() - _floor_t0) / 1000.0 / _reveal_scale / INTRO_FLOOR_SEC, 0.0, 1.0))
		for it in draw_order():
			if it.has("ch"):
				_draw_char(it.ch)
		return
	var n := Game.N
	for j in n:
		for i in n:
			_draw_cell(Vector2(i, j))
	for cell in game.tiles:
		_draw_condition(cell)
	_draw_edge()

	_draw_footprints()

	var act = null
	if drag != null and drag.on:
		act = drag
	elif pending != null:
		act = pending
	var res: Dictionary = {}
	if act != null:
		res = game.check_p(act)
		_draw_highlight(act, res.ok)

	var covered := false
	for it in draw_order():
		if it.has("ch"):
			if not covered:       # the battlers are drawn after everything on the board: a hidden board goes under them
				covered = true
				_draw_board_cover()
			_draw_char(it.ch)
		elif it.has("tile"):
			_draw_special(it.tile)
		elif it.has("hint"):
			_draw_hint(it)
		else:
			_draw_iso(it, 0.0, PLACED_THICK, "player" if it.owner == "p" else "cpu")
	chor.draw_fx(self)          # effect animations (scenes/fx/) on top of the characters

	if act != null:
		var lift := LIFT if act == drag else PEND_LIFT
		_draw_iso(act, lift, THICK, "active")
		var d := Game.dims(act.rot)
		var c := _P(act.x + d.x / 2.0, act.y + d.y / 2.0, LIFT + THICK + 6)
		_label_box(c + Vector2(0, -16), ("-%d" % res.cost) if res.ok else res.why, res.ok)


## An animation faded the board out (hide_board): the background colour over it.
func _draw_board_cover() -> void:
	if chor.board_alpha < 1.0:
		var cover := Color(RenderingServer.get_default_clear_color(), 1.0 - chor.board_alpha)
		draw_rect(Rect2(to_local(Vector2.ZERO), get_viewport_rect().size / ZOOM).grow(8.0), cover)


func _cell_points(cell: Vector2) -> PackedVector2Array:
	return PackedVector2Array([_P(cell.x, cell.y), _P(cell.x + 1, cell.y), _P(cell.x + 1, cell.y + 1), _P(cell.x, cell.y + 1)])


## One square of the plain board.
func _draw_cell(cell: Vector2, alpha: float = 1.0) -> void:
	if tile_tex:
		draw_texture(tile_tex, _P(cell.x, cell.y) + Vector2(-HW, 0), Color(1, 1, 1, alpha))
	else:
		var q := _cell_points(cell)
		q.append(q[0])
		draw_polyline(q, Color(0.8, 0.8, 0.8, alpha), 1.0)


## A conditional tile: light green takes skills only, pink takes attacks only.
func _draw_condition(cell: Vector2, alpha: float = 1.0) -> void:
	var tc := Color(0.62, 0.92, 0.6, 0.75) if game.tiles[cell] == "skill" else Color(1.0, 0.65, 0.82, 0.75)
	tc.a *= alpha
	var tp := _cell_points(cell)
	draw_colored_polygon(tp, tc)
	tp.append(tp[0])
	draw_polyline(tp, Color(tc.darkened(0.4), tc.a), 1.0)


func _draw_edge(alpha: float = 1.0) -> void:
	var n := Game.N
	draw_polyline(PackedVector2Array([_P(0, 0), _P(n, 0), _P(n, n), _P(0, n), _P(0, 0)]), Color(0, 0, 0, alpha), 2.0)


## The board appearing (the opening of a battle), t seconds in.
func _draw_reveal(t: float) -> void:
	for cell in reveal.born:
		var a: float = reveal.cell_alpha(cell, t)
		if a > 0.0:
			_draw_cell(cell, a)
		var g: float = reveal.glow(cell, t)
		if g > 0.0:
			var tint: Color = FOOTPRINT_COLORS[reveal.side[cell]].lightened(0.5)
			draw_colored_polygon(_cell_points(cell), Color(tint, g * (0.6 if reveal.branch.has(cell) else 0.25)))
			if reveal.branch.has(cell):
				var half := Vector2(0.5, 0.5)
				var from: Vector2 = reveal.parent[cell] + half
				var to: Vector2 = cell + half
				draw_line(_P(from.x, from.y), _P(to.x, to.y), Color(tint.lightened(0.4), g), 2.0)
	var shown: float = reveal.tiles_alpha(t)
	if shown > 0.0:
		for cell in game.tiles:
			_draw_condition(cell, shown)
		for cell in _bonus_cells():
			_draw_special(cell, shown)
	_draw_edge(clampf((t - BoardReveal.GROW_SEC * 0.7) / (BoardReveal.GROW_SEC * 0.3), 0.0, 1.0))
	for cell in game.specials:
		var w: float = reveal.wave(cell, t)
		if w <= 0.0:
			continue
		var color: Color = Special.KINDS[game.specials[cell]].color
		if w < 1.0:           # two diamonds that spread from the square and die away
			var middle := _P(cell.x + 0.5, cell.y + 0.5)
			for lag in [0.0, 0.3]:
				var k := clampf((w - lag) / (1.0 - lag), 0.0, 1.0)
				if k <= 0.0:
					continue
				var r := 0.4 + 1.8 * k
				var ring := PackedVector2Array([middle + Vector2(0, -HH * r), middle + Vector2(HW * r, 0),
						middle + Vector2(0, HH * r), middle + Vector2(-HW * r, 0), middle + Vector2(0, -HH * r)])
				draw_polyline(ring, Color(color.lightened(0.2), 1.0 - k), 2.0)
			draw_colored_polygon(_cell_points(cell), Color(color.lightened(0.5), 0.7 * (1.0 - w)))
		_draw_special(cell, minf(1.0, w * 2.0))


## The squares under the two battlers: blue for you, red for the enemy. p: how far their entrance is (1 = there, as they
## stay). An outline closes in from outside and lands (INTRO_HIT), the square flashes white and cools to its colour while
## shockwaves spread and a column of light dies away above it.
func _draw_footprints(p: float = 1.0) -> void:
	var cs := float(Game.CHAR_SIZE)
	for who in Game.CH:
		var o: Vector2 = Game.CH[who]
		var fp := PackedVector2Array([_P(o.x, o.y), _P(o.x + cs, o.y), _P(o.x + cs, o.y + cs), _P(o.x, o.y + cs)])
		var c: Color = FOOTPRINT_COLORS[who]
		if p < INTRO_HIT:        # closing in
			var k := p / INTRO_HIT
			draw_colored_polygon(fp, Color(c, 0.35 * k))
			_draw_diamond(fp, lerpf(3.5, 1.0, k * k), Color(c.lightened(0.4), k), 2.0)
			continue
		var after := (p - INTRO_HIT) / (1.0 - INTRO_HIT)     # 0 as it lands, 1 when settled
		var hot := pow(1.0 - after, 2.0)
		if hot > 0.0:            # the column of light (fp: top, right, bottom, left corner)
			var up := Vector2(0.0, -110.0 * (0.4 + 0.6 * after))
			var clear := Color(c, 0.0)
			var glow := Color(c.lightened(0.4), 0.85 * hot)
			draw_polygon(PackedVector2Array([fp[3], fp[2], fp[1], fp[1] + up, fp[2] + up, fp[3] + up]),
					PackedColorArray([glow, glow, glow, clear, clear, clear]))
		draw_colored_polygon(fp, Color(c.lerp(Color.WHITE, hot), lerpf(0.55, 0.95, hot)))
		draw_polyline(PackedVector2Array([fp[0], fp[1], fp[2], fp[3], fp[0]]), c.darkened(0.45).lerp(Color.WHITE, hot), 1.0)
		if after < 1.0:          # two shockwaves, one after the other
			for lag in [0.0, 0.25]:
				var k := clampf((after - lag) / (1.0 - lag), 0.0, 1.0)
				if k > 0.0:
					_draw_diamond(fp, 1.0 + 2.6 * (1.0 - pow(1.0 - k, 2.0)), Color(c.lightened(0.3), 1.0 - k), 2.0)


## The outline of a footprint (its four corners), grown about its middle.
func _draw_diamond(corners: PackedVector2Array, grow: float, color: Color, width: float) -> void:
	var middle := (corners[0] + corners[2]) / 2.0
	var out := PackedVector2Array()
	for corner in corners:
		out.append(middle + (corner - middle) * grow)
	out.append(out[0])
	draw_polyline(out, color, width)


func _draw_highlight(m: Dictionary, ok: bool) -> void:
	var d := Game.dims(m.rot)
	var poly := [_P(m.x, m.y), _P(m.x + d.x, m.y), _P(m.x + d.x, m.y + d.y), _P(m.x, m.y + d.y)]
	draw_colored_polygon(PackedVector2Array(poly), Color(0, 0, 0, 0.25 if ok else 0.1))
	poly.append(poly[0])
	draw_polyline(PackedVector2Array(poly), Color.BLACK, 2.0)
	if not ok:
		draw_line(poly[0], poly[2], Color.BLACK, 2.0)
		draw_line(poly[1], poly[3], Color.BLACK, 2.0)


## style: "active" (black), "player" (white), "cpu" (grey), "hint" (pale yellow)
func _draw_iso(m: Dictionary, z: float, t: float, style: String) -> void:
	var d := Game.dims(m.rot)
	var x: int = m.x
	var y: int = m.y
	var z1 := z + t
	var top_c := Color.WHITE
	var left_c := Color(0.8, 0.8, 0.8)
	var right_c := Color(0.6, 0.6, 0.6)
	var pip_white := false
	var mk := _mark_of(m)
	if Marks.valid(mk.k) and style != "active":
		top_c = Marks.COLORS[mk.k]
		left_c = top_c.darkened(0.2)
		right_c = top_c.darkened(0.4)
	if style == "active":
		top_c = Color(0.05, 0.05, 0.05)
		left_c = Color(0.25, 0.25, 0.25)
		right_c = Color(0.4, 0.4, 0.4)
		pip_white = true
	elif style == "hint":
		top_c = Color(1.0, 0.9, 0.45, 0.85)
		left_c = Color(0.8, 0.7, 0.3, 0.85)
		right_c = Color(0.65, 0.55, 0.2, 0.85)
	elif style == "cpu":
		top_c = Color(0.72, 0.72, 0.72)
		left_c = Color(0.5, 0.5, 0.5)
		right_c = Color(0.38, 0.38, 0.38)
	var left := [_P(x, y + d.y, z1), _P(x + d.x, y + d.y, z1), _P(x + d.x, y + d.y, z), _P(x, y + d.y, z)]
	var right := [_P(x + d.x, y, z1), _P(x + d.x, y + d.y, z1), _P(x + d.x, y + d.y, z), _P(x + d.x, y, z)]
	var top := [_P(x, y, z1), _P(x + d.x, y, z1), _P(x + d.x, y + d.y, z1), _P(x, y + d.y, z1)]
	_poly(left, left_c)
	_poly(right, right_c)
	_poly(top, top_c)
	# divider and pips on the top face
	var line_c := Color.WHITE if pip_white else Color.BLACK
	if d.x == 2:
		draw_line(_P(x + 1, y + 0.12, z1), _P(x + 1, y + 0.88, z1), line_c, 1.0)
	else:
		draw_line(_P(x + 0.12, y + 1, z1), _P(x + 0.88, y + 1, z1), line_c, 1.0)
	var cs := Game.cells_of(m)
	var pips := [m.a, m.b]
	var pk: Array = m.get("pk", ["", ""])
	for k in 2:
		if pips[k] < 0:
			DominoArt.glyph(self, _P(cs[k].x + 0.5, cs[k].y + 0.5, z1), pips[k], line_c, 1.0)
		for idx in (DominoArt.PIPS[pips[k]] if pips[k] >= 0 else []):
			var gx: float = cs[k].x + 0.27 + (idx % 3) * 0.23
			var gy: float = cs[k].y + 0.27 + int(idx / 3.0) * 0.23
			DominoArt.dot(self, _P(gx, gy, z1) - Vector2(1, 1), pip_white, dot_tex, str(pk[k]))
	if Marks.valid(mk.k):
		DominoArt.draw_badge(self, _P(x, y + d.y, z1) + Vector2(9, -3), mk.k, mk.n, 7.0)


## The mark of a domino being drawn: a placed domino has it, the one being moved takes it from the hand.
func _mark_of(m: Dictionary) -> Dictionary:
	if m.has("mark"):
		return {"k": str(m.mark), "n": int(m.get("mark_n", 0))}
	if m.has("i") and m.i >= 0 and m.i < game.hand.size():
		return {"k": game.hand[m.i].mark, "n": game.hand[m.i].mark_n}
	return {"k": "", "n": 0}


func _poly(pts: Array, fill: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), fill)
	var o := pts.duplicate()
	o.append(pts[0])
	draw_polyline(PackedVector2Array(o), Color.BLACK, 1.0)


func _draw_char(who: String) -> void:
	var o: Vector2 = Game.CH[who]
	var other: Vector2 = Game.CH["c" if who == "p" else "p"]
	var half := Game.CHAR_SIZE / 2.0
	var center := _P(o.x + half, o.y + half)
	var to := (_P(other.x + half, other.y + half) - center).normalized()
	if who == "c" and death_layer.active:
		return          # the death layer draws the dying enemy
	var actor = chor.actors[who]
	# characters fade while a domino is being played so they do not hide the board, but not while they are acting
	var alpha := 0.2 if (sel >= 0 or pending != null or drag != null) else 1.0
	if actor.is_active():
		alpha = maxf(alpha, 0.65)
	actor.draw(self, center - Vector2(0.0, 4.0), to, alpha)


func _label_box(center: Vector2, txt: String, ok: bool) -> void:
	var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 8
	var r := Rect2((center - Vector2(w / 2.0, 9)).round(), Vector2(w, 18))
	draw_rect(r, Color.WHITE if ok else Color.BLACK)
	draw_rect(r, Color.BLACK, false, 1.0)
	draw_string(font, Vector2(r.position.x + 4, r.position.y + 13), txt,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color.BLACK if ok else Color.WHITE)


# ---- depth sorting --------------------------------------------------------
# The battlers stand on the ground and the placed dominoes are flat on it, so the battlers are always drawn above every
# domino: also when one lunges across the board to attack and passes over them. Dominoes are sorted among themselves, and
# the two battlers by where they are on the screen now (the one that is further back first).

## The conditional tiles with a bonus that no domino lies on yet: particles rise from these.
func _bonus_cells() -> Array:
	return game.tiles.keys().filter(func(c): return not game.occ.has(c) and game.condition_n(c) > 0)


## Everything on the board in the order it is drawn: placed dominoes, then the battlers ({"ch": "c"} and {"ch": "p"}).
func draw_order() -> Array:
	var tiles: Array = []
	for cell in game.specials.keys() + _bonus_cells():
		tiles.append({"tile": cell})
	var out: Array = depth_sorted(game.placed + _hint_items() + tiles)
	var who: Array = ["c", "p"]
	who.sort_custom(func(a, b): return _char_depth(a) < _char_depth(b))
	for w in who:
		out.append({"ch": w})
	return out


## How far forward a battler is on the screen: its footprint centre plus how far it has moved (a lunge).
func _char_depth(who: String) -> float:
	var o: Vector2 = Game.CH[who]
	var half := Game.CHAR_SIZE / 2.0
	return _P(o.x + half, o.y + half).y + chor.actors[who].offset.y

# A is drawn before B if A sits fully behind B along either board axis.
# If both axes disagree the two cannot overlap on screen, so their order does not matter.

func _rect(it: Dictionary) -> Array:
	if it.has("ch"):
		var o: Vector2 = Game.CH[it.ch]
		return [o.x, o.x + Game.CHAR_SIZE, o.y, o.y + Game.CHAR_SIZE]
	if it.has("tile"):
		return [it.tile.x, it.tile.x + 1, it.tile.y, it.tile.y + 1]
	var d := Game.dims(it.rot)
	return [it.x, it.x + d.x, it.y, it.y + d.y]


func _behind(r: Array, i: int, j: int) -> bool:
	return r[i][1] <= r[j][0] or r[i][3] <= r[j][2]


func _visit(j: int, items: Array, r: Array, vis: Array, out: Array) -> void:
	if vis[j]:
		return
	vis[j] = true
	for i in items.size():
		if i != j and _behind(r, i, j) and not _behind(r, j, i):
			_visit(i, items, r, vis, out)
	out.append(items[j])


func depth_sorted(items: Array) -> Array:
	var r := []
	var vis := []
	var out := []
	for it in items:
		r.append(_rect(it))
		vis.append(false)
	for j in items.size():
		_visit(j, items, r, vis, out)
	return out
