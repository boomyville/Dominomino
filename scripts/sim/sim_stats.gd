extends RefCounted
## What a simulation found out. add_run() takes the result of one gauntlet (sim_run.gd play_gauntlet) and adds it to running
## sums; report() turns the sums into the tables of the simulator window.
##
## THE QUESTION: what does having a domino in the deck change about how a battle goes?
## Every battle is one observation: the deck it started with (copies of each domino), the number of the battle (a later battle is
## harder) and how it went: win (1/0), loss (the part of max HP lost, 1 if it was lost) and score = win ? 1 - loss : 0, in 0..1.
## "Effect" below is a change of the average score of a battle, in points of 100 (+3.0: the average battle score is 3 points
## higher with the domino than without). A change of win rate is in percentage points.
##
## THE METHODS (each one answers a different weakness of the one before):
##   1. Descriptive: how often a domino was offered, taken, bought, drawn, played, what its plays did. "Pick lift" is taken /
##      taken-if-all-offered-were-equal: above 1 means the policy prefers it. With the "explore" policy it should be 1: that is the
##      check that the experiment is fair.
##   2. Stratified difference (Mantel-Haenszel style): battles with the domino against battles without it, compared WITHIN the same
##      battle number, then averaged with weights n1*n0/(n1+n0) (the weights that give the smallest variance). A confidence interval
##      comes from the variances of the strata. This removes the biggest confounder (later battles are harder and have bigger decks)
##      but not the other dominoes.
##   3. Ridge regression: score = battle-number effect + sum over dominoes of beta x copies (at most 3 counted). The betas are the
##      effect of one more copy WITH ALL OTHER DOMINOES HELD EQUAL, so a domino that only looks good because it often sits next to a
##      strong one is not credited for it. The ridge penalty is the same as saying "most dominoes do very little" (a prior of
##      about +-4 points): it pulls the betas of rarely seen dominoes towards 0, so a lucky streak cannot put a domino at the top.
##      It is the main ranking.
##   4. The standard errors are made larger by the design effect (Kish): battles of one run share a deck and its luck, so they are
##      not independent. deff = 1 + (mean battles per run - 1) x ICC, ICC measured from the data.
##   5. Many dominoes are tested at once, so some will look good by luck: p-values are corrected with Benjamini-Hochberg (false
##      discovery rate, q). A verdict of GOOD / BAD needs q < 0.10 and the two estimators (2 and 3) pointing the same way.
## Rates (clear rate, win rate) have Wilson 95% intervals.

const Dominoes = preload("res://scripts/dominoes.gd")
const SimKey = preload("res://scripts/sim/sim_key.gd")

## Every level of a kind is its own domino ("Slash|1", "Slash|2" ...: sim_key.gd), found as they turn up in decks, offers and shops.
const MAX_KINDS := 640
const RULES := 4                # raise it when the way a battle is scored or played changes, so old files are not added to new ones
const REG_MIN := 15             # battles with a domino before the regression takes it in (a column with almost no data is noise)
const MAX_STRATA := 15          # battle numbers 1 .. 15 (a later battle counts as 15)
const MAX_COPIES := 3           # copies of one domino that the regression counts
const PRIOR_SD := 0.04          # the ridge prior: a domino typically moves the score by about this much
const MIN_EXPOSURE := 30        # battles with a domino before a verdict is given
const FDR := 0.10
const MAX_ROWS := 100000        # raw battles kept for the CSV export

var version := data_version()   # which game these numbers are about
var settings := ""              # how it was played (sim_runner.gd)

# ---- the dominoes that are measured ----
var names: Array = []           # k -> key (kind and level, sim_key.gd)
var kind_of := {}               # key -> k
var rarity: Array = []          # k -> "c" / "u" / "r" / "l"
var eligible := {}              # the titles that are measured -> rarity
var K := 0                      # kinds registered so far

