extends RefCounted
## Player options, saved to user://settings.cfg. Read them anywhere as Settings.show_damage_taken ...
## The Settings window (settings_window.gd) changes them and calls save().

const PATH := "user://settings.cfg"
const UiThemes = preload("res://scripts/ui_themes.gd")
const Keybinds = preload("res://scripts/keybinds.gd")

## Show how much HP you would lose to the enemy's attacks (on the intent line and on your HP bar).
static var show_damage_taken := true
## Show a card under the domino info for every keyword its text names (Fury, Shield, Thorns ...). On by default. (A new name: the
## old setting, "show_status_info", was off by default and many saves hold that "off".)
static var show_status_cards := true
## Show each domino's name (up to two lines) under it in the hand.
static var show_domino_names := false
## Draw the dominoes of the hand slanted (isometric, as they lie on the board) instead of flat.
static var slant_hand := false
## Pick-one screens (choice_window.gd): on, a click on a choice takes it at once. Off, a click only highlights it and the
## Confirm button takes it. The shop asks before it buys (shop_window.gd).
static var quick_select := false
## Page up / page down buttons ("^" and "v") under every list or text that scrolls and does not fit (scroll_pager.gd). For phones,
## where dragging a list is hard.
static var show_scroll_buttons := true
## The scroll bar next to a scrolling list. Off, the list still scrolls (wheel, drag, the buttons above), it just has no bar.
static var show_scrollbars := true

## How far a wheel notch or touchpad swipe scrolls, 1.0 = Godot's own step (scroll_speed.gd).
static var scroll_speed := 0.5

## Pan the camera to the enemy when you attack it or put an effect on it (to you for an effect on yourself, and to you when the
## enemy attacks you), then back once the action has resolved.
static var pan_on_action := false

## Frames per second at the top of the screen.
static var show_fps := false

## Skip the opening of a battle (the battlers walking on): the board is there at once.
static var skip_battle_intro := false

const KEYS := ["show_damage_taken", "show_status_cards", "pan_on_action", "show_domino_names", "show_scroll_buttons", "show_scrollbars", "slant_hand", "quick_select", "show_fps", "skip_battle_intro"]

## The hint window's Foresight switch: the hint knows the real draws, random numbers and enemy plans (solver/sim_game.gd).
## It lives in the hint window, not in the Settings window, so it is not one of KEYS.
static var hint_foresight := false

## Animation speed: how long dominoes take to fly (draw, discard, added to hand) and how long the game
## waits between steps. "medium" is the original pacing, "instant" skips the flying and the waiting.
const SPEEDS := {"slow": 1.75, "medium": 1.0, "fast": 0.5, "instant": 0.0}
const SPEED_ORDER := ["slow", "medium", "fast", "instant"]
static var anim_speed := "medium"

## Volume, 0 to 1, of the master bus and of the two buses the game's sounds will play on ("Music", "SFX": made when missing, see
## apply_audio). The game has no sounds yet: the sliders are in the Settings window (General) ready for them.
const VOLUMES := {"master": "Master volume", "music": "Music", "sfx": "Effects"}
const VOLUME_ORDER := ["master", "music", "sfx"]
const BUSES := {"master": "Master", "music": "Music", "sfx": "SFX"}
static var volume := {"master": 1.0, "music": 1.0, "sfx": 1.0}

## Look of the windows and buttons (ui_themes.gd): the colours (felt, walnut) and the border art (a window skin: walnut, regal).
static var ui_theme := "felt"
static var ui_skin := "walnut"

## When the camera goes back to the middle of the board after it was dragged: "play" (when a domino is played), "turn"
## (at the start of every turn) or "never" (double click, or the round button, always does).
const CAMERA_MODES := {"play": "When a domino is played", "turn": "At the start of a turn", "never": "Never"}
const CAMERA_ORDER := ["play", "turn", "never"]
static var camera_recentre := "turn"

