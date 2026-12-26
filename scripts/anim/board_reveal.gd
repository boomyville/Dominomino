extends RefCounted
## When each part of the board appears in the opening of a battle (main.gd battle_intro). Branches grow out of the two
## battlers' squares like dendrites, thin and forking, and the squares between them fill in behind. Then the conditional
## tiles fade in, then the effect tiles, each with a shockwave. Times are seconds at medium animation speed from the
## start of the growth. It has its own random generator: the game's numbers are not touched.

const GROW_SEC := 1.3          # the last square starts to appear
const CELL_SEC := 0.25         # one square fades in
const PAUSE_SEC := 0.3         # between the board, the conditional tiles and the effect tiles
const TILES_SEC := 0.45        # the conditional tiles fade in
const SPREAD_SEC := 0.3        # the effect tiles nearest the battlers go first, the farthest this much later
const WAVE_SEC := 0.55         # the shockwave of one effect tile
const FORK := 0.3              # chance that a branch forks at a step
const FILL_STEP := 2.5         # the squares between branches fill this many times slower than a branch grows
const DIRS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]

var born := {}       # cell -> when it starts to appear
var parent := {}     # cell -> the cell it grew from (not for the battlers' own squares)
var side := {}       # cell -> "p" | "c": whose dendrite it belongs to
var branch := {}     # cell -> true: part of a branch (drawn with a vein), not filled in afterwards
var tiles_at := 0.0  # when the conditional tiles start
var fx_at := {}      # effect tile cell -> when it starts
var total := 0.0     # when everything is there


## size: the board is size x size. roots: {"p": the top-left cell of its footprint, "c": ...}, char_size cells wide.
func _init(size: int, roots: Dictionary, char_size: int, conditional: Array, effects: Array, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tips: Array = []
	for who in roots:
		var o: Vector2 = roots[who]
		for i in char_size:
			for j in char_size:
				var c := o + Vector2(i, j)
				born[c] = 0.0
				side[c] = who
		var middle: Vector2 = o + Vector2.ONE * (char_size - 1) / 2.0
		for k in 7:
			var dir := Vector2.from_angle(TAU * k / 7.0 + rng.randf_range(-0.3, 0.3))
			var start := (middle + dir * 0.7).round().clamp(o, o + Vector2.ONE * (char_size - 1))
			tips.append({"cell": start, "dir": dir, "t": 0.0})
	# the branches: each tip walks its own way, never touching another branch, so they stay thin
	while not tips.is_empty():
		var at := 0
		for k in tips.size():
			if tips[k].t < tips[at].t:
				at = k
		var tip: Dictionary = tips[at]
		var best = null
		var best_score := 0.0
		for d in DIRS:
			var c: Vector2 = tip.cell + d
			if not _free(c, size) or _neighbours(c) > 1:
				continue
			var score: float = d.dot(tip.dir) + rng.randf() * 0.9
			if score > best_score:
				best = c
				best_score = score
		if best == null:
			tips.remove_at(at)
			continue
		tip.t += rng.randf_range(0.7, 1.3)
		born[best] = tip.t
		parent[best] = tip.cell
		side[best] = side[tip.cell]
		branch[best] = true
		if rng.randf() < FORK:
			var turn := (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(1.0, 1.6)
			tips.append({"cell": best, "dir": tip.dir.rotated(turn), "t": tip.t})
		tip.cell = best
	# the squares between the branches, from the earliest neighbour
	while born.size() < size * size:
		var next = null
		var from = null
		var when := INF
		for c in born:
			for d in DIRS:
				var n: Vector2 = c + d
				if _free(n, size) and born[c] + FILL_STEP < when:
					next = n
					from = c
					when = born[c] + FILL_STEP
		born[next] = when + rng.randf() * 0.6
		parent[next] = from
		side[next] = side[from]
	var last := 0.001
	for c in born:
		last = maxf(last, born[c])
	for c in born:
		born[c] = born[c] / last * GROW_SEC
	total = GROW_SEC + CELL_SEC
	if not conditional.is_empty():
		tiles_at = total + PAUSE_SEC
		total = tiles_at + TILES_SEC
	if not effects.is_empty():
		var start := total + PAUSE_SEC
		var near := {}
		var far := 0.001
		for c in effects:
			var d := INF
			for who in roots:
				d = minf(d, c.distance_to(roots[who]))
			near[c] = d
			far = maxf(far, d)
		for c in effects:
			fx_at[c] = start + SPREAD_SEC * near[c] / far
			total = maxf(total, fx_at[c] + WAVE_SEC)


func _free(c: Vector2, size: int) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size and not born.has(c)


func _neighbours(c: Vector2) -> int:
	var n := 0
	for d in DIRS:
		if born.has(c + d):
			n += 1
	return n


## How visible a square is at time t (0 to 1).
func cell_alpha(c: Vector2, t: float) -> float:
	return clampf((t - born[c]) / CELL_SEC, 0.0, 1.0)


## The glow of a square that has just appeared: 1 as it does, then down to 0.
func glow(c: Vector2, t: float) -> float:
	var age: float = t - born[c]
	return clampf(1.0 - age / (CELL_SEC * 2.0), 0.0, 1.0) if age >= 0.0 else 0.0


func tiles_alpha(t: float) -> float:
	return clampf((t - tiles_at) / TILES_SEC, 0.0, 1.0)


## How far the shockwave of an effect tile is (0 not started, 1 over).
func wave(c: Vector2, t: float) -> float:
	return clampf((t - fx_at.get(c, 0.0)) / WAVE_SEC, 0.0, 1.0)