# ---- sums ----
var runs := 0
var cleared := 0
var nodes_cleared_sum := 0
var battles := 0
var by_strategy := {}           # name -> {runs, cleared, nodes, battles, wins, score, loss}
var by_policy := {}
var tot: Array = []             # [stratum] -> bucket
var with_: Array = []           # [k][stratum] -> bucket (battles in which the deck had domino k)
# bucket: [n, wins, loss, loss^2, score, score^2]
var exposure: PackedFloat64Array  # battles with the domino
var dr_n: PackedFloat64Array     # battles with the domino in which it was drawn at least once
var dr_win: PackedFloat64Array   # ... and how many of those were won
var dr_score: PackedFloat64Array
var offered: PackedFloat64Array
var picked: PackedFloat64Array
var expected: PackedFloat64Array
var shop_offered: PackedFloat64Array
var shop_afforded: PackedFloat64Array
var shop_bought: PackedFloat64Array
var drawn: PackedFloat64Array
var played: PackedFloat64Array
var dealt_by: PackedFloat64Array
var shield_by: PackedFloat64Array
var cost_by: PackedFloat64Array
# the regression: X'X, X'y for three outcomes, y'y
var P := 0                      # MAX_STRATA stratum columns, then MAX_KINDS domino columns
var xtx: PackedFloat64Array
var xty_score: PackedFloat64Array
var xty_win: PackedFloat64Array
var yty_score := 0.0
var yty_win := 0.0
var sum_score := 0.0
# the clustering of battles in runs (for the design effect)
var cl_runs := 0
var cl_sumsq_over_n := 0.0      # sum over runs of (sum of scores)^2 / battles
var cl_n2 := 0.0                # sum over runs of battles^2
var rows: Array = []            # raw battles for export: [run, strategy, policy, n, foe, won, hp_lost, turns, score, deck]


func _init() -> void:
	for row in Dominoes.TY:
		# "draft": the domino the creator's Sim button is testing (retired so it is not offered, but it is measured)
		if row.get("draft", false) or (row.r in ["c", "u", "r", "l"] and not row.get("ret", false)):
			eligible[row.n] = row.r
	P = MAX_STRATA + MAX_KINDS
	for s in MAX_STRATA + 1:
		tot.append(_bucket())
	for name in ["exposure", "dr_n", "dr_win", "dr_score", "offered", "picked", "expected", "shop_offered", "shop_afforded", "shop_bought", "drawn", "played", "dealt_by", "shield_by", "cost_by"]:
		var a := PackedFloat64Array()
		a.resize(MAX_KINDS)
		set(name, a)
	xtx = PackedFloat64Array()
	xtx.resize(P * P)
	xty_score = PackedFloat64Array()
	xty_score.resize(P)
	xty_win = PackedFloat64Array()
	xty_win.resize(P)
	for row in Dominoes.TY:                 # every domino of the catalogue at level 1 is in the table from the start
		if eligible.has(row.n):
			_kind("%s|1" % row.n)


## The number of a domino key, registering it when it is new. -1: not a domino that is measured (a weapon's domino, a token ...).
func _kind(key: String) -> int:
	if kind_of.has(key):
		return kind_of[key]
	var t := SimKey.title(key)
	if not eligible.has(t) or K >= MAX_KINDS:
		return -1
	kind_of[key] = K
	names.append(key)
	rarity.append(eligible[t])
	var per := []
	for s in MAX_STRATA + 1:
		per.append(_bucket())
	with_.append(per)
	K += 1
	return K - 1


const MIN_PLAYS := 10.0


static func _bucket() -> PackedFloat64Array:
	var b := PackedFloat64Array()
	b.resize(6)
	return b


## A short code of the domino data and the simulator's rules. A balance change to a domino changes it; a change of the code of an
## effect does not.
static func data_version() -> String:
	return "%08x" % hash("%d|%s" % [RULES, str(Dominoes.TY)])


# ---- adding what a run found -------------------------------------------------------------------------------------------