## Display. "windowed" or "fullscreen". A window can always be resized and has its title bar buttons. Its size is "1x" (960 x 540,
## the game's own pixels), "2x" (1920 x 1080) or "scale" (shown as "Custom": any other size, the picture grows with the window).
## Resizing a 1x / 2x window by hand makes it Custom (note_window_resized). Fullscreen always scales. Pixel perfect only matters when
## scaling: the picture then grows in whole steps (2x, 3x ...) with black bars, so every pixel stays the same size.
## The defaults ("windowed", "scale", off) are how the game behaved before these options existed.
const WINDOW_MODES := {"windowed": "Windowed", "fullscreen": "Fullscreen"}
const WINDOW_ORDER := ["windowed", "fullscreen"]
const RESOLUTIONS := {"1x": "1x", "scalable": "1x Scalable", "2x": "2x", "scale": "Custom"}
const RESOLUTION_ORDER := ["1x", "scalable", "2x", "scale"]
const BASE_SIZE := Vector2i(960, 540)
const TITLE_BAR := 32
static var window_mode := "windowed"
static var resolution := "scale"
static var pixel_perfect := false
static var _settle_until := 0      # msec: the game is changing the window size itself, so a resize event is not the player's


static func get_value(key: String) -> bool:
	match key:
		"show_fps":
			return show_fps
		"skip_battle_intro":
			return skip_battle_intro
		"show_damage_taken":
			return show_damage_taken
		"show_status_cards":
			return show_status_cards
		"pan_on_action":
			return pan_on_action
		"show_domino_names":
			return show_domino_names
		"show_scroll_buttons":
			return show_scroll_buttons
		"show_scrollbars":
			return show_scrollbars
		"slant_hand":
			return slant_hand
		"quick_select":
			return quick_select
	push_error("unknown setting: " + key)
	return false


static func set_value(key: String, value: bool) -> void:
	match key:
		"show_fps":
			show_fps = value
		"skip_battle_intro":
			skip_battle_intro = value
		"show_damage_taken":
			show_damage_taken = value
		"show_status_cards":
			show_status_cards = value
		"pan_on_action":
			pan_on_action = value
		"show_domino_names":
			show_domino_names = value
		"show_scroll_buttons":
			show_scroll_buttons = value
		"show_scrollbars":
			show_scrollbars = value
		"slant_hand":
			slant_hand = value
		"quick_select":
			quick_select = value
		_:
			push_error("unknown setting: " + key)


## 1.0 = the original pacing, bigger = slower, 0 = instant.
static func speed_scale() -> float:
	return SPEEDS[anim_speed]


## Change a volume (0 to 1) and save it. An unknown id is ignored.
static func set_volume(id: String, value: float) -> void:
	if VOLUMES.has(id):
		volume[id] = clampf(value, 0.0, 1.0)
		apply_audio()
		save()


## Put the volumes on the audio buses. The Music and SFX buses are made (sending to Master) when the project does not have them yet, so
## a sound only has to say bus = "Music" or "SFX". At zero a bus is muted.
static func apply_audio() -> void:
	for id in BUSES:
		var bus_name: String = BUSES[id]
		var i := AudioServer.get_bus_index(bus_name)
		if i < 0:
			AudioServer.add_bus()
			i = AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus_name)
			AudioServer.set_bus_send(i, "Master")
		var v: float = volume[id]
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


## Change the scroll speed (0.1 to 1.5) and save it.
static func set_scroll_speed(value: float) -> void:
	scroll_speed = clampf(value, 0.1, 1.5)
	save()


## Change when the camera recentres and save it. An unknown id is ignored.
static func set_camera(id: String) -> void:
	if CAMERA_MODES.has(id):
		camera_recentre = id
		save()


## Change the colours of the windows and save it. An unknown id is ignored. (The HUD notices and restyles itself.)
static func set_ui_theme(id: String) -> void:
	if UiThemes.PALETTES.has(id):
		ui_theme = id
		UiThemes.active = id
		save()


## Change the border art of the windows (a window skin) and save it. An unknown id is ignored.
static func set_ui_skin(id: String) -> void:
	if UiThemes.SKINS.has(id):
		ui_skin = id
		UiThemes.active_skin = id
		save()


## Change the animation speed and save it. An unknown id is ignored.
static func set_speed(id: String) -> void:
	if SPEEDS.has(id):
		anim_speed = id
		save()


## Change windowed / fullscreen, save it and apply it. An unknown id is ignored.
static func set_window_mode(id: String) -> void:
	if WINDOW_MODES.has(id):
		window_mode = id
		save()
		apply_display()


## Change 1x / 2x / scale, save it and apply it. An unknown id is ignored.
static func set_resolution(id: String) -> void:
	if RESOLUTIONS.has(id):
		resolution = id
		save()
		apply_display()


