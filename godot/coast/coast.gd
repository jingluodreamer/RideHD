extends Node3D

# The native window contains 12 sections behind the rider, one beneath the
# rider and 72 ahead. Every second edge point is sufficient for the wave field.
const SAMPLES := 43
const RAYS := 144
const Water := preload("res://coast/water.gdshader")
var _sea: MeshInstance3D
var _water := ShaderMaterial.new()
var _time := 0.
var _rock := ShaderMaterial.new()
var _cliff: MeshInstance3D
var _coast_indices := PackedInt32Array()
var _reefs: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
var _locations: Array[Transform3D] = []
var _at_sea := PackedByteArray()
var _breakers := PackedVector3Array()
var _capes: MeshInstance3D

func _prepare() -> void:
	_sea = MeshInstance3D.new()
	_cliff = MeshInstance3D.new()
	_reefs = MultiMeshInstance3D.new()
	_capes = MeshInstance3D.new()
	var wave := _ripples()
	_water.shader = Water
	_water.set_shader_parameter("chop",wave)
	_sea.material_override = _water
	_sea.mesh = _grid()
	_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea.extra_cull_margin = 65.
	add_child(_sea)
	_rock.shader = preload("res://coast/shale.gdshader")
	_rock.set_shader_parameter("cliff",preload("res://surfaces/rocky_terrain_02_diff_2k.jpg"))
	_rock.set_shader_parameter("detail",preload("res://scenery/cliff_side_diff_2k.jpg"))
	_rock.set_shader_parameter("weather",wave)
	_rock.set_shader_parameter("grass",preload("res://surfaces/withered_grass_diff_2k.jpg"))
	_cliff.material_override = _rock
	_cliff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cliff)
	_reefs.material_override = _rock
	_reefs.multimesh = MultiMesh.new()
	_reefs.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_reefs.multimesh.use_custom_data = true
	_reefs.multimesh.mesh = _stack()
	_reefs.extra_cull_margin = 65.
	add_child(_reefs)
	_capes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_capes.mesh = _headlands()
	add_child(_capes)

