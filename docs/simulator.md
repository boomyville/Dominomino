# The simulator (title screen: "Simulator (dev)")

The computer plays a **gauntlet** (10 nodes you choose: battle / shop / event) again and again, then ranks the dominoes.

## How to use it
1. Tabs **Gauntlet** (the 10 nodes, when to stop) and **Player** (strategy, deck choices, thinking, starting stack and its size, threads, autosave).
   The settings are remembered in `user://sim_settings.cfg`.
2. **Start simulation** (bottom bar). The bar counts cycles and cycles per minute. **Stop and save** ends it.
3. A finished run is saved with a time stamp: `user://sim/sim_dominoes_<date>_<time>.csv` (the table) and
   `user://sim/sim_battles_<date>_<time>.csv` (one line per battle, for Python / R).
4. **Report** tab, three sources: **Last run**, **Open CSV...** (a list of saved files, or Browse), **Aggregate all CSVs**
   (effects are added like a meta-analysis: each file weighted by 1 / se^2, counts added, rates re-made from the counts).
5. Every table except the aggregate has columns that compare it with the newest OTHER saved file (`Win/last`, `Adj/last`) and with
   all the OTHER saved files added up (`Win/all`, `Adj/all`): this table minus that one, so you see if a batch is off the norm.
6. **Columns** (report tab): the name plus at most 6 columns. Default: Battles, Win%, Score, Adj., q, Verdict. A seventh drops the one chosen
   first; the choice is remembered. **Open CSV... > Delete** removes a saved table and its battles file (asks first).
7. Click a column title to sort. Point at a domino name for its card (the same card as the library).

## One seed, many cycles, and saved runs
- **Gauntlet tab > Seed**: "One fixed seed" plays the SAME world (enemies, shops, rewards on offer, starting stack) in every cycle; only the
  player's own decisions differ (`bot_seed`). A number is used as it is, any other text is turned into a number (same as the title screen).
- The **best run** of a simulation (a cleared gauntlet first, then nodes cleared, then battle score) is kept. With a fixed seed it is saved
  when the simulation ends; **Save best run** (Report tab) does it any time: `user://sim/runs/run_seed<seed>_<date>_<time>.json`.
- A saved run is the seed, the settings and EVERY decision in order (`sim_log.gd`: choices, events, shop buys, each domino played with its
  place, end turn). `SimRun.replay(SimFiles.load_run(path))` plays it again exactly (tested). If the game changed so much that the record no
  longer fits, `result.broken` is true. The replay viewer (next domino, pause, auto-play, play the seed yourself) builds on this file.
- Why a record and not just the seed: the seed gives the world, the decisions give the run.

## Look ahead
**Player tab > Look ahead**: 1 turn (the default), 3 or 5. 3 and 5 use the hint's solver, so dominoes that pay off later (buffs,
Poison) count. Much slower. It does not see the real draw pile.

## Removal test
Tick **then take out one domino at a time** on the Gauntlet tab. The run is played (explore deck choices, the cycle limit or 20
runs), then for each domino the runs that had it are played again without it, with the same seed and bot seed.
- **New seeds** (the one to use for balance): every domino seen. The table is the average change and its 95% range. When the range
  includes 0, you cannot tell. With many dominoes a few will look real by chance.
- **Fixed seed**: the dominoes of the best run, for that one world only.
- "Removed" = the player never has it in a battle. Nothing replaces it, so the deck is thinner; offers and shops are unchanged.
- Saved after every domino as `user://sim/sim_removal_<date>_<time>.csv`.

## Score, versions
- A battle's score is 0 if lost, else 1 - (HP lost - HP healed) / max HP, so up to 2.
- "Aggregate all CSVs" adds only files of this version of the domino data with the same settings. A change to the CODE of an
  effect is not noticed (raise `RULES` in sim_stats.gd).

## Draw columns
`GIH%` = win rate of battles in which the domino was drawn; `IWD` = GIH% minus the win rate of battles that had it in the deck but never drew it
(the "improvement when drawn" of 17Lands / untapped.gg). Long battles draw more dominoes, so IWD leans a little on them.

## Levels
Every upgrade level of a domino is its own row (`Slash`, `Slash+`, `Slash++`, `Slash-` is downgraded). Key in code: `Slash|2` (`sim_key.gd`).

## Files (`scripts/sim/`)
| file | job |
|---|---|
| `sim_run.gd` | a real `Game` that walks the gauntlet instead of the map and records every battle |
| `sim_bot.gd` | plays battles: beam search in a private copy with no foresight (`solver/`), then plays it for real. Strategies: adaptive, balanced, aggressive, conservative, tempo |
| `sim_policy.gd` | deck choices: `explore` (by chance, fair for measuring), `greedy` (best so far, checks a ranking), shop and event rules |
| `sim_ui.gd` | headless UI that answers every question for the bot, keeps no logs |
| `sim_stats.gd` | the statistics (see the header of the file) |
| `sim_runner.gd` | runs cycles in the background, on threads (up to 8) or in time slices; every cycle uses a NEW `SimRun` |
| `sim_removal.gd` | the removal test: one runner per domino left out |
| `sim_files.gd` | save (dated), list, read, aggregate and compare the CSV tables |
| `sim_key.gd`, `sim_tree.gd` | domino key = kind + level; the table with card tooltips |
| `sim_window.gd` | the screen |

## Why a random stack is the default
**Starting dominoes** sets the size (6 to 60, default 20). Compare reports of one size only: "Aggregate all CSVs" adds every file.

The usual starting stack is the same dominoes every run, so no run has them and another does not: nothing to compare. A random
stack gives every domino a fair turn. With `explore`, the deck is made by chance, so a difference in results is the domino.

## Methods
Per battle: win, loss (HP lost / max HP, 1 if lost), score = win ? 1 - loss : 0. Effects are in points of 100.
Stratified difference by battle number (Mantel-Haenszel weights), ridge regression on copies of each domino (the ranking), Kish design
effect for battles that share a run, Benjamini-Hochberg false discovery rate, Wilson intervals for rates. A GOOD / BAD verdict needs
q < 0.10 and both estimators to agree.

## Toward a learned player
`sim_battles.csv` is a table of (deck, battle number, enemy) -> outcome. `SimPolicy.scores` (title -> value) is where a learned
value function plugs in; `greedy` already uses the regression betas. `SimBot` could replace `Search.score` with a learned model.
