extends Node
## Opt-in rewarded ads only. The player always chooses to watch; nothing is forced.
## Autoloaded as "Ads".
##
## Provider: when an ad network plugin is added to the Android export (for
## example Google AdMob), register it with set_provider(). Until then the game
## uses a short "test ad" screen so the flow can be played and tested.

signal finished(rewarded: bool)

var provider: Object = null  # needs: is_rewarded_ready() -> bool, show_rewarded(callback: Callable)
var showing := false

func set_provider(p: Object) -> void:
	provider = p

## Is there anything to offer? Apple's review refuses test screens, so iPhone and
## iPad show no ad buttons until a real ad network is set. "-- no_ads" shows the
## same thing on a computer.
func offered() -> bool:
	if provider != null:
		return true
	return OS.get_name() != "iOS" and not "no_ads" in OS.get_cmdline_user_args()

func ready_to_show() -> bool:
	if showing or not offered():
		return false
	if provider != null:
		return provider.is_rewarded_ready()
	return true

## Shows a rewarded ad, then calls cb(true) if the player watched it to the end.
func show_rewarded(cb: Callable) -> void:
	if showing:
		return
	if not offered():
		cb.call(false)
		return
	showing = true
	if provider != null:
		provider.show_rewarded(func(ok: bool): _done(ok, cb))
		return
	_test_ad(cb)

func _done(ok: bool, cb: Callable) -> void:
	showing = false
	if ok:
		Analytics.event("ad_reward")
	finished.emit(ok)
	cb.call(ok)

func _test_ad(cb: Callable) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.05, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_font_override("font", load("res://assets/fonts/alegreya_sans_medium.ttf"))
	bg.add_child(l)
	for s in range(3, 0, -1):
		l.text = "Test ad\n(a real ad plays here after release)\n\n%d" % s
		await get_tree().create_timer(1.0).timeout
	layer.queue_free()
	_done(true, cb)