func add_run(res: Dictionary) -> void:
	runs += 1
	if res.cleared:
		cleared += 1
	nodes_cleared_sum += int(res.nodes_cleared)
	var run_n := 0
	var run_sum := 0.0
	for b in res.battles:
		_add_battle(b, res)
		run_n += 1
		run_sum += float(b.score)
	if run_n > 0:
		cl_runs += 1
		cl_sumsq_over_n += run_sum * run_sum / run_n
		cl_n2 += float(run_n) * run_n
	for key in ["strategy", "policy"]:
		var table: Dictionary = by_strategy if key == "strategy" else by_policy
		var name := str(res[key])
		if not table.has(name):
			table[name] = {"runs": 0, "cleared": 0, "nodes": 0, "battles": 0, "wins": 0, "score": 0.0, "loss": 0.0}
		var e: Dictionary = table[name]
		e.runs += 1
		e.cleared += 1 if res.cleared else 0
		e.nodes += int(res.nodes_cleared)
		for b in res.battles:
			e.battles += 1
			e.wins += 1 if b.won else 0
			e.score += float(b.score)
			e.loss += float(b.loss)
	for o in res.offers:
		var n: int = o.shown.size()
		if n == 0:
			continue
		var share: float = float(o.taken.size()) / n
		for t in o.shown:
			var k := _kind(t)
			if k >= 0:
				offered[k] += 1.0
				expected[k] += share
		for t in o.taken:
			var kt := _kind(t)
			if kt >= 0:
				picked[kt] += 1.0
	for sh in res.shops:
		for it in sh.offered:
			var k2 := _kind(it.title)
			if k2 >= 0:
				shop_offered[k2] += 1.0
				if it.afforded:
					shop_afforded[k2] += 1.0
		for t in sh.bought:
			var kb := _kind(t)
			if kb >= 0:
				shop_bought[kb] += 1.0


func _add_battle(b: Dictionary, res: Dictionary) -> void:
	battles += 1
	var s := clampi(int(b.n), 1, MAX_STRATA)
	var win := 1.0 if b.won else 0.0
	var loss := float(b.loss)
	var score := float(b.score)
	_put(tot[s], win, loss, score)
	var active := [s - 1]                     # the columns of this battle: its stratum ...
	var vals := [1.0]
	for title in b.deck:
		var k := _kind(title)
		if k < 0:
			continue
		exposure[k] += 1.0
		if int(b.drawn.get(title, 0)) > 0:
			dr_n[k] += 1.0
			dr_win[k] += win
			dr_score[k] += score
		_put(with_[k][s], win, loss, score)
		active.append(MAX_STRATA + k)         # ... and the dominoes it holds
		vals.append(float(mini(int(b.deck[title]), MAX_COPIES)))
	for ai in active.size():
		var a: int = active[ai]
		xty_score[a] += vals[ai] * score
		xty_win[a] += vals[ai] * win
		for bi in active.size():
			xtx[a * P + int(active[bi])] += vals[ai] * vals[bi]
	yty_score += score * score
	yty_win += win * win
	sum_score += score
	for title in b.drawn:
		var kd := _kind(title)
		if kd >= 0:
			drawn[kd] += float(b.drawn[title])
	for title in b.played:
		var k3 := _kind(title)
		if k3 >= 0:
			played[k3] += float(b.played[title])
			dealt_by[k3] += float(b.dealt_by.get(title, 0))
			shield_by[k3] += float(b.shield_by.get(title, 0))
			cost_by[k3] += float(b.cost_by.get(title, 0))
	if rows.size() < MAX_ROWS:
		var parts := []
		for title in b.deck:
			parts.append("%s x%d" % [SimKey.label(title), int(b.deck[title])])
		parts.sort()
		rows.append([runs, str(res.strategy), str(res.policy), int(b.n), str(b.foe), 1 if b.won else 0, int(b.hp_lost), int(b.turns),
				snappedf(score, 0.0001), "; ".join(parts)])


static func _put(bucket: PackedFloat64Array, win: float, loss: float, score: float) -> void:
	bucket[0] += 1.0
	bucket[1] += win
	bucket[2] += loss
	bucket[3] += loss * loss
	bucket[4] += score
	bucket[5] += score * score


# ---- small statistics -------------------------------------------------------------------------------------------------

## The normal distribution function (Abramowitz and Stegun 26.2.17, error under 1e-7).
static func normal_cdf(z: float) -> float:
	var x := absf(z)
	var t := 1.0 / (1.0 + 0.2316419 * x)
	var d := 0.3989422804014327 * exp(-x * x / 2.0)
	var p := d * t * (0.319381530 + t * (-0.356563782 + t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))))
	return 1.0 - p if z >= 0.0 else p


