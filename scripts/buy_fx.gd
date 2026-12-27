class_name BuyFx
extends RefCounted
## The short motion of a buy or sell button's icon (Yahya, Dec 27, after the animated
## icons of a web library): on a press the coin or gem of the button hops with a tilt
## (buying) or shakes left and right (selling), about a third of a second, and comes
## back. Only buttons that buy or sell wear it, so they stand apart from the rest.
##
## The moving copy lives on its own layer above everything, so the motion still plays
## when the press builds the page again and the pressed button is gone.

const TIME := 0.34
static var slow := 1.0   # dev shots stretch the motion to catch its frames
const ICON_COLORS := ["icon_normal_color", "icon_pressed_color", "icon_hover_color", "icon_focus_color", "icon_hover_pressed_color", "icon_disabled_color"]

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
		b.pressed.connect(func() -> void: kick_button(b, sell))
	return b

## Play it on a button: its own icon moves; a button with no icon gets its currency's coin.
static func kick_button(b: Button, sell := false) -> void:
	if not is_instance_valid(b) or not b.is_inside_tree():
		return
	var t: Texture2D = b.icon
	var r: Rect2
	if t != null:
		var w := float(t.get_width())
		var mx := b.get_theme_constant("icon_max_width")
		if mx > 0:
			w = minf(w, float(mx))
		var h := w * float(t.get_height()) / maxf(1.0, float(t.get_width()))
		var sbx: StyleBox = b.get_theme_stylebox("normal")
		var left := sbx.get_margin(SIDE_LEFT) if sbx != null else 0.0
		if b.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER:
			left = (b.size.x - w) / 2.0
		elif b.icon_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
			left = b.size.x - w - (sbx.get_margin(SIDE_RIGHT) if sbx != null else 0.0)
		r = Rect2(left, (b.size.y - h) / 2.0, w, h)
		for c in ICON_COLORS:   # the button's own icon steps aside while its copy moves
			b.add_theme_color_override(c, Color(1, 1, 1, 0))
		b.get_tree().create_timer(TIME * slow + 0.02).timeout.connect(func() -> void:
			if is_instance_valid(b):
				for c in ICON_COLORS:
					b.remove_theme_color_override(c))
	else:
		t = load(Store.GEM_ICON if (b.text.to_upper().contains("GEM") or b.text.contains("$")) else Store.GOLD_ICON)
		var s := minf(b.size.y * 0.52, 30.0)
		r = Rect2(10.0, (b.size.y - s) / 2.0, s, s)
	var gt := b.get_global_transform_with_canvas()
	kick(b.get_tree(), t, Rect2(gt * r.position, r.size * gt.get_scale()), sell)

## Play it with a picture at a place on the screen (for pages that draw their own buttons).
static func kick(tree: SceneTree, t: Texture2D, r: Rect2, sell := false) -> void:
	if tree == null or t == null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	tree.root.add_child(layer)
	var p := TextureRect.new()
	p.texture = t
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.position = r.position
	p.size = r.size
	p.pivot_offset = r.size / 2.0
	layer.add_child(p)
	var tw := p.create_tween()
	tw.set_speed_scale(1.0 / slow)
	var home := r.position
	if sell:
		# a shake that dies out: right, left, right, home
		var a := r.size.x * 0.24
		for k in 4:
			var side := (1.0 if k % 2 == 0 else -1.0) * a * (1.0 - k * 0.24)
			tw.tween_property(p, "position:x", home.x + side, TIME / 5.0).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(p, "rotation", deg_to_rad(side / a * 10.0), TIME / 5.0)
		tw.tween_property(p, "position:x", home.x, TIME / 5.0).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(p, "rotation", 0.0, TIME / 5.0)
	else:
		# a hop with a tilt, landing with a small bounce
		tw.tween_property(p, "position:y", home.y - r.size.y * 0.55, TIME * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "rotation", deg_to_rad(-14.0), TIME * 0.4)
		tw.parallel().tween_property(p, "scale", Vector2(1.18, 1.18), TIME * 0.4)
		tw.tween_property(p, "position:y", home.y, TIME * 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(p, "rotation", 0.0, TIME * 0.6)
		tw.parallel().tween_property(p, "scale", Vector2.ONE, TIME * 0.6)
	tw.tween_callback(layer.queue_free)
