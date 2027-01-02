extends RefCounted
## Something that fights: the player or the enemy. Holds HP, shield and statuses, and knows how to
## take damage and work out the damage it deals. (The old code kept these as two loose dictionaries.)

const DamageCmd = preload("res://scripts/cmd/damage_cmd.gd")
const StatusFury = preload("res://scripts/status/status_fury.gd")
const StatusPower = preload("res://scripts/status/status_power.gd")
const StatusBoost = preload("res://scripts/status/status_boost.gd")
const StatusStalwart = preload("res://scripts/status/status_stalwart.gd")
const StatusBerserk = preload("res://scripts/status/status_berserk.gd")
const StatusRegenerative = preload("res://scripts/status/status_regenerative.gd")
const StatusBurn = preload("res://scripts/status/status_burn.gd")
const StatusPoison = preload("res://scripts/status/status_poison.gd")
const StatusParalysis = preload("res://scripts/status/status_paralysis.gd")
const StatusFrozen = preload("res://scripts/status/status_frozen.gd")
const StatusEnhance = preload("res://scripts/status/status_enhance.gd")
const StatusChaotic = preload("res://scripts/status/status_chaotic.gd")
const StatusEnfeeble = preload("res://scripts/status/status_enfeeble.gd")
const StatusVulnerable = preload("res://scripts/status/status_vulnerable.gd")
const StatusStrikepower = preload("res://scripts/status/status_strikepower.gd")
const StatusThorns = preload("res://scripts/status/status_thorns.gd")
const StatusRegen = preload("res://scripts/status/status_regen.gd")
const StatusInvincibility = preload("res://scripts/status/status_invincibility.gd")
const StatusQuiver = preload("res://scripts/status/status_quiver.gd")
const StatusHaste = preload("res://scripts/status/status_haste.gd")
const StatusEncumbered = preload("res://scripts/status/status_encumbered.gd")
const StatusStun = preload("res://scripts/status/status_stun.gd")
const StatusEcho = preload("res://scripts/status/status_echo.gd")
const StatusOverdrive = preload("res://scripts/status/status_overdrive.gd")
const StatusVigour = preload("res://scripts/status/status_vigour.gd")
const StatusDoubled = preload("res://scripts/status/status_doubled.gd")
const StatusFortitude = preload("res://scripts/status/status_fortitude.gd")
const StatusEqualisation = preload("res://scripts/status/status_equalisation.gd")
const StatusInduction = preload("res://scripts/status/status_induction.gd")
const StatusEndurance = preload("res://scripts/status/status_endurance.gd")
const StatusFidgety = preload("res://scripts/status/status_fidgety.gd")
const StatusRestraint = preload("res://scripts/status/status_restraint.gd")

## Order the statuses are listed in on a tag.
const STATUS_ORDER := ["fury", "power", "boost", "enhance", "vigour", "overdrive", "berserk", "stalwart", "regenerative", "burn", "poison",
		"paralysis", "frozen", "chaotic", "enfeeble", "vulnerable", "thorns", "regen", "invincibility", "haste", "encumbered",
		"stun", "echo", "doubled", "fortitude", "induction", "equalisation", "endurance", "quiver", "fidgety", "restraint", "strikepower"]

var hp := 50
var max_hp := 50
var shield := 0
var max_shield := 9
var statuses := {}     # id -> Status (each one is a model, see model.gd)
## Every battler has lives (shown as hearts under its tag). The enemy loses one instead of being defeated (see
## DamageCmd); the player's are Game.lives, which lasts the whole run and is copied here so both sides read the same way.
var lives := 1
var damage_scale := 1.0      # every attack of this combatant times this (the simulator's scenarios)


## While a domino attack resolves: the Fury (or Impair) its last hit used. Only that ticks down when the attack is over, so
## Fury gained after the hit is kept. null = no domino attack is resolving (enemy attacks: tick as usual).
var fury_spent = null

func _init(hit_points: int = 50) -> void:
	hp = hit_points
	max_hp = hit_points


