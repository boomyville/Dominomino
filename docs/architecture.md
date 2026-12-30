# How the Godot game is put together

```
data/dominoes.json the catalogue, written with readable names ("name", "rarity", "effects"...), see docs/dominoes.md; dominoes.gd loads it (CATALOGUE);
                 domino_schema.gd turns it into the short-key table TY (n, r, c, p, fx...) and build() turns each TY row into:
  domino_data.gd   DominoData   a KIND of domino: title, rarity, condition, effects
    effects/       Effect       one class per kind of effect (damage, shield, draw, ...)
    conditions/    Condition    play conditions: cond_count (a number: "n:sh:lt:1"), cond_status (a status: "s:p:ge:3:fury")
domino.gd        Domino       one domino you hold: its DominoData plus its own pips (a, b)

model.gd         AbstractModel  the one base class of everything that reacts to combat: Relic, Status, Domino.
                              Empty event hooks (on_turn_end, after_damage ...) and damage math hooks
combat_log.gd    CombatLog    what has happened this battle, as a list of events you can query
cmd/             DamageCmd, PowerCmd, CreatureCmd: the only code that changes HP, shield and statuses

combatant.gd     Combatant    HP, shield, max shield and statuses. The player is one, the enemy is a Foe
foe.gd             Foe        a Combatant with a level, a name and the intents it has planned
status/          Status       one class per status: Fury (and Impair), Power, Boost

game.gd          Game         the rules and turn flow. No nodes, so tests run it headless
run_map.gd       RunMap       the map of an act (Slay the Spire style, drawn landscape): nodes (battle, shop), lines, where you are, saved with the run.
                              To add a node kind (event, mini boss, rest): a row in RunMap.TYPES, an icon in images/map_icons/, a branch in Game._visit
new effect types (domino_schema.gd EFFECT): discard_for_shield, damage_equal_shield, lose_all_shield, fury_per_hp_lost, shield_if_first_play,
                              damage_less_per_hand, gain_shield_percent, damage_unless_fatal_lose_lives, copy_self,
                              fury_to_shield, damage_grows_while_held, kill_enemy (Death Blow: `effect_execute.gd`, the number is how many lives it takes, 99 = all; its play conditions are `enemy_hp_below_yours` / `enemy_hp_below_your_max_hp`) (discard, reroll, uptick, upgrade, mark: see effects/effect_targets.gd). New statuses: Double Damage, Fortitude, Equalisation (every domino costs 3 energy: `Game.check`), Induction (energy per attack domino played) and Endurance (saves you once from 0 HP or 0 lives, through the `on_death` hook; given by the Equaliser, the Dynamo and the Phoenix Feather).
domino categories: a row's "categories" (domino_schema.gd CATEGORIES). Only a "contact" attack triggers Thorns; categories also decide where a domino can turn up (dominoes.json can_offer, characters.gd); the info cards
                              under a domino show its categories, and what events did to it (Uptick +N, top/bottom of the stack). A domino
                              with "retired": true is out of the game (never rolled, never in the starting deck) but keeps its place in the list
events.gd        Events       the events of the map (a node kind): LIST of events, the options they offer (reward slots, see rewards.gd), claim().
                              Numbers are rolled from the seed. To add an event: a row in LIST + images/event_art/<splash>.png (+ an NPC bust)
                              5 events now (shrine, Spiny Treasure, Corrupted Waters, Madness, Blessing). An event is picked at random from
                              the events of the act (LIST "acts"). An option is reward slots (rewards.gd): gems, reroll/uptick/pin for good
                              A domino has pin "top"/"bottom" (domino.gd): where THIS domino starts every battle (game.start_battle)
event_window.gd  the event screen (scenes/event_window.tscn): splash, busts, dialogue box: description, conversation (later), options
map_window.gd    the map screen (scenes/map_window.tscn): draws game.map; ask() returns the node you clicked. Game.travel() runs the loop
                              Debug buttons on it: RunMap.reroll_future (the nodes after you at random) and set_future_type (all battles / shops / events)
shop.gd            Shop       what the shop sells, costs and does when you buy (Game.buy, generate_shop ... call it)
rewards.gd         Rewards    every reward outside a battle (boons, spoils): one slot format, one window
save_game.gd       SaveGame   the run on disk, checked before anything is touched (also checks the Restart Battle data)
library.gd         Library    the numbers of the Library window: what was offered, skipped and played
null_ui.gd       NullUI       stand-in for the screen in tests. game.gd calls ui.refresh(), ui.pause(),
                              ui.pick() ... and main.gd answers them
main.gd          the board     draws the isometric board, dominoes and characters, handles the board side
                              of the input, and answers the hooks game.gd calls
ui_themes.gd     UiThemes     the look of windows, buttons and panels: a colour scheme (PALETTES: felt, walnut) and a border art (SKINS: a RPG Maker style window skin
                              in images/window_skins: walnut, regal) -> build() a Theme from main_theme.tres. Settings.ui_theme / ui_skin pick them (Settings window);
                              hud._apply_ui_theme() puts it on the HUD, the tray, hint line, round buttons, toasts. Window scenes have theme_type_variation WindowPanel.
hud.gd           the HUD       scenes/hud.tscn: containers for the top bar, bottom bar, hand tray, tags,
                              floating numbers, toast and the windows. main.gd calls hud.refresh()
icons.gd         icons: your PNG from images/effect_icons (or indicator_icons, element_icons, domino_pips)/<name>.png if it exists, else a built-in 8x8 pixel icon
elements.gd      pip number -> element (1 light, 2 earth, 3 water, 4 fire, 5 lightning, 6 darkness)
relics/          relics.gd = the artifacts and weapons (data/relics.json, keys in relic_schema.gd), relic.gd = what a relic does (hook, condition, action)
hp_preview.gd    the dark block on an HP bar that shows HP about to be lost
```

