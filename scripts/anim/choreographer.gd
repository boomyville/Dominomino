extends Node
## Plays action sequences (actions.gd) on the two characters, one step after another, and runs the effects of the domino
## (or the enemy action) at the steps that ask for them. main.gd owns one and forwards the ui hooks game.gd calls:
## choreograph(), foe_act(), hit_taken() and hit_beat().
##
## Game waits for a sequence to finish before it goes on, so dominoes played while one is running wait their turn in
## Game.play_queue: their sequence starts when the one before it is over.
##
## A Godot 4.1 to 4.4 gotcha (see docs/architecture.md): arithmetic after an `await` can read a stale value, so every
## step works things out before it waits and only calls a function after.

const SfxLibrary = preload("res://scripts/sfx/sfx_library.gd")
const Actions = preload("res://scripts/anim/actions.gd")
const Actor = preload("res://scripts/anim/actor.gd")
const ActCursor = preload("res://scripts/anim/act_cursor.gd")
const SpriteDefs = preload("res://scripts/anim/sprite_defs.gd")
const Fx = preload("res://scripts/anim/fx.gd")
const FxLibrary = preload("res://scripts/anim/fx_library.gd")
const ScreenFx = preload("res://scripts/anim/screen_fx.gd")
const Shake = preload("res://scripts/anim/shake.gd")
const Settings = preload("res://scripts/settings.gd")

const MOVE_SEC := 0.22
const JUMP_SEC := 0.18
const RETURN_SEC := 0.2
const BEAT_SEC := 0.26         # the wait between the hits of a multi-hit domino when there is no pose to play again
const PUSH_SEC := 0.14         # one push back (the push step)
const LIFT_SEC := 0.18         # a lift step without a time
const FLASH_SEC := 0.25        # how long the tint of an fx step lasts when it does not say
const BOARD_FADE_SEC := 0.3    # hide_board / show_board without a time

var host                       # main.gd: char_center(who), pause(sec), time_scale
var actors := {}               # "p" / "c" -> Actor
var strike := ""               # the last slash or cast the running sequence played (a multi-hit plays it again)
var hit_steps: Array = []      # the effect, shake and flash steps since that strike that a multi-hit plays again (repeats())
var combo := []                # the poses the hits of this damage step take turns with ("then"), empty = repeat strike
var _combo_i := 0              # which of them the last hit used
var fx_list := []              # the effect animations playing now (fx.gd), main.gd draws them with draw_fx()
var enemy_still: Texture2D = null   # the enemy's still image, for the enemies that have no scene of their own
const FOE_STOP_EXTRA := 8.0    # the enemy stops this much further from you (isometric view looks too close)
var _enemy := ""               # the enemy whose sprite the "c" actor has
var _who := "p"                # whose sequence is running
var _depth := 0                # sequences inside sequences (Dual Wield replays a domino inside a domino)
var _posed := false            # did the last pose step play something? (a hold after a skipped pose does nothing)
var _busy_end_ms := 0          # when the last effect animation or move a sequence started without waiting is over (Time.get_ticks_msec)
var _tweens := {}              # "p" / "c" -> the Tween moving that character now (a new move replaces it)
var screen = null              # screen_fx.gd, made by the first step that needs it
var board_alpha := 1.0         # how visible the board is (hide_board / show_board). The host draws it with this
var _board_tween: Tween = null
var _camera_moved := false     # a camera_target without its camera_reset yet


func setup(player_tex: Texture2D, enemy_tex: Texture2D) -> void:
	enemy_still = enemy_tex
	actors["p"] = Actor.new("p", player_tex)
	actors["c"] = Actor.new("c", enemy_tex)


## The enemy of this battle: the sprite it names ("sprite" in enemies.json), else the scene named after it, else the
## shared one (SpriteDefs.enemy_art).
func set_enemy(title: String, art: String = "") -> void:
	if title + "|" + art == _enemy:
		return
	_enemy = title + "|" + art
	actors["c"].sprite = SpriteDefs.enemy_art(art, title)
	actors["c"].reset()


## 1.0 normal, bigger = slower, 0 = nothing is animated.
func scale_now() -> float:
	return Settings.speed_scale() * float(host.time_scale)


## Both characters stand still at their spots again (a new game, a restart).
func reset() -> void:
	for who in actors:
		actors[who].reset()
	strike = ""
	hit_steps = []
	combo = []
	fx_list = []
	_busy_end_ms = 0
	_depth = 0
	if screen != null:
		screen.stop()
	if _board_tween != null:
		_board_tween.kill()
	board_alpha = 1.0
	if _camera_moved:
		_camera_moved = false
		host.camera_reset(true)


