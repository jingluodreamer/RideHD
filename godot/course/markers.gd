extends RefCounted

const Geometry := preload("res://scenery/geometry.gd")
const Finish := preload("res://scenery/road_finish.gdshader")
const ORANGE := Color("ed5316")
const WHITE := Color("f5f1df")
const RUBBER := Color("222528")

var _meshes := {}
var _surface := ShaderMaterial.new()

func _init() -> void:
	_surface.shader = Finish

func make(kind: int) -> MeshInstance3D:
	if not _meshes.has(kind):
		var g := Geometry.new()
		match kind:
			1:
				g.box(Vector3.UP*.03,Vector3(.425,.06,.425),RUBBER,Geometry.RUBBER)
				g.tube(Vector3.UP*.055,Vector3.UP*.24,.17,.115,ORANGE,16,Geometry.PAINT)
				g.tube(Vector3.UP*.24,Vector3.UP*.342,.115,.085,WHITE,16,Geometry.GLASS,false,.11)
				g.tube(Vector3.UP*.342,Vector3.UP*.528,.085,.031,ORANGE,16,Geometry.PAINT,true)
				g.disk(Vector3.UP*.529,Vector3.UP,.024,RUBBER,14)
			2:
				g.tube(Vector3.UP*.012,Vector3.UP*.085,.355,.355,RUBBER,16,Geometry.RUBBER,true)
				for j in 5:
					var y := .085+j*.18
					g.tube(Vector3.UP*y,Vector3.UP*(y+.18),.30-j*.014,.286-j*.014,
						ORANGE if j%2==0 else WHITE,16,Geometry.PAINT,true)
				g.tube(Vector3.UP*.98,Vector3.UP*1.015,.245,.244,ORANGE,18,Geometry.PAINT,true)
			_:
				for side in [-1,1]:
					g.box(Vector3(.47*side,.046,0),Vector3(.14,.092,.66),RUBBER)
					g.box(Vector3(.47*side,.59,0),Vector3(.058,1.18,.061),Color("92918b"),Geometry.STEEL)
					g.disk(Vector3(.47*side,1.19,.045),Vector3.BACK,.077,ORANGE,12,Geometry.GLASS,.84)
				for h: float in [.54,.92]:
					g.box(Vector3(0,h,.066),Vector3(1.38,.23,.06),WHITE,Geometry.PAINT)
					for j in 5:
						var x := -.654+.264*j
						g.face(Vector3(x,h-.115,.098),Vector3(x+.116,h-.115,.098),
							Vector3(x+.22,h+.115,.098),Vector3(x+.104,h+.115,.098),ORANGE,Vector3.BACK,Geometry.PAINT)
		var mesh := ArrayMesh.new()
		g.append_to(mesh,_surface)
		_meshes[kind] = mesh
	var node := MeshInstance3D.new()
	node.mesh = _meshes[kind]
	return node