## Models, hooks and commands
Game is plain data and rules (no nodes). Three rules keep it easy to extend:

1. **One list of models.** `Game.active_models()` is every relic, every status on both combatants and every
   domino in your hand. `Game.dispatch("after_damage", ctx)` calls that hook on each, lowest `priority` first,
   then in list order, so the result never depends on who was added first. Hooks are listed in
   `AbstractModel.HOOKS`; override only what you need. A hook gets `game == null` in a preview.
2. **Commands change state.** An effect or relic says what it wants (`DamageCmd.attack(game, game.pl, game.foe, 6)`,
   `PowerCmd.apply(game, game.pl, "fury", 2)`, `CreatureCmd.gain_shield(game, game.pl, 4)`). The command runs the
   math hooks, changes the Combatant, writes the history, updates stats, shows the floating text and runs the
   after hooks. A Combatant only stores numbers and does basic subtraction. Pass `silent = true` to run a command on
   preview copies: nothing is logged or shown. `tests/test_architecture.gd` fails if an effect, condition or relic
   writes to a Combatant directly.
3. **Ask the history, do not keep counters.** `game.history` holds events like `domino_played {attack, cost}`,
   `hp_lost {who, amount}`, `turn_ended {hand_empty}`. `history.count("domino_played", {"turn": history.prev(),
   "attack": true})` answers "attacks last turn". `game.bat` only keeps `extra_draw`, which is not history.

Damage is worked out in three passes (`DamageCmd.calculate`): additive (`modify_damage_additive`, summed),
multiplicative (`modify_damage_multiplicative`, multiplied), then cap/override (`modify_damage_cap`, by priority).
Only the last pass cares about order, and priority sets it. A status checks `is_source(ctx)` or `ctx.target == owner`
so it only acts for its own side.

### Add a model that reacts (a new relic kind, status or domino power)
Extend `model.gd` (or `status.gd`), override a hook, and add it to the list `active_models()` builds. To change damage,
override a `modify_damage_*` hook. To react to something that has no hook yet, add the hook to `model.gd` and
`HOOKS`, then call `game.emit(type, "your_hook", data)` where it happens.

## Animations
Game never knows about animations. It tells the ui object two things (main.gd forwards them to hud.gd; NullUI just
records them in tests):
- `card_entered(domino, source)` when a domino goes into the hand. `source` is `"stack"` (drawn, or found in the draw
  pile: it flies from the Stack button) or `"top"` (made by an effect or added by a weapon: it flies in from the top of
  the screen). Every entry goes through `Game._enter_hand`. An effect that makes a domino calls `game.add_to_hand(d)`.
- `card_discarded(domino)` when a domino leaves the hand for the discard pile (a discard effect, or an ephemeral
  domino at the end of the turn): it is flung off the screen.

(Characters have their own animations: see "Action sequences and the play queue" below.)
hud.gd turns these into `FlyingDomino` nodes (`scripts/flying_domino.gd`, on the fly layer). An arriving domino's
slot in the tray exists at once but is **locked** (`DominoView.locked`): it draws nothing and ignores the mouse until
the flyer lands, so it cannot be selected or dragged. The flyer asks for its slot's position every frame, so it still
lands right when the hand re-centres. Dominoes drawn together leave the pile one after the other. A domino discarded
while it is still flying in is flung from where it is. New game, restart and rewind cancel every flight.

The **Discard** button next to Stack opens the stack window with only the discard pile (`StackWindow.open_discard`).
**Animation speed** (Settings window: Slow, Medium, Fast, Instant) is `Settings.anim_speed`, saved with the other
options. `Settings.speed_scale()` scales the flights and every wait in `main.pause()`. Medium is the original pacing and
Instant skips flying and waiting. To animate something new, use `Settings.speed_scale()` (0 means do not animate).

**Display** (Settings window: Window = Windowed / Fullscreen, Size = 1x / 2x / Custom, Pixel perfect) is `Settings.window_mode`,
`Settings.resolution` and `Settings.pixel_perfect`, saved with the other options. `Settings.apply_display()` puts them on the main
window (called at startup from `hud.gd` and on every change): 1x is 960 x 540 and 2x is 1920 x 1080 (the window is set to that size and centred, title bar on the screen), Custom (id `scale`) and
Fullscreen stretch the picture to the window. A window is always resizable: dragging the window to another size makes it Custom, and to exactly 960 x 540 / 1920 x 1080 makes it 1x / 2x
(`Settings.note_window_resized`, called from the Settings window on `size_changed`). Pixel perfect ON: the game is drawn at 960 x 540 (stretch mode viewport) and enlarged with nearest filtering in whole steps with bars
(`content_scale_stretch` integer, `Settings.integer_scale()`). It only counts when the picture scales. Scaling with it OFF (`Settings.smooth_scale()`):
stretch mode canvas_items with a linear default texture filter on the window, so any size is smooth. Nodes must not set their own
`texture_filter` (main.gd and round_button.gd inherit it from the window). Phones and the headless tests skip it all
(`Settings.display_supported()`); a browser only gets Fullscreen and Pixel perfect (`size_supported()`).

**Pan to the action** (Settings window: "Pan the camera to the target of an attack or effect", off by default) is `Settings.pan_on_action`.
`main.choreograph()` / `foe_act()` pan the camera to the target of the action (`DominoData.targets_enemy()`, which asks each
effect's `targets_enemy()`; the enemy's own attack pans to you, its skills to itself) and back when it has resolved.
`_focus_t` blends `_place_board()` between the board at rest and the panned view (limited by `PAN_LIMIT`).

