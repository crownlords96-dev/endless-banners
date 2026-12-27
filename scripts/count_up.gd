class_name CountUp
extends RefCounted
## Numbers that count to their new value (Yahya, Dec 27: "use this animation for all the
## numbers in the game", pointing at countUp.js). Written here for Godot in the same
## manner: the number runs fast at first and settles gently on its value (ease out expo),
## keeping its commas, decimals and k / M ending.
##
##   CountUp.put(label_or_button, "1,250", "gold")          # from the value last shown as "gold"
##   CountUp.put(label, "SALADIN: 480 POINTS", "range_last", true, 2.0, ":")   # from 0
##
## `key` names what the number is, so a page that is built again still counts from the
## value the player saw last. With no key the node's own last value is used.

const BALANCE := 1.0   # seconds for a balance that changed
const RESULT := 2.0    # seconds for a score or prize counted from 0 (countUp.js's default)

static var _last := {}   # key -> the plain number last shown
static var _rx: RegEx

## Shows `text` on `node` (anything with a `text`), its first number counted from the
## old value. `zero`: count from 0 (a result) unless this very value was shown already.
## `after`: look for the number only behind this piece of the text.
static func put(node: Node, text: String, key := "", zero := false, dur := -1.0, after := "") -> void:
	if node == null:
		return
	if String(node.get_meta("cu_to", "")) == text:
		return   # already shown, or counting to it
	node.set_meta("cu_to", text)
	var m := _find(text, after)
	if m.is_empty():
		node.set("text", text)
		return
	var k := key if key != "" else "node:%d" % node.get_instance_id()
	var to: float = m["raw"]
	var from: float = to
	if _last.has(k):
		from = float(_last[k])
		if zero and from != to:
			from = 0.0
	elif zero:
		from = 0.0
	_last[k] = to
	if node.has_meta("cu_tw"):
		var old: Variant = node.get_meta("cu_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	if is_equal_approx(from, to) or not node.is_inside_tree():
		node.set("text", text)
		return
	if dur <= 0.0:
		dur = RESULT if zero else BALANCE
	node.set("text", _frame(m, from))
	var tw := node.create_tween()
	tw.tween_method(func(v: float) -> void: node.set("text", _frame(m, v)), from, to, dur).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: node.set("text", text))
	node.set_meta("cu_tw", tw)

## Forget what was shown (a new account, a test).
static func reset() -> void:
	_last.clear()

static func _find(text: String, after: String) -> Dictionary:
	if _rx == null:
		_rx = RegEx.new()
		_rx.compile("(\\d[\\d,]*)(\\.\\d+)?([kKmM](?![A-Za-z]))?")
	var at := 0
	if after != "":
		var i := text.find(after)
		if i >= 0:
			at = i + after.length()
	var r := _rx.search(text, at)
	if r == null:
		return {}
	var whole := r.get_string(1)
	var frac := r.get_string(2)
	var unit := r.get_string(3)
	var mult := 1.0
	if unit.to_lower() == "k":
		mult = 1000.0
	elif unit.to_lower() == "m":
		mult = 1000000.0
	var n := float(whole.replace(",", "") + frac)
	return {"pre": text.substr(0, r.get_start()), "post": text.substr(r.get_end()), "raw": n * mult,
		"commas": whole.contains(","), "dec": maxi(0, frac.length() - 1), "unit": unit, "mult": mult}

## The text while the number stands at `v` (a plain number).
static func _frame(m: Dictionary, v: float) -> String:
	var mult: float = m["mult"]
	var s := ""
	if mult > 1.0 and v >= mult:
		s = ("%.*f" % [int(m["dec"]), v / mult]) + String(m["unit"])
	elif mult > 1.0:
		s = _commas(int(round(v)), true)
	elif int(m["dec"]) > 0:
		s = "%.*f" % [int(m["dec"]), v]
	else:
		s = _commas(int(round(v)), bool(m["commas"]))
	return String(m["pre"]) + s + String(m["post"])

static func _commas(n: int, on: bool) -> String:
	var s := str(absi(n))
	if on:
		var out := ""
		while s.length() > 3:
			out = "," + s.substr(s.length() - 3) + out
			s = s.substr(0, s.length() - 3)
		s += out
	return ("-" if n < 0 else "") + s