static func set_pixel_perfect(on: bool) -> void:
	pixel_perfect = on
	save()
	apply_display()


## True when the picture is stretched to the window (fullscreen, or a window set to "scale"): the only time Pixel perfect counts.
static func is_scaling() -> bool:
	return resolution != "scalable" and (window_mode == "fullscreen" or resolution == "scale")


## True when the picture grows in whole steps only.
static func integer_scale() -> bool:
	return pixel_perfect and is_scaling()


## True when the picture is stretched smoothly (anti-aliased) to any size: scaling without Pixel perfect.
static func smooth_scale() -> bool:
	return is_scaling() and not pixel_perfect


## The display options make no sense on phones or in the headless tests.
static func display_supported() -> bool:
	return not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"


## The game is shown inside the editor's Game tab: the editor owns the window.
static func embedded() -> bool:
	return Engine.is_embedded_in_editor()


## A browser decides how big its page is, and so does the editor's Game tab: there the window is left alone.
static func size_supported() -> bool:
	return display_supported() and not OS.has_feature("web") and not embedded()


## How the picture is stretched to the window.
static func _apply_scaling(win: Window) -> void:
	# Pixel perfect (or a fixed 1x / 2x window): the game is drawn at 960 x 540 and the result is enlarged with nearest filtering, in
	# whole steps when scaling. Smooth: the game is drawn at the window's own resolution with linear filtering, so any size is smooth.
	# Window.content_scale_stretch: 0 = fractional, 1 = integer (set by name, so an engine without it only logs an error)
	# 1x Scalable: no stretching at all. One game pixel is one screen pixel and a bigger window shows more of the game.
	var smooth := smooth_scale()
	var scalable := resolution == "scalable"
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if smooth else Window.CONTENT_SCALE_MODE_VIEWPORT
	if scalable:
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	win.min_size = BASE_SIZE if scalable and size_supported() else Vector2i.ZERO     # (smaller would cut the screen off)
	win.set("content_scale_stretch", 1 if integer_scale() else 0)
	win.canvas_item_default_texture_filter = \
		Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR if smooth else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST


## Put the display options to work on the main window. startup: the game is just starting (a browser does not allow fullscreen
## without a click, so it is skipped then).
static func apply_display(startup := false) -> void:
	if not display_supported():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var win := tree.root
	_apply_scaling(win)
	if embedded():          # changing the mode or size here puts the picture and the mouse out of step
		return
	if window_mode == "fullscreen":
		if startup and OS.has_feature("web"):
			return
		win.unresizable = false
		win.mode = Window.MODE_FULLSCREEN
		return
	_settle_until = Time.get_ticks_msec() + 500
	var leaving := win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	# Windows can come out of fullscreen into a maximised window, which looks just the same: ask again until it is a window
	for attempt in 3:
		if win.mode == Window.MODE_WINDOWED:
			break
		win.mode = Window.MODE_WINDOWED
		await tree.process_frame
	if leaving:
		await tree.process_frame
		win.borderless = false
	if window_mode != "windowed":       # (changed again while we waited)
		return
	win.unresizable = false
	if not size_supported():
		return
	if resolution == "2x" and not fits_2x():      # its button is greyed out: what is left is Custom
		resolution = "scale"
		save()
		_apply_scaling(win)
	var area := DisplayServer.screen_get_usable_rect(win.current_screen)
	var frame := win.get_size_with_decorations() - win.size
	frame.y = maxi(frame.y, TITLE_BAR)      # (just out of fullscreen there may be no title bar to measure yet)
	var keep := resolution == "scale" or resolution == "scalable"       # these take any window size
	var wanted: Vector2i = win.size if keep else BASE_SIZE * (2 if resolution == "2x" else 1)
	if leaving and keep:
		wanted = BASE_SIZE * 2           # the size it had is no use: it may still be the whole screen
	var fitted := fit_size(wanted, area.size - frame)
	if keep and fitted == wanted and not leaving:
		return
	win.size = fitted
	# put the whole window, title bar included, on the screen (position is where the picture starts, below the title bar)
	var pos := area.position + (area.size - win.size - frame) / 2 + Vector2i(frame.x / 2, frame.y)
	win.position = Vector2i(maxi(pos.x, area.position.x + frame.x / 2), maxi(pos.y, area.position.y + frame.y))
	_settle_until = Time.get_ticks_msec() + 500
	print("Window: mode %d, size %s, screen %s" % [win.mode, win.size, area.size])


