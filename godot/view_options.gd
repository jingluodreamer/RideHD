extends RefCounted
## Godot owns the real window and 3D render targets. The native display page
## edits the same flags. Keep them separate from the classic port's rr95.ini.
const Core := preload("core.gd")
const Ride := preload("ride.gd")
const FILE := "user://display.cfg"
const FULLSCREEN := 4
const STILL := 8
const ORIGINAL := 16
const LIMITS := [Vector2(1920.,1200.), Vector2(1440.,900.), Vector2(2880.,1800.)]

var _window: Window
var _game: Ride
var _core: Core
var _flags := 0
var _serial := 0
var _sync := -1

func bind(window: Window, game: Ride, core: Core) -> void:
	_window = window
	_game = game
	_core = core
	var file := ConfigFile.new()
	if file.load(FILE) == OK:
		var level := int(file.get_value("display","quality",0))
		_flags = level if level in [0,1,2] else 0
		if file.get_value("display","fullscreen",false):
			_flags |= FULLSCREEN
		if not file.get_value("display","motion_blur",true):
			_flags |= STILL
		if not file.get_value("display","video_4x",true):
			_flags |= ORIGINAL
	_window.size_changed.connect(_resolution)
	_apply()

func sync_native() -> void:
	# Ignore frames still in transit when the player uses the fullscreen key.
	_serial = (_serial+1) & 65535
	_core.send(5,_flags,_serial)

func toggle_fullscreen() -> void:
	var mode := DisplayServer.window_get_mode()
	if mode in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
		_flags &= ~FULLSCREEN
	else:
		_flags |= FULLSCREEN
	_apply()
	_save()
	sync_native()

func receive(packet: PackedByteArray) -> void:
	if packet.decode_u32(44) != _serial:
		return
	var limit := packet.decode_u16(48)
	if limit in [30,60,120] and limit != Engine.max_fps:
		Engine.max_fps = limit
	var sync := packet.decode_u16(50)
	if sync != _sync:
		_sync = sync
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if sync else DisplayServer.VSYNC_DISABLED)
	var flags := packet.decode_u32(40)
	if flags == _flags or flags > 31 or (flags & 3) == 3:
		return
	_flags = flags
	_apply()
	_save()

func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("display","quality",_flags & 3)
	file.set_value("display","fullscreen",bool(_flags & FULLSCREEN))
	file.set_value("display","motion_blur",not (_flags & STILL))
	file.set_value("display","video_4x",not (_flags & ORIGINAL))
	if file.save(FILE) != OK:
		push_warning("本次画面设置已生效，但未能写入 "+ProjectSettings.globalize_path(FILE))

func _apply() -> void:
	var fullscreen := bool(_flags & FULLSCREEN)
	var current := DisplayServer.window_get_mode()
	if fullscreen != (current in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_game.sky.motion_enabled = not (_flags & STILL)
	_resolution()

func _resolution() -> void:
	# HUD text is always drawn at display resolution. Higher settings also
	# supersample on smaller screens, where a cap alone would have no effect.
	var size := DisplayServer.window_get_size()
	var level := _flags & 3
	var budget: Vector2 = LIMITS[level]
	var ratio := minf(1.3 if level == 2 else 1.,minf(budget.x/maxi(1,size.x),budget.y/maxi(1,size.y)))
	# MSAA covers silhouettes. SMAA also smooths high-contrast seams,
	# hairline paintwork and leaves inside the rasterized triangles.
	_window.msaa_3d = Viewport.MSAA_4X if level==2 else Viewport.MSAA_2X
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
