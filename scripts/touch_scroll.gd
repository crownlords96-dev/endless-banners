extends Control
## Natural touch scrolling for every list inside the open window: drag anywhere
## (also when the finger starts on a button), fling with momentum, soft
## stretch at the ends. A press that turns into a drag never fires the button.
## Scroll bars become a thin indicator that fades out when idle, and a small
## bouncing chevron shows that a list continues below.

const DEADZONE := 12.0
const FRICTION := 4.5        # momentum decay per second
const EDGE_PULL := 0.35      # how far you can pull past an end, as a fraction of the drag

var area: Control            # only ScrollContainers under this control are handled
var main_scroll: ScrollContainer
var _sc: ScrollContainer     # the list being dragged
var _press := Vector2.INF
var _last := Vector2.ZERO
var _dragging := false
var _vel := 0.0
var _fling: ScrollContainer
var _stretch := 0.0          # visual pull past an end (px)
var _idle := {}              # scroll container -> seconds since it moved
var _t := 0.0
var _ignore := false         # our own synthetic motion event
var drag_ended_ms := -100000

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## True for a moment after a drag, so button callbacks can ignore the release.
func just_dragged() -> bool:
	return _dragging or Time.get_ticks_msec() - drag_ended_ms < 120

func _lists() -> Array:
	if area == null or not area.is_visible_in_tree():
		return []
	return area.find_children("*", "ScrollContainer", true, false).filter(
		func(s): return (s as Control).is_visible_in_tree() and (s as ScrollContainer).vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED)

func _list_at(p: Vector2) -> ScrollContainer:
	var best: ScrollContainer = null
	for s in _lists():
		var sc: ScrollContainer = s
		if sc.get_global_rect().has_point(p) and _max(sc) > 0.0:
			best = sc  # find_children is depth-first, so a later hit is nested deeper
	return best

func _max(sc: ScrollContainer) -> float:
	var bar := sc.get_v_scroll_bar()
	var m := maxf(0.0, bar.max_value - bar.page)
	# the bar can keep the last page's height for a while: trust the content's size
	if sc.get_child_count() > 0 and sc.get_child(0) is Control:
		var c := sc.get_child(0) as Control
		m = minf(m, maxf(0.0, c.get_combined_minimum_size().y - sc.size.y))
	return m

func _input(ev: InputEvent) -> void:
	if _ignore:
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_sc = _list_at(ev.position)
			_press = ev.position if _sc != null else Vector2.INF
			_last = ev.position
			_dragging = false
			_vel = 0.0
			_fling = null
		else:
			if _dragging:
				drag_ended_ms = Time.get_ticks_msec()
				_fling = _sc
			_dragging = false
			_press = Vector2.INF
	elif ev is InputEventMouseMotion and _press != Vector2.INF and _sc != null and is_instance_valid(_sc):
		if not _dragging and absf(ev.position.y - _press.y) > DEADZONE and absf(ev.position.y - _press.y) > absf(ev.position.x - _press.x):
			_dragging = true
			_cancel_press()
		if _dragging:
			var dy: float = ev.position.y - _last.y
			_last = ev.position
			_scroll_by(_sc, -dy)
			var dt := maxf(get_process_delta_time(), 0.008)
			_vel = lerpf(_vel, -dy / dt, 0.4)
			get_viewport().set_input_as_handled()

## Move the pointer far away for the control under the finger, so the button
## it pressed is no longer "pressed inside" and its release does nothing.
func _cancel_press() -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(-10000, -10000)
	mm.global_position = mm.position
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	_ignore = true
	get_viewport().push_input(mm)
	_ignore = false

func _scroll_by(sc: ScrollContainer, d: float) -> void:
	var mx := _max(sc)
	var want := sc.scroll_vertical + d + (_stretch if sc == main_scroll else 0.0)
	if want < 0.0:
		_stretch = want * EDGE_PULL
		sc.scroll_vertical = 0
	elif want > mx:
		_stretch = (want - mx) * EDGE_PULL
		sc.scroll_vertical = int(mx)
	else:
		_stretch = 0.0
		sc.scroll_vertical = int(roundf(want))
	_stretch = clampf(_stretch, -60.0, 60.0)
	_idle[sc] = 0.0

func _process(delta: float) -> void:
	_t += delta
	if _fling != null and is_instance_valid(_fling) and not _dragging:
		if absf(_vel) > 20.0:
			var before := _fling.scroll_vertical
			_scroll_by(_fling, _vel * delta)
			_vel *= exp(-FRICTION * delta)
			if _fling.scroll_vertical == before:
				_vel = 0.0
		else:
			_fling = null
	if not _dragging:
		_stretch = lerpf(_stretch, 0.0, minf(1.0, delta * 14.0))
	# rubber stretch: the window content slides a little past the end and springs back
	if main_scroll != null and main_scroll.get_child_count() > 0:
		var c := main_scroll.get_child(0) as Control
		if c != null and (absf(_stretch) > 0.01 or absf(c.position.y + main_scroll.scroll_vertical) > 0.01):
			c.position.y = -main_scroll.scroll_vertical - _stretch
	# thin scroll indicators fade out when a list rests
	for s in _lists():
		var sc: ScrollContainer = s
		sc.scroll_deadzone = 100000  # the built-in drag is replaced by ours
		_idle[sc] = float(_idle.get(sc, 9.0)) + delta
		var bar := sc.get_v_scroll_bar()
		var target := 0.85 if float(_idle[sc]) < 0.9 else 0.0
		bar.modulate.a = move_toward(bar.modulate.a, target, delta * 3.0)
	for k in _idle.keys():
		if not is_instance_valid(k):
			_idle.erase(k)
	queue_redraw()

func _draw() -> void:
	# a soft bouncing chevron at the bottom of the window while more lies below
	if main_scroll == null or not main_scroll.is_visible_in_tree():
		return
	var mx := _max(main_scroll)
	var left := mx - main_scroll.scroll_vertical
	if mx <= 0.0 or left < 40.0:
		return
	var r := main_scroll.get_global_rect()
	var a := clampf(left / 200.0, 0.0, 1.0) * 0.8
	var c := Vector2(r.position.x + r.size.x * 0.5, r.end.y - 18.0 + sin(_t * 4.0) * 4.0) - get_global_rect().position
	var w := 11.0
	for i in 2:
		var y := c.y + i * 7.0
		draw_polyline(PackedVector2Array([Vector2(c.x - w, y - 5), Vector2(c.x, y + 3), Vector2(c.x + w, y - 5)]), Color(1, 1, 1, a * (1.0 - i * 0.35)), 3.0, true)
