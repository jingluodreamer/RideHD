extends MeshInstance3D
## The native signal has three timed states, shared by the approaching cars.
const Geometry := preload("res://scenery/geometry.gd")
const Finish := preload("res://scenery/road_finish.gdshader")
static var _models := {}
static var _material: ShaderMaterial
var _stage := -1

func set_light(phase: int) -> void:
	if phase == _stage:
		return
	_stage = phase
	if _models.has(phase):
		mesh = _models[phase]
		return
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = Finish
	var g := Geometry.new()
	var mast := Color("5a6560")
	var shell := Color("20332e")
	g.tube(Vector3(0,-.25,0),Vector3(0,3.67,0),.084,.055,mast,10,Geometry.STEEL,true)
	g.tube(Vector3(0,0,0),Vector3(0,.38,0),.185,.13,mast,10,Geometry.STEEL,true)
	g.box(Vector3(0,3.14,.10),Vector3(.445,1.15,.23),shell,Geometry.PAINT)
	g.box(Vector3(0,3.14,.192),Vector3(.41,1.09,.12),Color("192121"))
	for i in 3:
		var base := Vector3(0,2.80+.342*i,.273)
		var c := Color(["4efc92","ffac1d","ff2e1f"][i])
		g.disk(base,Vector3.BACK,.138,shell,14,Geometry.STEEL)
		g.disk(base+Vector3.BACK*.015,Vector3.BACK,.109,c if i == phase else c*.18,14,Geometry.GLASS,3. if i==phase else 0.)
		g.box(base+Vector3(0,.132,.081),Vector3(.284,.025,.183),shell)
	var m := ArrayMesh.new()
	g.append_to(m,_material)
	_models[phase] = m
	mesh = m