func _ripples() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = .034
	noise.fractal_octaves = 5
	noise.seed = 9517
	const SIDE := 192
	const ROW := SIDE*2
	var field := noise.get_seamless_image(SIDE,SIDE)
	field.convert(Image.FORMAT_RG8)
	var bytes := field.get_data()
	# The second channel samples the same swell rotated and shifted.
	var dst := 1
	var end := bytes.size()
	for y in SIDE:
		var src := (y+127)%SIDE*2 + 48*ROW
		for x in SIDE:
			bytes[dst] = bytes[src]
			dst += 2
			src += ROW
			if src>=end:
				src -= end
	var image := Image.create_from_data(SIDE,SIDE,false,Image.FORMAT_RG8,bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _grid() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var directions := PackedVector3Array()
	for i in RAYS:
		var angle := TAU*i/RAYS
		directions.append(Vector3(cos(angle),0.,sin(angle)))
	var r := .05
	while r < 1490.:
		var begin := vertices.size()
		for i in RAYS:
			vertices.append(directions[i]*r)
			if begin:
				var v := begin+i
				var w := begin+(i+1)%RAYS
				indices.append(v-RAYS)
				indices.append(v)
				indices.append(w)
				indices.append(v-RAYS)
				indices.append(w)
				indices.append(w-RAYS)
		# Retain cross-section density through the entire native road window.
		r += clampf(r*.056,.86,5.2) if r<385. else r*.17
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = indices
	var disk := ArrayMesh.new()
	disk.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return disk

# Salt-eroded pillars descend far below their local waterline. The elongated
# footing remains closed from a downhill camera or across the next inlet.
func _stack() -> ArrayMesh:
	var sides := 13
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_smooth_group(-1)
	_rng.seed = 63275
	var profile := PackedVector2Array([Vector2(1.63,-6.),Vector2(1.27,-.48),
		Vector2(1.,.15),Vector2(.93,.43),Vector2(.74,.71),Vector2(.58,.89),
		Vector2(.26,.98),Vector2(0.,1.05)])
	for r in profile.size():
		var q := profile[r]
		for i in sides:
			var a := i*TAU/sides+.13*sin(3.*i)
			var radius := q.x*(.9+.11*sin(i*3.34)+_rng.randf_range(-.09,.12))
			var h := q.y + _rng.randf_range(-.086,.08) * minf(q.x,1.)
			h += cos(a)*.14*q.x + sin(a*3.1)*.114*q.x
			var p := Vector3(radius*cos(a)+maxf(q.y,0.)*.27,h,radius*sin(a))
			builder.add_vertex(p)
			if r:
				var j := r*sides+i
				var k := r*sides+(i+1)%sides
				for index in [j-sides,k-sides,j,j,k-sides,k]:
					builder.add_index(index)
	builder.generate_normals()
	return builder.commit()

func _place(origin: Vector3, width: float, height: float, length: float, offshore := false) -> void:
	_at_sea.append(int(offshore))
	var rotation := Basis(Vector3.UP,_rng.randf_range(0.,TAU))
	_locations.append(Transform3D(rotation.scaled_local(Vector3(width,height,length)),origin))

func _outcrops(edge: Transform3D, n: int) -> void:
	_rng.seed = n*79513 + 927
	if _rng.randf()<.56:
		var radius := _rng.randf_range(.32,1.15)
		var toe := edge.origin - edge.basis.x*_rng.randf_range(4.87,5.86)
		for j in _rng.randi_range(2,5):
			var p := toe + edge.basis.z*_rng.randf_range(-1.6,1.6)
			p -= edge.basis.x*_rng.randf_range(-.21,1.)
			_place(p-Vector3.UP*.22,radius*.91,radius*.68,radius)
			radius *= .75
	if n%6 != 2 or _rng.randf()<.21:
		return
	var tall := n%24 == 8
	var stack := edge.origin - edge.basis.x*_rng.randf_range(12.7,19.4)
	var width := _rng.randf_range(1.1,2.63)*(1.24 if tall else 1.)
	_breakers.append(Vector3(stack.x,stack.z,width*1.28))
	var height := _rng.randf_range(1.93,3.83) if tall else _rng.randf_range(.7,1.84)
	for j in _rng.randi_range(4,8):
		var p := stack + edge.basis.z*_rng.randf_range(-width,width)
		p += edge.basis.x*_rng.randf_range(-width,width*.73)
		_place(p-Vector3.UP*1.33,width,height,width*.79,true)
		width *= .85
		height *= .74

func _shoreline(edges: Array[Transform3D], widths: PackedFloat32Array, first: int) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var soil := PackedVector2Array()
	# Continue the existing shoulder beyond its outermost solid surface.
	var wall := PackedVector2Array([Vector2(3.72,-.077),Vector2(4.16,-.09),
		Vector2(4.33,-.14),Vector2(4.9,.064),
		Vector2(5.72,-.083),Vector2(6.84,-.35),Vector2(8.18,-1.33),
		Vector2(10.3,-3.13),Vector2(12.1,-6.64),Vector2(14.2,-10.),
		Vector2(16.6,-18.),Vector2(18.3,-32.),Vector2(18.7,-68.)])
	var columns := wall.size()
	if _coast_indices.size()!=(edges.size()-1)*(columns-1)*6:
		_coast_indices.clear()
		for i in range(1,edges.size()):
			for c in range(1,columns):
				var j := i*columns+c
				_coast_indices.append_array(PackedInt32Array([j-columns-1,j-columns,j,j-columns-1,j,j-1]))
	for i in edges.size():
		var edge := edges[i]
		_rng.seed = (first+i)*4673
		var major := .41+.36*sin(.346*(first+i))
		for c in columns:
			var p := wall[c]
			var power := .33 + (c-2)*.185
			if not c:
				p.x -= widths[i]
			elif c>=2:
				p.x += _rng.randf_range(-.38,.81)*power + major*power*power
				p.y += _rng.randf_range(-.18,.21)*power
			soil.append(Vector2(1. if c<2 else 0.,0.))
			vertices.append(edge.origin-edge.basis.x*p.x+Vector3.UP*p.y)
			normals.append(-edge.basis.x)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_INDEX] = _coast_indices
	data[Mesh.ARRAY_TEX_UV] = soil
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_cliff.mesh = mesh

