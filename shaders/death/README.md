# Death shaders

When the enemy is defeated one of these plays over its sprite (`scripts/anim/death_fx.gd` explains how). Which enemy dies how is
`DEATH` in `scripts/foe.gd`:

    const DEATH := {"Gruff Hare": "fade", "Bone Rabbit": "dust", "Iron Hare": "burn", ...}

| type | what it does |
| --- | --- |
| `fade` | fades out |
| `red_wipe` | flashes pure red, then fades away from the feet up to the head |
| `dust` | turns one solid color, then is blown away like a plume of dust (away from the player) |
| `burn` | burns away in a noisy pattern with a glowing edge |
| `implode` | flashes white, squashes into a line and the line shrinks to nothing |
| `pixelate` | breaks into bigger and bigger blocks that vanish one by one |
| `glitch` | slices slide sideways, the colors split and the slices flicker out |
| `soul` | turns pale and ghostly and floats up |

## Watch one

Put `DeathFx.preview = "dust"` (any type) at the end of `_ready` in `scripts/main.gd`, start a battle and press the debug End battle
button. Every enemy then dies that way. Take the line out again when you are done.

## Make or change one

Each type is a plain canvas_item shader. Open it in the editor and change it, or copy one, give it the name of the new type and add
the name and how many seconds it takes to `TYPES` in `death_fx.gd`. The game sets these uniforms (a shader may leave out any it does
not need, but `progress` is the one that matters):

- `progress`: 0 to 1 through the death.
- `body`: where the sprite is in the texture, as `vec4(left, top, right, bottom)` uv. The texture has empty room around the sprite so
  things can fly out of it; `body` is how a shader finds the sprite itself (the feet are `body.w`).
- `wind`: a direction (away from the player, a little up) for dust and smoke.

Write `COLOR` completely (`COLOR = vec4(rgb, alpha)`): the shader reads the sprite with `texture(TEXTURE, UV)`.
