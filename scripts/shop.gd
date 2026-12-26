extends RefCounted
## The shop between battles: what it sells, what things cost and what buying does. The state stays in Game (g.shop, g.gems,
## g.shop_note); Game has one-line methods that call these (shop_price, can_buy, buy, generate_shop, leave_shop,
## upgradable_dominoes, upgradable_weapons), so the shop window and the tests keep talking to Game.
## A shop item is {kind: domino / relic / weapon / upgrade, item, price, sold} (an upgrade also has a mode).

const Dominoes = preload("res://scripts/dominoes.gd")
const Relics = preload("res://scripts/relics/relics.gd")
const Library = preload("res://scripts/library.gd")

## The upgrade in every shop is one of these, chosen at random.
const UPGRADE_MODES := ["pick", "random", "random2"]
const UPGRADE_PRICE := {"pick": 5, "random": 3, "random2": 6, "weapon": 6}
## A shop has a 10% chance of also offering to upgrade one of your weapons.
const WEAPON_UPGRADE_CHANCE := 0.1
const UPGRADE_TEXT := {
	"pick": "[b]Upgrade a domino[/b]\nChoose any domino you own that is not at its top level. It goes up a level.",
	"random": "[b]Upgrade a random domino[/b]\nOne domino you own, picked at random, goes up a level.",
	"random2": "[b]Upgrade 2 random dominoes[/b]\nTwo different dominoes you own, picked at random, each go up a level.",
	"weapon": "[b]Upgrade a weapon[/b]\nChoose one of your weapons. It goes up a level, and so do the dominoes it adds.",
}


static func price(g, i: int) -> int:
	return maxi(1, g.shop[i].price - g.relic_sum("shop_discount"))


## Can shop item i be bought right now? (An upgrade also needs a domino that is not at its top level.)
static func can_buy(g, i: int) -> bool:
	if i < 0 or i >= g.shop.size() or g.shop[i].sold or g.gems < price(g, i):
		return false
	if g.shop[i].kind != "upgrade":
		return true
	return not (upgradable_weapons(g) if g.shop[i].mode == "weapon" else upgradable_dominoes(g)).is_empty()


## Buy shop item i. An upgrade of mode "pick" needs target: the domino in your collection to upgrade (mode "weapon":
## the weapon). Nothing is paid when this returns false.
static func buy(g, i: int, target = null) -> bool:
	if not can_buy(g, i):
		return false
	if g.shop[i].kind == "upgrade" and g.shop[i].mode == "pick" and (target == null or not upgradable_dominoes(g).has(target)):
		return false
	if g.shop[i].kind == "upgrade" and g.shop[i].mode == "weapon" and (target == null or not upgradable_weapons(g).has(target)):
		return false
	g.gems -= price(g, i)
	g.shop[i].sold = true
	g.shop_note = ""
	match g.shop[i].kind:
		"domino":
			g.collection.append(g.shop[i].item)
		"relic":
			g.add_relic(g.shop[i].item)
		"weapon":
			g.stored_weapons.append(g.shop[i].item)
		"upgrade":
			_buy_upgrade(g, g.shop[i].mode, target)
	return true


## The dominoes in your collection that can still go up a level (weapon dominoes take their weapon's level).
static func upgradable_dominoes(g) -> Array:
	return g.collection.filter(func(d): return d.can_upgrade() and d.data.rarity != "w")


## The weapons (the equipped one and the ones in your inventory) that can still go up a level.
static func upgradable_weapons(g) -> Array:
	var out := []
	for w in [g.weapon] + g.stored_weapons:
		if w != null and w.can_upgrade():
			out.append(w)
	return out


