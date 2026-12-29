extends Node3D

const Builder = preload("res://bike/bike_mesh.gd")
const Surface = preload("res://bike/bike.gdshader")
const FRONT_AXLE = Vector3(0, Builder.AXLE, -Builder.REAR)
const REAR_AXLE = Vector3(0, Builder.AXLE, Builder.REAR)
static var _fork_axis := (Builder.HEAD - FRONT_AXLE).normalized()
static var _swing_axis := (REAR_AXLE - Builder.PIVOT).normalized()
static var _swing_length_squared := (REAR_AXLE - Builder.PIVOT).length_squared()
const SEAT_PIVOT = Vector3(0, .68, .22)

# Geometry is shared by class and detail level. Each rider has a single finish
# instance so braking, police strobes and livery can change independently.
static var _models: Dictionary = {}
static var _windscreen: ShaderMaterial
var _parts: Array[MeshInstance3D] = []
var _surface := ShaderMaterial.new()
var _hero := false
var _police := false
var _model := -1
var _trim := -1
var _phase := 0.
var _roll := 0.
var _steer := 0.
var _dive := 0.
var _low := false

func setup(index: int, paint: Color, hero: bool, police: bool, character := 0) -> void:
	_hero = hero
	_police = police
	_phase = index * 2.47
	_surface.shader = Surface
	_surface.set_shader_parameter("makes",preload("res://bike/makers.svg"))
	_surface.set_shader_parameter("police",police)
	_surface.set_shader_parameter("paint",paint)
	_surface.set_shader_parameter("entrant",character if hero and not police else -1)
	_surface.set_shader_parameter("number",float(posmod(index+1,100)))
	if _parts.is_empty():
		for label: String in ["Chassis","RearWheel","FrontWheel","ClipOns","Swingarm","FrontFork"]:
			var part := MeshInstance3D.new()
			part.name = label
			add_child(part)
			part.set_instance_shader_parameter(&"component",_parts.size())
			_parts.append(part)
	_model = -1

func lights(enabled: bool) -> void:
	_surface.set_shader_parameter("night",enabled)

func _select(variant: int) -> void:
	var model := Builder.Spec.COP if _police else clampi(variant,0,Builder.Spec.AGGRESSORE)
	var family := Builder.family_for(model)
	if not _hero and is_inside_tree():
		var camera := get_viewport().get_camera_3d()
		if camera:
			var limit := 12. if _low else 14.5
			_low = global_position.distance_squared_to(camera.global_position) > limit*limit
	else:
		_low = false
	var tier := Builder.DETAIL if _hero else (Builder.FAR if _low else Builder.ROAD)
	# Two shared levels per family and 16 close-up slots. This caps the
	# cache at 24 sets even after browsing the whole showroom.
	var key := 8+model if _hero else family*2+tier
	if _trim != model:
		_trim = model
		var spec: Dictionary = Builder.Spec.DATA[model]
		_surface.set_shader_parameter("short_cowl",spec.shell in [Builder.Spec.BARE,Builder.Spec.BELLY])
		_surface.set_shader_parameter("tail_offset",Vector2(spec.reach,spec.rise))
		_surface.set_shader_parameter("trim",float(model%5))
		_surface.set_shader_parameter("model",model)
	if _model == key:
		return
	_model = key
	if not _models.has(key):
		_models[key] = Builder.new().build(family,tier,model)
	var meshes: Array = _models[key]
	for i in _parts.size():
		_parts[i].visible = i < meshes.size()
		_parts[i].mesh = meshes[i] if i < meshes.size() else null
		_parts[i].transform = Transform3D.IDENTITY
		if _parts[i].mesh:
			_parts[i].set_surface_override_material(0,_surface)
	# Keep only the close-up screen transparent. The rest of the bike
	# stays in the opaque pass, with its own paint and brake-light state.
	var chassis := _parts[Builder.FRAME]
	if chassis.mesh.get_surface_count() == 2:
		if not _windscreen:
			_windscreen = ShaderMaterial.new()
			_windscreen.shader = preload("res://bike/screen.gdshader")
		chassis.set_surface_override_material(1,_windscreen)

func pose(delta: float, state: Dictionary) -> void:
	_select(int(state.get("variant",_trim if _trim>=0 else 12)))
	var time := float(state.get("time",0.))
	var brake := clampf(float(state.get("brake",0.)),0.,1.)
	var speed := float(state.get("speed",0.))
	var riding := int(state.get("mode",0)) == 0
	var lean := clampf(float(state.get("lean",0.)),-1.,1.) if riding else 0.
	_surface.set_shader_parameter("brake",brake)
	if _police:
		_surface.set_shader_parameter("siren",smoothstep(-.6,.6,sin(time*11.+_phase)))
	_roll = fposmod(_roll - speed*delta/Builder.AXLE,TAU)
	if _low:
		return
	_surface.set_shader_parameter("rolling",smoothstep(1.,24.,absf(speed)))
	var dt := clampf(delta,0.,.1)
	var target := -lean*lerpf(.17,.032,smoothstep(1.,24.,absf(speed)))
	_steer = lerpf(_steer,target,1.-exp(-dt*12.))
	_dive = lerpf(_dive,brake*smoothstep(0.,3.,absf(speed)),1.-exp(-dt*15.))
	var jounce := sin(28.*time+_phase)*.0025 + sin(17.*time+_phase)*.003
	jounce *= smoothstep(0.,20.,absf(speed))
	var shift := float(state.get("shift",0.))
	var rpm := float(state.get("rpm",0.))
	jounce += rpm*.0011*sin(time*87.+_phase)
	var height := jounce - .006*_dive - .004*absf(lean) + (0. if riding else .01)
	var pitch := Basis(Vector3.RIGHT,-.032*_dive+jounce*.45-.008*shift)
	var frame := Transform3D(pitch,SEAT_PIVOT-pitch*SEAT_PIVOT+Vector3.UP*height)
	# Keep the swingarm length fixed as its pivot rises or falls.
	var pivot := frame * Builder.PIVOT
	var dy := REAR_AXLE.y - pivot.y
	var z := REAR_AXLE.z - sqrt(_swing_length_squared - dy*dy)
	frame.origin.z += z - pivot.z
	pivot.z = z
	_parts[Builder.FRAME].transform = frame

	# Re-align the fork and swingarm between the sprung frame and fixed contact
	# points. Only the two wheel meshes spin. Calipers stay with the suspension.
	var head := frame * Builder.HEAD
	var rake := _fork_axis.signed_angle_to(head-FRONT_AXLE,Vector3.RIGHT)
	var turn := Basis(Vector3.RIGHT,rake) * Basis(_fork_axis,_steer)
	var swing := Basis(Vector3.RIGHT,_swing_axis.signed_angle_to(REAR_AXLE-pivot,Vector3.RIGHT))
	var spin := Basis(Vector3.RIGHT,_roll)
	# Give the IK solver the exact rigid transforms applied to the saddle
	# and handlebars, expressed in the bike's local coordinates.
	state["seat_frame"] = frame
	state["steering_frame"] = Transform3D(turn,head-turn*Builder.HEAD)
	_parts[Builder.STEERING].transform = Transform3D(turn,head)
	_parts[Builder.FORK].transform = Transform3D(turn,FRONT_AXLE)
	_parts[Builder.SWINGARM].transform = Transform3D(swing,pivot)
	_parts[Builder.REAR_WHEEL].transform = Transform3D(spin,REAR_AXLE)
	_parts[Builder.FRONT_WHEEL].transform = Transform3D(turn*spin,FRONT_AXLE)
