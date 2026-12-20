# The simulator (title screen: "Simulator (dev)")

The computer plays a **gauntlet** (10 nodes you choose: battle / shop / event) again and again, then ranks the dominoes.

## How to use it
1. Pick the 10 nodes (or a preset), the strategy, how it chooses dominoes, how hard it thinks, the starting stack.
2. **Start**. The window counts cycles. **Stop and show the report** ends it; **Report so far** looks without stopping.
3. Click a column title to sort. **Export CSV** writes `user://sim_dominoes.csv` and `user://sim_battles.csv` (one line per battle, for Python / R).

## Files (`scripts/sim/`)
| file | job |
|---|---|
| `sim_run.gd` | a real `Game` that walks the gauntlet instead of the map and records every battle |
| `sim_bot.gd` | plays battles: beam search in a private copy with no foresight (`solver/`), then plays it for real. Strategies: adaptive, balanced, aggressive, conservative, tempo |
| `sim_policy.gd` | deck choices: `explore` (by chance, fair for measuring), `greedy` (best so far, checks a ranking), shop and event rules |
| `sim_ui.gd` | headless UI that answers every question for the bot, keeps no logs |
| `sim_stats.gd` | the statistics (see the header of the file) |
| `sim_runner.gd` | runs cycles in the background (time slices; threads are experimental) |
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
