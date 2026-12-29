extends Node3D

const Tour := preload("res://tour.gd")
const HDRI := preload("res://surfaces/kloppenheim_06_puresky_4k.hdr")
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var camera := Camera3D.new()
var _shutter := MeshInstance3D.new()
var _motion := ShaderMaterial.new()
var motion_enabled := true
var _day: Sky
var _dusk: Dictionary[int,Sky] = {}
var _headlamp := SpotLight3D.new()
var _rim := OmniLight3D.new()
var _studio: ReflectionProbe
var _bounce: OmniLight3D

func _init() -> void:
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = HDRI
	panorama.filter = true
	var sky := Sky.new()
	sky.sky_material = panorama
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	_day = sky
	environment.sky_rotation = Vector3(0,-.7,0)
	environment.background_energy_multiplier = .82
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = .85
	environment.ambient_light_color = Color("adc3da")
	environment.ambient_light_energy = .86
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = .98
	environment.tonemap_white = 5.6
	environment.ssao_enabled = true
	environment.ssao_radius = .455
	environment.ssao_intensity = 2.88
	environment.ssao_detail = .94
	environment.ssao_power = 1.84
	environment.ssao_light_affect = .46
	environment.fog_enabled = true
	environment.fog_light_color = Color("afc3d6")
	environment.fog_light_energy = .84
	environment.fog_density = .0042
	environment.fog_sky_affect = .16
	environment.fog_sun_scatter = .13
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.067
	environment.adjustment_saturation = .945
	environment.glow_enabled = true
	environment.glow_intensity = .32
	environment.glow_strength = .81
	environment.glow_bloom = .012
	environment.glow_hdr_threshold = 1.36
	sun.light_color = Color("ffe6c7")
	sun.light_energy = 2.0
	sun.light_angular_distance = .48
	sun.shadow_enabled = true
	sun.shadow_bias = .034
	sun.shadow_normal_bias = .68
	sun.directional_shadow_max_distance = 88
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = .067
	sun.directional_shadow_split_2 = .18
	sun.directional_shadow_split_3 = .43
	sun.directional_shadow_blend_splits = true
	sun.rotation_degrees = Vector3(-36,59,0)
	add_child(sun)
	camera.fov = 53.
	camera.near = .11
	camera.far = 1600.
	camera.current = true
	add_child(camera)
	# A short exposure affects passing scenery only. Set up its pipeline
	# beneath the startup logo so it is ready before the rider accelerates.
	var film := QuadMesh.new()
	film.size = Vector2(2.,2.)
	_motion.shader = preload("shutter.gdshader")
	_motion.render_priority = -127
	_shutter.mesh = film
	_shutter.material_override = _motion
	_shutter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shutter.position.z = -1.
	camera.add_child(_shutter)
	_headlamp.light_color = Color("e3f2ff")
	_headlamp.light_energy = 6.4
	_headlamp.spot_angle = 29.
	_headlamp.spot_range = 38.
	_headlamp.spot_attenuation = 1.5
	_headlamp.light_specular = .28
	_headlamp.hide()
	add_child(_headlamp)
	_rim.position = Vector3(-2.4,1.,-3.8)
	_rim.omni_range = 6.
	_rim.light_energy = 2.
	_rim.hide()
	camera.add_child(_rim)

func beam(frame: Transform3D, riding: bool) -> void:
	_headlamp.visible = riding and _rim.visible
	if _headlamp.visible:
		_headlamp.transform = frame.translated_local(Vector3(0,.88,-1.07)).rotated_local(Vector3.RIGHT,-.097)

func _evening(route: int) -> void:
	var desert := route==Tour.VEGAS
	if not _dusk.has(route):
		var mat := ShaderMaterial.new()
		mat.shader = preload("dusk.gdshader")
		mat.set_shader_parameter("desert",desert)
		mat.set_shader_parameter("aurora",route==Tour.ICELAND)
		mat.set_shader_parameter("overcast",route==Tour.LONDON)
		mat.set_shader_parameter("clouds",preload("res://surfaces/withered_grass_diff_2k.jpg"))
		var sky := Sky.new()
		sky.sky_material = mat
		sky.radiance_size = Sky.RADIANCE_SIZE_128
		_dusk[route] = sky
	environment.sky = _dusk[route]
	environment.sky_rotation = Vector3.ZERO
	environment.background_energy_multiplier = 1.
	environment.ambient_light_sky_contribution = .42
	environment.ambient_light_color = Color("ffb9d4" if desert else "83afff")
	environment.ambient_light_energy = .71 if desert else .64
	environment.fog_light_color = Color("c76c71" if desert else "314371")
	environment.fog_density = .0051 if desert else .0044
	environment.fog_sky_affect = .04
	environment.glow_intensity = .82
	environment.glow_bloom = .055
	environment.glow_hdr_threshold = .91
	sun.rotation_degrees = Vector3(-17.,-52.,0.)
	sun.light_energy = 1.54 if desert else .68
	sun.light_color = Color("ffb266" if desert else "94c2ff")
	_rim.light_color = Color("ffc682" if desert else "3bcafa")
	_rim.show()

func exposure(speed: float, forward: Vector3) -> void:
	_shutter.visible = motion_enabled and speed > 17.
	if _shutter.visible:
		var distance := minf(speed,66.) * smoothstep(17.,38.,speed) / 255.
		_motion.set_shader_parameter("travel",camera.basis.inverse()*forward*distance)