## Action sequences and the play queue
What a character does on screen while a domino resolves is an **action sequence**: a list of steps. Each domino can have one in its
row (`"anim"`, and `"quick"` for animation speed Fast), else `scripts/anim/actions.gd` picks one from what the domino does (attack, skill,
summoner). Slash's reads `[["move_to_enemy", 24], ["jump", 60], "slash", ["fx", "slash_hit", {"wait": 8, "tint": "#ff9090"}], "damage_enemy", "return_to_base"]` with `["slash"]` as the quick one.
The steps (moves, poses, `hold` N frames, `damage_enemy`, `effects`) are described at the top of `actions.gd`.

```
anim/sprite_defs.gd    which scene is each character (an enemy can have its own: scenes/sprites/enemies/<name>.tscn), where it stands (shift) (scenes/sprites/player_sprite.tscn: an AnimatedSprite2D you edit in the editor), which poses the enemy may skip
anim/anim_sprite.gd    AnimSprite   reads the scene's SpriteFrames: every animation is a pose, which frame to draw
anim/fx_library.gd     FxLibrary    finds an effect animation (scenes/fx/<name>.tres, a SpriteFrames with one animation), colors and vectors from a step's options
anim/fx.gd             Fx           one effect animation playing on a character: follows it, draws the frames (or a plain shape when there are none yet)
anim/death_fx.gd       DeathFx      the death types (shaders/death/<type>.gdshader), the frame a shader plays on, the DeathFx.preview switch for testing
anim/death_layer.gd    DeathLayer   a child of main.gd: draws the dying enemy through its death shader while `progress` goes 0 to 1
anim/actor.gd          Actor        a character on the board: pose, offset, lift. Draws itself (or acts a pose without an animation out from the idle frame)
anim/actions.gd        Actions      the sequences and the list of steps
anim/choreographer.gd  Choreographer  plays a sequence step by step (tweens, timers) and runs the effects when a step asks
anim/fx_cursor.gd      FxCursor     runs the effects of one domino a piece at a time (run_attack / run_rest)
anim/act_cursor.gd     ActCursor    the same for one enemy action
```
Game still never knows about animations. It calls three more ui hooks (NullUI answers them without showing anything):
- `choreograph(domino, cursor)` from `Game.run_fx`: the real UI plays the sequence and the cursor runs the effects at the steps that ask for them
  (`damage_enemy` runs the effects up to and including the next attack, so the damage number pops out there; `effects` runs the rest).
  Effects a sequence leaves out run when it ends, so none is ever lost. NullUI just runs them all.
- `foe_act(intent, act)` from `end_turn`: the same for one enemy action (`act` is a Callable that does it).
- `hit_taken(who, taken, absorbed)` from `DamageCmd` for every hit: the damage pose plays on whoever was hit (a triple hit plays it three times, each with its
  own floating number). `hit_beat(more)` is the wait between the hits of a multi-hit domino: the strike pose plays again.
The `fx` step plays an **effect animation** (`scenes/fx/<name>.tres`, see `scenes/fx/README.md`) on the target or the user as part of a sequence, with an
optional tint that flashes the character's sprite. `Choreographer.start_fx` starts it without waiting and returns how long the step should wait (`wait` can be
a number of frames, so the damage pops out in the middle of it); a sequence waits for its effects to finish before the next domino starts, and a multi-hit
domino plays the last one again at every hit. `main.gd` draws them with `chor.draw_fx` on top of the characters.
Moves work on either character: `push` (back, away from the other one, `times` n), `lift` (up or down to a height), `move` ([x, y] from the base),
`target_to_base` and `return_to_base`, each with `on`, `sec` or `speed`, and `wait: false` to start the next step at once (a push while an
explosion plays). Every move goes through `Choreographer._begin_tween`: one Tween per character, a new move replaces one still going, and a sequence
waits for them all before it ends. Whoever is not at its base when a sequence ends (a pushed target too) goes back. A sequence is still a flat list: a step
that must overlap another uses `wait: false` instead of a nested structure.
When the enemy is defeated `Game.battle_won` calls `ui.foe_died(foe.death_type())` before the victory screen. `main.gd` hands it to its `DeathLayer`, which copies the
frame the enemy last showed into a texture of its own with empty room around it (a shader needs uv 0..1 across the sprite, and dust needs room to fly into), stops
`main.gd` drawing the enemy, and draws the copy through `shaders/death/<type>.gdshader` while a Tween runs the shader's `progress` from 0 to 1. Which enemy dies how is
`Foe.DEATH`. `DeathFx.preview = "dust"` makes every enemy die that way (for watching a type). Animation speed Instant skips it.
Animation speed **Fast** plays the `quick` sequences, **Instant** plays none (the effects just happen), and a domino replayed inside another one
(Dual Wield) uses the quick one too. Distances are board pixels (the board is drawn at 2x).

**The play queue.** `Game.play_domino` places the domino and pays for it at once, then puts it in `Game.play_queue`. Dominoes resolve one at a time
(`_drain_queue`), so the player can keep playing while one animates: the new domino lands on the board and waits, and its effects and animation
start when the ones before it are done. The first `play_domino` call returns when the whole queue is done; a call made during that adds to it and returns
at once. `can_queue()` says whether the player can play or end the turn now (`busy` 0, or 2 while resolving). End turn pressed while the queue runs
is remembered (`end_turn_requested`) and happens when it is empty. Because the queue has not finished changing the shield, the hand and so on, a domino
with a play condition has to wait (`queue_block`), and so does a skill while a queued Berserk is about to apply. The queue is dropped when the battle is won
or the run ends. `main.gd` keeps the selection, the drag and the domino waiting for OK on the same domino when an effect changes the hand (`_follow_hand`).

