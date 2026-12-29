extends Node3D
## The native tile ring has 256 track units per step. A lane spans 250
## lateral units. Longitudinal scale follows the stock speedometer at 60 Hz.
const Tour := preload("res://tour.gd")
const STEP := Tour.STEP
const LATERAL := Tour.LATERAL
const HEIGHT := 0.0154
const TURN := LATERAL / STEP
const STRIDE := 40
const LANE := 250.0 * LATERAL
const TRACK_START := 12800
# Native RingSegment.nForkEvent, from TILEFORK.H.
const AFTER_MERGE := 1
const BEFORE_SPLIT := 3
# Allow space for a fallen rider to slide and run back to the bike before
# the seaward shoulder falls away. All dimensions are in metres.
const COAST_LEDGE := 9.6
# Beyond this separation the inland side road recedes below the terrain.
const FORK_VERGE := 22.
const Paving := preload("pavement.gdshader")
const ASPHALT := preload("res://surfaces/asphalt_02_diff_2k.jpg")
const ROCK := preload("res://surfaces/rocky_terrain_02_diff_2k.jpg")
const GRASS := preload("res://surfaces/withered_grass_diff_2k.jpg")
const WALK := preload("res://surfaces/concrete_pavement_diff_2k.jpg")
const NORMAL := preload("res://surfaces/asphalt_02_nor_gl_2k.jpg")
const ROUGH := preload("res://surfaces/asphalt_02_rough_1k.jpg")
const GROUND_TONES := ["b1b36c","7c945c","c8c67e","ffd890","dfbd85"]

var pavement := MeshInstance3D.new()
var landscape := MeshInstance3D.new()
var ground := ShaderMaterial.new()
var material := ShaderMaterial.new()
var tiles: Array[PackedInt32Array] = []
var center := PackedVector3Array()
var angle := PackedFloat32Array()
var coast_ledge := PackedFloat32Array()
var first := 0
var generation := 0
var course := -1
var route := -1
var _last_update := -100000
var _finish := 0
var _record: ImageTexture
var _walking_surface: TriangleMesh
var _walking_cells: Dictionary[int,TriangleMesh] = {}
var _road_vertices := PackedVector3Array()
const COLUMNS := 18
var _paving_indices := PackedInt32Array()

func _init() -> void:
	material.shader = Paving
	material.set_shader_parameter("asphalt",ASPHALT)
	material.set_shader_parameter("stones",NORMAL)
	material.set_shader_parameter("roughness_tex",ROUGH)
	material.set_shader_parameter("verge",GRASS)
	material.set_shader_parameter("pavement",WALK)
	material.set_shader_parameter("grit",ROCK)
	material.set_shader_parameter("lane_width",LANE)
	material.set_shader_parameter("start_z",STEP*57.65)
	pavement.material_override = material
	pavement.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pavement)
	ground.shader = preload("terrain.gdshader")
	ground.set_shader_parameter("grass",GRASS)
	ground.set_shader_parameter("rock",ROCK)
	var field := PlaneMesh.new()
	field.size = Vector2(810.,810.)
	field.subdivide_width = 179
	field.subdivide_depth = 179
	landscape.mesh = field
	landscape.material_override = ground
	landscape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	landscape.extra_cull_margin = 240.
	add_child(landscape)

# One texel per road cross-section. The pavement interpolates the
# stored path along its own triangles, including crests and banked turns.
func record_line(samples: PackedByteArray, enabled: bool) -> void:
	_record = null
	if not samples.is_empty():
		var image := Image.create_from_data(samples.size(),1,false,Image.FORMAT_R8,samples)
		_record = ImageTexture.create_from_image(image)
	material.set_shader_parameter("record_path",_record)
	display_line(enabled)

func display_line(enabled: bool) -> bool:
	var present := _record!=null
	material.set_shader_parameter("record_size",_record.get_width() if present and enabled else 0)
	return present

