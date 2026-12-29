extends RefCounted
## This screen only runs outside the original game session.
const Sprint := preload("sprint.gd")
const Game := preload("ride.gd")
const Interface := preload("interface.gd")
const SOURCE := "user://installation.cfg"
signal play(path: String)
var game: Game
var ui: Interface
var folder := ""
var dialog := FileDialog.new()
var exhaust := AudioStreamPlayer.new()

func _init(parent: Node, ride: Game, display: Interface) -> void:
	game = ride
	ui = display
	var saved := ConfigFile.new()
	if saved.load(SOURCE)==OK:
		folder = saved.get_value("game","folder","")
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050
	stream.buffer_length = .12
	exhaust.stream = stream
	parent.add_child(exhaust)
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	dialog.use_native_dialog = true
	dialog.title = "选择包含 DATA、IMAGES、AUDIO 和 TEXT 的游戏目录"
	dialog.dir_selected.connect(_selected)
	parent.add_child(dialog)
	home()

func home(problem := "") -> void:
	exhaust.stop()
	ui.sprint = null
	ui.error = ""
	ui.home = true
	ui.problem = problem
	ui.high_res_menu = true
	ui.screen = 9
	ui.page.items.clear()
	for label in ["海岸试骑","完整游戏","退出游戏"]:
		ui.page.items.append({"label":label,"enabled":true})
	ui.choice = 0 if problem.is_empty() else 1
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.showroom(9,0,1,0)
	game.show()

func _selected(path: String) -> void:
	if not valid(path):
		ui.problem = "目录不完整，请选择包含 DATA、IMAGES、AUDIO 和 TEXT 的文件夹。"
		return
	folder = path
	var saved := ConfigFile.new()
	saved.set_value("game","folder",folder)
	saved.save(SOURCE)
	play.emit(folder)

static func valid(path: String) -> bool:
	if path.is_empty():
		return false
	for file in ["DATA/GLOBAL.RSC","DATA/BIKESPEC.RSC","DATA/FAMILIES.RSC","DATA/PALETTE.RAW",
			"TEXT/ENU.DLL","TEXT/FUTB.DLL","TEXT/FUTD.DLL","TEXT/FUTR.DLL","TEXT/BADLOC.DLL",
			"IMAGES/MAIN.RRI","IMAGES/SPLASH.RRI","IMAGES/MATTE.BOB"]:
		if not FileAccess.file_exists(path.path_join(file)):
			return false
	return DirAccess.dir_exists_absolute(path.path_join("AUDIO/EFFECTS")) and DirAccess.dir_exists_absolute(path.path_join("AUDIO/MUSIC"))

func start_sprint() -> void:
	ui.home = false
	ui.sprint = Sprint.new()
	exhaust.play()
	update(0.)

func update(dt: float) -> void:
	if ui.home:
		game.preview(dt)
		return
	var race := ui.sprint
	var gas := Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake := Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	if not race.done:
		game.receive(race.step(dt,gas,brake,float(right)-float(left)))
		game.tick(dt)
		ui.show_race(game)
	if exhaust.playing:
		race.sound(exhaust.get_stream_playback(),exhaust.stream.mix_rate)

func activate() -> void:
	match ui.choice:
		0: start_sprint()
		1:
			if valid(folder):
				play.emit(folder)
			else:
				dialog.popup_centered_ratio(.75)
		2: ui.get_tree().quit()

func input(event: InputEvent) -> void:
	if dialog.visible:
		return
	if ui.home and event is InputEventMouse:
		for i in ui.page.items.size():
			if ui._option_rect(i).has_point(event.position):
				ui.choice = i
				if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
					activate()
				return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = event.keycode
	if ui.home:
		match key:
			KEY_UP, KEY_LEFT, KEY_W, KEY_A: ui.choice = posmod(ui.choice-1,3)
			KEY_DOWN, KEY_RIGHT, KEY_S, KEY_D: ui.choice = (ui.choice+1)%3
			KEY_ENTER, KEY_KP_ENTER: activate()
			KEY_F2: dialog.popup_centered_ratio(.75)
			KEY_ESCAPE: ui.get_tree().quit()
	elif ui.sprint.done:
		if key==KEY_ESCAPE or key==KEY_BACKSPACE:
			home()
		elif key==KEY_ENTER or key==KEY_KP_ENTER:
			start_sprint()
	elif key==KEY_ESCAPE:
		ui.sprint.paused = not ui.sprint.paused
	elif key==KEY_BACKSPACE and ui.sprint.paused:
		home()
	elif key in [KEY_J,KEY_INSERT,KEY_ENTER,KEY_SPACE]:
		ui.sprint.strike(key)