## Pips: stable, unstable and volatile
Every kind of domino has two core pips, one for each half, written in `dominoes.json` as `"p": [left, right]` (the pips are
also what the domino costs in energy, so stronger dominoes have higher pips). Each pip has a stability (`pip_spec.gd`):
- **stable** (nearly every pip): a number from 0 to 6.
- **unstable**: `[lo, hi, "u"]`, a range such as 1-6. Rolled when the battle starts and kept all battle.
- **volatile** (extremely rare): `[lo, hi, "v"]`. Rolled at the start of the battle and again at the start of every turn,
  even in the stack and the discard pile (`Game._roll_volatile_pips`). Once played on the board its pips never change.

A `Domino` holds both **core** pips (`specs`, from the kind) and **current** pips (`a`, `b`, what it shows and costs).
Rerolls, Uptick and the volatile re-rolls only change the current pips, and a battle works on copies of your collection,
so they all end with the battle. Dominoes in your collection, the shop and rewards show ranges (`1-6|6`, and effect
numbers such as `Deal 9-36 damage`) until `roll_all` gives them values at the start of a battle (`Domino.unsettled()`).
`Domino.shift_core()` changes the core pips for good (for later events). The rewind snapshot stores the whole state of each domino (`Domino.get_state`), not just the current pips.

An effect row can take its number from something other than the pip total with `"src"` (`pip_metric.gd`): `sum` (default),
`max`, `min`, `diff` or `prod`. The effect text says where the number comes from. Add a pip-based effect by giving the row
a `src`, for example Product Smash: `{"k": "dmg", "src": "prod", "m": "S", "a": 1, "b": 0}`.
`tests/test_pips.gd` checks the rolls, the core/current split and the balance rules (rarer dominoes have higher pips).

## Levels: upgrades and downgrades
A domino has a level: 1 is normal, 0 is downgraded, and it can go up to 4 (common), 3 (uncommon) or 2 (rare). Weapon dominoes
and Garbage have one level. `Domino.level()`, `upgrade()`, `downgrade()` and `display_name()` ("Slash", "Slash-", "Slash+",
"Slash++") work on the domino; the level is stored by pointing `Domino.data` at that level's `DominoData`
(`DominoData.at_level(n)`, built the first time it is asked for and cached).

`scripts/upgrades.gd` works out every level from the level 1 catalogue row, so no domino needs its levels written out:
- **Upgrade** (level 2 and up): helpful numbers (damage, shield, draw, heal ...) rise by about a third of their value per level
  (Slash 7, 9, 12, 14). From level 3 a small extra effect is added: draw 1, gain 1 max shield or heal 1. A domino with no
  number to raise gets an extra effect on every level.
- **Downgrade** (level 0), chosen from the domino's name so it never changes: usually lower numbers (about 6 in 10); otherwise a
  drawback (lose 1 HP, discard 1 at random, 2 Impair on yourself, lose 1 energy: the effects `selfdmg`, `discard` (random), `impS`,
  `energy`) or a restriction (needs 4 dominoes in hand `n:hand:ge:4`, ends your turn `endturn`, ephemeral, not on turn 1 `n:turn:ge:2`,
  only with no shield `n:sh:lt:1`, only if you lost no HP this battle `n:hpLost:le:0`).
To change how levels work edit `Upgrades.level_row`; to hand-write a level for one domino, return your own row for it there.
A battle copies your dominoes with their level, so all of this is part of a battle automatically.

Every shop has one **upgrade** item (picked at random): choose a domino for 5 gems (`Game.buy(i, domino)`; the shop window
shows the dominoes you can upgrade as they will look), a random domino for 3 gems, or two different random dominoes for 6.
`Game.upgradable_dominoes()` lists what can still go up. A domino with a level other than 1 shows a small tag above its top-right
corner (`+`, `++`, `+++`, or a red `-`), see `DominoArt.sides`.

## Weapon levels, breaking artifacts, no repeated dominoes
- **Weapons have levels** like dominoes (`Relic.level`, `upgrade()`, `downgrade()`, `display_name()`): a common weapon can go up 3 times
  (level 4), an uncommon one twice, a rare one once, and down to level 0. The dominoes a weapon adds are made at the weapon's level
  (`Game._weapon_dominoes`, as far as they can go; a weapon domino has the tier of its weapon). A shop has a 10% chance of also offering
  "upgrade a weapon" for 6 gems (`Shop.WEAPON_UPGRADE_CHANCE`): you choose from the weapons you own, equipped or stored.
- **A shop never sells the same domino twice, and the reward screen never offers a domino the shop sells** (nor the same one twice):
  `Dominoes.rand_type(rng, exclude)`, `Game.new_domino(exclude)`.
- **New hooks and statuses:** `on_death` (called by `Game._death_reason` when HP or lives run out: an artifact can save you),
  `modify_shield_multiplicative` and `modify_heal_multiplicative` (used by `CreatureCmd.gain_shield` / `heal`). The statuses
  **Stalwart** (doubles shield you gain) and **Regenerative** (doubles healing) use them and go down by 1 each time you end a turn.
- **Artifacts:** Eye Patch (`ignore_hand`: ignores every "hold N dominoes" condition, `Condition.hand_size`), Vambrace
  (start a battle with 1 Stalwart), and artifacts that **break**: a row with `"breaks": true`
  does its action once and then `Game.break_relic` removes it (Jade Pendant on death: +3 lives and half your HP; Peanut Butter;
  Umbrella; Incense Stick).

