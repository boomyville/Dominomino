# Notes for AI agents (and anyone new) working on Dominomino

Godot 4.7.2 project, GDScript only, no addons in git (the optional Switch exporter is downloaded into addons/).

## Running the game's tests (headless)

```bash
GODOT=$(tools/setup_godot.sh)     # downloads Godot 4.7.2 from github.com into ~/godot the first time, imports the project
GODOT=$GODOT tests/run_all.sh     # one line per test file; about 2 minutes on one core
$GODOT --headless --path . -s tests/test_ui.gd     # a single test file; prints FAIL lines and "CHECKS: n  FAILURES: m"
```

Things that bite:

- **Import first.** A fresh clone has no `.godot/` folder. Without an import pass every picture and font fails to load,
  and dozens of tests fail with `Failed loading resource` / `Nonexistent function 'setup'` that have nothing to do with
  your change. `tools/setup_godot.sh` does the import (two passes; the first one can still print font errors). If the
  results look absurd, `rm -rf .godot` and run the script again.
- **Disk.** A test that hits a script error can spam `~/.local/share/godot/app_userdata/Dominomino/logs/godot.log`
  by gigabytes (it filled a 250 GB sandbox once; after that every `fwrite` fails and everything looks broken).
  Run tests inside `(ulimit -f 100000; ...)` and delete that log folder between runs.
- **One core, no display.** Tests are quick (1 to 4 s each) once imported; running them in parallel does not help.
  Never run the game itself; only `--headless -s tests/...`.
- To check that a failure is yours, run the same test on a worktree of upstream (`git worktree add ../base <commit>`,
  copy `.godot/` into it) and compare the `FAIL` lines.

## Conventions

- Code changes are handed over as git patch files: one full patch on clean upstream master and one incremental patch on
  top of the previous one (`git format-patch -1 --stdout`). Re-pull and rebase before each patch: master moves fast.
- The UI talks to the game through `ui.toast(text, kind)` (kinds: `info`, `warn`, `alert`); `null_ui.gd` and
  `solver/silent_ui.gd` must accept the same calls, and tests read `ui.log`.
- Short messages are toasts (`scripts/toast_stack.gd`); the hint line (bottom left) is the permanent "what to do next",
  and says what a tile or marked domino under the pointer does while one is hovered / clicked (`hud.set_tile_info`).