func select(course: int, route := -1) -> void:
	if _studio:
		_studio.hide()
		_studio.queue_free()
		_studio = null
		_bounce.hide()
		_bounce.queue_free()
		_bounce = null
	_headlamp.hide()
	_rim.hide()
	environment.sky = _day
	environment.sky_rotation = Vector3(0,-.7,0)
	environment.background_energy_multiplier = .82
	environment.ambient_light_sky_contribution = .85
	environment.ambient_light_color = Color("adc3da")
	environment.fog_sky_affect = .16
	environment.glow_intensity = .32
	environment.glow_bloom = .012
	environment.glow_hdr_threshold = 1.36
	sun.light_energy = 2.
	environment.ambient_light_energy = .73
	environment.fog_density = [.0041,.0055,.004,.0037,.0038][course]
	environment.fog_light_color = Color(["b6cada","aac1c7","bccbd8","ebd3ae","bacfdd"][course])
	sun.rotation_degrees = Vector3(-[36.,41.,33.,24.,31.][course],59.,0.)
	sun.light_color = Color(["ffe6c7","fff2dc","ffe1b4","ffce91","ffe2b8"][course])

	match route:
		Tour.TOKYO,Tour.VEGAS: _evening(route)
		Tour.LONDON:
			_evening(route)
			environment.fog_light_color = Color("70819b")
			environment.fog_density = .0063
			environment.ambient_light_color = Color("b8c9de")
			sun.light_energy = 1.13
			sun.light_color = Color("b5d3fa")
			_rim.light_color = Color("ffd294")
		Tour.DUBAI:
			sun.rotation_degrees = Vector3(-26.,-68.,0.)
			sun.light_color = Color("ffdd99")
			environment.fog_light_color = Color("fbc58e")
			environment.fog_density = .0025
			environment.background_energy_multiplier = 1.06
		Tour.KYOTO:
			sun.light_color = Color("ffdc92")
			sun.rotation_degrees = Vector3(-35.,47.,0.)
			environment.fog_density = .0049
			environment.fog_light_color = Color("efc7a1")
		Tour.ICELAND:
			_evening(route)
			sun.light_color = Color("a6cbff")
			environment.ambient_light_color = Color("81bace")
			environment.ambient_light_energy = .92
			environment.fog_light_color = Color("254372")
			environment.fog_density = .0039
			_rim.light_color = Color("48e7c5")
		Tour.RIO:
			sun.rotation_degrees = Vector3(-48.,-47.,0.)
			environment.fog_density = .0033
			environment.fog_light_color = Color("8fd2df")
			sun.light_color = Color("fff0ce")
		Tour.SHANGHAI:
			_evening(route)
			environment.fog_light_color = Color("694588")
			environment.fog_density = .0041
			environment.ambient_light_color = Color("aa97fa")
			environment.sky_rotation = Vector3(0,.87,0)
			_rim.light_color = Color("ff507c")
		Tour.CHONGQING:
			environment.fog_light_color = Color("efbf8e")
			environment.fog_density = .0057
			sun.rotation_degrees = Vector3(-25,-54,0)
			sun.light_color = Color("ffc284")
			sun.light_energy = 2.23
		Tour.ZHANGJIAJIE:
			environment.fog_light_color = Color("9fc6c1")
			environment.fog_density = .0076
			environment.background_energy_multiplier = .66
			sun.light_color = Color("fff5da")
			sun.rotation_degrees = Vector3(-49,126,0)
		Tour.DUNHUANG:
			sun.light_color = Color("ffb969")
			sun.rotation_degrees = Vector3(-18,72,0)
			sun.light_energy = 2.63
			environment.fog_light_color = Color("ffca8b")
			environment.fog_density = .0043
			environment.ambient_light_energy = .51
		Tour.XIAMEN:
			environment.fog_light_color = Color("95c9dc")
			environment.fog_density = .0031
			sun.light_color = Color("fff4da")
			sun.rotation_degrees = Vector3(-32,45,0)
		Tour.ALPS:
			environment.fog_light_color = Color("ccdef3")
			environment.fog_density = .0049
			sun.light_color = Color("f7faff")
			sun.light_energy = 1.67
		Tour.MOROCCO:
			environment.fog_light_color = Color("fac393")
			environment.fog_density = .0038
			sun.light_color = Color("ffddab")
			sun.rotation_degrees = Vector3(-51,109,0)
		Tour.AEGEAN:
			environment.fog_light_color = Color("8ccade")
			environment.fog_density = .0034
			sun.light_color = Color("fff8e2")
			sun.rotation_degrees = Vector3(-52,-67,0)

# Capture just the static scenery around the parked bike. The showroom model
# occupies its own layer, so a change of jacket or bike needs no recapture.
func showroom(at: Transform3D, course: int, indoors: bool) -> void:
	if indoors:
		sun.rotation_degrees = Vector3(-25.,-68.,0.)
		sun.light_energy = 2.6
		sun.light_color = Color("ffe8c6")
		environment.ambient_light_energy = .39
	elif course == 2:
		sun.rotation_degrees = Vector3(-31,-134,0)
		sun.light_energy = 2.43
	_studio = ReflectionProbe.new()
	_studio.size = Vector3(5.,4.,5.)
	_studio.max_distance = 55.
	_studio.intensity = 1.38
	_studio.cull_mask = 1
	_studio.reflection_mask = 2
	_studio.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_studio.position = at * Vector3(0.,1.,0.)
	add_child(_studio)
	_bounce = OmniLight3D.new()
	_bounce.position = at * Vector3(2.10,2.75,-2.05)
	_bounce.light_cull_mask = 2
	_bounce.light_specular = .011
	_bounce.light_color = Color("ecf1fa")
	_bounce.light_energy = 1.68 if indoors else 3.25
	_bounce.omni_range = 6.
	_bounce.light_size = .23
	add_child(_bounce)
