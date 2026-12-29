extends RefCounted
const Ride := preload("ride.gd")
const Profile := preload("profile.gd")
const LIMITS := [Vector2(1920.,1200.), Vector2(1440.,900.), Vector2(2880.,1800.)]
var _window: Window
var _game: Ride
var _profile: Profile
var _paused := false
var _focused := true
var _level := -1
var _high_refresh := false
var _base_scale := 1.
var _target := 60.
var _tier := 0
var _frames := 0
var _slow_frames := 0
var _seconds := 0.
var _settling := 0.
var _stable := 0
var _recovery := 6
var _trial := 0
const SCALES := [1.,.9,.8,.72]

func bind(window: Window, game: Ride, profile: Profile) -> void:
	_window = window
	_game = game
	_profile = profile
	_window.size_changed.connect(_resolution)
	apply()
	# Prime the first downscale pass on the opening screen. Otherwise
	# first-use pipeline creation can stall a busy corner mid-race.
	if _base_scale>=.999 and _level!=2:
		_scale(SCALES[1])
		RenderingServer.frame_post_draw.connect(_restore_scale,CONNECT_ONE_SHOT)

func _restore_scale() -> void:
	_scale(_base_scale*SCALES[_tier])

func focus(value: bool) -> void:
	_focused = value
	pause(_paused)

func pause(value: bool) -> void:
	_paused = value
	OS.low_processor_usage_mode = value or not _focused
	if not _focused:
		Engine.max_fps = 12
	elif value:
		Engine.max_fps = 24
	else:
		Engine.max_fps = 120 if _profile.high_refresh else 60

func apply() -> void:
	pause(_paused)
	var current := DisplayServer.window_get_mode()
	if _profile.fullscreen != (current in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if _profile.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_game.sky.motion_enabled = _profile.blur
	_game.wide_view = _profile.wide_view
	_game.steady_view = _profile.steady_view
	_game.road.display_line(_profile.show_line)
	_game.weather.enabled = _profile.weather
	if not _profile.weather:
		_game.weather.hide()
	AudioServer.set_bus_volume_db(0,linear_to_db(_profile.volume*.01))
	if _level!=_profile.quality or _high_refresh!=_profile.high_refresh:
		_resolution()

func _resolution() -> void:
	# HUD text is always drawn at display resolution. Higher settings also
	# supersample on smaller screens, where a cap alone would have no effect.
	var size := DisplayServer.window_get_size()
	var level := _profile.quality
	_level = level
	_high_refresh = _profile.high_refresh
	var budget: Vector2 = LIMITS[level]
	var ratio := minf(1.3 if level == 2 else 1.,minf(budget.x/maxi(1,size.x),budget.y/maxi(1,size.y)))
	# Keep the multisample pipeline stable throughout each race. In
	# balanced mode SMAA smooths silhouettes and fine paintwork in one pass.
	_window.msaa_3d = Viewport.MSAA_4X if level==2 else Viewport.MSAA_DISABLED
	_window.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if level==1 else Viewport.SCREEN_SPACE_AA_SMAA
	_base_scale = ratio
	var hz := DisplayServer.screen_get_refresh_rate(_window.current_screen)
	_target = 120. if _profile.high_refresh else 60.
	if hz>0.:
		_target = minf(hz,_target)
	_tier = 0
	_frames = 0
	_slow_frames = 0
	_seconds = 0.
	_settling = 0.
	_stable = 0
	_recovery = 6
	_trial = 0
	_scale(ratio)
	var sun := _game.sky.sun
	sun.directional_shadow_max_distance = [72.,57.,88.][level]
	_game.sky.environment.ssao_enabled = level!=1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level==2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = [.167,.24,.067][level]
	sun.directional_shadow_blend_splits = level==2

func _scale(ratio: float) -> void:
	# FSR cannot be selected at a supersampling scale, even momentarily.
	if ratio >= .999:
		_window.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	_window.scaling_3d_scale = maxf(.25,ratio)
	if ratio < .999:
		_window.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	_window.fsr_sharpness = .63

# Keep ultra quality fixed. Ignore interruptions and single long
# frames. If restoring detail immediately costs frames, wait longer before
# trying again so a sustained GPU load doesn't cause repeated resizes.
func sample(dt: float) -> void:
	if _profile.quality==2 or dt<=0. or dt>.1 or _paused:
		_slow_frames = 0
		return
	if _settling>1.e-8:
		_settling -= dt
		return
	_frames += 1
	_seconds += dt
	# Six consecutive frames over 1.5 budgets warrant an early step.
	# Ignore individual hitches and leave a full second between changes.
	_slow_frames = _slow_frames+1 if dt*_target>=1.5 else 0
	var sustained := _slow_frames>=6
	if not sustained and _seconds+1.e-8<.5:
		return
	var rate := _frames/_seconds
	if _seconds+1.e-8<1.:
		if not sustained and (_tier!=0 or rate>=_target*.78):
			return
		_settling = maxf(.3,1.-_seconds)
	_slow_frames = 0
	_frames = 0
	_seconds = 0.
	var last := _tier
	if _trial>0:
		_trial -= 1
		if _trial==0:
			_recovery = 6
	if sustained or rate<_target*.9:
		if _trial>0:
			_recovery = mini(30,_recovery*2)
			_trial = 0
		var last_tier := 2 if _profile.quality==0 else SCALES.size()-1
		_tier = mini(_tier+1,last_tier)
		_stable = 0
	elif rate>=_target*.97 and _tier>0:
		_stable += 1
		if _stable>=_recovery:
			_tier -= 1
			_stable = 0
			_trial = 9
	else:
		_stable = 0
	if last!=_tier:
		_game.sky.environment.ssao_enabled = _profile.quality==0 and _tier==0
		_scale(_base_scale*SCALES[_tier])
