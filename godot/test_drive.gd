extends RefCounted
## Command-line regression checks reuse rr95's own event queue and clock.
## Never run timed input or captures against the player's normal save path.
var arguments := PackedStringArray()
var folder := ""
var times := PackedInt32Array()
var next := 0
var start := 0
var last_screen := -999
var last_mode := -1
var last_tick := 0
var sprint_started := false

func prepare() -> bool:
	var root := OS.get_environment("XDG_DATA_HOME")
	var cmd := OS.get_cmdline_user_args()
	if not root.is_absolute_path() or not cmd.has("--quit-after-ms") or not cmd.has("--test-drive"):
		return false
	folder = root.path_join("captures")
	var i := 0
	while i < cmd.size():
		var opt := cmd[i]
		i += 1
		match opt:
			"--test-drive":
				continue
			"--autopilot","--autopilot-left","--no-cops":
				arguments.append(opt)
			"--press","--hold","--race-speed","--quit-after-ms":
				if i >= cmd.size():
					return false
				arguments.append(opt)
				arguments.append(cmd[i])
				i += 1
			"--frames":
				if i >= cmd.size():
					return false
				for v in cmd[i].split(",",false):
					times.append(int(v))
				times.sort()
				i += 1
			_:
				return false
	if times.size() and DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	start = Time.get_ticks_msec()
	return true

func update(screen: int, game: Node3D, viewport: Viewport) -> void:
	var now := Time.get_ticks_msec()-start
	if last_tick and now-last_tick > 100:
		print("HD gap=",now-last_tick," ms at ",now," screen=",last_screen)
	last_tick = now
	var mode: int = game.player.mode if game.player and screen==-1 else -1
	if last_screen!=screen or mode!=last_mode:
		print("HD t=",now," screen=",screen," mode=",mode)
		last_screen = screen
		last_mode = mode
	if next>=times.size() or now<times[next]:
		return
	var path := folder.path_join("%05d.png"%times[next])
	next += 1
	await RenderingServer.frame_post_draw
	if not is_instance_valid(viewport):
		return
	var image := viewport.get_texture().get_image()
	if image:
		var error := image.save_png(path)
		print("HD frame=",now," fps=",Engine.get_frames_per_second()," size=",image.get_size()," result=",error)

# Exercise the exported launcher without an installation or external inputs.
func update_launcher(screen: int, game: Node3D, viewport: Viewport) -> bool:
	var now := Time.get_ticks_msec()-start
	if not sprint_started and arguments.has("--autopilot") and now>=2000:
		sprint_started = true
		for key: int in [KEY_ENTER,KEY_W]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			event.keycode = key
			event.pressed = true
			Input.parse_input_event(event)
	if now>=int(arguments[arguments.find("--quit-after-ms")+1]):
		return true
	update(screen,game,viewport)
	return false
