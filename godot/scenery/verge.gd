extends Node3D

const Road = preload("res://course/road.gd")
const Models = preload("verge_models.gd")
const Meadow = preload("meadow.gdshader")
const VineLeaves = preload("vines.gdshader")
const Atlas = preload("branches.png")

class Plants:
	var packed := PackedFloat32Array()

	func plant(pose: Transform3D, shade: Color) -> void:
		# MultiMesh reads three row-major 3x4 transform rows, then RGBA.
		var b := pose.basis
		var p := pose.origin
		packed.append_array(PackedFloat32Array([
			b.x.x,b.y.x,b.z.x,p.x,
			b.x.y,b.y.y,b.z.y,p.y,
			b.x.z,b.y.z,b.z.z,p.z,
			shade.r,shade.g,shade.b,shade.a]))


class Plot:
	var origin: Vector3
	var grass := Plants.new()
	var vines := Plants.new()


class Batch extends MultiMeshInstance3D:
	var data := PackedFloat32Array()

	func _init(model: Mesh) -> void:
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_custom_data = true
		multimesh.mesh = model

	func include(plants: Plants) -> void:
		data.append_array(plants.packed)

	func draw() -> void:
		var count := data.size()/16
		if count>multimesh.instance_count:
			multimesh.instance_count = count+64
		if count:
			data.resize(multimesh.instance_count*16)
			multimesh.buffer = data
		multimesh.visible_instance_count = count
		data = PackedFloat32Array()


var _grass: Batch
var _rows: Batch
var _far: Batch
var _plots := {}
var _rng := RandomNumberGenerator.new()
var _clearing := false


func _init() -> void:
	var stalks := ShaderMaterial.new()
	var stakes := ShaderMaterial.new()
	var leaves := ShaderMaterial.new()
	stalks.shader = Meadow
	stakes.shader = VineLeaves
	stakes.set_shader_parameter("trellis",true)
	leaves.shader = VineLeaves
	leaves.set_shader_parameter("leaves",Atlas)
	var models := Models.new()
	_grass = Batch.new(models.meadow(stalks))
	_grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rows = Batch.new(models.trellis(stakes,leaves))
	_far = Batch.new(models.trellis(stakes,leaves,false))
	_far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_far)
	add_child(_grass)
	add_child(_rows)

# A high-speed fall can carry the player several rows into a vineyard.
# Clear only the narrow line between the chase camera and the rider.
func sightline(eye: Vector3, focus: Vector3, active: bool) -> void:
	if not active and not _clearing:
		return
	_clearing = active
	_rows.set_instance_shader_parameter(&"sight_end",Vector4(focus.x,focus.y,focus.z,1. if active else 0.))
	if active:
		_rows.set_instance_shader_parameter(&"sight_origin",eye)


func rebuild(road: Node3D) -> void:
	var terrain := road as Road
	var active := {}
	if visible and (terrain.course==2 or terrain.course==3):
		for i in range(2,terrain.tiles.size()-3):
			if not _open(terrain,i):
				continue
			# Only the few new sections entering the road window need planting.
			var tile := terrain.tiles[i][0]>>8
			var key := Vector2i(terrain.course,tile)
			var plot: Plot = _plots.get(key)
			if not plot or plot.origin.distance_squared_to(terrain.center[i])>0.0001:
				plot = Plot.new()
				plot.origin = terrain.center[i]
				for s: int in [-1,1]:
					_rng.seed = tile*7919+24731*s+terrain.course
					_grasses(terrain,i,s,plot.grass)
					_vines(terrain,i,tile,s,plot.vines)
			active[key] = plot
			# The grass shader finishes fading by 109 m. Leave room for
			# two tile advances and the chase camera between ring updates.
			if i<43 and plot.origin.distance_squared_to(terrain.center[12])<129.*129.:
				_grass.include(plot.grass)
			# Keep identical leaf placement across the detail transition.
			# Distant vines omit thin canes and fruit beyond the shadow range.
			if i<32:
				_rows.include(plot.vines)
			else:
				_far.include(plot.vines)
	_plots = active
	_far.draw()
	_rows.draw()
	_grass.draw()


func _open(road: Road, i: int) -> bool:
	for k in range(i-1,i+3):
		var t := road.tiles[k]
		if t[18]==2 or t[11]==3 or t[13] in [1,2,3,4,7]:
			return false
	return true


func _position(road: Road, i: int, side: int, f: float, offset: float) -> Vector3:
	var distance := side*offset
	var start_lane := road.edge(i,side)+distance/Road.LATERAL
	var end_lane := road.edge(i+1,side)+distance/Road.LATERAL
	var a := road.at(road.tiles[i][0],start_lane,road.surface_height(i,distance)).origin
	var b := road.at(road.tiles[i+1][0],end_lane,road.surface_height(i+1,distance)).origin
	return a.lerp(b,f)


func _grasses(road: Road, i: int, side: int, plants: Plants) -> void:
	var green := road.course==2
	var count := _rng.randi_range(2,7)
	for j in count:
		var f := _rng.randf_range(0.0,1.0)
		var offset := _rng.randf_range(1.373,4.637)
		var size := _rng.randf_range(0.661,1.164)
		var height := _rng.randf_range(0.67,1.404)
		var p := _position(road,i,side,f,offset)
		# Shear the tuft's base along the current grade but keep blades
		# upright. A flat base would float on the downhill side of a crest.
		var yaw := lerpf(road.angle[i],road.angle[i+1],f)
		var across := Vector3(cos(yaw),0.,sin(yaw))
		var grade := road.tiles[i][2]*Road.HEIGHT/Road.STEP
		var back := Vector3(-across.z,-grade,across.x)
		var basis := Basis(across,Vector3.UP,back)*Basis(Vector3.UP,_rng.randf()*TAU)
		basis = basis.scaled_local(Vector3(size,height,size))
		var tone := Color("909f64") if green else Color("c5a972")
		tone = tone.lerp(Color("e6cb93"),_rng.randf_range(0.04,0.864))
		tone.a = _rng.randf()
		plants.plant(Transform3D(basis,p),tone)


func _vines(road: Road, i: int, tile: int, side: int, plants: Plants) -> void:
	var t := road.tiles[i]
	if absi(t[1])>19 or absi(t[2])>51:
		return
	# Farm boundaries use the same parcel offsets as the houses and barns
	# placed by the course. Leave a clear strip around every farmhouse.
	var n := tile+7*int(side>0)
	var napa := road.course==3
	if napa and (n%22<=1 or n%22>=20):
		return
	var parcel := (n+9*int(side<0))/18
	if posmod(parcel*17+side*3,11) >= (8 if napa else 4):
		return
	var count := 2 if tile%2==0 else 1
	for row in count:
		var f := (tile%2+2*row)/3.0+0.119
		var offset := 6.836 if napa else 16.114
		var spans := 4 if napa else 2
		if napa and ((n%7==0 and f<0.36) or (n%7==6 and f>0.66)):
			offset += Models.SPAN
			spans -= 1
		var p := _position(road,i,side,f,offset)
		for j in spans:
			var q := _position(road,i,side,f,offset+Models.SPAN*(j+1))
			var x := (q-p)/Models.SPAN
			var z := x.cross(Vector3.UP).normalized()
			var height := 0.938+0.074*sin(19.352*tile+4.27*j+row)
			var basis := Basis(x,Vector3.UP*height,z)
			var tone := Color("9fb866").lerp(Color("e6d87e"),0.52+0.36*sin(7.973*tile+row*3.43+j))
			plants.plant(Transform3D(basis,p),tone)
			p = q
