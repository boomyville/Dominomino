# The simulator (title screen: "Simulator (dev)")

The computer plays a **gauntlet** (10 nodes you choose: battle / shop / event) again and again, then ranks the dominoes.

## How to use it
1. Tabs **Gauntlet** (the 10 nodes, when to stop) and **Player** (strategy, deck choices, thinking, starting stack, threads, autosave).
   The settings are remembered in `user://sim_settings.cfg`.
2. **Start simulation** (bottom bar). The bar counts cycles and cycles per minute. **Stop and save** ends it.
3. A finished run is saved with a time stamp: `user://sim/sim_dominoes_<date>_<time>.csv` (the table) and
   `user://sim/sim_battles_<date>_<time>.csv` (one line per battle, for Python / R).
4. **Report** tab, three sources: **Last run**, **Open CSV...** (a list of saved files, or Browse), **Aggregate all CSVs**
   (effects are added like a meta-analysis: each file weighted by 1 / se^2, counts added, rates re-made from the counts).
5. Every table except the aggregate has columns that compare it with the newest OTHER saved file (`Win/last`, `Adj/last`) and with
   all the OTHER saved files added up (`Win/all`, `Adj/all`): this table minus that one, so you see if a batch is off the norm.
6. Click a column title to sort. Point at a domino name for its card (the same card as the library).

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
| `sim_files.gd` | save (dated), list, read, aggregate and compare the CSV tables |
| `sim_key.gd`, `sim_tree.gd` | domino key = kind + level; the table with card tooltips |
| `sim_window.gd` | the screen |

## Why "random 20 dominoes" is the default starting stack
The usual starting stack is the same 20 dominoes every run, so no run has them and another does not: nothing to compare. A random
stack gives every domino a fair turn. With `explore`, the deck is made by chance, so a difference in results is the domino.

## Methods
Per battle: win, loss (HP lost / max HP, 1 if lost), score = win ? 1 - loss : 0. Effects are in points of 100.
Stratified difference by battle number (Mantel-Haenszel weights), ridge regression on copies of each domino (the ranking), Kish design
effect for battles that share a run, Benjamini-Hochberg false discovery rate, Wilson intervals for rates. A GOOD / BAD verdict needs
q < 0.10 and both estimators to agree.

## Toward a learned player
`sim_battles.csv` is a table of (deck, battle number, enemy) -> outcome. `SimPolicy.scores` (title -> value) is where a learned
value function plugs in; `greedy` already uses the regression betas. `SimBot` could replace `Search.score` with a learned model.
