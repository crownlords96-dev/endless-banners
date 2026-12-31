class_name Upright3D
extends Node3D
## Keeps a held shield's emblem upright. The shield hangs on the hand bone, so the wrist
## rolls it: the emblem lay on its side whenever the forearm stood up (run, second idle).
## This node sits between the bone's pivot and the shield and turns the shield about its
## own face so the emblem's top stays as near to world up as the face allows.
## `face` and `top` are in the pivot's space: the way the front looks, the emblem's top.

var face := Vector3(1, 0, 0)
var top := Vector3(0, -1, 0)
var _roll := 0.0

func _ready() -> void:
	process_priority = 100   # after the animation has moved the bones

func _process(delta: float) -> void:
	var piv := get_parent() as Node3D
	if piv == null:
		return
	var b := piv.global_basis.orthonormalized()
	var n := (b * face).normalized()
	var want := Vector3.UP - n * n.dot(Vector3.UP)
	# a shield lying flat (held overhead) has no upright: keep the last turn
	if want.length() > 0.3:
		var goal := (b * top).normalized().signed_angle_to(want.normalized(), n)
		_roll = lerp_angle(_roll, goal, clampf(delta * 14.0, 0.0, 1.0))
	basis = Basis(face.normalized(), _roll)
