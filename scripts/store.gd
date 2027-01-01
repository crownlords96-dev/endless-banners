extends Node
## The store: items are bought with GEMS; gems are bought with real money (Google Play
## Billing) in packs. Autoloaded as "Store".
##
## Provider: once the Google Play Billing plugin is added to the Android export and the
## products below exist in Play Console, register it with set_provider(). Until then the
## store runs in TEST MODE: "buying" unlocks the bundle locally and charges nothing.
## A provider needs: price(id) -> String ("" if unknown), buy(id, cb: Callable(ok: bool)),
## restore(cb: Callable(ids: Array)).

signal changed

# Outfit bundles ("price" in gems; "pid" was their old Play product id)
const BUNDLES := {
	"starter": {"pid": "bundle_starter", "n": "Starter Style Pack", "price": "100",
		"d": "Ponytail, Azure hair and a Red Scarf.",
		"look": {"hair": "ponytail", "hairc": "azure", "acc": "scarf", "outfit": "crimson", "cloak": "brown"}},
	"royal": {"pid": "bundle_royal", "n": "Royal Bundle", "price": "300",
		"d": "Royal Garb, Royal Red Cloak and a Gold Crown.",
		"look": {"outfit": "royal", "cloak": "red", "acc": "crown", "hairc": "blond"}},
	"shadow": {"pid": "bundle_shadow", "n": "Shadow Bundle", "price": "300",
		"d": "Shadow Garb, Night Cloak, Shadow Mask and Silver hair.",
		"look": {"outfit": "shadow", "cloak": "night", "acc": "mask", "hairc": "silver", "hair": "long"}},
	"frost": {"pid": "bundle_frost", "n": "Frost Lord Bundle", "price": "300",
		"d": "Frost Lord Garb, White Fur Cloak and a Frost Circlet.",
		"look": {"outfit": "frost", "cloak": "fur", "acc": "circlet", "hairc": "white"}},
	"crown96": {"pid": "bundle_crown96", "n": "Crown 96 Legendary Bundle", "price": "500",
		"d": "Crown 96 Regalia, Golden Cloak, the Crown of 96 and Flame hair.",
		"look": {"outfit": "gold96", "cloak": "gold", "acc": "crown96", "hairc": "flame", "hair": "spiky"}, "best": true},
}
const ORDER := ["starter", "royal", "shadow", "frost", "crown96"]
# Store moves (Moves.SHOP, product id = "pid"): real combat moves, sold for money.
const MOVE_PRICES := {"mv_azure_wrath": "300"}  # gems

# ---- Two currencies (Yahya, Dec 16): GOLD from battles and chests, GEMS bought with
# real money (some from events). Every store item is priced in gems; real money only buys
# the gem packs below (Play Console CONSUMABLE products: the provider must consume them).
const GEM_PACKS := [
	{"pid": "gems_1", "n": "Pile of Gems", "gems": 100, "price": "$0.99"},
	{"pid": "gems_2", "n": "Pouch of Gems", "gems": 550, "price": "$4.99", "bonus": 10},
	{"pid": "gems_3", "n": "Bowl of Gems", "gems": 1200, "price": "$9.99", "bonus": 20},
	{"pid": "gems_4", "n": "Chest of Gems", "gems": 2500, "price": "$19.99", "bonus": 25},
	{"pid": "gems_5", "n": "Royal Chest of Gems", "gems": 6500, "price": "$49.99", "bonus": 30, "best": true},
	{"pid": "gems_6", "n": "Crown Hoard", "gems": 14000, "price": "$99.99", "bonus": 40},
]
# Gold for gems (no real money).
const GOLD_PACKS := [
	{"id": "goldp_1", "n": "Stack of Gold", "gold": 5000, "cost": 50},
	{"id": "goldp_2", "n": "Purse of Gold", "gold": 16000, "cost": 150},
	{"id": "goldp_3", "n": "Bucket of Gold", "gold": 45000, "cost": 400},
	{"id": "goldp_4", "n": "Chest of Gold", "gold": 120000, "cost": 1000},
]
const GEM_ICON := "res://assets/icons/gem_currency.png"
const GOLD_ICON := "res://assets/icons/gold.png"

var provider: Object = null
var busy := false

func gems() -> int:
	return 0 if Data.S == null else int(Data.S.get("gem_bal", 0))

func add_gems(n: int) -> void:
	if Data.S != null:
		Data.S["gem_bal"] = maxi(0, gems() + n)

## A price written in dollars ("$2.99") or gems ("300") as gems: $1 = 100 gems,
## rounded to the nearest 10.
static func to_gems(p: String) -> int:
	p = p.strip_edges()
	if p.begins_with("$"):
		return maxi(10, int(round(p.trim_prefix("$").to_float() * 10.0)) * 10)
	return int(p.replace(",", "").to_int())

func gem_pack(pid: String) -> Dictionary:
	for gp in GEM_PACKS:
		if gp["pid"] == pid:
			return gp
	return {}

## The real-money price of a gem pack (the store's local price while Play is not wired).
func pack_price(pid: String) -> String:
	var gp := gem_pack(pid)
	if gp.is_empty():
		gp = Offers.find(pid)
	if gp.is_empty():
		return ""
	if provider != null:
		var pr := String(provider.price(pid))
		if pr != "":
			return pr
	return String(gp["price"])

func set_provider(p: Object) -> void:
	provider = p

func test_mode() -> bool:
	return provider == null

