extends RefCounted
## The keyboard and controller bindings: up to SLOTS keys and one controller button per action. Saved by settings.gd (section "keys" of settings.cfg), changed on the Keys page
## of the Settings window, read by keyboard.gd.

const SLOTS := 2
## A controller input is a code too, above every keycode: PAD + button number, or PAD + AXIS + axis number (the triggers).
const PAD := 1 << 30
const AXIS := 100
const PAD_DEFAULTS := {
	"confirm": PAD + JOY_BUTTON_A, "cancel": PAD + JOY_BUTTON_B, "rotate": PAD + JOY_BUTTON_X, "end_turn": PAD + JOY_BUTTON_Y,
	"up": PAD + JOY_BUTTON_DPAD_UP, "down": PAD + JOY_BUTTON_DPAD_DOWN, "left": PAD + JOY_BUTTON_DPAD_LEFT,
	"right": PAD + JOY_BUTTON_DPAD_RIGHT, "next_pane": PAD + JOY_BUTTON_RIGHT_SHOULDER, "menu": PAD + JOY_BUTTON_START,
	"page_up": PAD + AXIS + JOY_AXIS_TRIGGER_LEFT, "page_down": PAD + AXIS + JOY_AXIS_TRIGGER_RIGHT,
}
const PAD_NAMES := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start", 7: "L3", 8: "R3", 9: "LB", 10: "RB",
	11: "D-Up", 12: "D-Down", 13: "D-Left", 14: "D-Right", 104: "LT", 105: "RT"}
## id, label, default keys
const ACTIONS := [
	["confirm", "OK / place", [KEY_ENTER, KEY_SPACE]],
	["cancel", "Cancel / back", [KEY_ESCAPE, KEY_BACKSPACE]],
	["up", "Up", [KEY_UP]],
	["down", "Down", [KEY_DOWN]],
	["left", "Left", [KEY_LEFT]],
	["right", "Right", [KEY_RIGHT]],
	["next_pane", "Next pane / battle buttons", [KEY_TAB]],
	["page_up", "Scroll page up", [KEY_PAGEUP]],
	["page_down", "Scroll page down", [KEY_PAGEDOWN]],
	["rotate", "Rotate domino", [KEY_R]],
	["end_turn", "End turn", [KEY_E]],
	["menu", "Open / close settings", [KEY_F10]],
	["pick_1", "Domino 1", [KEY_1]],
	["pick_2", "Domino 2", [KEY_2]],
	["pick_3", "Domino 3", [KEY_3]],
	["pick_4", "Domino 4", [KEY_4]],
	["pick_5", "Domino 5", [KEY_5]],
	["pick_6", "Domino 6", [KEY_6]],
	["pick_7", "Domino 7", [KEY_7]],
	["pick_8", "Domino 8", [KEY_8]],
	["pick_9", "Domino 9", [KEY_9]],
	["pick_10", "Domino 10", [KEY_0]],
]

static var _keys := {}           # id -> Array of keycodes
static var _pads := {}           # id -> controller code
static var capture := Callable()  # set while the Settings window waits for a key: it gets the next code
static var using_pad := false     # the last input came from a controller: hints name its buttons


static func reset() -> void:
	_keys = {}
	for a in ACTIONS:
		_keys[a[0]] = (a[2] as Array).duplicate()
	_pads = PAD_DEFAULTS.duplicate()


static func keys(id: String) -> Array:
	if _keys.is_empty():
		reset()
	return _keys.get(id, [])


static func normalise(code: int) -> int:
	return KEY_ENTER if code == KEY_KP_ENTER else code


static func pad(id: String) -> int:
	if _keys.is_empty():
		reset()
	return _pads.get(id, KEY_NONE)


## The action a key or controller input is bound to, "" for none.
static func action_of(code: int) -> String:
	for a in ACTIONS:
		if code >= PAD:
			if pad(a[0]) == code:
				return a[0]
			continue
		if keys(a[0]).has(normalise(code)):
			return a[0]
	return ""


## Put a key on a slot of an action. A key does one thing only: an action that had it loses it, and if that left it with no key at
## all it gets the one that was replaced here (so OK and Cancel cannot be lost).
static func bind(id: String, slot: int, code: int) -> void:
	if code >= PAD:
		_bind_pad(id, code)
		return
	code = normalise(code)
	var mine := keys(id)
	var old: int = mine[slot] if slot < mine.size() else KEY_NONE
	if slot < mine.size():
		mine[slot] = code
	else:
		mine.append(code)
	while mine.count(code) > 1:
		mine.remove_at(mine.rfind(code))
	for a in ACTIONS:
		var other := keys(a[0])
		if a[0] != id and other.has(code):
			other.erase(code)
			if other.is_empty() and old != KEY_NONE and not mine.has(old):
				other.append(old)


## One controller input per action: the action that had it gets the one replaced here.
static func _bind_pad(id: String, code: int) -> void:
	var old := pad(id)
	for a in ACTIONS:
		if a[0] != id and pad(a[0]) == code:
			_pads[a[0]] = old
	_pads[id] = code


static func pad_name(id: String) -> String:
	var code := pad(id)
	return "-" if code == KEY_NONE else str(PAD_NAMES.get(code - PAD, "Button %d" % (code - PAD)))


## What to press, for a hint: the controller's button when that is what is in use.
static func label(id: String) -> String:
	return pad_name(id) if using_pad and pad(id) != KEY_NONE else key_name(id, 0)


static func key_name(id: String, slot: int) -> String:
	var k := keys(id)
	return OS.get_keycode_string(k[slot]) if slot < k.size() else "-"


static func write(cfg: ConfigFile) -> void:
	for a in ACTIONS:
		cfg.set_value("keys", a[0], keys(a[0]))
		cfg.set_value("pad", a[0], pad(a[0]))


static func read(cfg: ConfigFile) -> void:
	reset()
	for a in ACTIONS:
		if cfg.has_section_key("pad", a[0]):
			_pads[a[0]] = int(cfg.get_value("pad", a[0]))
		var v = cfg.get_value("keys", a[0], []) if cfg.has_section_key("keys", a[0]) else null
		if v is Array:
			_keys[a[0]] = v.map(func(k): return int(k)).slice(0, SLOTS)
