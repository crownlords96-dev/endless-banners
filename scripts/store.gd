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

var provider: Object = null
var busy := false

func set_provider(p: Object) -> void:
	provider = p

func test_mode() -> bool:
	return provider == null

func price(id: String) -> String:
	if provider != null:
		var pr := String(provider.price(BUNDLES[id]["pid"]))
		if pr != "":
			return pr
	return String(BUNDLES[id]["price"])

func owns(id: String) -> bool:
	return Data.S != null and id in Data.S.get("owned", [])

func _grant(id: String) -> void:
	if Data.S == null:
		return
	if not Data.S.has("owned"):
		Data.S["owned"] = []
	if not id in Data.S["owned"]:
		Data.S["owned"].append(id)
	Data.save_game()
	changed.emit()

## Buy a bundle, then cb(ok).
func buy(id: String, cb: Callable) -> void:
	if busy or not BUNDLES.has(id) or owns(id):
		cb.call(false)
		return
	busy = true
	if provider != null:
		provider.buy(BUNDLES[id]["pid"], func(ok: bool):
			busy = false
			if ok:
				_grant(id)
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
	cb.call(true)

## Restore bundles bought on another install (needs the billing provider).
func restore(cb: Callable) -> void:
	if provider == null:
		cb.call(0)
		return
	provider.restore(func(pids: Array):
		var n := 0
		for id in BUNDLES:
			if BUNDLES[id]["pid"] in pids and not owns(id):
				_grant(id)
				n += 1
		cb.call(n))
