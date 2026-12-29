extends MultiMeshInstance3D
## A world-space volume moves with the camera. Its drops stay fixed to
## their own trajectories when the player brakes or changes direction.
const Tour := preload("res://tour.gd")
const Road := preload("road.gd")
const COUNT := 1840
var enabled := true
var _surface := ShaderMaterial.new()
var _snow := false
var _selected := false

func _init() -> void:
	hide()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-17.,-9.,-17.),Vector3(34.,18.,34.))
	_surface.shader = preload("precipitation.gdshader")
	material_override = _surface

func _seed() -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 7152
	for i in COUNT:
		multimesh.set_instance_transform(i,Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))

func select(track: int) -> void:
	hide()
	_selected = track in [Tour.TOKYO,Tour.ALPS,Tour.LONDON]
	if not _selected:
		return
	if not multimesh:
		_seed()
	_snow = track==Tour.ALPS
	_surface.set_shader_parameter("snow",_snow)

# The road ring places the player at index 12..14. A portal within the
# field of view clips the flakes on its covered side, even on a slope.
static func portal(road: Road) -> Vector4:
	for i in range(5,22):
		var inside := road.tiles[i][11]==3
		if inside==(road.tiles[i-1][11]==3):
			continue
		# The roof ends at the last covered profile. Both portals are
		# vertical even where the road itself is pitched.
		var j := i if inside else i-1
		var axis := Vector3(sin(road.angle[j]),0.,-cos(road.angle[j]))
		if inside:
			axis = -axis
		return Vector4(axis.x,axis.y,axis.z,-axis.dot(road.center[j]))
	return Vector4(0.,0.,0.,-1. if road.tiles[12][11]==3 else 1.)

func update(road: Road, camera: Camera3D, clock: float, velocity: Vector3) -> void:
	if not enabled or not _selected:
		hide()
		return
	var boundary := portal(road) if _snow else Vector4(0.,0.,0.,1.)
	if boundary==Vector4(0.,0.,0.,-1.):
		hide()
		return
	show()
	position = camera.position
	_surface.set_shader_parameter("seconds",clock)
	_surface.set_shader_parameter("velocity",velocity)
	_surface.set_shader_parameter("portal",boundary)