func configure(index: int, track := -1) -> void:
	if _record:
		record_line(PackedByteArray(),false)
	course = index
	route = track
	material.set_shader_parameter("start_z",STEP*57.65)
	_last_update = -100000
	_finish = 0
	tiles.clear()
	material.set_shader_parameter("urban",index == 0)
	material.set_shader_parameter("forest",index == 1)
	material.set_shader_parameter("coastal",index == 4)
	var tone := Color(GROUND_TONES[index])
	var climate := 0
	match route:
		Tour.TOKYO: climate = 1
		Tour.SHANGHAI: climate = 5
		Tour.ZHANGJIAJIE: climate = 6
		Tour.VEGAS: climate = 2
		Tour.LONDON: climate = 7
		Tour.DUBAI: climate = 8
		Tour.KYOTO:
			climate = 9
			tone = Color("aaa054")
		Tour.ICELAND:
			climate = 10
			tone = Color("595765")
		Tour.RIO: climate = 11
		Tour.ALPS:
			climate = 3
			tone = Color("cbe3f9")
		Tour.MOROCCO,Tour.DUNHUANG:
			climate = 4
			tone = Color("eda05e" if route==Tour.MOROCCO else "f9c786")
	material.set_shader_parameter("climate",climate)
	ground.set_shader_parameter("climate",climate)
	material.set_shader_parameter("field_color",tone)
	ground.set_shader_parameter("field_color",tone)
	ground.set_shader_parameter("hilliness",[.67,1.6,.98,1.05,1.3][index])
	ground.set_shader_parameter("coast",index==4)
	material.set_shader_parameter("finish_z",-999.0)

func update_ring(packet: PackedInt32Array, begin: int, count: int, finish: int) -> bool:
	var z := packet[begin]
	var shift := (z - first) >> 8
	if absi(z - _last_update) < 3*256 and finish == _finish and not tiles.is_empty():
		var here := begin + 12*STRIDE
		if packet[here+19] == tiles[12+shift][19]:
			return false
	# Store the world-space pose of an overlapping cross-section before the
	# rolling window changes. Incoming geometry can never move the old road.
	var pivot := clampi(12 + shift, 0, tiles.size()-1) if not tiles.is_empty() else -1
	if pivot >= 0 and (pivot - shift < 0 or pivot - shift >= count):
		pivot = -1
	if pivot < 0:
		generation += 1
	var pos := center[pivot] if pivot >= 0 else Vector3.ZERO
	var yaw := angle[pivot] if pivot >= 0 else 0.0
	first = z
	_last_update = z
	_finish = finish
	tiles.resize(count)
	center.resize(count)
	angle.resize(count)
	for i in count:
		tiles[i] = packet.slice(begin+i*STRIDE,begin+(i+1)*STRIDE)
	pivot = pivot-shift if pivot >= 0 else 12
	center[pivot] = pos
	angle[pivot] = yaw
	for i in range(pivot, count-1):
		angle[i+1] = angle[i]+tiles[i][1]*TURN
		center[i+1] = center[i] + _step(i)
	for i in range(pivot-1,-1,-1):
		angle[i] = angle[i+1]-tiles[i][1]*TURN
		center[i] = center[i+1]-_step(i)
	if finish > 0:
		material.set_shader_parameter("finish_z",finish*STEP/256.)
	if course==4:
		# Four-lane stretches without barriers have a long run-off in the
		# native simulation. Keep both the road mesh and sea cliff beyond it.
		coast_ledge.resize(count)
		var width := COAST_LEDGE
		for i in count:
			var t := tiles[i]
			var open := t[13]==0 and t[18]==1 and t[6]-t[5]>=1000
			width = minf(20.4,width+1.8) if open else COAST_LEDGE
			coast_ledge[i] = width
		for i in range(count-2,-1,-1):
			coast_ledge[i] = minf(coast_ledge[i],coast_ledge[i+1]+1.8)
	_build_mesh()
	var ribbon := PackedVector4Array()
	for i in tiles.size():
		var p := center[i]
		ribbon.append(Vector4(p.x,p.y,p.z,0.))
	landscape.position = center[12].snapped(Vector3.ONE*4.5)
	ground.set_shader_parameter("samples",ribbon)
	return true

