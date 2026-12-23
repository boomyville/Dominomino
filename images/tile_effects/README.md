# Effect tile art

Name a file after the kind of tile: `heal`, `fury`, `impair`, `hurt`, `draw`, `discard`.

- `<kind>.png`: square frames side by side in one row (4 frames of 32 x 32 = a 128 x 32 picture). Plays at 8 frames per second.
- `<kind>.tres`: or a Godot SpriteFrames resource, for your own speed. The first animation is played. It wins over the PNG.

The bottom middle of a frame sits just below the middle of the tile. A tile is 32 x 16 board pixels.
A kind with no file shows rising dots in its colour.