## Balance
`scripts/balance.gd` scores every domino in "damage points" (damage 1, shield 0.9, draw 2, Power 4, Fury 1.8 ...) and divides by
its energy cost. The target per energy by rarity is common 1.4, uncommon 2.0, rare 3.0 (weapons 2.6); a condition or ephemeral
domino may be 20% / 30% stronger, and every domino must be within 35% of its target (`tests/test_balance.gd` checks this, the
upgrade levels, and plays every domino at every level once). For a table of everything run
`godot --headless -s tools/balance_report.gd` (add `-- all` for every level). To change numbers on purpose, edit `dominoes.json`, run the
report until nothing says TOO STRONG or TOO WEAK, then run `tools/dump_domino_values.gd` to rewrite
`tests/fixtures/domino_values.json` (the test in test_rules.gd that stops accidental changes).

## Attack and skill dominoes, counters, equipment dominoes
- **Types:** every domino is an **attack** (it has a damage effect, a hit, pip damage ...) or a **skill** (everything else). `DominoData.type()`,
  `Domino.type()`. Weapon, regular and created dominoes all count. The info card says it ("Common attack").
- **Weapon dominoes** have rarity `w` and a `"tier"` (c, u, r): the rarity of their weapon. The tier sets how far they level up (common 4, uncommon 3,
  rare 2, the same as the weapon) and their balance target, which is 20% above a regular domino of that rarity (`Balance.WEAPON_BONUS`).
  A weapon's `adds` list can mix weapon-only dominoes and regular ones (the Short Sword adds a Slash and a Quick Strike).
- **Equipment tag:** `Domino.origin` is `"collection"` (yours), `"equipment"` (made by a weapon or artifact) or `"created"` (made by a domino, like a Phantom Shiv).
  Only the first stays: `Game._strip_temporary_dominoes()` removes the others from the collection when a battle ends or starts.
  `Domino.is_equipment()` is what Dual Wield looks for.
- **Counters on artifacts** (`"count"` in a relic row, see relic.gd): a **down** counter (`{"mode": "down", "start": 3}`) goes down by 1 each time the
  artifact works and breaks it at 0; with `"vc": true` the amount is `v` times the counter (Incense Stick gives 3, 2, then 1 Power). An **up** counter
  (`{"mode": "up", "every": 3, "event": "attack", "reset": "turn"}`) counts the attacks, skills or dominoes you play, works every 3 and resets to 0 at the start
  of every turn (War Gloves: every 3 attacks, 3 shield). The number shows on the artifact's icon (`Relic.counter_text()`).
- **Berserk** is a status (`only attack dominoes can be played`, checked in `Game.cond_ok`) that goes down 1 at the start of each turn.
  The catalogue writes each domino once, with a list per level for the values that change (`DominoSchema.expand` / `compact`; see `docs/dominoes.md`). **Dual Wield** and **Barrage** use the `replay` effect (`Game.replay_domino`: play a
  domino from your hand for free, it does not go on the board, then discard it). Others: `addhand` (Phantom Blades), `typedmg`, `playeddmg`, `scrap`, `drawattack`.

## Title screen, saving, the library, boons
- **Title screen** (`title_screen.tscn`, shown by `Hud.show_title`): New game, Load game (greyed out without a save), Achievements (later), Library, Settings,
  Quit game. The game starts there; the **Menu** button in the game goes back to it (after saving). `main.gd` runs the flows: `_start_new_run`, `_load_run`.
