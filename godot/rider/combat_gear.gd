extends Node3D
## Render the native weapon in rider space. Resolve each link from the wrist
## outwards so no frame can stretch the chain or change the native hit range.
const COUNT := 14
const PITCH := .046
static var _link: TorusMesh
static var _rubber: ArrayMesh
var baton: MeshInstance3D
var chain: MultiMeshInstance3D
var _direction := PackedVector3Array()
var _speed := PackedVector3Array()
var _origin := Vector3.ZERO
var _last_side := 0.

func _make_baton() -> void:
	if not _rubber:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		# Height from the fist, radius and reflectance of the ferrules,
		# knurled grip, hand stop, tapered rubber shaft and rounded tip.
		var rings := [[-.1,.002,.11],[-.099,.019,.14],[-.094,.024,.19],
			[-.087,.024,.33],[-.081,.018,.07],[-.072,.018,.04]]
		for i in 11:
			var y := -.066+.013*i
			rings.append([y,.019,.09])
			rings.append([y+.004,.02,.13])
			rings.append([y+.007,.018,.05])
		rings.append_array([[.078,.021,.08],[.082,.033,.27],[.088,.035,.34],
			[.093,.033,.14],[.098,.022,.095],[.13,.021,.105],[.44,.024,.072],
			[.454,.023,.09],[.465,.016,.11],[.47,.001,.096]])
		for k in rings.size():
			var r: Array = rings[k]
			var tint: float = r[2]
			surface.set_color(Color(tint*.84,tint*.92,tint))
			for j in 20:
				var a := TAU*j/20.
				surface.add_vertex(Vector3(cos(a)*r[1], r[0], sin(a)*r[1]))
				if k:
					var b := 20*k
					var n := (j+1)%20
					for index in [b+j-20,b+n-20,b+j,b+n-20,b+n,b+j]:
						surface.add_index(index)
		surface.generate_normals()
		var coating := StandardMaterial3D.new()
		coating.vertex_color_use_as_albedo = true
		coating.roughness = .39
		surface.set_material(coating)
		_rubber = surface.commit()
	baton = MeshInstance3D.new()
	baton.mesh = _rubber
	add_child(baton)

func _make_chain() -> void:
	if not _link:
		_link = TorusMesh.new()
		_link.outer_radius = .024
		_link.inner_radius = .014
		_link.rings = 14
		_link.ring_segments = 8
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color("cbd2db")
		steel.metallic = .82
		steel.roughness = .245
		_link.material = steel
	chain = MultiMeshInstance3D.new()
	var links := MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	links.mesh = _link
	links.instance_count = COUNT
	chain.multimesh = links
	add_child(chain)
	_direction.resize(COUNT)
	_speed.resize(COUNT)

func hide_gear() -> void:
	hide()
	_last_side = 0.

func pose(dt: float, kind: int, grip: Vector3, side: float, wind: float, strike: float,
		sweep: float, airspeed: float) -> void:
	show()
	var tip := Vector3(side * (.19 + .75 * strike),
			.72 - 1.16 * sweep + .27 * wind, .7 * wind + (.5 - sweep) * 1.22).normalized()
	if baton:
		baton.visible = kind == 4
	if chain:
		chain.visible = kind == 5
	if kind == 4:
		if not baton:
			_make_baton()
		var x := Vector3.FORWARD.cross(tip).normalized()
		baton.transform = Transform3D(Basis(x, tip, x.cross(tip)), grip)
		_last_side = 0.
		return
	if not chain:
		_make_chain()
	if _last_side != side or _origin.distance_squared_to(grip) > .45:
		_direction.fill(tip)
		_speed.fill(Vector3.ZERO)
		_origin = grip
	_last_side = side
	# Damp angular velocity at each joint. Tension propagates from the hand,
	# while the free end lags during the sweep and drops under its own weight.
	var drag := clampf(airspeed * .006,0.,.36)
	var last := _origin
	var steps := clampi(ceili(dt*120.),1,12)
	var h := dt/steps
	var momentum := (grip-last).limit_length(.20)/maxf(.008,dt)
	for step in steps:
		var leading := tip
		for i in COUNT:
			var along := float(i)/COUNT
			var dir := _direction[i]
			var response := lerpf(88.,52.,along)
			var force := Vector3(side*.08,-.96*(1.-strike),drag) * along
			var target := (tip*.53+leading*.47+force*.37-momentum*.018*along).normalized()
			var v := _speed[i] + (target-dir)*response*response*h
			v /= 1.+1.27*response*h
			dir = (dir + v*h).normalized()
			_direction[i] = dir
			_speed[i] = v.slide(dir)
			leading = dir
	_origin = grip
	var pivot := grip
	var axis := Vector3.UP
	for i in COUNT:
		var direction := _direction[i]
		axis = axis.slide(direction)
		if axis.length_squared() < .00001:
			axis = Vector3.FORWARD.slide(direction)
		axis = axis.normalized()
		var basis := Basis.looking_at(direction,axis)
		basis *= Basis(Vector3.FORWARD,(i % 2) * PI * .5)
		basis = basis.scaled_local(Vector3(.82,1.,1.36))
		chain.multimesh.set_instance_transform(i,Transform3D(basis,pivot+PITCH*.5*direction))
		pivot += PITCH*direction