## Two sided p-value of a z score.
static func p_value(z: float) -> float:
	return 2.0 * (1.0 - normal_cdf(absf(z)))


## The Wilson 95% interval of a rate k / n: Vector2(low, high).
static func wilson(k: float, n: float, z: float = 1.96) -> Vector2:
	if n <= 0.0:
		return Vector2(0.0, 1.0)
	var p := k / n
	var den := 1.0 + z * z / n
	var centre := (p + z * z / (2.0 * n)) / den
	var half := z * sqrt(p * (1.0 - p) / n + z * z / (4.0 * n * n)) / den
	return Vector2(maxf(0.0, centre - half), minf(1.0, centre + half))


## Benjamini-Hochberg: the q-value of each p-value (same order as the input).
static func bh_q(p: Array) -> Array:
	var n := p.size()
	var order := range(n)
	order.sort_custom(func(a, b): return p[a] < p[b])
	var q := []
	q.resize(n)
	var running := 1.0
	for r in range(n - 1, -1, -1):
		var i: int = order[r]
		running = minf(running, float(p[i]) * n / (r + 1))
		q[i] = running
	return q


# ---- the report ---------------------------------------------------------------------------------------------------------

## The mean and its variance of one outcome in a bucket group: [n, mean, variance of a single battle]. outcome: "score", "win", "loss".
static func _moments(n: float, b: PackedFloat64Array, outcome: String) -> Array:
	if n <= 0.0:
		return [0.0, 0.0, 0.0]
	var s1: float
	var s2: float
	match outcome:
		"win":
			s1 = b[1]
			s2 = b[1]
		"loss":
			s1 = b[2]
			s2 = b[3]
		_:
			s1 = b[4]
			s2 = b[5]
	var mean := s1 / n
	var v := maxf(0.0, (s2 - n * mean * mean) / maxf(1.0, n - 1.0))
	return [n, mean, v]


## The stratified difference (with - without) of an outcome for domino k: {delta, se, n1}. se is not yet made larger by the design effect.
func stratified(k: int, outcome: String) -> Dictionary:
	var wsum := 0.0
	var dsum := 0.0
	var vsum := 0.0
	var n1_total := 0.0
	for s in range(1, MAX_STRATA + 1):
		var w: PackedFloat64Array = with_[k][s]
		var t: PackedFloat64Array = tot[s]
		var n1 := w[0]
		var n0 := t[0] - w[0]
		n1_total += n1
		if n1 < 2.0 or n0 < 2.0:
			continue
		var without := _bucket()
		for j in 6:
			without[j] = t[j] - w[j]
		var m1 := _moments(n1, w, outcome)
		var m0 := _moments(n0, without, outcome)
		var weight := n1 * n0 / (n1 + n0)
		wsum += weight
		dsum += weight * (float(m1[1]) - float(m0[1]))
		vsum += weight * weight * (float(m1[2]) / n1 + float(m0[2]) / n0)
	if wsum <= 0.0:
		return {"delta": 0.0, "se": INF, "n1": n1_total}
	return {"delta": dsum / wsum, "se": sqrt(vsum) / wsum, "n1": n1_total}


## The intraclass correlation of the battle score inside a run (one way ANOVA estimator) and the design effect of the average run.
func design_effect() -> Dictionary:
	if cl_runs < 5 or battles < 20:
		return {"icc": 0.0, "deff": 1.0}
	var n := float(battles)
	var r := float(cl_runs)
	var grand := sum_score / n
	var ssb := cl_sumsq_over_n - n * grand * grand
	var ssw := (yty_score - cl_sumsq_over_n)
	var msb := ssb / maxf(1.0, r - 1.0)
	var msw := ssw / maxf(1.0, n - r)
	var m0 := (n - cl_n2 / n) / maxf(1.0, r - 1.0)
	var icc := clampf((msb - msw) / maxf(1e-9, msb + (m0 - 1.0) * msw), 0.0, 0.95)
	var mean_len := n / r
	return {"icc": icc, "deff": 1.0 + (mean_len - 1.0) * icc}


