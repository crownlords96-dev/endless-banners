class_name BuyFx
extends RefCounted
## The short motion of a buy or sell button (Yahya, Dec 27-28, after the animated icons
## of a web library): on a press the WHOLE button makes one short motion and its icon
## stays where it is inside it. Buying: the button dips and pops. Selling: it shakes
## left and right. About a third of a second. Only buttons that buy or sell wear it,
## so they stand apart from the rest.
##
## A press often builds the page again, so the pressed button is gone a frame later:
## the motion then plays on the new button standing in its place.

const TIME := 0.34
static var slow := 1.0   # dev shots stretch the motion to catch its frames

## True for the words of a button that buys or sells.
static func is_trade(text: String) -> bool:
	var t := text.strip_edges().to_upper()
	return t.begins_with("BUY") or t.begins_with("SELL")

## Give a button the motion when its words buy or sell. Safe to call on any button.
## `always`: a button that buys without saying so (a bare price).
static func attach(b: Button, always := false) -> Button:
	if b != null and (always or is_trade(b.text)) and not b.has_meta("buy_fx"):
		b.set_meta("buy_fx", true)
		var sell := b.text.strip_edges().to_upper().begins_with("SELL")
		# where it stands is noted at the touch: the press itself may take the button away
		b.button_down.connect(func() -> void: b.set_meta("buy_at", b.get_global_rect().get_center()))
		b.pressed.connect(func() -> void: _pressed(b, sell))
	return b

static func _pressed(b: Button, sell: bool) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not is_instance_valid(b):
		return
	var at := Vector2.INF
	if b.is_inside_tree():
		at = b.get_global_rect().get_center()
	elif b.has_meta("buy_at"):
		at = b.get_meta("buy_at")
	if at == Vector2.INF:
		return
	# two frames on: after the game's own press code, and after a page built again
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(b) and b.is_inside_tree() and not b.is_queued_for_deletion():
		kick(b, sell)
		return
	var best: Button = null
	var far := 40.0
	for n in tree.root.find_children("*", "Button", true, false):
		var c := n as Button
		if c.has_meta("buy_fx") and c.is_visible_in_tree() and not c.is_queued_for_deletion():
			var d := c.get_global_rect().get_center().distance_to(at)
			if d < far:
				far = d
				best = c
	if best != null:
		kick(best, sell)

## Play it on a button (or any control): the whole of it moves about its middle.
static func kick(b: Control, sell := false) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	for m in ["fx_tw", "buy_tw"]:   # ButtonFx's own tap tween would fight this one
		if b.has_meta(m):
			var old: Variant = b.get_meta(m)
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
	b.pivot_offset = b.size / 2.0
	b.scale = Vector2.ONE
	b.rotation = 0.0
	var tw := b.create_tween()
	tw.set_speed_scale(1.0 / slow)
	b.set_meta("buy_tw", tw)
	if sell:
		# a shake that dies out: the button leans right, left, right, and stands
		var lean := [4.0, -3.2, 2.2, -1.2, 0.0]
		for a in lean:
			tw.tween_property(b, "rotation", deg_to_rad(a), TIME / lean.size()).set_trans(Tween.TRANS_SINE)
	else:
		# a dip and a pop: pressed in, springs out a little bigger, settles
		tw.tween_property(b, "scale", Vector2(0.92, 0.9), TIME * 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2(1.09, 1.09), TIME * 0.33).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale", Vector2.ONE, TIME * 0.45).set_trans(Tween.TRANS_SINE)