## One of the player's dominoes is played: its sequence, with the effects run by the cursor (fx_cursor.gd).
func play_domino(d, cursor) -> void:
	if scale_now() <= 0.0:
		await cursor.run_rest()
		return
	var steps: Array = Actions.for_domino(d.data, _quick())
	await perform("p", steps, cursor)


## One of the enemy's actions: act is the Callable that does it (game.gd _run_enemy_effect).
func play_foe(intent: Dictionary, act: Callable, data = null) -> void:
	var cursor = ActCursor.new(act)
	if scale_now() <= 0.0:
		await cursor.run_rest()
		return
	# an attack with a real domino plays that domino's own animation (Stab stabs), anything else the plain one
	var steps: Array = Actions.for_domino(data, _quick()) if data != null and data.has_attack() \
			else Actions.for_foe(str(intent.k), _quick())
	await perform("c", steps, cursor)


## Fast animation speed plays the short sequences, and so does a domino played inside another one.
func _quick() -> bool:
	return Settings.anim_speed == "fast" or _depth > 0


## Play the steps of a sequence for one character, then whatever effects are left, then stand at the base again.
func perform(who: String, steps: Array, cursor) -> void:
	_enter(who)
	for step in steps:
		await _step(who, step, cursor)
	await cursor.run_rest()
	await _settle(who)
	await _finish_busy()
	# a sequence cannot leave the board hidden or the camera away
	if board_alpha < 1.0:
		await _fade_board(1.0, {})
	await _camera_back()
	_leave()


func _enter(who: String) -> void:
	_depth += 1
	_who = who
	_posed = false


func _leave() -> void:
	_depth -= 1
	if _depth <= 0:
		_depth = 0
		strike = ""
		hit_steps = []


func _step(who: String, step, cursor) -> void:
	var sname := Actions.step_name(step)
	var arg = Actions.step_arg(step)
	var opts: Dictionary = Actions.step_opts(step)
	match sname:
		"slash", "cast", "summon", "lunge", "damage", "stab", "defend", "evade", "fall", "rise":
			await _pose(who, sname)
		"jump":
			await _jump(who, Actions.number(arg, 40.0), opts)
		"move_to_enemy", "move_to_target":
			await _approach(who, Actions.number(arg, 24.0), true, opts)
		"advance":
			await _approach(who, Actions.number(arg, 24.0), false, opts)
		"return_to_base":
			await _return(_fx_who(who, str(opts.get("on", "user"))), opts)
		"target_to_base":
			await _return(_fx_who(who, str(opts.get("on", "target"))), opts)
		"push", "knockback":
			await _push(who, Actions.number(arg, 16.0), opts)
		"lift":
			await _lift(_fx_who(who, str(opts.get("on", "target"))), Actions.number(arg, 0.0), opts)
		"move":
			await _move(_fx_who(who, str(opts.get("on", "user"))), FxLibrary.vector_of(arg), opts)
		"hold", "wait":
			await _hold(Actions.number(arg, 0.0))
		"damage_enemy", "damage_player", "hit":
			var before := combo          # (a domino played inside this one has its own)
			_start_combo(opts.get("then", []))
			await cursor.run_attack()
			combo = before
		"effects":
			await cursor.run_rest()
		"fx":
			await _fx(who, step)
		"sound":
			SfxLibrary.play(self if is_inside_tree() else host, str(arg))
			if repeats(step):
				hit_steps.append(step)
		"hide_board":
			await _fade_board(0.0, opts)
		"show_board":
			await _fade_board(1.0, opts)
		"camera_target":
			await _camera_to(_fx_who(who, str(opts.get("on", "target"))))
		"camera_reset":
			await _camera_back()
		"wait_fx":
			await _finish_busy()
		"shake", "shake_target", "flash_screen", "flash_target":
			var sec := start_screen_step(who, step)
			if sec > 0.0:
				await get_tree().create_timer(sec).timeout
		_:
			if actors[who].sprite.has_frames(sname):
				await _pose(who, sname)          # any animation of the character's SpriteFrames is a pose
			else:
				push_warning("Unknown action step: %s" % sname)


## The first hit used the pose already played; "then" names the poses of the next hits, and after the last it starts over.
func _start_combo(then) -> void:
	combo = []
	_combo_i = -1
	if not (then is Array) or then.is_empty():
		return
	combo = then.duplicate()
	if strike != "":
		combo.push_front(strike)
		_combo_i = 0