func _bank_widths(road: Node3D) -> PackedFloat32Array:
	# When the selected road runs inland, support the other branch on a
	# continuous shelf. Ease its ends into the bank before a split or merge.
	var widths := PackedFloat32Array()
	widths.resize(road.tiles.size())
	for i in widths.size():
		var t: PackedInt32Array = road.tiles[i]
		if t[18]==2 and t[19]==1:
			var previous: bool = i>0 and road.tiles[i-1][18]==2
			var following: bool = i+1<widths.size() and road.tiles[i+1][18]==2
			if previous or following:
				var span: float = (t[5]-t[21])*road.LATERAL - road.branch_offset(i)
				widths[i] = maxf(0.,span)
	for i in range(1,widths.size()):
		widths[i] = maxf(widths[i],widths[i-1]-3.6)
	for i in range(widths.size()-2,-1,-1):
		widths[i] = maxf(widths[i],widths[i+1]-3.6)
	for i in widths.size():
		widths[i] += road.coast_ledge[i]-5.
	return widths

func rebuild(road: Node3D) -> void:
	if not _sea:
		_prepare()
	var widths := _bank_widths(road)
	var samples := PackedVector4Array()
	var edges: Array[Transform3D] = []
	_locations.clear()
	_at_sea.clear()
	_breakers.clear()
	for i in road.tiles.size():
		var t: PackedInt32Array = road.tiles[i]
		var pose: Transform3D = road.at(t[0],road.edge(i,-1))
		pose.origin -= pose.basis.x*widths[i]
		# Keep the approach and deck of the transverse pier clear.
		var pier: bool = t[13] in [1,2,3] and (t[14]&0x30)!=0
		edges.append(pose.translated(Vector3.DOWN*.56) if pier else pose)
		if (t[0]>>8)%2==0:
			var extent: float = widths[i] + (t[6]-t[5])*road.LATERAL + 7.
			if t[18]==2 and t[19]==0:
				extent += maxf(0.,road.branch_offset(i)+(t[22]-t[6])*road.LATERAL)
			var q := pose.origin
			samples.append(Vector4(q.x,q.y,q.z,maxf(22.,extent)))
		if pier:
			continue
		_outcrops(pose,t[0]>>8)
		# A low headland separates the two carriageways at the merge.
		if t[18]==2 and road.coastal_return(i):
			for j in range(maxi(0,i-8),i-2):
				var frame: Transform3D = road.at(road.tiles[j][0],road.edge(j,-1))
				var back := float(i-j)
				var ridge := frame.origin-frame.basis.x*(11.2+.77*maxf(0.,back-5.))
				var size := 4.3-.26*absf(back-5.)
				_place(ridge,size,2.5+.81*cos(back*2.2),size*.96)
		# Leave the entire returning lane free. Any loose rock belongs
		# in the median, measured from the inner edge of the other road.
		if t[18]==2 and t[19]==1 and _rng.randf()<.34:
			var median: float = (t[5]-t[22])*road.LATERAL-road.branch_offset(i)
			if median<10.:
				continue
			var x := widths[i]-_rng.randf_range(5.,median-5.)
			var toe := pose.origin+pose.basis.x*x
			var size := _rng.randf_range(.46,1.48)
			for j in _rng.randi_range(2,5):
				var p := toe + pose.basis.z*_rng.randf_range(-2.1,2.1)
				p += pose.basis.x*_rng.randf_range(-1.42,1.42)
				_place(p-Vector3.UP*.18,size,size*.6,size*.8)
				size *= .71
	_water.set_shader_parameter("points",samples.size())
	samples.resize(SAMPLES)
	_water.set_shader_parameter("shore",samples)
	_water.set_shader_parameter("groups",_breakers.size())
	_breakers.resize(16)
	_water.set_shader_parameter("rocks",_breakers)
	_shoreline(edges,widths,road.tiles[0][0]>>8)
	var instances := _reefs.multimesh
	if instances.instance_count < _locations.size():
		instances.instance_count = _locations.size()+35
	for i in _locations.size():
		instances.set_instance_transform(i,_locations[i])
		instances.set_instance_custom_data(i,Color(_at_sea[i],0.,0.,0.))
	instances.visible_instance_count = _locations.size()

