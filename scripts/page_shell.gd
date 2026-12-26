class_name PageShell
extends RefCounted
## Full-screen pages for the lobby buttons (Yahya, Dec 16: no more popup windows).
##
## Every window listed in PAGES opens as a whole page while the player is in the
## lobby: its own backdrop picture, a top bar with a back button, the page name and
## the gold/gem pills, and the window's content filling the screen under the bar.
## main.begin_win() calls main._page_shell_apply(), which reads this file.
##
## Other code opens a page like this (it is the same as setting main.panel and
## calling main.begin_win(true), plus an optional title and backdrop):
##     var box := PageShell.open(main, "arena", "Arena", "res://assets/art/pages/arena_bg.jpg")
##     main.add(my_content)   # or box.add_child(...)
## Backdrop pictures: res://assets/art/pages/<page>_bg.jpg (or .png) is used when it
## exists; otherwise the lobby's city picture, darkened.

## page id (main.panel) -> name shown in the top bar.
const PAGES := {
	"hero": "Hero", "profile": "Profile", "cmdr": "Commander", "poses": "Victory Poses",
	"smith": "Smith", "shop": "Merchant", "skills": "Skills",
	"armory": "Armory", "arm_detail": "Armory", "quests": "Daily", "arena": "Arena",
	"bag": "Bag", "wardrobe": "Style", "style_shop": "Style Shop",
	"chat": "Chat", "dm": "Chat", "player": "Player", "mail": "Mail",
}

## Sub-pages whose back button returns to their parent page, not to the lobby.
const BACK := {"arm_detail": "v_armory", "dm": "v_chat", "competition": "v_arena", "events": "_events_back", "arena": "_arena_close"}

## Height of the top bar in screen pixels.
const BAR_H := 46

## Titles and backdrops given to open() (they win over PAGES and the default picture).
static var custom := {}

## Open (or rebuild) a full page. Returns the box the page's content goes in.
static func open(main: Node, id: String, title := "", bg := "") -> VBoxContainer:
	var c := {}
	if title != "":
		c["title"] = title
	if bg != "":
		c["bg"] = bg
	if c.is_empty():
		custom.erase(id)
	else:
		custom[id] = c
	main.set("panel", id)
	main.call("begin_win", true)
	return main.get("win_box")

## Is this window shown as a full page?
static func is_page(id: String) -> bool:
	return PAGES.has(id) or custom.has(id)

static func title_of(id: String) -> String:
	return String(custom.get(id, {}).get("title", PAGES.get(id, id.capitalize())))

## The page's own backdrop, or "" for the default (lobby city).
static func bg_of(id: String) -> String:
	var p := String(custom.get(id, {}).get("bg", ""))
	if p != "" and ResourceLoader.exists(p):
		return p
	for ext in ["jpg", "png", "webp"]:
		var f := "res://assets/art/pages/%s_bg.%s" % [id, ext]
		if ResourceLoader.exists(f):
			return f
	return ""

## Name of the main.gd function the back button calls ("" = close to the lobby).
static func back_of(id: String) -> String:
	return String(BACK.get(id, ""))
