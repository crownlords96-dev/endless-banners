class_name Heaven3D
extends Ult3D
## Liu Che's ultimate, "Sword of Heaven": a sword three times his height falls out of the sky
## where the opponent stands and stays in the sand; as long as it stands, lightning goes down
## it and jumps to where he is. Every blow shows its ring first, so he can run out of it.

const SIZE := 6.6            # metres from point to pommel
const DEEP := 1.1           # ...of which this much is in the sand
const HIT := 2.1
const FALL := 0.24
const BOLTS := 4
const EVERY := 1.25
const WARN := 0.6
const ZAP := 1.15
const GOLD := Color(1.0, 0.82, 0.36)
const SKY := Color(0.55, 0.8, 1.0)

var blade: Node3D
var beam: MeshInstance3D
var beam_m: StandardMaterial3D
var pt := Vector3.ZERO
var spot := Vector3.ZERO     # of the next bolt
var bolts := 0
var fixed := false

static func raise(battle: Node, into: Node3D, who: Fighter3D, def: Dictionary, mine: bool, far: bool) -> Heaven3D:
	var s := Heaven3D.new()
	s.tint = GOLD
	s.begin(battle, into, who, def, mine, far)
	s.blade = (load(String(def["model"])) as PackedScene).instantiate()
	s.blade.scale = Vector3.ONE * SIZE
	s.blade.rotation.y = who.holder.rotation.y
	s.blade.visible = false
	s.add_child(s.blade)
	# the light it comes down in
	s.beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.75
	cm.bottom_radius = 0.95
	cm.height = 16.0
	cm.cap_top = false
	cm.cap_bottom = false
	s.beam.mesh = cm
	s.beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.beam_m = StandardMaterial3D.new()
	s.beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.beam_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	s.beam_m.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.0)
	s.beam.material_override = s.beam_m
	s.add_child(s.beam)
	s.pt = s.at_foe()
	Sfx.play("ult_rise")
	return s

func _process(dt: float) -> void:
	clock += dt
	if ended() and phase in ["come", "stand"]:
		unmark()
		beam.visible = false
		go("leave")
	match phase:
		"come":
			# it hangs over him and follows, slower and slower
			var k := clampf(clock / show_t, 0.0, 1.0)
			if not fixed:
				pt = pt.lerp(at_foe(), minf(1.0, dt * lerpf(9.0, 2.0, k)))
				if k >= 0.78:
					var to := settle(pt, clock - show_t * 0.78)
					if to != Vector3.INF:
						pt = to
						fixed = true
			mark(pt, HIT, k)
			beam.global_position = pt + Vector3(0, 8, 0)
			beam_m.albedo_color.a = 0.34 * k
			blade.visible = true
			blade.global_position = pt + Vector3(0, lerpf(12.0, 7.6, 1.0 - pow(1.0 - k, 2.0)), 0)
			if k >= 1.0 and fixed:
				go("fall")
				Sfx.play("swing_heavy")
		"fall":
			var k := clampf(clock / FALL, 0.0, 1.0)
			blade.global_position = pt + Vector3(0, lerpf(7.6, -DEEP, k * k), 0)
			if k >= 1.0:
				_struck()
		"stand":
			beam_m.albedo_color.a = move_toward(beam_m.albedo_color.a, 0.0, dt * 0.8)
			_lightning(dt)
		"leave":
			# drawn back up into the sky
			var k := clampf(clock / 0.7, 0.0, 1.0)
			blade.global_position = pt + Vector3(0, lerpf(-DEEP, 15.0, k * k), 0)
			if clock < 0.05:
				Bits3D.dirt(world, pt, 14, 1.4)
			if k >= 1.0:
				queue_free()

func _struck() -> void:
	unmark()
	go("stand")
	Sfx.play("ult_boom")
	Sfx.play("boss_slam")
	Sfx.play("hit_heavy")
	war.shake = maxf(war.shake, 0.7)
	Bits3D.rocks(world, pt, 2.3, 12)
	Bits3D.dirt(world, pt, 30, 2.2)
	Bits3D.ring(world, pt, GOLD, 6.0, 0.6)
	Bits3D.shell(world, pt + Vector3(0, 0.4, 0), GOLD, 3.0, 0.4)
	Bits3D.sparks(world, pt + Vector3(0, 0.5, 0), Vector3.UP, GOLD, 26, 9.0)
	war._volley_hits(f, pt, HIT, float(u["mult"]), float(u["down"]))

func _lightning(_dt: float) -> void:
	if bolts >= BOLTS:
		unmark()
		if clock > EVERY * 0.7:
			go("leave")
		return
	if clock < EVERY - WARN:
		spot = at_foe()
		return
	var k := (clock - (EVERY - WARN)) / WARN
	if k < 0.55:
		spot = spot.lerp(at_foe(), 0.2)
	mark(spot, ZAP, k)
	if k < 1.0:
		return
	var to := settle(spot, clock - EVERY)
	if to == Vector3.INF:
		return
	unmark()
	clock = 0.0
	bolts += 1
	# down the sword first, then across to him
	var top := pt + Vector3(0, SIZE - DEEP - 0.3, 0)
	Bits3D.bolt(world, to, SKY, 8.0)
	_arc(top, to + Vector3(0, 0.1, 0))
	Bits3D.sparks(world, top, Vector3.UP, SKY, 14, 6.0)
	Sfx.play("thunder")
	Sfx.play("quake")
	war.shake = maxf(war.shake, 0.35)
	war._volley_hits(f, to, ZAP + 0.15, float(u["zap"]))

func _arc(a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Bits3D._bolt_mesh(a, b, 8, 0.16, 0.5)
	mi.material_override = Bits3D._glow(Color(0.85, 0.95, 1.0, 1.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
	mi.global_position = Vector3.ZERO
	var tw := mi.create_tween()
	tw.tween_interval(0.09)
	tw.tween_callback(func(): mi.mesh = Bits3D._bolt_mesh(a, b, 8, 0.12, 0.5))
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, 0.14)
	tw.tween_callback(mi.queue_free)