## The ridge regression of the battle score (and of the win) on the battle number and the copies of every domino that was seen in
## at least REG_MIN battles. Returns {ok, beta{k: score effect}, beta_win{k}, se{k}, sigma2, lambda} (k: the number of the domino).
func regression(deff: float) -> Dictionary:
	var n := float(battles)
	var cols := []                                  # the columns of X'X that are used: the battle numbers, then the active dominoes
	for s in MAX_STRATA:
		cols.append(s)
	var active := []
	for k in K:
		if exposure[k] >= REG_MIN:
			active.append(k)
			cols.append(MAX_STRATA + k)
	var p := cols.size()
	if battles < p + 10 or active.is_empty():
		return {"ok": false}
	var mean := sum_score / n
	var var_y := maxf(1e-6, yty_score / n - mean * mean)
	var lambda := var_y / (PRIOR_SD * PRIOR_SD)
	var a := PackedFloat64Array()
	a.resize(p * p)
	var bs_rhs := PackedFloat64Array()
	var bw_rhs := PackedFloat64Array()
	bs_rhs.resize(p)
	bw_rhs.resize(p)
	for i in p:
		bs_rhs[i] = xty_score[cols[i]]
		bw_rhs[i] = xty_win[cols[i]]
		for j in p:
			a[i * p + j] = xtx[int(cols[i]) * P + int(cols[j])]
	var plain := a.duplicate()
	for i in p:
		a[i * p + i] += lambda if i >= MAX_STRATA else 1e-6
	var l := _cholesky(a, p)
	if l.is_empty():
		return {"ok": false}
	var linv := _invert_lower(l, p)
	var bs := _solve_with(linv, bs_rhs, p)
	var bw := _solve_with(linv, bw_rhs, p)
	var fit := 0.0                                   # beta' X'X beta
	for i in p:
		var row := 0.0
		for j in p:
			row += plain[i * p + j] * bs[j]
		fit += bs[i] * row
	var rss := maxf(0.0, yty_score - 2.0 * _dot(bs, bs_rhs) + fit)
	var sigma2 := rss / maxf(1.0, n - p)
	var beta := {}
	var beta_w := {}
	var se := {}
	for ai in active.size():
		var c := MAX_STRATA + ai
		var inv_cc := 0.0                              # (A^-1)[c][c] = the squared length of column c of L^-1
		for j in range(c, p):
			var v: float = linv[j * p + c]
			inv_cc += v * v
		var k: int = active[ai]
		beta[k] = bs[c]
		beta_w[k] = bw[c]
		se[k] = sqrt(sigma2 * inv_cc * deff)           # (conservative: ignores that the penalty shrinks the variance too)
	return {"ok": true, "beta": beta, "beta_win": beta_w, "se": se, "sigma2": sigma2, "lambda": lambda}


