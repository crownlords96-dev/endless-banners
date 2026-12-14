extends Node
## Cosmetic style bundles bought with real money (Google Play Billing).
## Autoloaded as "Store". Bundles only change how the hero looks: no power is sold.
##
## Provider: once the Google Play Billing plugin is added to the Android export and the
## products below exist in Play Console, register it with set_provider(). Until then the
## store runs in TEST MODE: "buying" unlocks the bundle locally and charges nothing.
## A provider needs: price(id) -> String ("" if unknown), buy(id, cb: Callable(ok: bool)),
## restore(cb: Callable(ids: Array)).

signal changed

# Play Console product ids (one-time, non-consumable "in-app products")
const BUNDLES := {
	"starter": {"pid": "bundle_starter", "n": "Starter Style Pack", "price": "$0.99",
		"d": "Ponytail, Azure hair and a Red Scarf.",
		"look": {"hair": "ponytail", "hairc": "azure", "acc": "scarf", "outfit": "crimson", "cloak": "brown"}},
	"royal": {"pid": "bundle_royal", "n": "Royal Bundle", "price": "$2.99",
		"d": "Royal Garb, Royal Red Cloak and a Gold Crown.",
		"look": {"outfit": "royal", "cloak": "red", "acc": "crown", "hairc": "blond"}},
	"shadow": {"pid": "bundle_shadow", "n": "Shadow Bundle", "price": "$2.99",
		"d": "Shadow Garb, Night Cloak, Shadow Mask and Silver hair.",
		"look": {"outfit": "shadow", "cloak": "night", "acc": "mask", "hairc": "silver", "hair": "long"}},
	"frost": {"pid": "bundle_frost", "n": "Frost Lord Bundle", "price": "$2.99",
		"d": "Frost Lord Garb, White Fur Cloak and a Frost Circlet.",
		"look": {"outfit": "frost", "cloak": "fur", "acc": "circlet", "hairc": "white"}},
	"crown96": {"pid": "bundle_crown96", "n": "Crown 96 Legendary Bundle", "price": "$4.99",
		"d": "Crown 96 Regalia, Golden Cloak, the Crown of 96 and Flame hair.",
		"look": {"outfit": "gold96", "cloak": "gold", "acc": "crown96", "hairc": "flame", "hair": "spiky"}, "best": true},
}
const ORDER := ["starter", "royal", "shadow", "frost", "crown96"]
# Store moves (Moves.SHOP, product id = "pid"): real combat moves, sold for money.
const MOVE_PRICES := {"mv_azure_wrath": "$2.99"}

var provider: Object = null
var busy := false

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
		return {"pid": id, "n": ShopCfg.val(id, "n", mv["n"]), "price": ShopCfg.price(id, MOVE_PRICES.get(id, "$2.99")),
			"kind": "mv", "tier": 3, "d": ShopCfg.val(id, "d", mv["d"])}
	return Treasury.item(id)

func name_of(id: String) -> String:
	return String(item(id).get("n", id))

func price(id: String) -> String:
	var it := item(id)
	if it.is_empty():
		return ""
	if provider != null:
		var pr := String(provider.price(it["pid"]))
		if pr != "":
			return pr
	return String(it["price"])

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

## Buy a bundle, then cb(ok).
func buy(id: String, cb: Callable) -> void:
	if busy or item(id).is_empty() or owns(id):
		cb.call(false)
		return
	busy = true
	if provider != null:
		provider.buy(item(id)["pid"], func(ok: bool):
			busy = false
			if ok:
				_grant(id)
				Analytics.event("store_purchase", {"item": id})
			cb.call(ok))
		return
	# test mode: nothing is charged. Release builds never hand out paid items for free.
	if not OS.is_debug_build():
		busy = false
		cb.call(false)
		return
	await get_tree().create_timer(0.4).timeout
	busy = false
	_grant(id)
	Analytics.event("store_purchase", {"item": id, "test": 1})
	cb.call(true)

## Restore bundles bought on another install (needs the billing provider).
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