## Play a pose and wait until it is over. Without art the enemy skips its optional poses.
func _pose(who: String, pn: String) -> void:
	var a = actors[who]
	var sec: float = a.begin(pn, scale_now())
	_posed = sec >= 0.0
	if _posed and (pn == "slash" or pn == "cast" or pn == "stab"):
		strike = pn
		hit_steps = []
	if sec > 0.0:
		await get_tree().create_timer(sec).timeout


## Who an effect animation plays on: "target" is the other character, "user" the one whose sequence it is.
func _fx_who(who: String, on: String) -> String:
	match on:
		"user":
			return who
		"player":
			return "p"
		"enemy":
			return "c"
	return "c" if who == "p" else "p"


## Start an effect animation (an ["fx", name, {options}] step, see actions.gd) and tint the character it is on. Does not wait.
## Returns how many real seconds the step has to wait before the next step (0 if it waits for nothing), or -1.0 if nothing
## is animated (animation speed Instant).
func start_fx(who: String, step) -> float:
	var sc := scale_now()
	if sc <= 0.0:
		return -1.0
	var fx_arg = Actions.step_arg(step)
	var fx_name := "" if fx_arg == null else str(fx_arg)
	var o: Dictionary = Actions.step_opts(step)
	var on := _fx_who(who, str(o.get("on", "target")))
	var actor = actors[on]
	var total := 0.0
	if fx_name != "":
		var fx = Fx.new(actor, fx_name, o, sc)
		if who == "c":          # the art is drawn for your side: mirror it when the enemy attacks
			fx.mirror = not fx.mirror
			fx.offset.x = -fx.offset.x
		fx_list.append(fx)
		total = fx.length_real()
	if (fx_name != "" or o.has("tint")) and repeats(step):
		hit_steps.append(step)
	if o.has("tint"):
		var sec: float = float(o.get("tint_sec", FLASH_SEC)) * sc
		actor.start_flash(FxLibrary.color_of(o.get("tint")), sec)
		if fx_name == "":
			total = sec
	_busy_end_ms = maxi(_busy_end_ms, Time.get_ticks_msec() + int(total * 1000.0))
	return _wait_of(o.get("wait", true), total, sc)


## The seconds a step with this "wait" holds up the sequence, total being how long what it started takes.
func _wait_of(w, total: float, sc: float) -> float:
	if w is bool:
		return total if w else 0.0
	if w is String and w.ends_with("%"):
		return total * clampf(w.to_float() / 100.0, 0.0, 1.0)
	return maxf(0.0, float(w)) * SpriteDefs.FRAME_SEC * sc


func _fx(who: String, step) -> void:
	var sec := start_fx(who, step)
	if sec > 0.0:
		await get_tree().create_timer(sec).timeout


## Start a shake or flash step (see actions.gd). Returns what start_fx returns: the real seconds to wait, -1.0 if nothing is
## animated.
func start_screen_step(who: String, step) -> float:
	var sc := scale_now()
	if sc <= 0.0:
		return -1.0
	var sname := Actions.step_name(step)
	var o: Dictionary = Actions.step_opts(step)
	var total: float = maxf(0.0, float(o.get("sec", Actions.SCREEN_SEC[sname]))) * sc
	var actor = actors[_fx_who(who, str(o.get("on", "target")))]
	var color := FxLibrary.color_of(o.get("color", Actions.SCREEN_COLOR.get(sname, "#ffffff")))
	match sname:
		"shake_target":
			actor.shake = Shake.new(total, float(o.get("power", 4.0)), o.get("dir", "x"))
		"flash_target":
			actor.start_cover(color, total)
		"shake":
			_screen().start_shake(Shake.new(total, float(o.get("power", 4.0)), o.get("dir", "both")))
		"flash_screen":
			_screen().start_flash(color, total, str(o.get("fade", "out")))
	if repeats(step):
		hit_steps.append(step)
	_busy_end_ms = maxi(_busy_end_ms, Time.get_ticks_msec() + int(total * 1000.0))
	return _wait_of(o.get("wait", true), total, sc)


func _fade_board(alpha: float, opts: Dictionary) -> void:
	var sec := maxf(0.0, float(opts.get("sec", BOARD_FADE_SEC))) * scale_now()
	if _board_tween != null:
		_board_tween.kill()
		_board_tween = null
	if sec <= 0.0 or not is_inside_tree():
		board_alpha = alpha
		return
	_board_tween = create_tween()
	_board_tween.tween_property(self, "board_alpha", alpha, sec)
	_busy_end_ms = maxi(_busy_end_ms, Time.get_ticks_msec() + int(sec * 1000.0))
	if bool(opts.get("wait", true)):
		await get_tree().create_timer(sec).timeout


