extends Node3D
## Common skeleton and limb solver for clothed actors in bike or street space.

const Body = preload("rider_mesh.gd")
const FIST := Vector3(0, -.058, .005)
static var _binding: Skin
var _rig := Skeleton3D.new()
var _model := MeshInstance3D.new()


func _install(mesh: ArrayMesh) -> void:
	if _binding == null:
		_binding = Skin.new()
		for i in Body.BONES:
			_binding.add_bind(i, Transform3D(Basis.IDENTITY, -Body.rest(i)))
	if _rig.get_parent() == null:
		add_child(_rig)
		for i in Body.BONES:
			_rig.add_bone("joint_%d" % i)
			_rig.set_bone_rest(i, Transform3D(Basis.IDENTITY, Body.rest(i)))
		_rig.add_child(_model)
		_model.skeleton = NodePath("..")
		_model.skin = _binding
		_model.custom_aabb = AABB(Vector3(-1.3, -.45, -1.35), Vector3(2.6, 2.65, 2.7))
	_model.mesh = mesh


func _joint(bone: int, p: Vector3, basis: Basis) -> void:
	_rig.set_bone_pose(bone, Transform3D(basis, p))


# Solve a chain with an elbow/knee pole. The extra bone at the bend keeps the
# rigid cap on the angle bisector and maintains the joint volume when tucked.
func _limb(side: int, arm: bool, origin: Vector3, target: Vector3, pole: Vector3,
		end_rotation: Basis) -> Vector3:
	var a := Body.UPPER_ARM if arm else Body.UPPER_LEG
	var b := Body.LOWER_ARM + FIST.length() if arm else Body.LOWER_LEG
	if arm:
		target += end_rotation * FIST
	var bone := side + (Body.ARM if arm else Body.THIGH)
	var vector := target - origin
	var d := clampf(vector.length(), absf(a - b) + .01, a + b - .001)
	var along := vector.normalized()
	if along.is_zero_approx():
		along = Vector3.DOWN
	var bend := pole.slide(along).normalized()
	if bend.is_zero_approx():
		bend = along.cross(Vector3.UP if absf(along.y) < .98 else Vector3.RIGHT).normalized()
	var x := (bend.cross(along) if arm else along.cross(bend)).normalized()
	var split := (a * a - b * b + d * d) / (2.0 * d)
	var mid := origin + along * split + bend * sqrt(maxf(0.0, a * a - split * split))
	var end := origin + along * d
	var top := (origin - mid).normalized()
	var bottom := (mid - end).normalized()
	var joint := end
	if arm:
		# Clamp wrist flexion while preserving the exact contact point on the grip.
		var flex := end_rotation.y.angle_to(bottom)
		var axis := end_rotation.y.cross(bottom)
		if flex > .43 and axis.length_squared() > .000001:
			end_rotation = Basis(axis.normalized(), flex - .43) * end_rotation
		joint -= end_rotation * FIST
		bottom = (mid - joint).normalized()
	var center := (top + bottom).normalized()
	var lower_x := x.slide(bottom).normalized()
	var middle_x := x.slide(center).normalized()
	_joint(bone, origin, Basis(x, top, x.cross(top)))
	_joint(bone + 1, mid, Basis(middle_x, center, middle_x.cross(center)))
	_joint(bone + 2, mid, Basis(lower_x, bottom, lower_x.cross(bottom)))
	_joint(bone + 3, joint, end_rotation)
	return end


func _window(x: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, x) * (1.0 - smoothstep(c, d, x))