func _step(i: int) -> Vector3:
	var a := (angle[i]+angle[i+1])*.5
	return Vector3(sin(a)*STEP, tiles[i][2]*HEIGHT, -cos(a)*STEP)

func at(z: float, lane: float = 0.0, rise: float = 0.0) -> Transform3D:
	var fi := clampf((z-first)/256.,0.,tiles.size()-1.0001)
	var i := int(fi)
	var k := fi-i
	var heading := lerpf(angle[i],angle[i+1],k)
	var grade := lerpf(tiles[i][2],tiles[i+1][2],k)
	var side := Vector3(cos(heading),0,sin(heading))
	var normal := Vector3(sin(heading),0,-cos(heading))
	var forward := (normal*STEP+Vector3.UP*(grade*HEIGHT)).normalized()
	var up := side.cross(forward)
	var point := center[i].lerp(center[i+1],k) + side*(lane*LATERAL)
	return Transform3D(Basis(side,up,-forward),point+Vector3.UP*rise)

func shoulder_height(i: int, lane: float) -> float:
	if lane>=edge(i,-1) and lane<=edge(i,1):
		return 0.
	if tiles[i][18]==2:
		var deck := branch_rise(tiles[i][0],lane)
		if deck>0.:
			return deck
	var side := -1 if lane<edge(i,-1) else 1
	var distance := (lane-edge(i,side))*LATERAL
	return surface_height(i,clampf(distance,-27.,27.))

# A foot or shoulder can cross one section boundary. Build the three
# neighbouring spans directly from the CPU vertex buffer. Reading back
# the entire pavement mesh during a crash forces a GPU synchronisation.
func _contact_patch(i: int) -> TriangleMesh:
	if _road_vertices.is_empty():
		if not _walking_surface:
			_walking_surface = pavement.mesh.generate_triangle_mesh()
		return _walking_surface
	if _walking_cells.has(i):
		return _walking_cells[i]
	var stride := (COLUMNS-1)*6
	var first_index := maxi(0,i-1)*stride
	var end_index := mini(tiles.size()-1,i+2)*stride
	var faces := PackedVector3Array()
	faces.resize(end_index-first_index)
	for j in faces.size():
		faces[j] = _road_vertices[_paving_indices[first_index+j]]
	var surface := TriangleMesh.new()
	surface.create_from_faces(faces)
	_walking_cells[i] = surface
	return surface

# A fallen rider spans two or more triangles. Sample the mesh used for
# rendering, including the raised kerb and the second deck of a fork.
func _height_at(point: Vector3) -> float:
	var hit := _walking_surface.intersect_segment(point+Vector3.UP*1.8,point-Vector3.UP*1.8)
	return point.y if hit.is_empty() else hit.position.y

func footing(z: float, lane: float, spread: float) -> Transform3D:
	var i := clampi(floori((z-first)/256.),0,tiles.size()-1)
	var pose := at(z,lane,shoulder_height(i,lane))
	_walking_surface = _contact_patch(i)
	var point := pose.origin
	var right := pose.basis.x
	var forward := -pose.basis.z
	var front := _height_at(point+forward*.84)
	var rear := _height_at(point-forward*.84)
	var across := right*spread
	var left := _height_at(point-across)
	var high := _height_at(point+across)
	var level := _height_at(point)
	var slope := clampf((high-left)/(.001+2.*spread),-.26,.26)
	forward.y = clampf((front-rear)/1.68,-.53,.53)
	right.y = slope
	var up := right.cross(forward).normalized()
	pose.basis = Basis(right.normalized(),up,right.normalized().cross(up))
	# Fit a plane above the contact samples. At a kerb, sample the inside
	# edge as well, so the bracing hand stays above the raised pavement.
	level = maxf(level,maxf((front+rear)*.5,maxf(left+spread*slope,high-spread*slope)))
	if absf(left-high)>.025:
		for fraction: float in [-.6,-.3,.3,.6]:
			level = maxf(level,_height_at(point+across*fraction)-slope*spread*fraction)
	pose.origin.y = level+.004
	return pose

