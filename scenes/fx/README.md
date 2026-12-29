# Effect animations

One file per effect, `scenes/fx/<name>.tres`, a **SpriteFrames** resource with one animation. A domino plays it from its action
sequence with the `fx` step (see `scripts/anim/actions.gd`):

    ["fx", "slash_hit", {"on": "target", "wait": 6, "tint": "#ff9090"}]

**Animation studio > Browse** (next to Effect) shows every effect as a moving picture, which dominoes use it, and its speed,
and puts the one you pick into the sequence. RPG Maker MV sheets are imported with `python tools/import_mv_animations.py`.
`explosion.tres` is an empty template: an effect without frames is drawn as a plain shape.

## RPG Maker MV sheets
`python tools/import_mv_animations.py` cuts them into effects. It spots big ones (384x192, 192x384, 384x384, spread over 2 or 4
cells in a row) and stitches them; check its guess. To redo a sheet already in the game, give it `images/effect_animations`
(or the original folder) and pick its number. A 384 effect is large on the board: `"scale": 0.5` on the step halves it.

## Make an effect

1. Put your sprite sheet in `images/effect_animations/` (any folder will do).
2. Double click the effect file (or right click the FileSystem panel > New Resource > SpriteFrames, save it here as `<name>.tres`).
3. In the SpriteFrames panel select the animation `play` (the game plays `play`, or else the first animation that has frames).
4. Click "Add Frames from Sprite Sheet", pick the sheet, set Horizontal / Vertical to the number of cells and select the frames in order.
5. Set the animation's speed (FPS) and turn Loop off. Per frame durations work too. Save.

The frames are drawn centered on the spot you pick with `at`. Make the cell as big as the effect: the game draws it at its own size
(the board is drawn at 2x), `scale` changes that.

## Where an effect plays
Like RPG Maker MV's "position": each effect has its own, **top**, **center** (default) or **bottom** (the feet), plus a Y offset
and a mirror switch. Set them in the studio's effect browser and press **Save placing**; every domino using the effect
follows. They are `metadata/position`, `metadata/y_offset` and `metadata/flip` in the `.tres`. A step or a template can
override them.

## The `fx` step

`["fx", "<name>", {options}]`, all options are optional:

| option | what it does |
| --- | --- |
| `"on"` | `"target"` (default, the other character), `"user"`, `"player"` or `"enemy"` |
| `"at"` | `"top"`, `"center"` or `"bottom"` of the character. Not given: the effect's own (below) |
| `"offset"` | `[x, y]` board pixels from that spot |
| `"scale"` | `1.0` normal, `2.0` twice as big |
| `"flip"` | `true` mirrors it |
| `"wait"` | `true` (default) the next step waits for the animation, `false` it does not, a number: it starts after that many frames (1/60 s) |
| `"tint"` | a color (`"#ff6060"`, `"red"`, `[1, 0.4, 0.4]`): the sprite of that character flashes it and fades back |
| `"tint_sec"` | how long the flash takes, default `0.25` |

`wait` is how you time the damage: the damage numbers come from the `damage_enemy` step after the `fx`, so `"wait": 6` makes them pop
out 6 frames into the animation. The tint multiplies the sprite, so a red tint reddens it and white does nothing.

`["fx", "", {"tint": "#6060ff"}]` has no animation: only the flash.

## Shakes and flashes
These are steps of their own, without any art (all of them can be built in the animation studio):

    ["shake", {"sec": 0.3, "power": 6, "dir": "both", "wait": false}]
    ["shake_target", {"sec": 0.3, "power": 4, "dir": "x"}]
    ["flash_screen", {"color": "#ff0000a0", "sec": 0.2, "fade": "out"}]
    ["flash_target", {"color": "#ffffff", "sec": 0.25}]

`"wait": false` (or wait frames 0) lets the next step run at the same time, e.g. a shake while the damage pops out.

A multi-hit domino plays the effect, shake and flash steps that follow its slash or cast again at every hit (not those
`"on": "user"`). `"each_hit": false` (or `true`) on a step changes that: the studio's **Repeat each hit** box.

## Examples

A big attack with an explosion on the target, the damage in the middle of it:

    "anim": [["move_to_enemy", 24], "slash", ["fx", "explosion", {"scale": 1.5, "wait": 10, "tint": "#ffb060"}], "damage_enemy", "return_to_base"]

A skill with an effect on the user:

    "anim": ["cast", ["fx", "heal", {"on": "user", "at": "feet"}], "effects"]

Hit the target back while the explosion plays, three small shoves, then let it settle:

    "anim": [["move_to_enemy", 24], "slash", ["fx", "explosion", {"wait": 10}], ["push", 12, {"times": 3, "wait": false}], "damage_enemy", "target_to_base"]

Knock the target into the air and let it drop (`lift` 0 is the ground):

    "anim": ["slash", ["lift", 50, {"speed": 300}], "damage_enemy", ["lift", 0, {"speed": 150}]]

The moves (`push`, `lift`, `move`, `target_to_base`) are in `scripts/anim/actions.gd`.

The `quick` sequence (animation speed Fast) is separate: add the `fx` there too if you want it at that speed. Animation speed Instant
plays nothing.