## Is there room on this screen for a 2x window, title bar and all? (True where the game does not size its window.)
static func fits_2x() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not size_supported():
		return true
	var win := tree.root
	var frame := win.get_size_with_decorations() - win.size
	frame.y = maxi(frame.y, TITLE_BAR)
	var room := DisplayServer.screen_get_usable_rect(win.current_screen).size - frame
	return room.x >= BASE_SIZE.x * 2 and room.y >= BASE_SIZE.y * 2


## wanted, or when that does not fit in room the biggest 16:9 size that does with some desktop left around it. A window as
## big as the screen cannot be told from fullscreen.
static func fit_size(wanted: Vector2i, room: Vector2i) -> Vector2i:
	if wanted.x <= room.x and wanted.y <= room.y:
		return wanted
	var k := minf(float(room.x) / BASE_SIZE.x, float(room.y) / BASE_SIZE.y) * 0.9
	return Vector2i(Vector2(BASE_SIZE) * k)


## The window was resized (by the player dragging it, maximising it ...). Exactly 960 x 540 is 1x, exactly 1920 x 1080 is 2x, any
## other size is Custom.
static func note_window_resized(win: Window) -> void:
	if not size_supported() or window_mode != "windowed" or win.mode == Window.MODE_FULLSCREEN:
		return
	if Time.get_ticks_msec() < _settle_until or resolution == "scalable":
		return
	var id := "scale"
	if win.size == BASE_SIZE:
		id = "1x"
	elif win.size == BASE_SIZE * 2:
		id = "2x"
	if id != resolution:
		resolution = id
		save()
		_apply_scaling(win)     # Custom may stretch smoothly, a 1x / 2x window never did (the window itself is left alone)


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		Keybinds.reset()
		apply_audio()
		return
	for k in KEYS:
		set_value(k, bool(cfg.get_value("options", k, get_value(k))))
	var id := str(cfg.get_value("options", "anim_speed", "medium"))
	anim_speed = id if SPEEDS.has(id) else "medium"
	var cam := str(cfg.get_value("options", "camera_recentre", "turn"))
	camera_recentre = cam if CAMERA_MODES.has(cam) else "turn"
	var wm := str(cfg.get_value("options", "window_mode", "windowed"))
	window_mode = wm if WINDOW_MODES.has(wm) else "windowed"
	var res := str(cfg.get_value("options", "resolution", "scale"))
	resolution = res if RESOLUTIONS.has(res) else "scale"
	pixel_perfect = bool(cfg.get_value("options", "pixel_perfect", false))
	hint_foresight = bool(cfg.get_value("options", "hint_foresight", false))
	var th := str(cfg.get_value("options", "ui_theme", "felt"))
	ui_theme = th if UiThemes.PALETTES.has(th) else "felt"
	UiThemes.active = ui_theme
	var sk := str(cfg.get_value("options", "ui_skin", "walnut"))
	ui_skin = sk if UiThemes.SKINS.has(sk) else "walnut"
	UiThemes.active_skin = ui_skin
	for vid in VOLUMES:
		volume[vid] = clampf(float(cfg.get_value("options", "volume_" + vid, 1.0)), 0.0, 1.0)
	scroll_speed = clampf(float(cfg.get_value("options", "scroll_speed", 0.5)), 0.1, 1.5)
	Keybinds.read(cfg)
	apply_audio()


static func save() -> void:
	var cfg := ConfigFile.new()
	for k in KEYS:
		cfg.set_value("options", k, get_value(k))
	cfg.set_value("options", "anim_speed", anim_speed)
	cfg.set_value("options", "camera_recentre", camera_recentre)
	cfg.set_value("options", "window_mode", window_mode)
	cfg.set_value("options", "resolution", resolution)
	cfg.set_value("options", "pixel_perfect", pixel_perfect)
	cfg.set_value("options", "hint_foresight", hint_foresight)
	cfg.set_value("options", "ui_theme", ui_theme)
	cfg.set_value("options", "ui_skin", ui_skin)
	cfg.set_value("options", "scroll_speed", scroll_speed)
	for id in VOLUMES:
		cfg.set_value("options", "volume_" + id, volume[id])
	Keybinds.write(cfg)
	cfg.save(PATH)
