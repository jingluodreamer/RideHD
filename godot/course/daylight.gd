extends Node3D

const HDRI := preload("res://surfaces/kloppenheim_06_puresky_4k.hdr")
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var camera := Camera3D.new()
var _shutter := MeshInstance3D.new()
var _motion := ShaderMaterial.new()
var motion_enabled := true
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

func exposure(speed: float, forward: Vector3) -> void:
	_shutter.visible = motion_enabled and speed > 17.
	if _shutter.visible:
		var distance := minf(speed,66.) * smoothstep(17.,38.,speed) / 255.
		_motion.set_shader_parameter("travel",camera.basis.inverse()*forward*distance)

func select(course: int) -> void:
	if _studio:
		_studio.hide()
		_studio.queue_free()
		_studio = null
		_bounce.hide()
		_bounce.queue_free()
		_bounce = null
	sun.light_energy = 2.
	environment.ambient_light_energy = .73
	environment.fog_density = [.0041,.0055,.004,.0037,.0038][course]
	environment.fog_light_color = Color(["b6cada","aac1c7","bccbd8","ebd3ae","bacfdd"][course])
	sun.rotation_degrees = Vector3(-[36.,41.,33.,24.,31.][course],59.,0.)
	sun.light_color = Color(["ffe6c7","fff2dc","ffe1b4","ffce91","ffe2b8"][course])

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