## The host moves the camera, if it has one.
func _camera_to(on: String) -> void:
	if host.has_method("camera_to"):
		_camera_moved = true
		await host.camera_to(on)


func _camera_back() -> void:
	if _camera_moved:
		_camera_moved = false
		await host.camera_reset()


func _screen():
	if screen == null:
		screen = ScreenFx.new()
		add_child(screen)
	return screen


## The end of a sequence: wait for the effect animations and moves it started without waiting that are still going.
func _finish_busy() -> void:
	var left := float(_busy_end_ms - Time.get_ticks_msec()) / 1000.0
	if left > 0.0:
		await get_tree().create_timer(left).timeout
	for on in _tweens:                        # the timer can fire a frame before a move's last step
		var tw = _tweens[on]
		if tw != null and tw.is_valid() and tw.is_running():
			await tw.finished


## Draw the effect animations that are playing (main.gd calls this after it has drawn the characters).
func draw_fx(canvas: CanvasItem) -> void:
	var keep := []
	for fx in fx_list:
		if fx.done():
			continue
		fx.draw(canvas)
		keep.append(fx)
	fx_list = keep


## Wait some frames (1/60 s) on the last frame of the pose before.
func _hold(frames: float) -> void:
	if not _posed or frames <= 0.0:
		return
	await get_tree().create_timer(frames * SpriteDefs.FRAME_SEC * scale_now()).timeout


## Where a character stands on the board at rest: the middle of its base (its footprint). The run goes from base to base, so the
## shift (which only moves the art, see sprite_defs.gd) is not part of it: both sprites are drawn moved by their own shift.
func _feet(who: String) -> Vector2:
	return host.char_center(who)


## Seconds a move takes (real ones): "sec" says it, "speed" (board pixels per second at normal speed) works it out from the
## distance, else base_sec. The animation speed setting makes it longer or shorter.
func _dur(distance: float, base_sec: float, opts: Dictionary) -> float:
	var sc := scale_now()
	if opts.has("sec"):
		return maxf(0.0, float(opts.get("sec"))) * sc
	if opts.has("speed"):
		return distance / maxf(1.0, float(opts.get("speed"))) * sc
	return base_sec * sc


## A new Tween for moving this character. The one that was moving it (a move that did not wait) is replaced.
func _begin_tween(on: String) -> Tween:
	var old = _tweens.get(on)
	if old != null and old.is_valid():
		old.kill()
	var tw := create_tween()
	_tweens[on] = tw
	return tw


## Remember when the move is over, and wait for it unless the step said "wait": false.
func _end_tween(tw: Tween, total_sec: float, wait: bool) -> void:
	_busy_end_ms = maxi(_busy_end_ms, Time.get_ticks_msec() + int(total_sec * 1000.0))
	if wait:
		await tw.finished


