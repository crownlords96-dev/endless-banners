extends "res://scripts/smith_tutorial.gd"
## Shop lesson (Yahya, Dec 13): after the Smith lesson and a second win, Sir Alden shows
## Merchant Pell once: open the Shop, buy a potion (the first one is paid for), the
## watch-an-ad gold button, selling spare loot, then leave. Data.S["tut_shop"], skippable.

var pots0 := 0

static func should_run_shop(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--shop-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_shop", false)) or not bool(Data.S.get("tut_smith", false)):
		return false
	return int(Data.S.get("wins", 0)) >= 2

func _dev_flag() -> String:
	return "--shop-shots"

func _skip() -> void:
	Data.S["tut_shop"] = true
	Data.save_game()
	_end()

func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	match s:
		0:
			if not started:
				_say("Running low on potions? Tap SHOP to visit Merchant Pell.", false, "tab")
			else:
				_say("Tap SHOP to come back to the merchant.", false, "tab")
			started = true
		1:
			pots0 = int(Data.S["potions"])
			if pots0 >= Data.POTMAX:
				_say("Buy Health Potions here. Each heals 40%% in a duel, and you can carry %d. Your bag is full for now!" % Data.POTMAX, true, "buy")
				return
			var c := Data.pot_cost()
			var gift := ""
			if int(Data.S["gold"]) < c:
				Data.S["gold"] = c
				Data.save_game()
				main.call("render_hud")
				main.call("v_shop")
				gift = " This one is on me!"
			_say("Tap BUY for a Health Potion: it heals 40%% in a duel. You can carry %d.%s" % [Data.POTMAX, gift], false, "buy")
		2:
			_say("Short on gold? Watch a short ad here for free gold. Only if you want to!", true, "watch")
		3:
			_say("Sell the loot you don't need from your pack. Equipped gear always stays with you.", true, "sell")
		4:
			_say("Well traded! Tap LEAVE, and good luck on the road.", false, "leave")
		5:
			Data.S["tut_shop"] = true
			Data.save_game()
			_end()

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	if step == 1:
		_after_buy()
	elif step == 2:
		_go(3)
	elif step == 3:
		_go(4)

func _after_buy() -> void:
	_go(2 if _find("watch") != null else 3)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "shop":
				_go(1)
		1, 2, 3:
			if panel != "shop":
				_go(0)
			elif step == 1 and int(Data.S["potions"]) > pots0:
				_after_buy()
		4:
			if panel == "":
				_go(5)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Shop" and b.icon != null)
		"buy":
			return _find_button(wb, func(b: Button): return b.text.begins_with("BUY ·"))
		"watch":
			return _find_button(wb, func(b: Button): return b.text == "WATCH")
		"sell":
			# the first item in the pack, or the junk button
			var cellb := _find_button(wb, func(b: Button): return b.tooltip_text != "" and b.custom_minimum_size == Vector2(58, 58))
			if cellb != null:
				return cellb
			return _find_button(wb, func(b: Button): return b.text.begins_with("SELL"))
		"leave":
			return _find_button(wb, func(b: Button): return b.text == "LEAVE")
	return null
