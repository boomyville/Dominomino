# Character sprites

Drop animated poses here. Every pose is ONE png: a horizontal strip of equally sized frames.

```
images/sprites/player/<pose>.png
images/sprites/enemy/<pose>.png
```

| pose     | player | enemy    | plays when |
|----------|--------|----------|------------|
| `idle`   | yes    | yes      | standing around (loops). Until it exists the still `images/player.png` / `enemy.png` is used |
| `slash`  | yes    | **required** | a `slash` step: the attack swing |
| `damage` | yes    | **required** | the character is hit, once per hit (a triple hit plays it three times) |
| `lunge`  | yes    | optional | while it runs at the other character (`move_to_enemy`) |
| `summon` | yes    | optional | a `summon` step (dominoes that make dominoes, enemy Garbage) |
| `cast`   | yes    | optional | a `cast` step (shield, heal, draw, buffs, ...) |
| `jump`   | yes    | optional | while it rises in a `jump` step |

* One frame is the size of the still image (`images/player.png`, `enemy.png`, both 100x100 now), so a 6 frame slash is
  600x100. To use another size set `frame` for that side in `scripts/anim/sprite_defs.gd`.
* How fast a strip plays (`fps`) and whether it loops is in `POSE` in `scripts/anim/sprite_defs.gd`. A pose that does not
  loop stops on its last frame, and a `["hold", 30]` step holds that frame for 30 frames (1/60 s each).
* **No file is not an error.** The player's poses, and the enemy's slash and damage, are acted out from the still image
  (lean, flash, ring) so the game works with no art at all. The enemy's optional poses are simply skipped until you draw them.
* The sequences (what happens in what order for each domino) are in `scripts/anim/actions.gd` and the `"anim"` / `"quick"`
  keys of a row in `scripts/dominoes.gd`.