func edge(i: int, side: int) -> float:
	return float(tiles[i][5 if side < 0 else 6])

func shared_verge(i: int) -> bool:
	var t := tiles[i]
	return t[18]==2 and course in [1,2] and absf(t[39]*LATERAL)<=FORK_VERGE

func branch_offset(i: int) -> float:
	var t := tiles[i]
	var gap := t[39]*LATERAL*(1. if t[19]==0 else -1.)
	if course==4 and absf(gap)>14.:
		return signf(gap)*(14.+14.*tanh((absf(gap)-14.)/14.))
	return gap

# The pipe adds the full gap of the current section to actors on the
# other road. Compare distances to the two strips before removing that gap.
func _on_branch(t: PackedInt32Array, lane: float, gap: float) -> bool:
	var local := lane-gap
	var away := absf(local-clampf(local,t[21],t[22]))
	return away*LATERAL<=LANE and away<absf(lane-clampf(lane,t[5],t[6]))

func _deck_height(gap: float) -> float:
	return .022+.17*smoothstep(0.,.85,absf(gap))

# The mesh interpolates the horizontal offset and deck elevation separately.
func _branch_profile(i: int, fraction: float) -> Vector2:
	var gap := branch_offset(i)
	var section := Vector2(gap,_deck_height(gap))
	if i+1<tiles.size() and tiles[i+1][18]==2 and tiles[i+1][19]==tiles[i][19]:
		var next := branch_offset(i+1)
		return section.lerp(Vector2(next,_deck_height(next)),fraction)
	if i+1<tiles.size() and tiles[i+1][38]==AFTER_MERGE:
		return section.lerp(Vector2(0.,_deck_height(0.)),fraction)
	return section

# z and lane retain the simulation units used by at(). Only the Pacific
# route compresses the space between roads. Preserve the local lane offset.
func project_lane(z: float, lane: float) -> float:
	if course!=4:
		return lane
	var fi := (z-first)/256.
	var i := floori(fi)
	if i<0 or i>=tiles.size() or tiles[i][18]!=2:
		return lane
	var t := tiles[i]
	var gap := t[39] if t[19]==0 else -t[39]
	if not _on_branch(t,lane,gap):
		return lane
	return lane-gap+_branch_profile(i,fi-i).x/LATERAL

# Lane has already been projected. Keep tyres and feet on the second strip.
func branch_rise(z: float, lane: float) -> float:
	var fi := (z-first)/256.
	var i := floori(fi)
	if i<0 or i>=tiles.size() or tiles[i][18]!=2:
		return 0.
	if course!=4 and not shared_verge(i):
		return 0.
	var section := _branch_profile(i,fi-i)
	return section.y if _on_branch(tiles[i],lane,section.x/LATERAL) else 0.

# The native engine collapses the unselected route between the fork and
# the merge. Here the coastal side returns already separated by a bluff.
func coastal_return(i: int) -> bool:
	return (course==4 and i>0 and i+1<tiles.size() and tiles[i-1][18]!=2
		and tiles[i][18]==2 and tiles[i+1][18]==2 and branch_offset(i)<-25.)