## Run at the other character's BASE, in a straight line from where this one stands to where the other one stands (so along
## whatever diagonal the two bases are on, never just left or right). stop_short true: stop px away from their base.
## false: move px toward it.
func _approach(who: String, px: float, stop_short: bool, opts: Dictionary) -> void:
	if stop_short and who == "c":
		px += FOE_STOP_EXTRA
	var a = actors[who]
	var other := "c" if who == "p" else "p"
	var to: Vector2 = _feet(other) - _feet(who)
	var travel := maxf(0.0, to.length() - px) if stop_short else px
	var target: Vector2 = to.normalized() * travel
	var sec := _dur(travel, MOVE_SEC, opts)
	var wait := bool(opts.get("wait", true))
	if a.sprite.has_frames("lunge"):
		a.set_pose("lunge", scale_now())
	var tw := _begin_tween(who)
	tw.tween_property(a, "offset", target, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _end_tween(tw, sec, wait)


## Rise px above the ground (the jump pose plays).
func _jump(who: String, px: float, opts: Dictionary) -> void:
	var a = actors[who]
	var sec := _dur(absf(px - a.lift), JUMP_SEC, opts)
	var wait := bool(opts.get("wait", true))
	if a.sprite.playable("jump"):
		a.set_pose("jump", scale_now())
	var tw := _begin_tween(who)
	tw.tween_property(a, "lift", px, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _end_tween(tw, sec, wait)


## Go back to the base and the ground. A character that is not the one acting (a target that was pushed) keeps its pose.
func _return(on: String, opts: Dictionary) -> void:
	var a = actors[on]
	var sec := _dur(a.offset.length() + absf(a.lift), RETURN_SEC, opts)
	var wait := bool(opts.get("wait", true))
	var tw := _begin_tween(on).set_parallel(true)
	tw.tween_property(a, "offset", Vector2.ZERO, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(a, "lift", 0.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _end_tween(tw, sec, wait)
	if wait:
		a.set_pose("idle", 1.0)


## Push a character back px, away from the other one's base (the target by default, "on": "user" is a recoil). "times": n pushes
## of px one after the other (each takes "sec", or px / "speed").
func _push(who: String, px: float, opts: Dictionary) -> void:
	var on := _fx_who(who, str(opts.get("on", "target")))
	var other := "c" if on == "p" else "p"
	var a = actors[on]
	var away: Vector2 = (_feet(on) - _feet(other)).normalized()
	var times := maxi(1, int(opts.get("times", 1)))
	var each := _dur(absf(px), PUSH_SEC, opts)
	var start: Vector2 = a.offset
	var wait := bool(opts.get("wait", true))
	var tw := _begin_tween(on)
	for i in times:
		tw.tween_property(a, "offset", start + away * px * float(i + 1), each).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _end_tween(tw, each * float(times), wait)


## Put a character at a height above the ground (negative: below it), from where it is now. Up or down, in "sec" seconds or at
## "speed" pixels per second. The target by default.
func _lift(on: String, px: float, opts: Dictionary) -> void:
	var a = actors[on]
	var sec := _dur(absf(px - a.lift), LIFT_SEC, opts)
	var wait := bool(opts.get("wait", true))
	var tw := _begin_tween(on)
	tw.tween_property(a, "lift", px, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _end_tween(tw, sec, wait)


## Move a character to a spot given as [x, y] board pixels from its base ([0, 0] is the base). The user by default.
func _move(on: String, to: Vector2, opts: Dictionary) -> void:
	var a = actors[on]
	var sec := _dur((to - a.offset).length(), MOVE_SEC, opts)
	var wait := bool(opts.get("wait", true))
	var tw := _begin_tween(on)
	tw.tween_property(a, "offset", to, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _end_tween(tw, sec, wait)


## Is a move of this character still going (one that did not wait)?
func _moving(on: String) -> bool:
	var tw = _tweens.get(on)
	return tw != null and tw.is_valid() and tw.is_running()


## The end of a sequence: whoever is not at its base (the one who ran, and a target that was pushed or lifted, or is still being
## pushed) goes back.
func _settle(who: String) -> void:
	var other := "c" if who == "p" else "p"
	var b = actors[other]
	if b.offset != Vector2.ZERO or b.lift != 0.0 or _moving(other):
		await _return(other, {"wait": false})
	var a = actors[who]
	if a.offset != Vector2.ZERO or a.lift != 0.0 or _moving(who):
		await _return(who, {})
	else:
		a.set_pose("idle", 1.0)


## A character was hit (called for every hit, so a triple hit shows three of them): the damage pose plays over what it is doing.
func react(who: String, pn: String) -> void:
	var sc := scale_now()
	if sc <= 0.0 or not actors.has(who):
		return
	actors[who].start_reaction(pn, sc)


## Does a multi-hit play this effect step again at every hit? What its "each_hit" says, else: yes unless it is on the user.
static func repeats(step) -> bool:
	var o: Dictionary = Actions.step_opts(step)
	return bool(o.get("each_hit", Actions.repeats_by_default(Actions.step_name(step), str(o.get("on", "")))))


## The wait between two hits of a multi-hit domino: the strike pose of the sequence plays again for the next hit, and so do
## the effect, shake and flash steps that followed it. more is false after the last hit. Without a pose to play it is a plain
## wait before them.
func hit_beat(more: bool) -> void:
	var posing: bool = strike != "" or not combo.is_empty()
	if not more or (not posing and hit_steps.is_empty()) or scale_now() <= 0.0:
		await host.pause(BEAT_SEC)
		return
	var who := _who
	var again: Array = hit_steps          # (read before the wait, see the note at the top)
	hit_steps = []                        # playing them records them for the hit after this one
	if posing:
		var pn := strike
		if not combo.is_empty():
			_combo_i += 1
			pn = str(combo[_combo_i % combo.size()])
		await _pose(who, pn)
		hit_steps = []                    # (a strike pose empties it too)
	else:
		await host.pause(BEAT_SEC)
	for step in again:
		await _step(who, step, null)