## Give a level to the chosen domino ("pick"), a random one ("random") or two different random ones ("random2").
static func _buy_upgrade(g, mode: String, target) -> void:
	var chosen := []
	if mode == "weapon":
		var before_w: String = target.display_name()
		target.upgrade()
		g.shop_note = "Upgraded: %s is now %s (and so are the dominoes it adds)" % [before_w, target.display_name()]
		g.ui.show_upgrades([{"d": target, "before": before_w}])
		return
	if mode == "pick":
		chosen = [target]
	else:
		var pool := upgradable_dominoes(g)
		g.rshuffle(pool)
		chosen = pool.slice(0, 1 if mode == "random" else 2)
	var lines := []
	var shown := []
	for d in chosen:
		var before: String = d.display_name()
		var was = d.copy()
		d.upgrade()
		lines.append("%s is now %s" % [before, d.display_name()])
		shown.append({"d": d, "before": before, "was": was})
	g.shop_note = "Upgraded: " + ", ".join(lines)
	g.ui.show_upgrades(shown)          # which dominoes went up (a window; the shop stays behind it)


## What a rarity costs as a domino: common 2-3 gems, uncommon 4-5, rare 6-8.
static func _domino_price(g, r: String) -> int:
	match r:
		"c":
			return g.rng.randi_range(2, 3)
		"u":
			return g.rng.randi_range(4, 5)
		"r":
			return g.rng.randi_range(6, 8)
	return 1


## 5 dominoes (one of them always rare), 2 artifacts (twice the price of a domino of their rarity) and
## 1 weapon (1.5 times). Rarer ones turn up less often (60 / 30 / 10).
static func generate(g) -> Array:
	var used: Array = g.reward_ids.duplicate()    # the shop never sells two of the same domino, nor one the last victory offered
	var doms := [g.make_domino(Dominoes.rand_type_of("r", g.rng, used, g.player_categories(), "shop"))]
	used.append(doms[0].data.id)
	for i in 4:
		var d = g.new_domino(used, "shop")
		used.append(d.data.id)
		doms.append(d)
	g.rshuffle(doms)
	var items := []
	for d in doms:
		items.append({"kind": "domino", "item": d, "price": _domino_price(g, d.data.rarity), "sold": false})
	for r in Relics.roll(g.relic_ids(), 2, g.rng, g.character):
		items.append({"kind": "relic", "item": r, "price": 2 * _domino_price(g, r.rarity), "sold": false})
	for w in Relics.roll_weapons(g.relic_ids(), 1, g.rng, "", g.character):
		items.append({"kind": "weapon", "item": w, "price": roundi(1.5 * _domino_price(g, w.rarity)), "sold": false})
	var mode: String = UPGRADE_MODES[g.rng.randi() % UPGRADE_MODES.size()]
	items.append({"kind": "upgrade", "mode": mode, "item": {"text": UPGRADE_TEXT[mode]}, "price": UPGRADE_PRICE[mode], "sold": false})
	if g.rng.randf() < WEAPON_UPGRADE_CHANCE and not upgradable_weapons(g).is_empty():
		items.append({"kind": "upgrade", "mode": "weapon", "item": {"text": UPGRADE_TEXT["weapon"]}, "price": UPGRADE_PRICE["weapon"], "sold": false})
	for it in items:
		if it.kind != "upgrade":
			Library.offer(library_kind(it.kind), library_id(it), "shop")
	return items


## The library's name for a shop item's kind and the id it is listed under.
static func library_kind(shop_kind: String) -> String:
	return {"domino": "domino", "relic": "artifact", "weapon": "weapon"}[shop_kind]


static func library_id(it: Dictionary) -> String:
	return it.item.data.title if it.kind == "domino" else it.item.id


## You are leaving the shop: everything you could have afforded but did not buy counts as skipped in the library.
static func leave(g) -> void:
	for i in g.shop.size():
		var it: Dictionary = g.shop[i]
		if it.kind == "upgrade" or it.sold or it.get("counted", false):
			continue
		it["counted"] = true
		if g.gems >= price(g, i):
			Library.skip(library_kind(it.kind), library_id(it), "shop")