# Signed metres beyond the asphalt edge, measured along the cross-section.
func surface_height(i: int, offset: float) -> float:
	var t := tiles[i]
	if t[13] in [1,2,3] and (t[14]&0x30):
		return 0.
	var m := t[0]*STEP/256.
	if offset< -2.3 and Tour.quay(route,(t[0]-TRACK_START)>>8):
		return -2.6
	if absf(offset)>2.3 and Tour.city_bridge(route,(t[0]-TRACK_START)>>8):
		return -2.6
	var swell := 1.6*sin(m*.043)+1.1*sin(m*.083)
	var distance := absf(offset)
	if course==4 and offset<0.:
		var drop := distance-coast_ledge[i]
		return .015*clampf(distance/.08,0.,1.)-.915*smoothstep(0.,1.6,drop)-8.1*smoothstep(1.6,7.,drop)
	var h := (6. if course==1 else 1.) + swell
	if offset>=0.:
		h = (12. if course in [1,4] else 3.) - swell
	var curb := .125 if course==0 else .015
	if distance < 5.:
		return curb*clampf(distance/.08,0.,1.)
	if distance < 12.:
		return lerpf(curb,h*.16,(distance-5.)/7.)
	if distance < 23.:
		return lerpf(h*.16,h*.45,(distance-12.)/11.)
	if distance < 29.:
		return lerpf(h*.45,h*.56,(distance-23.)/6.)
	return lerpf(h*.56,-8.,clampf((distance-29.)/6.,0.,1.))

func _section(i: int, alt: bool = false) -> Vector2:
	var t := tiles[i]
	if alt:
		return Vector2(t[21]-t[20],t[22]-t[20])*LATERAL
	return Vector2(t[5]-t[4],t[6]-t[4])*LATERAL

