# The simulator (title screen: "Simulator (dev)")

The computer plays a **gauntlet** (10 nodes you choose: battle / shop / event) again and again, then ranks the dominoes.

## How to use it
1. Tabs **Gauntlet** (the 10 nodes, when to stop) and **Player** (strategy, deck choices, thinking, extra random dominoes, threads, autosave).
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
  longer fits, `result.broken` is true.
- Why a record and not just the seed: the seed gives the world, the decisions give the run.

## Watching a run
**Report tab > Watch best run** (or **Watch saved...**) plays a run again on the real battle screen: **Pause**, **Next** (one step),
speed, **Exit replay**. Rewards, shops and events are told in a line at the top. Your own saved game is not touched.
Your own runs are watched the same way (**Watch saved...**, files `player_...json`).

## Your runs are recorded
Every run started with **New game** is written to `user://sim/runs/player_<date>_seed<seed>.json` at the start of each turn and at the
end (the newest 30 are kept): every domino and place, choices, map, shop, events, rewind, restart, gear and debug buttons
(`scripts/replay/recorder.gd`). **Load game** carries the record on; the load itself is recorded, because loading does not restore
everything exactly. A game saved before this cannot be replayed.

## You against the AI
**Gauntlet tab > Play it yourself against the AI**: you play this gauntlet (seed, extra dominoes and intro as set; the Player tab's
effort, look ahead and strategy are the AI). After each turn a window shows:
- **this turn**: your moves, and what the AI would have played from exactly your start of turn, with the same luck;
- **since the battle started**: you, against the AI playing the whole battle alone.
Score: damage - 1.5 x HP lost - 30 x life lost + 1.5 x heal + 0.2 x shield left + set up (Fury, Power, Boost, Echo, Enhance,
Vulnerable), +50 for winning, -100 for dying. It is a rule of thumb: card draw and energy kept for later are not counted.
The **menu** button leaves. Your saved game is not touched; the run is saved as `versus_...json` and can be watched.

## Crashes and resuming
Every finished run is written at once to `user://sim/journal/<date>.simj` (the newest 3 are kept). After a crash, or **Stop and
save**, **Resume** (bottom bar) counts those runs again and carries on with the same settings. Runs that were still being played are
lost. A resumed simulation replaces the report it saved before, so nothing is counted twice. Not possible after the domino data changed.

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

## Which dominoes are too strong? (Add one tab)
The gauntlet is played on **Runs each** seeds as it is, then on the same seeds with the domino added to the starting stack, one domino
after the other (`sim_addone.gd`). All rarities, one rarity, or the names you type.
- **Change**: battle score of a run with it minus without it. **+-**: 95% range. **vs rarity**: change minus the typical (median)
  change of the tested dominoes of that rarity (needs 4 of them, else all tested, else zero). Judge by this: one more domino thins the deck.
- **OP** / **WEAK**: q below 0.10 (chance of luck, corrected for testing many at once). **strong?** / **weak?**: a hint only.
- **AI rarely plays it**: played less than 25% of the times drawn. The result then says more about the AI than the domino.
- The gauntlet should be hard enough: the summary warns when, without the domino, more than 80% of runs clear it or more than 90% of battles are won.
- Saved after every domino (`user://sim/sim_addone_<date>_<time>.csv`); **Resume** carries on after a stop or a crash.

Report columns **DS/E** and **xRarity**: damage + shield per energy of the plays, and that against the typical domino of the rarity.
Poison, buffs, draws and heals are not in it.

## One domino, while you make it (the domino creator's "Sim" button)
The add-one test on one short fixed gauntlet (`scripts/domino_bench.gd`): 3 battles, 3 copies of the domino, 20 / 60 / 200 seeds.
The domino need not be saved. The baseline (without it) is played once and kept until the domino data or the enemies change
(tick **New baseline** after changing code). Results are kept in `user://sim/creator_bench.json`, so two versions of a domino are
compared seed by seed. 20 runs only show big differences; use 60 or 200 before deciding anything close.

## Training the AI
**Player tab > Train AI** (or `godot --headless --path . -s tools/train_bot.gd -- hours=8`). The AI tunes the numbers it judges a
turn by (`Search.WEIGHTS`: HP, enemy block, Garbage, set-up statuses, cards kept ...) by playing: cross-entropy method, a simple
kind of reinforcement learning (`sim_train.gd`). Separate processes play, so a crash only restarts one of them.
- Situation numbers change what the others are worth: `low_hp` (HP counts more when low), `brink` (ending below a third of max
  HP), `fade` and `fade_block` (set-up and enemy block count less against a nearly dead enemy).
- It uses the gauntlet, extra dominoes, intro and thinking effort of the simulator. Changing those starts the learning again
  (the old numbers are copied to `weights_previous.json`). After a change to the game it keeps what it learned and checks again.
- It can be stopped at any time and carries on later. It does not stop when the game is closed: it ends after its hours.
- Checks are played on seeds it did not train on, next to the "adaptive" strategy. The best one is saved to `user://sim/weights.json`.
- **Strategy: trained** also works before any training: it then uses the starting numbers, which already count set-up and kept
  cards (on 80 seeds it cleared 97.5% against 91% for adaptive before this change).
- Use it with **Strategy: trained** and look ahead 1 turn (also in Add one, Removal and You against the AI).
- It learns how to judge a turn, not new tricks: it still only looks as far as the turn it plays.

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

## Starting stack
Two of each starter domino, plus **Extra random dominoes** (0 to 48, default 10) picked from the common, uncommon and rare ones the
character can be offered. The three starting rewards are always taken on top (when the intro is on), and a boon can change the
count. With 0 extra, only rewards and shops add other dominoes, so they get few battles each.

## Methods
Per battle: win, loss (HP lost / max HP, 1 if lost), score = win ? 1 - loss : 0. Effects are in points of 100.
Stratified difference by battle number (Mantel-Haenszel weights), ridge regression on copies of each domino (the ranking), Kish design
effect for battles that share a run, Benjamini-Hochberg false discovery rate, Wilson intervals for rates. A GOOD / BAD verdict needs
q < 0.10 and both estimators to agree.

## Toward a learned player
`sim_battles.csv` is a table of (deck, battle number, enemy) -> outcome. `SimPolicy.scores` (title -> value) is where a learned
value function plugs in; `greedy` already uses the regression betas. `SimBot` could replace `Search.score` with a learned model.

## You against the AI: three comparisons (`replay/versus.gd`)
After each of your turns the window shows:
- **this turn**: the AI plays your turn from exactly your start of turn.
- **since the battle started**: the AI plays the battle alone from the first turn, but from YOUR HP and lives at the start of that battle.
- **the entire run** (`replay/ai_run.gd`): the AI plays the whole gauntlet on its own in the background, with its own deck, its own HP carried from
  battle to battle and its own lives. The window shows where it was at the same battle and turn: HP, lives, enemy HP, gems, deck size,
  battles won, turns played. Its deck choices use the "explore" policy (random) unless the cfg of `versus_requested` has a `policy`.