- **New run:** `Game.new_game(-1, false)` sets the run up without starting a battle, then `Game.run_intro()`: you choose 1 of 3 random **boons**
  (`scripts/boons.gd`: upgrade 3 dominoes, remove 2, +20 max HP, a rare domino screen, a common weapon / artifact screen, an uncommon weapon / artifact,
  Beginner's Luck), then 3 reward screens that only offer common dominoes, then the first battle. A weapon from a boon is equipped at once.
- **Saving** (`scripts/save_game.gd`, `user://save.dat`): written at the start of every turn (`Game.snapshot_turn` calls `ui.autosave_point()`) and when the run
  ends, so Load game puts you back at the start of the turn you were in (a run that ended is saved at the start of the turn you lost in). It stores the
  collection, artifacts and weapons (with levels and counters) and the turn snapshot (piles, board, both fighters, random numbers).
- **Library** (`scripts/library.gd`, `user://library.dat`; `library_window.gd`): tabs for dominoes, artifacts and weapons with their effects and numbers: offered and
  skipped in reward screens, offered in shops and skipped when you could afford them, and for dominoes how often they were played and how many turns
  they waited in your hand before that (`Domino.hand_turn`). `Library.flush()` writes the numbers at every autosave point. Tests point `Library.path` and
  `SaveGame.path` at other files.
- **Legendary** dominoes (rarity `l`, Beginner's Luck) are only given by boons, cannot be upgraded, but have a downgrade (`DominoData.lowest_level`).
- **Weapons:** the common weapons are Short Sword, Rapier (Rapier Thrust removes the enemy's shield first), Machete (Machete Chop does double damage to an enemy with
  no shield) and Swift Sword (Swift Strike goes on top of the stack, only on turn 1, hits hard, draws 3 and discards 3). The old uncommon Rapier is now the Killing Edge, which adds a Death Blow (kills an enemy with less HP than you) to the bottom of the stack; level 0 takes only 1 life, level 2 compares with your max HP, level 3 is no longer on the bottom.
- **A second before the victory screen:** `Game.battle_won` pauses for 1 second (scaled by the animation speed) so the last animations can play.

## Showing upgrades, Self Improvement, the library tools
- **Which dominoes were upgraded:** `Boons` (Upgrade 3 dominoes) and the shop's upgrades call `ui.show_upgrades([{d, before}])`. The real UI (`main.gd` -> `hud.show_upgrades`,
  `upgrade_window.gd`) shows each upgraded domino or weapon as it is now with "Slash to Slash+" beside it and waits for OK. In a battle (Self Improvement) the game
  shows a toast with the names instead, because the `+` tags on the hand already show the change.
- **Self Improvement** (uncommon skill, 2|2): level 1 upgrades every other domino in your hand (`upgradeall` with `"w": "hand"`), level 2 also starts every battle on top of
  the stack (`"top": true`, `DominoData.top`; collection dominoes with it are drawn first), level 3 upgrades your hand and your stack (`"w": "hand+stack"`).
  These upgrades last for the battle (a battle uses copies); restarting a turn puts the levels back (`_states` keeps the whole domino state).
- **Library tools** (`library_window.gd`): Sort (dominoes: name, type, energy cost, highest pip, lowest pip; artifacts and weapons: name, rarity) with an ascending /
  descending button, filters for type and rarity, and a search. The search needs every word to match the name, type, rarity or "ephemeral" of an entry:
  "attack" shows the attack dominoes, "iron" every domino with iron in its name, "rare attack" the rare attacks. Rows are built once per tab and shown, hidden and
  reordered, so typing is quick.

## The screen
Everything except the board is a scene made of containers, styled by one theme (`themes/main_theme.tres`):

```
scenes/hud.tscn              Hud (hud.gd)
  Layout (VBox)                top bar | gap | bottom bar | Tray (the hand: one DominoView each)
  Tags                         EnemyTag, PlayerTag      scenes/combatant_tag.tscn   HP bar, status, intents
  Floats                       FloatingText labels that rise and fade (floating_text.gd); damage / healing numbers
                               (start_number: big White font, red / green, lobbed away from the other character);
                               StatusPopup (status_popup.gd): a gained effect's icon and text, queued by Hud.queue_status
                               so they pop up one at a time
  Windows (CenterContainer)    PickWindow               scenes/choice_window.tscn   cards in a grid, Skip (choice_window.gd)
                               GameOver                 scenes/game_over_window.tscn  statistics table
scenes/domino_view.tscn      one hand domino: draws itself, turns mouse/touch into tap / drag signals
scenes/domino_card.tscn      a choice in the pick window: a flat domino picture + a RichTextLabel
scenes/flat_domino.tscn      a flat domino picture (cards, and the ghost that follows the pointer)
```
Text about a domino (name, effect lines with icons, condition) is built in `domino_text.gd` for a RichTextLabel.
To change how something looks, edit the scene in the editor or the theme file; to change what it shows,
edit the matching script. The board stays in `_draw` on purpose: isometric depth sorting does not fit containers.

## Add a new effect
1. Copy a small file in `scripts/effects/` (for example `effect_heal.gd`) and change `text()` and `apply()`.
2. Add it to `KINDS` in `effects/effect_factory.gd`.
   An effect that is done "for every X" is not a class of its own: any effect with a number can be chained (`effects/link.gd`). A row with `"per": "hand_skill"` (or fury, shield, hp_lost ...) is done once for everything of that kind there is now. A row with `"from": 0` is done once for every point that the effect at that index of the same domino produced: the discard effects produce the dominoes they discarded, `lose_fury` the Fury it took. An effect that produces something calls `produce(game, n)` and says how it reads in `output_phrase()`. The line, the number under the hand domino ("for each ... (N now)"), the damage preview and the playing are all worked out by `effect.gd`, so a new "per X" is one entry in `link.gd`.

   Effects that act on dominoes (`discard`, `reroll`, `uptick`, `upgrade`, `mark`) share `effects/effect_targets.gd`: the row says which dominoes (`"pick"`: all, type, random, choose, up_to, any, with `"count"`), the class says what is done to them. "Uptick 3 random dominoes" is `{"type": "uptick", "pick": "random", "count": 3, "scaling": "fixed", "amount": 1}`; a new action is a small class with `verb`, `past`, `can_target`, `do_all`.
   An effect that only puts a status on you or the enemy (Fury, Power, Boost, Impair, Berserk, Stalwart ...) needs no new file and no factory line: add a row to `KINDS` in `effects/effect_status.gd` (status, sign, who gets it, card text). Dominoes (`"k"`) and artifacts (`"do"`) both use that kind, and it takes part in the damage preview by itself. A brand new status also needs its class in `status/`, registered in `combatant.gd`.
3. Use its id as `"k"` in a row of `dominoes.json`. Add an icon with the same id in `icons.gd`.

## Add a new status
1. Copy `status/status_power.gd` (or `status_fury.gd` if it should tick down).
2. Add it to `_make_status` and `STATUS_ORDER` in `combatant.gd`.
3. Give it an effect that calls `PowerCmd.apply(game, game.pl, "<id>", n)`.
Override `modify_damage_additive` / `modify_damage_multiplicative` for damage and `after_attack` for ticking.

## Add a new play condition
Most conditions are a number compared with X: add a measure to `MEASURES` in `conditions/cond_count.gd` and a
readable pattern (e.g. `hand_has_X_or_more` -> `n:hand:ge:X`) to `PATTERNS` in `domino_schema.gd`; it is then listed in
"Create a domino" too. A new status in `combatant.gd` (`STATUS_ORDER`, `_make_status`) works in the status conditions
(`have_at_least_X_condition_S` ...) with no other change; a status that is only on or off returns false from
`Status.numbered()` and then ignores X. Anything else: copy a file in `scripts/conditions/` and register it in
`conditions/condition_factory.gd`.

## A Godot 4.1 to 4.4 gotcha
Arithmetic written right after an `await` can read a stale value. Keep code after an `await` to plain calls
(see `announce_new_card()`, `_new_turn_state()` and `_start_next_battle()` in `game.gd`).

## Tests
(The UI scripts are not covered by these tests yet, only the rules.)
```
godot --headless -s tests/test_rules.gd
```
`tests/fixtures/domino_values.json` holds every effect size from the web build; the test checks that the Godot
numbers match it.

## Icons
Helper icons (a fixed set: damage, shield, heal, first ...) have a name (`Max Shield` -> `max_shield`). Put
`<n>.png` (16x16) in the matching `res://images/` folder (`effect_icons`, `indicator_icons`, `element_icons` or `domino_pips`; `Icons.folder_for()`) and it replaces the built-in icon. `Icons.NAME` maps effect/intent
kinds to names; full list in `images/effect_icons/README.md`. In any RichTextLabel text, `:fury:` shows that icon
(`DominoText.append_rich`). `Icons.SIZE` (16) sets the draw size. Artifact icons are `res://images/artifact_icons/<relic name>.png` and weapon icons
`res://images/weapon_icons/<weapon name>.png` (32x32, `Icons.RELIC_SIZE`).

Each domino can write its own text in `dominoes.json`: `"s"` is the short text drawn under a hand domino (`"{0}{damage}"`:
the calculated damage of effect 0 and a sword; `{first}` marks a first-play-only domino) and `"d"` is the long text in the
domino info (`"Deal {0} damage."`; `{v0}` is the base number before Fury / Power). A domino that cannot be played shows one
red X in place of its effects (markers stay). Without `"s"` / `"d"` the text is built from the effects. See `desc_text.gd`.

## Relics
`relics/relics.gd` is a table. Each row: when (`on`: battle, turn, turn_end, play, victory, passive), an optional
condition (`if`), one action (`do`) and an amount (`v`). Add a row and it works; new conditions or actions go in
`relic.gd`. `game.gd` dispatches the matching model hook (`on_battle_start`, `on_turn_start`, `on_turn_end`, `on_domino_played`, `on_victory`) at those moments.
"once" and conditions about earlier turns ask `game.history`. Only EQUIPPED relics (`game.relics`, at most `EQUIP_SLOTS` = 8) do anything; the rest sit in
`game.stored_relics` until you equip them in the inventory.

## Previews
`game.preview_player_attack(i)` runs a domino's effects on copies of the combatants (`Effect.preview`) to get the
HP the enemy would lose. `game.preview_intents()` does the same for the enemy's attacks against your shield.
Both feed the tags in `hud.update_tags`. A new effect that changes damage should override `preview` and use the commands with `silent = true`.

## More tests
```
godot --headless -s tests/test_features.gd   # relics, new dominoes, previews, icons
godot --headless -s tests/test_descriptions.gd   # short / long domino text templates
godot --headless -s tests/test_ui.gd         # tags, previews on the bars, relic bar and cards
godot --headless -s tests/test_architecture.gd   # hook order, damage passes, history, commands, no direct writes
godot --headless -s tests/test_animation.gd      # flying dominoes and locks, discard pile, speed setting
godot --headless -s tests/test_actions.gd        # action sequences, sprite poses, effect cursors, the play queue, hit hooks
godot --headless -s tests/test_death.gd          # death types and shader files, which enemy dies how, the frame snapshot, the victory hook
godot --headless -s tests/test_pips.gd           # stable / unstable / volatile pips, core vs current, pip effects, balance
godot --headless -s tests/test_upgrades.gd       # levels, downgrades, the shop upgrade, level tag, deselecting, game over table
godot --headless -s tests/test_weapons.gd        # weapon levels, weapon upgrade in the shop, no repeats, new artifacts
godot --headless -s tests/test_balance.gd        # every domino near its target strength, every level plays
godot --headless -s tests/test_equipment.gd      # weapon tiers, equipment tag, types, counters, Berserk, type dominoes
godot --headless -s tests/test_title.gd          # title screen, library numbers, saving and loading, boons, new run, new weapons
godot --headless -s tests/test_improve.gd        # Self Improvement, the upgrade window, library sort / filter / search
godot --headless -s tests/test_schema.gd         # the readable catalogue, its converter and validation, the Create a domino window
```

## Rewards, healing and the screen between battles
- You do not heal between battles: HP carries over (`game.fresh_player()` clears shield and statuses only).
- Each victory is a domino pick (1 of 3). With `relic_chance` (20%) you first choose: a domino, or a random artifact
  (equipped if a slot is free, otherwise unequipped).
- After the reward `ui.intermission(game)` shows a blank screen with your stats and the buttons: Show domino stack,
  Inventory, NEXT BATTLE (`intermission_window.gd`). Equip artifacts there; the next battle uses what is equipped.

## Windows and settings
`hud.tscn` has a ModalLayer holding the settings, stack, inventory and intermission windows; it blocks the game under it
while any is open. `settings.gd` holds the options (saved to user://settings.cfg): show estimated damage taken, show
status names, show status info cards, animation speed, volume, window and theme options. The Settings window (`settings_window.gd`) has five
folder tabs, one page each: General (volume, animation speed), Game (the toggles, camera), Graphics (window mode and size, colours, border),
Run (seed, battle log, reset, menu) and Debug (end battle, add to hand, mark hand, create a domino). `glossary.gd` has the text of those cards; `domino_info.gd` is the info panel
(used by the HUD and the stack window). The names of the dominoes in a weapon's text (the reward window, the inventory, the shop, the
HUD) are links: a click opens `domino_modal.gd`, a CanvasLayer of its own above every window with the cards of all the dominoes the weapon
adds (the clicked one first), closed by its Close button, a click outside it or Escape. In the choice window a weapon's card is as tall as its
text (`fit_items`). The stack window lists `game.battle_deck_entries()` (or `collection_entries()`
between battles): not drawn = full, in hand = bordered and faded, drawn = faded more.

## Seed, restart and rewind
`game.seed_value` is set when a game starts (shown read-only in Settings). All game randomness goes through `game.rng`;
`start_battle()` reseeds it from the seed and the battle number, and the enemy plan of each turn comes only from
(seed, battle, turn). So **Restart battle** (`restart_battle()`) gives the same stack order, hand and plans, with HP,
lives and stats from the start of the battle. The **Piece of Time** (artifact, `rewind` passive) shows the Rewind turn
button: `snapshot_turn()` saves the turn start (piles, board, fighters, energy, random state) and `restart_turn()` puts it
back for 1 life (not with 1 life left).

## Weapons and ephemeral dominoes
A weapon is a relic with `weapon: true` (table `Relics.WEAPONS`); `game.weapon` holds the one equipped (own slot,
never unequipped, only replaced; spares sit in `game.stored_weapons`). Its `adds` list puts dominoes into the stack
(`pos`: stack, bottom, top) at battle start or into your hand each turn. Weapon dominoes have rarity `w` (never offered
elsewhere). A domino row with `"e": true` is ephemeral: unplayed copies go to the discard pile at end of turn.

## Gems, victory and the shop
Start with 9 gems; a win gives 2-3 (+ Jeweler's Loupe). Order after a win: victory screen (`victory_window.gd`) -> reward
-> screen between battles. After battle 1 (always) and otherwise 30% (`SHOP_CHANCE`) the last button is SHOP: 5 dominoes
(one rare, all different), 2 artifacts, 1 weapon and 1 upgrade (`generate_shop()`; 1 shop in 10 adds a weapon upgrade), prices: domino c 2-3 / u 4-5 / r 6-8, artifacts x2, weapons x1.5.

## The readable catalogue

`data/dominoes.json` is the file you edit (`Dominoes.CATALOGUE` once loaded): each domino is `{"name": ..., "rarity": "common", "pips": [1, 4],
"effects": [{"type": "damage", "scaling": "linear", "per_pip": 1, "plus": 2}]}`. `docs/dominoes.md` lists every rarity,
condition, effect type and scaling. `scripts/domino_schema.gd` converts those rows once when the game starts into the short
rows (`Dominoes.TY`, with `n`, `r`, `c`, `p`, `fx`) that the engine, `upgrades.gd` and the tests read, so nothing else changed.
Mistakes (an unknown key or type, pips above 6) are printed with the domino's name. New dominoes go at the end, after Garbage:
saved games remember a domino by its position.

Making a domino without typing the table: Settings has **Create a domino (dev)** when the game runs from the Godot editor
(`scripts/domino_creator.gd`). Drop-downs and fields build the readable row, the card on the right is the preview and anything
wrong is listed in red. **Save** adds the entry at the end of `dominoes.json`; **Copy entry** puts the
same text on the clipboard. The game needs a restart to play with the new domino.

The same window edits a domino that exists: pick one in its "Edit existing" drop-down, or select a domino in the Library and press
**Edit this domino (dev)**. The name is locked (weapons and other dominoes refer to it by name), **Save** replaces that entry in
`dominoes.json` (`DominoSchema.save_to_file`), and a hand-written animation, which the form has no fields for, is kept as it was.
The **Level** drop-down edits the upgrades and the downgrade: the form shows one level at a time, and a level ticked "Write this level by
hand" is saved as a `levels` entry with only the keys that differ from the base domino. The window fills the screen with the buttons in
its header, and only the form and the preview scroll.
**Help** opens a long guide (`scripts/domino_help.gd`): scaling, several effects, extras, conditions, texts, levels, animation and a
worked example. Keep its examples in step with the catalogue when effect types change.

## The hint button

`solver/solver.gd` answers "how should I play this turn" four ways; `hint_window.gd` shows it and `main.gd` (show_hint) lays a plan on the board.
It plays the real rules in a private copy of the battle (`solver/sim_game.gd`), so a new effect, status or artifact counts without
any change to the solver. `solver/search.gd` is a beam search over one turn; the solver then looks one turn further with a shuffled
draw pile and made-up enemy plans. Things to keep in mind:
- new state on Game that a turn can change must be copied in SimGame.load_from and save_point / go_back
- anything that writes to disk or to the Library during a play needs an override in SimGame (see Game._note_use)
- it is not exhaustive: it keeps the best lines at each step (Search.width, spots, node_limit; Solver.TIME_LIMITS)
- the window has three tabs, a 1, 3 and 5 turn outlook (`Solver.begin(game, horizon, foresight)`). After the turn of a line the solver
  plays the next turns itself, each with its best line, and judges the line by where that leads. A tab starts when it is first shown
- Foresight (a switch in the hint window, `Settings.hint_foresight`) makes the simulation keep the real draw pile order, the real random
  numbers and the real seed (the enemy's plans of later turns come from it), and let the enemy place its dominoes, because that uses
  random numbers too. Then there is a single future and nothing is "random". Anything new that uses `rng` or the seed in a way the
  simulation does not copy (see SimGame.load_from) will make foresight inexact: tests/test_foresight.gd plays a plan in the real game
  and compares
- each plan lists the status changes of the turn for you and for the enemy (`pl_change`, `foe_change` of the numbers in search.gd)