## Any product: a style bundle id ("royal") or a Crown Treasury id ("ldr_aldric").
func item(id: String) -> Dictionary:
	if BUNDLES.has(id):
		return BUNDLES[id]
	var mv := Moves.by_pid(id)
	if not mv.is_empty():
		# Yahya's Shop page can rename a store move, change its words and price
		return {"pid": id, "n": ShopCfg.val(id, "n", mv["n"]), "price": ShopCfg.price(id, MOVE_PRICES.get(id, "300")),
			"kind": "mv", "tier": 3, "d": ShopCfg.val(id, "d", mv["d"])}
	return Treasury.item(id)

func name_of(id: String) -> String:
	return String(item(id).get("n", id))

## Gems an item costs (0 if unknown).
func cost(id: String) -> int:
	var it := item(id)
	if it.is_empty():
		return 0
	return to_gems(String(it["price"]))

## An item's price for a button or tag: "❖ 300" (main turns ❖ into the gem icon).
func price(id: String) -> String:
	var c := cost(id)
	return "" if c <= 0 else "❖ %d" % c

func owns(id: String) -> bool:
	if Treasury.has_item(id):
		return Treasury.owns(id)
	return Data.S != null and id in Data.S.get("owned", [])

func _grant(id: String) -> void:
	if Data.S == null:
		return
	if not Data.S.has("owned"):
		Data.S["owned"] = []
	var ids := [id]
	if Treasury.kind_of(id) == "pack":
		ids.append_array(Treasury.pack_parts(Treasury.key_of(id)))
	for i in ids:
		if not i in Data.S["owned"]:
			Data.S["owned"].append(i)
	Data.save_game()
	if not Moves.by_pid(id).is_empty():
		Moves.on_bought(id)  # into an empty move button
	changed.emit()

## Buy an item with gems, then cb(ok). Not enough gems: cb(false), nothing taken.
func buy(id: String, cb: Callable) -> void:
	var c := cost(id)
	if busy or c <= 0 or owns(id) or gems() < c:
		cb.call(false)
		return
	add_gems(-c)
	_grant(id)
	Analytics.event("store_purchase", {"item": id, "gems": c})
	cb.call(true)

## Extra gems the first time a player buys a gem pack (Yahya, Jan 1): as many as the pack
## holds, once for each pack, in the game or on the web shop, whichever comes first.
func first_bonus(pid: String) -> int:
	var gp := gem_pack(pid)
	if gp.is_empty() or Data.S == null or pid in Data.S.get("gem_first", []):
		return 0
	return int(gp["gems"])

## These packs were bought: returns the first-time gems they earn and uses them up.
func first_taken(pids: Array) -> int:
	var n := 0
	for p in pids:
		var x := first_bonus(String(p))
		if x > 0:
			n += x
			Data.S["gem_first"] = Data.S.get("gem_first", []) + [String(p)]
	return n

## Buy a gem pack with real money, then cb(ok). Test mode (no billing yet): debug
## builds get the gems for free, release builds never do.
func buy_gems(pid: String, cb: Callable) -> void:
	var gp := gem_pack(pid)
	if busy or gp.is_empty():
		cb.call(false)
		return
	busy = true
	if provider != null:
		provider.buy(pid, func(ok: bool):
			busy = false
			if ok:
				_got_gems(pid, int(gp["gems"]), false)
			cb.call(ok))
		return
	if not OS.is_debug_build():
		busy = false
		cb.call(false)
		return
	await get_tree().create_timer(0.4).timeout
	busy = false
	_got_gems(pid, int(gp["gems"]), true)
	cb.call(true)

## Buy a daily chest or a supply (Offers) with real money, then cb(words of the gift, "" = no).
## Test mode is the same as for gem packs. The provider must consume these products too.
func buy_offer(pid: String, cb: Callable) -> void:
	if busy or not Offers.can_buy(pid):
		cb.call("")
		return
	busy = true
	if provider != null:
		provider.buy(pid, func(ok: bool):
			busy = false
			cb.call(_got_offer(pid, false) if ok else ""))
		return
	if not OS.is_debug_build():
		busy = false
		cb.call("")
		return
	await get_tree().create_timer(0.4).timeout
	busy = false
	cb.call(_got_offer(pid, true))

func _got_offer(pid: String, test: bool) -> String:
	var txt := Offers.grant(pid)
	changed.emit()
	var ev := {"pack": pid}
	if test:
		ev["test"] = 1
	Analytics.event("offer_purchase", ev)
	return txt

func _got_gems(pid: String, n: int, test: bool) -> void:
	n += first_taken([pid])
	add_gems(n)
	Data.save_game()
	changed.emit()
	var ev := {"item": pid, "gems": n}
	if test:
		ev["test"] = 1
	Analytics.event("gem_purchase", ev)

## Trade gems for a gold pack.
func buy_gold(id: String) -> bool:
	for gp in GOLD_PACKS:
		if gp["id"] == id and gems() >= int(gp["cost"]):
			add_gems(-int(gp["cost"]))
			Data.S["gold"] = int(Data.S["gold"]) + int(gp["gold"])
			Data.save_game()
			changed.emit()
			Analytics.event("gold_pack", {"item": id, "gems": int(gp["cost"])})
			return true
	return false

## Gem packs are consumables: nothing to restore. Kept for items bought with real
## money before the switch to gems (needs the billing provider).
func restore(cb: Callable) -> void:
	if provider == null:
		cb.call(0)
		return
	provider.restore(func(pids: Array):
		var n := 0
		for id in BUNDLES.keys() + Treasury.all_ids() + Moves.SHOP.map(func(m): return m["pid"]):
			if item(id)["pid"] in pids and not owns(id):
				_grant(id)
				n += 1
		cb.call(n))
