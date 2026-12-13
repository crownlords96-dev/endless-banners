extends Node
## Usage stats through Firebase Analytics (godotx_firebase Android plugin).
## Tells us where players stop: which stage, which class, which screen.
## No names, chat or save data are sent: only the event names below and
## small numbers. Off switch: Settings > Usage stats (Data.stats_on).
## Without the plugin (desktop, web, smoke tests) events are only kept in
## `recent` so tests can check them.

var core: Object = null
var fa: Object = null
var ready_ok := false
var queue: Array = []          # events logged before Firebase finished starting
var recent: Array = []         # last events, for tests and the debug log
var _screen := ""
var _t0 := 0                   # battle start, msec

func _ready() -> void:
	if Engine.has_singleton("GodotxFirebaseCore") and Engine.has_singleton("GodotxFirebaseAnalytics"):
		core = Engine.get_singleton("GodotxFirebaseCore")
		fa = Engine.get_singleton("GodotxFirebaseAnalytics")
		core.core_initialized.connect(_on_core)
		fa.analytics_initialized.connect(_on_fa)
		core.initialize()

func _on_core(ok: bool) -> void:
	if ok and fa != null:
		fa.initialize()

func _on_fa(ok: bool) -> void:
	ready_ok = ok
	if not ok:
		return
	set_enabled(Data.stats_on)
	for q in queue:
		fa.log_event(q[0], q[1])
	queue.clear()

## Turns collection on or off (Settings), also inside Firebase.
func set_enabled(on: bool) -> void:
	if fa != null and ready_ok and fa.has_method("set_analytics_collection_enabled"):
		fa.set_analytics_collection_enabled(on)

## Logs one event. Values are sent as text (what the plugin takes).
func event(name: String, params := {}) -> void:
	if not Data.stats_on:
		return
	var p := {}
	for k in params:
		p[String(k)] = str(params[k])
	recent.append([name, p])
	if recent.size() > 40:
		recent.pop_front()
	if fa == null:
		return
	if ready_ok:
		fa.log_event(name, p)
	elif queue.size() < 50:
		queue.append([name, p])

## A window or view the player opened (only when it changes).
func screen(name: String) -> void:
	if name == "" or name == _screen:
		return
	_screen = name
	event("screen_open", {"screen": name})

func _hero() -> Dictionary:
	if Data.S == null:
		return {}
	return {"cls": Data.S.get("cls", ""), "lvl": int(Data.S.get("lvl", 1))}

func battle_start(stage: int, arena := false) -> void:
	_t0 = Time.get_ticks_msec()
	var p := _hero()
	p["stage"] = stage
	p["arena"] = 1 if arena else 0
	event("battle_start", p)

func battle_end(stage: int, win: bool, arena := false) -> void:
	var p := _hero()
	p["stage"] = stage
	p["win"] = 1 if win else 0
	p["arena"] = 1 if arena else 0
	p["secs"] = int((Time.get_ticks_msec() - _t0) / 1000)
	event("battle_end", p)

func has(name: String) -> bool:
	for r in recent:
		if r[0] == name:
			return true
	return false
