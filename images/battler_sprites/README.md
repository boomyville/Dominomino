# Character sprites

The characters are AnimatedSprite2D scenes that you edit in the Godot editor, like any other animated sprite:

```
scenes/sprites/player_sprite.tscn      uses scenes/sprites/player_frames.tres  (the sheet: images/battler_sprites/player_sheet.png)
scenes/sprites/enemy_sprite.tscn       empty: add a SpriteFrames when you have the enemy's sheet
```

**Add or change a pose**
1. Put the sprite sheet in `images/battler_sprites/` (the player's must be `images/battler_sprites/player_sheet.png`, or change the path inside
   `player_frames.tres`).
2. Open the scene, select the `AnimatedSprite2D` node and open the **SpriteFrames** panel at the bottom.
3. Make one **animation per pose** and name it after the pose: `idle slash lunge summon cast jump damage` (`stab defend evade fall rise` are
   there too). Any name works as a step in an action sequence.
4. Cut the frames with **Add Frames from Sprite Sheet** (the grid button), then set the animation's **FPS** and **Loop**.
   A pose that does not loop stops on its last frame, and a `["hold", 30]` step holds that frame for 30 frames (1/60 s each).
5. In the Inspector set **Offset** so the character's **feet are on the node's origin** (the point the character stands on) and
   tick **Flip H** if the sheet faces the wrong way. Optional: **Metadata > height** (a float) is how far the head is above the
   feet, where the HP tag sits; without it the top of the idle frame is used.

The player's `player_frames.tres` is your Godot 3 `SwordmasterSprites.tres` converted to Godot 4: damage, defend, evade, fall,
idle, jump, rise, slash, stab, and `spell` renamed `cast`. `summon` is a copy of `cast` for now and there is no `lunge` yet: make them
in the editor. `slash`, `stab` and `cast` end with a frame from another row because that is how the old file had them (delete the
last frame in the panel if it looks wrong). Offset is `(0, 4)` and height `52`, a guess from the 160x160 cells: if the character floats or
sinks, change the Offset's y.

**Where the character stands.** A character stands on its base, the dark footprint on the board (`Game.CH` in `scripts/game.gd`, 2x2 tiles). When a domino
says `move_to_enemy` it runs in a straight line from its own base to the other character's base. `shift` in `scripts/anim/sprite_defs.gd` moves the drawn
character (board pixels, a tile is 32 x 16, the board is drawn at 2x; + is right / down) so the art lines up with the base: player (0, -32), enemy (0, 32). The HP tags follow a shift, the run does not.
The Offset in the scene is for fine tuning one sprite.

**One scene per enemy.** An enemy named "Gruff Hare" uses `scenes/sprites/enemies/gruff_hare.tscn` if it exists (an AnimatedSprite2D
scene made like the player's), else the shared `enemy_sprite.tscn`. Names: Gruff Hare, Bone Rabbit, Iron Hare, Void Rabbit, Warlord Hare, then
`hare_lord_6`, `hare_lord_7` ... Each can have different animations: a missing optional pose (`lunge summon cast jump`) is skipped for that enemy.

**No animation for a pose is not an error.** It is acted out from the idle frame (a small lunge, a flash, a ring, no tilt), and
with no scene frames at all the old still pictures `images/battler_sprites/player_still.png` / `enemy_still.png` are used. The enemy's optional poses
(`lunge summon cast jump`) are skipped when it has no animation for them.

Which poses play for which domino is in `scripts/anim/actions.gd` and the `"anim"` / `"quick"` keys of a row in `scripts/dominoes.gd`.