func tick(delta: float, focus: Transform3D) -> void:
	_time += delta
	_water.set_shader_parameter("seconds",_time)
	_sea.position = focus.origin - Vector3.UP*1.34
	_capes.position = _sea.position
	_rock.set_shader_parameter("level",_sea.position.y)

# Bake cape relief and light once. The profile also masks the reflection
# of the sky in the water below each headland.
func _headlands() -> ArrayMesh:
	const BEARINGS := 768
	const ROWS := 13
	var profile := PackedByteArray()
	profile.resize(BEARINGS)
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var coat := ShaderMaterial.new()
	coat.shader = preload("res://coast/headland.gdshader")
	coat.set_shader_parameter("cliff",preload("res://scenery/cliff_side_diff_2k.jpg"))
	coat.set_shader_parameter("scrub",preload("res://surfaces/withered_grass_diff_2k.jpg"))
	var noise := FastNoiseLite.new()
	noise.seed = 98193
	noise.frequency = .034
	noise.fractal_octaves = 4
	var shrub := Color("475942").srgb_to_linear()
	var stone := Color("786f5e").srgb_to_linear()
	var sky := Color("8fa8b5").srgb_to_linear()
	var sun := Vector3(.735,.515,.441)
	# Bearing, angular half-width, distance, crest.
	for cap: Vector4 in [Vector4(-1.895,.326,586.,59.),Vector4(-1.976,.188,447.,29.),
		Vector4(-2.18,.092,429.,14.),Vector4(-2.692,.096,459.,18.),
		Vector4(2.52,.31,562.,38.),Vector4(2.63,.137,429.,25.),
		Vector4(1.82,.348,574.,55.),Vector4(1.96,.15,459.,31.)]:
		var cols := 1+ceili(cap.y*BEARINGS*.57)
		var haze := .13+.55*smoothstep(393.,636.,cap.z)
		var start := vertices.size()
		for row in ROWS:
			var across := float(row)/(ROWS-1)
			var cliff := smoothstep(.0,.58,across)*(.51+.49*across)
			for k in cols:
				var u := k*2./(cols-1)-1.
				var a := cap.x+u*cap.y
				var dir := Vector2.from_angle(a)
				var r := cap.z+across*cap.w*1.62
				var p := dir*r
				var grain := noise.get_noise_2dv(p)
				var spur := noise.get_noise_2dv(dir*cap.z*.55)
				r += grain*cap.w*.15
				var ridge := pow(maxf(.0,1.-u*u),.55)
				var top := cap.w*ridge*cliff*(.90+.43*spur+.18*grain+.19*cos(u*5.6+cap.x))
				var h := top-(3.5 if row else 26.)
				var j := vertices.size()
				vertices.append(Vector3(dir.x*r,h,dir.y*r))
				var bin := int((a/TAU+.5)*BEARINGS)
				profile[bin] = maxi(profile[bin],clampi(roundi(h/r*1800.),0,255))
				if row and k:
					indices.append_array(PackedInt32Array([j-cols-1,j-cols,j,j-cols-1,j,j-1]))
		for j in range(start,vertices.size()):
			var p := vertices[j]
			var k := (j-start)%cols
			var left := vertices[j-1] if k else p
			var right := vertices[j+1] if k+1<cols else p
			var foot := vertices[j-cols] if j>=start+cols else p
			var top := vertices[j+cols] if j+cols<vertices.size() else p
			var face := (right-left).cross(top-foot).normalized()
			var grain := noise.get_noise_3dv(p*2.73)
			var exposure := clampf(face.dot(sun)+grain*.28,0.,1.)
			var growth := smoothstep(.51,.93,face.y+grain*.54)*smoothstep(.8,7.,p.y)
			var soil := stone.lerp(shrub,growth)*(.19+.81*exposure)
			soil = soil.darkened(.42*(1.-smoothstep(.1,4.,p.y)))
			colors.append(soil.lerp(sky,haze))
	var line := Image.create_from_data(BEARINGS,1,false,Image.FORMAT_R8,profile)
	line.generate_mipmaps()
	_water.set_shader_parameter("silhouette",ImageTexture.create_from_image(line))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,coat)
	return mesh
