extends Node3D
## Keep the skyline compass-aligned and beyond the 72-section road window.
## The mesh follows the rider, so the distant texture uses mountain coordinates.
const Tour := preload("res://tour.gd")
const Rock := preload("res://scenery/cliff_side_diff_2k.jpg")
const Grass := preload("res://surfaces/withered_grass_diff_2k.jpg")
const Shale := preload("hills.gdshader")
const VALLEYS := ["897c54","344f39","597240","9c7d3c","838450"]
const SUMMITS := ["796c5d","65796f","777d6c","947452","7e7869"]
const AIR := ["9fb7cd","93a9b4","acbfd0","b8b6b0","a2baca"]
const SIDES := 896
const ROWS := 42
var _ridge := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _noise := FastNoiseLite.new()
var _ranges: Dictionary[int,ArrayMesh] = {}
var _directions := PackedVector2Array()
var _indices := PackedInt32Array()

func _init() -> void:
	_material.shader = Shale
	_material.set_shader_parameter("rock",Rock)
	_material.set_shader_parameter("grass",Grass)
	_ridge.material_override = _material
	_ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ridge)
	_noise.frequency = .0048
	_noise.fractal_octaves = 4
	_noise.fractal_gain = .42

func _grid() -> void:
	_directions.resize(SIDES)
	for i in SIDES:
		_directions[i] = Vector2.from_angle(TAU*i/SIDES)
	_indices.resize((ROWS-1)*SIDES*6)
	for j in (ROWS-1)*SIDES:
		var k := j+1 if (j+1)%SIDES else j+1-SIDES
		var n := j*6
		_indices[n] = j
		_indices[n+1] = j+SIDES
		_indices[n+2] = k+SIDES
		_indices[n+3] = j
		_indices[n+4] = k+SIDES
		_indices[n+5] = k

func select(course: int, route := -1) -> void:
	_material.set_shader_parameter("valley",Color(VALLEYS[course]))
	_material.set_shader_parameter("summit",Color(SUMMITS[course]))
	_material.set_shader_parameter("air",Color(AIR[course]))
	_material.set_shader_parameter("snow",route==Tour.ALPS)
	_material.set_shader_parameter("mist",route==Tour.ZHANGJIAJIE)
	if route in [Tour.TOKYO,Tour.SHANGHAI]:
		_material.set_shader_parameter("air",Color("203968"))
	elif route==Tour.VEGAS:
		_material.set_shader_parameter("air",Color("a66478"))
	elif route==Tour.ALPS:
		_material.set_shader_parameter("air",Color("c3dbef"))
	elif route in [Tour.MOROCCO,Tour.DUNHUANG]:
		_material.set_shader_parameter("air",Color("df9b70"))
		_material.set_shader_parameter("valley",Color("dd8146"))
		_material.set_shader_parameter("summit",Color("bb6243"))
	if route==Tour.LONDON:
		_material.set_shader_parameter("air",Color("79889c"))
	elif route==Tour.DUBAI:
		_material.set_shader_parameter("air",Color("efc699"))
		_material.set_shader_parameter("valley",Color("e5b06e"))
	elif route==Tour.ICELAND:
		_material.set_shader_parameter("air",Color("204271"))
		_material.set_shader_parameter("valley",Color("26395a"))
		_material.set_shader_parameter("summit",Color("7384a5"))
	elif route==Tour.KYOTO:
		_material.set_shader_parameter("air",Color("ebc195"))
		_material.set_shader_parameter("valley",Color("923f21"))
	elif route==Tour.RIO:
		_material.set_shader_parameter("air",Color("90cfd6"))
	elif route==Tour.DUNHUANG:
		_material.set_shader_parameter("valley",Color("e1a568"))
		_material.set_shader_parameter("summit",Color("c48263"))
	elif route==Tour.ZHANGJIAJIE:
		_material.set_shader_parameter("air",Color("92aaa1"))
	if _ranges.has(course):
		_ridge.mesh = _ranges[course]
		return
	if _indices.is_empty():
		_grid()
	_noise.seed = 9500+course
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var climate := PackedVector2Array()
	vertices.resize(ROWS*SIDES)
	normals.resize(ROWS*SIDES)
	climate.resize(ROWS*SIDES)
	var height: float = [73.,166.,109.,75.,105.][course]
	for k in ROWS:
		var r := 366.+13.*k
		var near_range := 1.-smoothstep(0.,95.,absf(r-458.))
		var far_range := smoothstep(520.,710.,r)
		var envelope := .21+.47*near_range+1.18*far_range
		var foot := 1.-smoothstep(366.,448.,r)
		for i in SIDES:
			var axis := _directions[i]
			var p := axis*r
			var basin := _noise.get_noise_2dv(p*.51)
			var spur := _noise.get_noise_2dv(p)
			var cut := _noise.get_noise_2dv(p*3.48)
			var mass := .86+.53*basin+.46*spur-.16*absf(cut)
			var h := height*envelope*mass-112.*foot
			if course==4:
				h = lerpf(-58.,h,smoothstep(-.34,.13,axis.x))
			var j := k*SIDES+i
			vertices[j] = Vector3(p.x,h,p.y)
			climate[j] = Vector2(basin+spur*.37,cut)
	for j in vertices.size():
		var before := j-1 if j%SIDES else j-1+SIDES
		var after := j+1 if (j+1)%SIDES else j+1-SIDES
		var a := vertices[after]-vertices[before]
		var outer := j+SIDES if j+SIDES<vertices.size() else j
		var inner := j-SIDES if j>=SIDES else j
		var b := vertices[outer]-vertices[inner]
		normals[j] = a.cross(b).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = climate
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_ranges[course] = mesh
	_ridge.mesh = mesh
