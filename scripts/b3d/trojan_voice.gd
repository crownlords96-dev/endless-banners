class_name TrojanVoice
extends Node
## Team voice for the Trojan Horse (Yahya, Jan 2 2027): one tap opens the microphone, one tap shuts it. What
## he says is made small (16 kHz, 4 bits a sample, 8 kB a second, nothing at all while he is silent) and
## handed to `send`; what the team says comes in by `hear`. Nothing is ever kept or written down.
## `send` is empty until there are online rooms: today the button only shows that he is heard.
##
## The store builds do not ask for the microphone yet: RECORD_AUDIO in export_presets.cfg and the privacy
## pages come together with the online rooms.

const RATE := 16000
const PIECE := 640             # samples in one packet: 40 ms
const GATE := 0.012            # quieter than this is the room, not he
const HANG := 0.35             # a word's end is not cut
const STEPS := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const MOVE := [-1, -1, -1, -1, 2, 4, 6, 8]

var on := false
var level := 0.0               # how loud he is now, 0..1
var talking := false
var send := Callable()         # (packet: PackedByteArray)
var mates := {}                # who -> {player, play, quiet (seconds), muted}
var _mic: AudioStreamPlayer
var _cap: AudioEffectCapture
var _rest := PackedFloat32Array()
var _at := 0.0
var _sum := 0.0
var _n := 0
var _open := 0.0
var _enc := [0, 0]

## Is there a microphone the game may use on this device?
static func allowed() -> bool:
	return not (OS.get_name() in ["Android", "iOS"]) or OS.get_granted_permissions().has("android.permission.RECORD_AUDIO")

func toggle() -> bool:
	if on:
		shut()
	else:
		open()
	return on

func open() -> void:
	if on:
		return
	ProjectSettings.set_setting("audio/driver/enable_input", true)    # read when the stream starts
	if OS.get_name() == "Android" and not allowed():
		OS.request_permission("android.permission.RECORD_AUDIO")
		if not allowed():
			return
	if _cap == null:
		# a bus nobody hears: he must not hear himself
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, "TrojanMic")
		AudioServer.set_bus_mute(i, true)
		_cap = AudioEffectCapture.new()
		_cap.buffer_length = 0.5
		AudioServer.add_bus_effect(i, _cap)
		_mic = AudioStreamPlayer.new()
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = "TrojanMic"
		add_child(_mic)
	_cap.clear_buffer()
	_mic.play()
	on = true

func shut() -> void:
	on = false
	talking = false
	level = 0.0
	_rest.clear()
	_open = 0.0
	if _mic != null:
		_mic.stop()

func _exit_tree() -> void:
	shut()
	var i := AudioServer.get_bus_index("TrojanMic")
	if i > 0:
		AudioServer.remove_bus(i)

func _process(dt: float) -> void:
	if on and _cap != null:
		var n := _cap.get_frames_available()
		if n > 0:
			take(_cap.get_buffer(n), AudioServer.get_mix_rate())
	talking = on and _open > 0.0
	level = move_toward(level, 0.0, dt * 2.5)
	for m: Dictionary in mates.values():
		m["quiet"] = float(m["quiet"]) + dt

## Raw sound from the microphone: down to 16 kHz by averaging, then out in pieces while he speaks.
func take(raw: PackedVector2Array, rate: float) -> void:
	var step := RATE / rate
	for v in raw:
		_sum += (v.x + v.y) * 0.5
		_n += 1
		_at += step
		if _at >= 1.0:
			_at -= 1.0
			_rest.append(_sum / _n)
			_sum = 0.0
			_n = 0
	while _rest.size() >= PIECE:
		var p := _rest.slice(0, PIECE)
		_rest = _rest.slice(PIECE)
		var e := 0.0
		for s in p:
			e += s * s
		e = sqrt(e / PIECE)
		level = maxf(level, clampf(e * 6.0, 0.0, 1.0))
		if e > GATE:
			_open = HANG
		if _open > 0.0 and send.is_valid():
			send.call(pack(p, _enc))
		_open = maxf(0.0, _open - float(PIECE) / RATE)

## IMA ADPCM: two bytes where it stands, one for the step, then two samples in each byte.
static func pack(p: PackedFloat32Array, st: Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(3 + p.size() / 2)
	out.encode_s16(0, st[0])
	out[2] = st[1]
	for i in p.size():
		var step: int = STEPS[st[1]]
		var d := int(clampf(p[i], -1.0, 1.0) * 32767.0) - int(st[0])
		var c := 0
		if d < 0:
			c = 8
			d = -d
		c |= mini(7, d * 4 / step)
		_walk(c, st)
		var b := 3 + i / 2
		out[b] = out[b] | (c if i % 2 == 0 else c << 4)
	return out

static func _walk(c: int, st: Array) -> void:
	var step: int = STEPS[st[1]]
	var d := (2 * (c & 7) + 1) * step / 8
	st[0] = clampi(int(st[0]) + (-d if c & 8 else d), -32768, 32767)
	st[1] = clampi(int(st[1]) + int(MOVE[c & 7]), 0, 88)

static func unpack(b: PackedByteArray) -> PackedVector2Array:
	var out := PackedVector2Array()
	if b.size() < 4 or b.size() > 3 + PIECE or b[2] > 88:      # from the net: never trusted
		return out
	var st := [b.decode_s16(0), int(b[2])]
	out.resize((b.size() - 3) * 2)
	for i in out.size():
		_walk((b[3 + i / 2] >> (4 if i % 2 else 0)) & 15, st)
		var v := float(st[0]) / 32768.0
		out[i] = Vector2(v, v)
	return out

## A piece of a team-mate's voice has come.
func hear(who: String, b: PackedByteArray) -> void:
	var m: Dictionary = mates.get(who, {})
	if m.is_empty():
		var g := AudioStreamGenerator.new()
		g.mix_rate = RATE
		g.buffer_length = 0.4
		var p := AudioStreamPlayer.new()
		p.stream = g
		p.volume_db = 2.0
		add_child(p)
		p.play()
		m = {"player": p, "play": p.get_stream_playback(), "quiet": 9.0, "muted": false}
		mates[who] = m
	if m["muted"] or not Data.sound_on:
		return
	m["quiet"] = 0.0
	var s := unpack(b)
	var play: AudioStreamGeneratorPlayback = m["play"]
	if play != null and play.can_push_buffer(s.size()):       # too much at once: the oldest wins, no growing delay
		play.push_buffer(s)

func mute(who: String, yes: bool) -> void:
	if mates.has(who):
		mates[who]["muted"] = yes

func speaks(who: String) -> bool:
	return mates.has(who) and float(mates[who]["quiet"]) < 0.3
