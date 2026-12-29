extends RefCounted
# Coordinates are in metres, with ground at y=0. Vehicles face -Z. Building
# doors and sign faces look towards +Z. Reuse this catalog across the race.

const Tour = preload("res://tour.gd")
const Geometry = preload("geometry.gd")
const Vegetation = preload("vegetation.gd")
const VehicleSpecs = preload("vehicle_specs.gd")
const Traffic = preload("traffic.gd")
const Contact = preload("contact.gdshader")
const Roadside = preload("roadside.gd")
const Buildings = preload("buildings.gd")
const Facade = preload("facade.gdshader")
const Wear = preload("res://surfaces/asphalt_02_rough_1k.jpg")
const Stone = preload("stone.gdshader")
const Terrain = preload("res://surfaces/rocky_terrain_02_diff_2k.jpg")
const Finish = preload("road_finish.gdshader")
const Bark = preload("bark.gdshader")
const Leaves = preload("leaves.gdshader")
const BranchAtlas = preload("branches.png")

var _meshes: Dictionary[String,ArrayMesh] = {}
var _builder := Thread.new()
var _facade := ShaderMaterial.new()
var _solid := ShaderMaterial.new()
var _contact := ShaderMaterial.new()
var _stone := ShaderMaterial.new()
var _bark := ShaderMaterial.new()
var _leaves := ShaderMaterial.new()


func _init() -> void:
	_solid.shader = Finish
	_facade.shader = Facade
	_facade.set_shader_parameter("wear",Wear)
	_contact.shader = Contact
	_stone.shader = Stone
	_stone.set_shader_parameter("rock",Terrain)
	_bark.shader = Bark
	_leaves.shader = Leaves
	_leaves.set_shader_parameter("leaves",BranchAtlas)


# Build only this course's car bodies during the countdown. Geometry and
# the result dictionary are private to the worker until it is joined.
func prepare_traffic(course: int) -> void:
	var jobs: Array[String] = []
	for art in VehicleSpecs.TRAFFIC_TYPES:
		var kind := VehicleSpecs.kind(course,art)
		if not _meshes.has(kind+"0"):
			jobs.append(kind)
	if not jobs.is_empty():
		_builder.start(_build_traffic.bind(jobs))

func _build_traffic(jobs: Array[String]) -> Dictionary[String,ArrayMesh]:
	var result: Dictionary[String,ArrayMesh] = {}
	for kind in jobs:
		for v in 2:
			result[kind+str(v)] = _build(kind,v)
	return result

func finish_traffic() -> void:
	if _builder.is_started():
		_meshes.merge(_builder.wait_to_finish())

func climate(route: int) -> void:
	finish_traffic()
	_solid.set_shader_parameter("night",Tour.night(route))
	_leaves.set_shader_parameter("snow",route==Tour.ALPS)
	_leaves.set_shader_parameter("autumn",route==Tour.KYOTO)
	_stone.set_shader_parameter("snow",route==Tour.ALPS)

func traffic_kind(course: int, art: int) -> String:
	finish_traffic()
	return VehicleSpecs.kind(course,art)


func make(kind: String, variant: int = 0) -> MeshInstance3D:
	var v := posmod(variant,8 if kind in ["sedan","pickup","truck","pine"] else 4)
	if kind in ["police", "barrier"]:
		v = 0
	elif VehicleSpecs.MODELS.has(kind):
		v = v%2
	elif kind in ["lamp", "chevron"]:
		v = v%2
	var key := kind+str(v)
	if not _meshes.has(key):
		_meshes[key] = _build(kind,v)
	var instance: MeshInstance3D = Traffic.RollingCar.new() if _meshes[key].has_meta(&"wheels") else MeshInstance3D.new()
	instance.name = key
	instance.mesh = _meshes[key]
	return instance


func _build(kind: String, v: int) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var solid := Geometry.new()
	var foliage: Geometry
	var shadow: Geometry
	var finish := _solid
	match kind:
		"house", "shop", "block", "barn", "tower":
			Buildings.new().build(kind,v,solid)
			finish = _facade
		"rock", "pole", "lamp", "barrier", "sign", "chevron":
			Roadside.new().build(kind,v,solid)
			if kind=="rock":
				finish = _stone
				var radius := 0.
				for p in solid.positions:
					radius = maxf(radius,Vector2(p.x,p.z).length())
				mesh.set_meta(&"radius",radius)
		_ when VehicleSpecs.MODELS.has(kind) or kind in ["sedan","truck"]:
			var car := Traffic.new()
			car.build(kind,v,solid)
			shadow = car.contact_shadow()
			mesh.set_meta(&"wheels",Vector3(car.wheel_front,car.wheel_back,car.width-.112))
		"pine", "oak", "palm", "bush":
			foliage = Vegetation.new().build(kind,v,solid)
			finish = _bark
		_:
			push_error("Unknown scenery type: "+kind)
	solid.append_to(mesh,finish)
	if foliage:
		foliage.append_to(mesh,_leaves)
	if shadow:
		shadow.append_to(mesh,_contact)
	return mesh