static func _dot(a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	var t := 0.0
	for i in a.size():
		t += a[i] * b[i]
	return t


## Cholesky factor L (lower, row major) of a symmetric positive definite matrix, or [] if it is not one.
static func _cholesky(a: PackedFloat64Array, p: int) -> PackedFloat64Array:
	var l := PackedFloat64Array()
	l.resize(p * p)
	for i in p:
		for j in range(i + 1):
			var sum := a[i * p + j]
			for k in j:
				sum -= l[i * p + k] * l[j * p + k]
			if i == j:
				if sum <= 1e-12:
					return PackedFloat64Array()
				l[i * p + i] = sqrt(sum)
			else:
				l[i * p + j] = sum / l[j * p + j]
	return l


## The inverse of a lower triangular matrix.
static func _invert_lower(l: PackedFloat64Array, p: int) -> PackedFloat64Array:
	var inv := PackedFloat64Array()
	inv.resize(p * p)
	for c in p:
		inv[c * p + c] = 1.0 / l[c * p + c]
		for r in range(c + 1, p):
			var sum := 0.0
			for k in range(c, r):
				sum += l[r * p + k] * inv[k * p + c]
			inv[r * p + c] = -sum / l[r * p + r]
	return inv


## A^-1 b for A = L L' from the inverse of L: x = L'^-1 (L^-1 b).
static func _solve_with(linv: PackedFloat64Array, b: PackedFloat64Array, p: int) -> PackedFloat64Array:
	var y := PackedFloat64Array()
	y.resize(p)
	for i in p:
		var s := 0.0
		for j in range(i + 1):
			s += linv[i * p + j] * b[j]
		y[i] = s
	var x := PackedFloat64Array()
	x.resize(p)
	for i in p:
		var s2 := 0.0
		for j in range(i, p):
			s2 += linv[j * p + i] * y[j]
		x[i] = s2
	return x


## Everything the window shows.
## {runs, cleared, clear_rate, clear_ci, battles, win_rate, win_ci, mean_score, mean_loss, nodes_mean, strategies: [...], policies: [...],
##  dominoes: [row], best: [titles], worst: [titles], icc, deff, regression_ok}
## A domino row: see _domino_row. Effects are in points of 100 (see the top of this file).
func report() -> Dictionary:
	var out := {"runs": runs, "cleared": cleared, "battles": battles}
	out["clear_rate"] = float(cleared) / maxf(1.0, runs)
	out["clear_ci"] = wilson(cleared, runs)
	var wins := 0.0
	var loss := 0.0
	var score := 0.0
	for s in range(1, MAX_STRATA + 1):
		wins += tot[s][1]
		loss += tot[s][2]
		score += tot[s][4]
	out["win_rate"] = wins / maxf(1.0, battles)
	out["win_ci"] = wilson(wins, battles)
	out["mean_score"] = score / maxf(1.0, battles)
	out["mean_loss"] = loss / maxf(1.0, battles)
	out["nodes_mean"] = float(nodes_cleared_sum) / maxf(1.0, runs)
	out["strategies"] = _group_rows(by_strategy)
	out["policies"] = _group_rows(by_policy)
	var de := design_effect()
	out["icc"] = de.icc
	out["deff"] = de.deff
	var reg := regression(float(de.deff))
	out["regression_ok"] = reg.ok
	var list := []
	for k in K:
		if exposure[k] > 0.0 or offered[k] > 0.0 or shop_offered[k] > 0.0:      # (the ones never seen are not worth a line)
			list.append(_domino_row(k, de.deff, reg))
			list[-1]["sim_runs"] = runs
			list[-1]["sim_battles"] = battles
			list[-1]["sim_cleared"] = cleared
	finish_rows(list)
	for row in list:
		row["version"] = version
		row["settings"] = settings
	out["dominoes"] = list
	var ranked: Array = list.filter(func(r): return r.n1 >= MIN_EXPOSURE and r.has("beta"))
	ranked.sort_custom(func(a, b): return a.beta > b.beta)
	out["best"] = ranked.slice(0, 5).map(func(r): return r.title)
	var tail := ranked.duplicate()
	tail.reverse()
	out["worst"] = tail.slice(0, 5).map(func(r): return r.title)
	return out


## z, p, q (Benjamini-Hochberg over all the rows) and the verdict of rows that have "beta" and "beta_se". Also used on rows read from
## files and on rows made by adding up several files (sim_files.gd).
static func finish_rows(list: Array) -> void:
	per_energy_columns(list)
	var p_values := []
	var with_p := []
	for r in list:
		r.erase("q")
		if r.has("beta") and r.has("beta_se") and float(r.beta_se) > 0.0:
			r["z"] = float(r.beta) / float(r.beta_se)
			r["p"] = p_value(float(r.z))
			if float(r.n1) >= MIN_EXPOSURE:
				p_values.append(r.p)
				with_p.append(r)
	var q := bh_q(p_values)
	for i in with_p.size():
		with_p[i]["q"] = q[i]
	for r in list:
		r["verdict"] = verdict_of(r)


func _group_rows(table: Dictionary) -> Array:
	var rows_out := []
	var keys := table.keys()
	keys.sort()
	for name in keys:
		var e: Dictionary = table[name]
		rows_out.append({"name": name, "runs": e.runs, "clear_rate": float(e.cleared) / maxf(1.0, e.runs),
				"clear_ci": wilson(e.cleared, e.runs), "nodes": float(e.nodes) / maxf(1.0, e.runs),
				"win_rate": float(e.wins) / maxf(1.0, e.battles), "score": float(e.score) / maxf(1.0, e.battles),
				"loss": float(e.loss) / maxf(1.0, e.battles)})
	return rows_out


## One line of the domino table. title: "Slash+" (what people read), key: "Slash|2", base: "Slash", level: 2.
## offered / picked: new dominoes in reward windows; pick_lift; shop_*: the shop; n1: battles with it in the deck;
## win_with / score_with: the win rate and average score (in %) of those battles; drawn, played, play_rate, dmg_play, shield_play,
## cost_play: what it did in battles; d_score, d_win, d_loss (+ _se): the stratified differences; beta, beta_se, beta_win: the ridge
## regression; z, p, q, verdict. A number that could not be worked out (too little data) is missing.
func _domino_row(k: int, deff: float, reg: Dictionary) -> Dictionary:
	var sd := sqrt(deff)
	var sc := stratified(k, "score")
	var wn := stratified(k, "win")
	var ls := stratified(k, "loss")
	var n1: float = sc.n1
	var wins := 0.0
	var scores := 0.0
	for s in range(1, MAX_STRATA + 1):
		wins += with_[k][s][1]
		scores += with_[k][s][4]
	var r := {"title": SimKey.label(names[k]), "key": names[k], "base": SimKey.title(names[k]), "level": SimKey.level(names[k]),
			"rarity": rarity[k],
			"offered": offered[k], "picked": picked[k], "pick_lift": (picked[k] / expected[k]) if expected[k] > 0.0 else 0.0,
			"shop_offered": shop_offered[k], "shop_afforded": shop_afforded[k], "shop_bought": shop_bought[k],
			"n1": n1, "win_with": 100.0 * wins / maxf(1.0, n1), "score_with": 100.0 * scores / maxf(1.0, n1),
			"n_drawn": dr_n[k],
			"drawn": drawn[k], "played": played[k],
			"play_rate": played[k] / drawn[k] if drawn[k] > 0.0 else 0.0,
			"dmg_play": dealt_by[k] / played[k] if played[k] > 0.0 else 0.0,
			"shield_play": shield_by[k] / played[k] if played[k] > 0.0 else 0.0,
			"cost_play": cost_by[k] / played[k] if played[k] > 0.0 else 0.0}
	draw_columns(r, dr_n[k], dr_win[k], n1, wins)
	if is_finite(float(sc.se)):
		r["d_score"] = 100.0 * float(sc.delta)
		r["d_score_se"] = 100.0 * float(sc.se) * sd
		r["d_win"] = 100.0 * float(wn.delta)
		r["d_win_se"] = 100.0 * float(wn.se) * sd
		r["d_loss"] = 100.0 * float(ls.delta)
	if reg.ok and reg.beta.has(k):
		r["beta"] = 100.0 * float(reg.beta[k])
		r["beta_se"] = 100.0 * float(reg.se[k])
		r["beta_win"] = 100.0 * float(reg.beta_win[k])
	return r


## The draw columns of a row, from the battles in which the domino was drawn (n_d, wins_d) and all battles with it (n1, wins):
## gih_win: win rate (%) when it was drawn ("games in hand"); gnd_win: when it was in the deck and never drawn; iwd: gih_win - gnd_win, "improvement
## when drawn", and its standard error. Missing when either group is empty. (A long battle draws more dominoes, so a domino that is drawn is
## a little more often in a battle that went on: the number is a hint, not a proof.)
static func draw_columns(r: Dictionary, n_d: float, wins_d: float, n1: float, wins: float) -> void:
	var n_n := n1 - n_d
	if n_d >= 1.0:
		r["gih_win"] = 100.0 * wins_d / n_d
	if n_n >= 1.0:
		r["gnd_win"] = 100.0 * (wins - wins_d) / n_n
	if n_d >= 1.0 and n_n >= 1.0:
		var p1 := wins_d / n_d
		var p0 := (wins - wins_d) / n_n
		r["iwd"] = 100.0 * (p1 - p0)
		r["iwd_se"] = 100.0 * sqrt(p1 * (1.0 - p1) / n_d + p0 * (1.0 - p0) / n_n)


## What a domino really did: per_energy = (damage dealt + shield gained while it was played) for each energy it cost (a free play
## counts as 1), and vs_rarity = that divided by the typical (median) domino of its rarity: 2.0 does twice as much. Only what happens
## at the moment of the play: Poison, buffs, draws and heals are not in it. Missing below MIN_PLAYS plays.
static func per_energy_columns(list: Array) -> void:
	var by_rarity := {}
	for r in list:
		r.erase("per_energy")
		r.erase("vs_rarity")
		if float(r.get("played", 0.0)) < MIN_PLAYS:
			continue
		r["per_energy"] = (float(r.get("dmg_play", 0.0)) + float(r.get("shield_play", 0.0))) / maxf(1.0, float(r.get("cost_play", 0.0)))
		if float(r.per_energy) > 0.0:          # a domino that does neither is not part of "typical"
			var group := str(r.get("rarity", ""))
			if not by_rarity.has(group):
				by_rarity[group] = []
			by_rarity[group].append(float(r.per_energy))
	for group in by_rarity:
		by_rarity[group].sort()
	for r in list:
		var group := str(r.get("rarity", ""))
		if r.has("per_energy") and by_rarity.has(group):
			var s: Array = by_rarity[group]
			var median: float = (float(s[(s.size() - 1) / 2]) + float(s[s.size() / 2])) / 2.0
			r["vs_rarity"] = float(r.per_energy) / median


static func verdict_of(r: Dictionary) -> String:
	if float(r.n1) < MIN_EXPOSURE or not r.has("beta"):
		return "low data"
	var agree_up: bool = float(r.beta) > 0.0 and float(r.get("d_score", 0.0)) > 0.0
	var agree_dn: bool = float(r.beta) < 0.0 and float(r.get("d_score", 0.0)) < 0.0
	var q: float = float(r.get("q", 1.0))
	if q < FDR and agree_up:
		return "GOOD"
	if q < FDR and agree_dn:
		return "BAD"
	if float(r.get("z", 0.0)) > 1.0:
		return "good?"
	if float(r.get("z", 0.0)) < -1.0:
		return "bad?"
	return "-"


## The numbers the greedy policy uses: domino key -> ridge effect on the score (a part of 1, not points).
func learned_scores() -> Dictionary:
	var out := {}
	var de := design_effect()
	var reg := regression(float(de.deff))
	if not reg.ok:
		return out
	for k in reg.beta:
		out[names[k]] = float(reg.beta[k])
	return out


# ---- export ------------------------------------------------------------------------------------------------------------

static func _csv(v) -> String:
	var s := str(v)
	if s.contains(",") or s.contains("\"") or s.contains("\n"):
		s = "\"%s\"" % s.replace("\"", "\"\"")
	return s


## The columns of the domino CSV (sim_files.gd reads the same ones back).
const CSV_COLUMNS := ["title", "base", "level", "rarity", "offered", "picked", "pick_lift", "shop_offered", "shop_afforded", "shop_bought", "n1",
		"win_with", "score_with", "n_drawn", "gih_win", "gnd_win", "iwd", "iwd_se", "drawn", "played", "play_rate", "dmg_play", "shield_play", "cost_play", "per_energy", "vs_rarity", "d_score", "d_score_se", "d_win",
		"d_win_se", "d_loss", "beta", "beta_se", "beta_win", "z", "p", "q", "verdict", "sim_runs", "sim_battles", "sim_cleared",
		"version", "settings"]


## The domino table as CSV text.
func domino_csv(rep: Dictionary) -> String:
	return rows_csv(rep.dominoes)


static func rows_csv(list: Array) -> String:
	var lines := [",".join(CSV_COLUMNS)]
	for r in list:
		var cells := []
		for c in CSV_COLUMNS:
			var v = r.get(c, "")
			cells.append(_csv(snappedf(v, 0.0001) if v is float else v))
		lines.append(",".join(cells))
	return "\n".join(lines) + "\n"


## One line per battle (for other tools: Python, R ...). deck = "Title x2; Other x1".
func battles_csv() -> String:
	var lines := ["run,strategy,policy,battle_no,enemy,won,hp_lost,turns,score,deck"]
	for r in rows:
		var cells := []
		for v in r:
			cells.append(_csv(v))
		lines.append(",".join(cells))
	return "\n".join(lines) + "\n"