func _build_mesh() -> void:
	var vert := PackedVector3Array()
	var norm := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var tex := PackedVector2Array()
	var edges := PackedVector2Array()
	var tri := PackedInt32Array()
	var curb := .125 if course == 0 else .015
	var branch := false
	var approach := -1
	var columns := COLUMNS
	# The base ribbon always has the same topology. Sharing one packed
	# index buffer avoids building over 1,400 small arrays on each shift.
	var count := tiles.size()*columns
	vert.resize(count)
	norm.resize(count)
	tangents.resize(count*4)
	tex.resize(count)
	edges.resize(count)
	if _paving_indices.size()!=(tiles.size()-1)*(columns-1)*6:
		_paving_indices.clear()
		for row in range(1,tiles.size()):
			for c in range(1,columns):
				var v := row*columns+c
				_paving_indices.append_array(PackedInt32Array([v-columns-1,v-1,v,v-columns-1,v,v-columns]))
	tri = _paving_indices
	for i in tiles.size():
		var t := tiles[i]
		var e := _section(i)
		var left := e.x
		var right := e.y
		var up := Vector3(sin(angle[i]),0.,-cos(angle[i]))
		var side := Vector3(cos(angle[i]),0.,sin(angle[i]))
		var road_normal := side.cross(up*STEP+Vector3.UP*(t[2]*HEIGHT)).normalized()
		var m := t[0]*STEP/256.
		# A one-way arm shares the trunk's paint origin through the fork.
		# Restore the local divider if an oncoming lane opens at a junction.
		var stripe := t[4]*LATERAL if t[4]==t[5] else 0.
		var marks := e+Vector2.ONE*stripe
		if t[18] == 2:
			branch = true
			if coastal_return(i):
				approach = i
		var offsets := [left-35.,left-29.,left-23.,left-12.,left-5.,left-3.55,left-.32,left-.08,left,
						right,right+.08,right+.32,right+3.55,right+5.,right+12.,right+23.,right+29.,right+35.]
		var heights := [-8.,surface_height(i,-29.),surface_height(i,-23.),surface_height(i,-12.),curb,curb,curb,curb,0.,
						0.,curb,curb,curb,curb,surface_height(i,12.),surface_height(i,23.),surface_height(i,29.),-8.]
		if route in [Tour.TOKYO,Tour.SHANGHAI,Tour.LONDON] and heights[3]<-2.:
			heights[4] = -2.6
			heights[5] = -2.6
			offsets[6] = left-2.3
			if route in [Tour.TOKYO,Tour.LONDON] and heights[14]<-2.:
				heights[12] = -2.6
				heights[13] = -2.6
				offsets[11] = right+2.3
		if t[18]==2 and t[19]==0:
			var reach := clampf(branch_offset(i)+(t[22]-t[6])*LATERAL,0.,29.)
			for j in range(13,columns):
				offsets[j] += reach
		elif t[18]==2 and course in [1,2]:
			# The unselected left arm also needs a flat bed under the asphalt.
			var gap := -branch_offset(i)
			var reach := clampf((t[5]-t[21])*LATERAL+gap,0.,29.)*(1.-smoothstep(FORK_VERGE,54.,gap))
			for j in 5:
				offsets[j] -= reach
		if course == 4:
			offsets[4] = left-coast_ledge[i]
			offsets[3] = left-coast_ledge[i]-1.6
			offsets[2] = left-coast_ledge[i]-3.
			offsets[1] = left-coast_ledge[i]-5.
			offsets[0] = left-coast_ledge[i]-7.
			heights[0] = -9.
			heights[1] = -5.
			heights[2] = -2.5
			heights[3] = -.9
		if t[13] in [1,2,3] and (t[14]&0x30):
			heights.fill(0.)
		for c in columns:
			var x: float = offsets[c]
			var v := i*columns+c
			vert[v] = center[i]+side*(x+t[4]*LATERAL)+Vector3.UP*heights[c]
			norm[v] = road_normal
			tangents[4*v] = side.x
			tangents[4*v+1] = 0.
			tangents[4*v+2] = side.z
			tangents[4*v+3] = 1.
			tex[v] = Vector2(x+stripe,m)
			edges[v] = marks
	if branch:
		# Both ribbons are shown at a fork. The active branch remains the
		# reference for the camera until the original engine latches a side.
		var previous := false
		for i in tiles.size():
			# Let the unselected road emerge from behind the bluff.
			var back := approach-i if approach>i and approach-i<=5 else 0
			var source := i+back
			var t := tiles[source]
			var e := _section(source,true)
			var gap := branch_offset(source)+.39*back*back
			var side := Vector3(cos(angle[i]),0.,sin(angle[i]))
			var v := vert.size()
			var sink := .013*back*back if course==4 else smoothstep(FORK_VERGE,54.,absf(gap))*16.
			# The strip on the other side meets the full-width single road
			# at the sections immediately before the split and after the merge.
			var join := t[18]==1 and t[38] in [AFTER_MERGE,BEFORE_SPLIT]
			var strip := e
			var neighbor := i+1 if t[38]==BEFORE_SPLIT else i-1
			if join and neighbor>=0 and neighbor<tiles.size():
				var arm := tiles[neighbor]
				strip = Vector2(arm[21]-t[20],arm[22]-t[20])*LATERAL
			var extra := _deck_height(gap)
			var stripe := t[20]*LATERAL if t[20]==t[21] else 0.
			var marks := e+Vector2.ONE*stripe
			for x: float in [strip.x-1.5,strip.x,strip.y,strip.y+1.5]:
				var lip := .28 if x<strip.x or x>strip.y else .0
				vert.append(center[i]+side*(gap+t[20]*LATERAL+x)+Vector3.UP*(extra-lip-sink))
				norm.append(Vector3.UP)
				tangents.append_array(PackedFloat32Array([side.x,0.,side.z,1.]))
				tex.append(Vector2(x+stripe,tiles[i][0]*STEP/256.))
				edges.append(marks)
			var shown := (t[18]==2 or join) and absf(gap)<58.
			if previous and shown:
				for j in range(v,v+3):
					tri.append_array(PackedInt32Array([j-4,j,j+1,j-4,j+1,j-3]))
			previous = shown
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vert
	arrays[Mesh.ARRAY_NORMAL] = norm
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = tex
	arrays[Mesh.ARRAY_TEX_UV2] = edges
	arrays[Mesh.ARRAY_INDEX] = tri
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	pavement.mesh = mesh
	_road_vertices = PackedVector3Array() if branch else vert
	_walking_cells.clear()
	_walking_surface = null
