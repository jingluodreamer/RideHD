extends RefCounted
const Ride := preload("ride.gd")
const Profile := preload("profile.gd")
const LIMITS := [Vector2(1920.,1200.), Vector2(1440.,900.), Vector2(2880.,1800.)]
var _window: Window
var _game: Ride
var _profile: Profile

func bind(window: Window, game: Ride, profile: Profile) -> void:
	_window = window
	_game = game
	_profile = profile
	_window.size_changed.connect(_resolution)
	apply()

func apply() -> void:
	var current := DisplayServer.window_get_mode()
	if _profile.fullscreen != (current in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _profile.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_game.sky.motion_enabled = _profile.blur
	AudioServer.set_bus_volume_db(0,linear_to_db(_profile.volume*.01))
	_resolution()

func _resolution() -> void:
	# HUD text is always drawn at display resolution. Higher settings also
	# supersample on smaller screens, where a cap alone would have no effect.
	var size := DisplayServer.window_get_size()
	var level := _profile.quality
	var budget: Vector2 = LIMITS[level]
	var ratio := minf(1.3 if level == 2 else 1.,minf(budget.x/maxi(1,size.x),budget.y/maxi(1,size.y)))
	# MSAA covers silhouettes. SMAA also smooths high-contrast seams,
	# hairline paintwork and leaves inside the rasterized triangles.
	_window.msaa_3d = Viewport.MSAA_4X if level==2 else (Viewport.MSAA_DISABLED if level==1 else Viewport.MSAA_2X)
	_window.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if level==1 else Viewport.SCREEN_SPACE_AA_SMAA
	# FSR cannot be selected at a supersampling scale, even momentarily.
	if ratio >= .999:
		_window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_window.scaling_3d_scale = maxf(.25,ratio)
	if ratio < .999:
		_window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	_window.fsr_sharpness = .63
	_game.sky.sun.directional_shadow_max_distance = 57. if level==1 else 88.
	_game.sky.environment.ssao_enabled = level!=1