static func _make_status(id: String):
	match id:
		"fury":
			return StatusFury.new()
		"power":
			return StatusPower.new()
		"boost":
			return StatusBoost.new()
		"stalwart":
			return StatusStalwart.new()
		"berserk":
			return StatusBerserk.new()
		"regenerative":
			return StatusRegenerative.new()
		"burn":
			return StatusBurn.new()
		"poison":
			return StatusPoison.new()
		"paralysis":
			return StatusParalysis.new()
		"frozen":
			return StatusFrozen.new()
		"enhance":
			return StatusEnhance.new()
		"chaotic":
			return StatusChaotic.new()
		"enfeeble":
			return StatusEnfeeble.new()
		"vulnerable":
			return StatusVulnerable.new()
		"thorns":
			return StatusThorns.new()
		"regen":
			return StatusRegen.new()
		"invincibility":
			return StatusInvincibility.new()
		"haste":
			return StatusHaste.new()
		"encumbered":
			return StatusEncumbered.new()
		"stun":
			return StatusStun.new()
		"echo":
			return StatusEcho.new()
		"overdrive":
			return StatusOverdrive.new()
		"vigour":
			return StatusVigour.new()
		"doubled":
			return StatusDoubled.new()
		"fortitude":
			return StatusFortitude.new()
		"strikepower":
			return StatusStrikepower.new()
		"restraint":
			return StatusRestraint.new()
		"fidgety":
			return StatusFidgety.new()
		"equalisation":
			return StatusEqualisation.new()
		"induction":
			return StatusInduction.new()
		"quiver":
			return StatusQuiver.new()
		"endurance":
			return StatusEndurance.new()
	push_error("unknown status: " + id)
	return null


## The status with this id (it is created at 0 the first time it is asked for).
func status(id: String):
	if not statuses.has(id):
		statuses[id] = _make_status(id)
		statuses[id].owner = self
	return statuses[id]


## The models that live on this combatant (its statuses).
func models() -> Array:
	return statuses.values()


func value(id: String) -> int:
	return statuses[id].value if statuses.has(id) else 0


func add(id: String, n: int) -> void:
	var s = status(id)
	s.value += n


## Damage this combatant deals with only its own statuses counted (never below 0). The game asks
## DamageCmd.attack_value instead, which also counts the target, relics and every other model.
func attack_damage(base: int) -> int:
	return DamageCmd.calculate(models(), base, {"source": self, "base": base})


## Tick this combatant's own statuses after an attack (Fury / Impair toward 0, Boost used up, Power
## stays). Used for copies in previews. In the game, DamageCmd.finish_attack runs the after_attack
## hook on every model instead.
func finish_attack() -> void:
	for s in models():
		s.after_attack(null, {"source": self})


## Shield soaks damage first. Returns {absorbed, taken}.
func take_damage(n: int) -> Dictionary:
	n = maxi(0, n)
	var absorbed := mini(shield, n)
	var taken := n - absorbed
	shield -= absorbed
	hp = maxi(0, hp - taken)
	return {"absorbed": absorbed, "taken": taken}


func lose_hp(n: int) -> void:
	hp = maxi(0, hp - n)


## Heals up to max HP. Returns how much was actually healed.
func heal(n: int) -> int:
	var h := mini(n, max_hp - hp)
	hp += h
	return h


## One text per status that is on, in tag order ("Fury 3", "Power +1" ...).
func status_lines() -> Array:
	var out := []
	for id in STATUS_ORDER:
		if statuses.has(id):
			var t: String = statuses[id].text()
			if t != "":
				out.append(t)
	return out


## Like status_lines(), but each status comes with its icon: [{k, text, name, num}].
func status_entries() -> Array:
	var out := []
	for id in STATUS_ORDER:
		if statuses.has(id):
			var s = statuses[id]
			var t: String = s.text()
			if t != "":
				out.append({"id": id, "k": s.icon_id(), "text": t, "name": s.label(), "num": s.number()})
	return out


## Everything about this combatant as plain data, and the way back (for restarting a turn).
func get_state() -> Dictionary:
	var st := {}
	for id in statuses:
		st[id] = statuses[id].get_state()
	return {"hp": hp, "max_hp": max_hp, "shield": shield, "max_shield": max_shield, "statuses": st, "lives": lives,
			"damage_scale": damage_scale}


func set_state(s: Dictionary) -> void:
	hp = s.hp
	max_hp = s.max_hp
	shield = s.shield
	max_shield = s.max_shield
	lives = int(s.get("lives", 1))          # (saves from before lives have none)
	damage_scale = float(s.get("damage_scale", 1.0))
	statuses.clear()
	for id in s.statuses:
		var restored_status = status(id)
		restored_status.set_state(s.statuses[id])


## A plain Combatant with the same HP, shield and statuses, for working out "what would happen"
## (the damage previews) without touching the real one.
func snapshot():
	var c = load("res://scripts/combatant.gd").new(max_hp)
	c.hp = hp
	c.shield = shield
	c.max_shield = max_shield
	c.lives = lives
	c.damage_scale = damage_scale
	for id in statuses:
		c.add(id, statuses[id].value)
	return c


## Text shown when Fury / Impair changes (never empty).
func fury_text() -> String:
	var t: String = status("fury").text()
	return t if t != "" else "Fury 0"
