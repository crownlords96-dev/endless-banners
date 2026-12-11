class_name Birds
extends RefCounted
## Small flying birds for the village and the world map.
## Each bird flaps through an 8-frame wing cycle (up, down and back), drawn
## pixel by pixel so it stays crisp at any zoom. A flock keeps its own state:
## call update() every frame and draw() from a _draw() / draw signal.

# Pixel art, 14 x 11, bird facing right, centre at column 7 / row 5.
# d dark, b back, c belly, h head, e eye, k beak, w wing, l feather tips.
const BODY := {
	4: "..........hh..",
	5: "ddbbbbbbbbhhek",
	6: ".dccccccbbhh..",
}
# the 8-frame wing beat: up high, up, half up, level, down, down low, back, rising
const WINGS := [
	{0: "....ll........", 1: "....lww.......", 2: "...lwww.......", 3: "...wwwww......"},
	{1: ".....ll.......", 2: "....lwww......", 3: "...wwwwww....."},
	{2: "......lll.....", 3: "...wwwwwww...."},
	{4: "..lwwwwww.....", 5: "...wwwwww....."},
	{7: "...wwwwww.....", 8: "....wwww......", 9: ".....wl......."},
	{7: "...wwwwww.....", 8: "...wwwww......", 9: "...www........", 10: "...ll........."},
	{7: "....wwwww.....", 8: ".....ll......."},
	{2: ".....ll.......", 3: "....wwww......"},
]

var birds: Array = []
var area := Rect2(0, 0, 512, 416)
var px := 1.0          # size of one bird pixel
var shadows := true

func _init(a: Rect2, pixel: float = 1.0, count: int = 3) -> void:
	area = a
	px = pixel
	for i in count:
		birds.append(_spawn(randf() * area.size.x))

func _spawn(x0: float = -1.0) -> Dictionary:
	var right := randf() < 0.5
	var x := x0 if x0 >= 0.0 else (area.position.x - 20.0 * px if right else area.end.x + 20.0 * px)
	if x0 >= 0.0:
		x += area.position.x
	return {
		"x": x, "y": area.position.y + randf() * area.size.y,
		"dir": 1.0 if right else -1.0,
		"spd": randf_range(22.0, 38.0) * px,
		"ph": randf() * 8.0,
		"rate": randf_range(10.0, 14.0),     # frames per second while flapping
		"glide": 0.0,
		"alt": randf_range(14.0, 26.0) * px,  # height above its shadow
		"col": randi() % 3,
	}

func update(delta: float) -> void:
	for i in birds.size():
		var b: Dictionary = birds[i]
		b["x"] += b["dir"] * b["spd"] * delta
		b["y"] += sin(b["x"] * 0.02 / px) * 6.0 * px * delta
		# every so often a bird stops beating and glides with wings out
		if b["glide"] > 0.0:
			b["glide"] -= delta
		else:
			b["ph"] += b["rate"] * delta
			if randf() < delta * 0.25:
				b["glide"] = randf_range(0.5, 1.2)
		if b["x"] < area.position.x - 40.0 * px or b["x"] > area.end.x + 40.0 * px:
			birds[i] = _spawn()

const COLS := [
	[Color("#3a2a22"), Color("#6e4a34"), Color("#e8d4b0"), Color("#f2b03a")],   # sparrow
	[Color("#2a2a3a"), Color("#4c5470"), Color("#d8dce8"), Color("#f2b03a")],   # swallow
	[Color("#2e3a26"), Color("#7a6a52"), Color("#4fa35a"), Color("#f2c14e")],   # wild duck
]

func draw_shadows(ci: CanvasItem) -> void:
	if not shadows:
		return
	for b in birds:
		var s := Vector2(floorf(b["x"]), floorf(b["y"] + b["alt"]))
		ci.draw_rect(Rect2(s.x - 3 * px, s.y, 7 * px, 2 * px), Color(0.16, 0.11, 0.3, 0.28))

func draw(ci: CanvasItem) -> void:
	for b in birds:
		var f := 3 if b["glide"] > 0.0 else int(b["ph"]) % 8
		draw_bird(ci, Vector2(floorf(b["x"]), floorf(b["y"])), f, b["dir"], COLS[b["col"]], px)

## One bird facing dir (1 = right) at frame f (0..7). p = size of one pixel.
static func draw_bird(ci: CanvasItem, at: Vector2, f: int, dir: float, c: Array, p: float) -> void:
	var pal := {
		"d": c[0], "b": (c[0] as Color).lerp(c[1], 0.5), "w": c[1], "l": (c[1] as Color).lightened(0.25),
		"c": c[2], "h": c[2], "e": Color("#111018"), "k": c[3],
	}
	_rows(ci, at, BODY, pal, dir, p)
	_rows(ci, at, WINGS[f % 8], pal, dir, p)

static func _rows(ci: CanvasItem, at: Vector2, rows: Dictionary, pal: Dictionary, dir: float, p: float) -> void:
	for r in rows:
		var line: String = rows[r]
		for i in line.length():
			var ch := line[i]
			if ch == ".":
				continue
			var x := (i - 7) * dir
			if dir < 0:
				x -= 1
			ci.draw_rect(Rect2(at.x + x * p, at.y + (int(r) - 5) * p, p, p), pal[ch])
