extends Node

const Core := preload("res://core.gd")
const Ride := preload("res://ride.gd")
const Interface := preload("res://interface.gd")
var core := Core.new()
var game := Ride.new()
var ui := Interface.new()
var view := preload("res://view_options.gd").new()
var closing := false
var warming := false
var deadline := 0
var test_drive: RefCounted
const Launch := preload("launch.gd")
var launch: Launch

func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().title = "暴力摩托高清版"
	view.bind(get_window(),game,core)
	add_child(game)
	game.hide()
	add_child(ui)
	ui.bind(core,game)
	var check := preload("res://test_drive.gd").new()
	if check.prepare():
		test_drive = check
	var local := Core.local_data()
	if Launch.valid(local):
		_start_native(local)
	else:
		launch = Launch.new(self,game,ui)
		launch.play.connect(_start_native)

func _start_native(data: String) -> void:
	ui.error = core.start(data,test_drive.arguments if test_drive else PackedStringArray())
	if not ui.error.is_empty():
		if launch:
			launch.home("未能启动比赛程序，请检查安装文件。")
		ui.queue_redraw()
		return
	ui.home = false
	ui.high_res_menu = false
	ui.screen = -10
	ui.queue_redraw()
	view.sync_native()
	# Compile the flag and rider materials behind the opaque startup logo
	# while the simulation is loading. The pipe already buffers the latest page.
	warming = true
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	game.showroom(9,0,1,0)
	game.show()
	var starter := Ride.Person.new()
	game.sky.camera.add_child(starter)
	starter.setup(0,10)
	starter.position = Vector3(.1,-.88,-3.8)
	starter.pose(.016,{"kind":10,"action":starter.Action.FLAG,"time":.58})
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	starter.hide()
	starter.queue_free()
	game.hide()
	warming = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_close()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not test_drive and ui and ui.sprint:
		ui.sprint.paused = true
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if not test_drive and core and core.pid > 0 and ui and ui.screen == -1:
			core.focus(what == NOTIFICATION_APPLICATION_FOCUS_IN)

func _close() -> void:
	if closing:
		return
	closing = true
	if core.pid<0:
		deadline = Time.get_ticks_msec()
		if launch and launch.exhaust.playing:
			launch.exhaust.stop()
			launch.exhaust.stream = null
			deadline += 150
		return
	core.request_close()
	deadline = Time.get_ticks_msec()+2500

func _exit_tree() -> void:
	core.stop()

func _process(delta: float) -> void:
	if warming:
		return
	if core.pid < 0:
		if closing:
			if Time.get_ticks_msec()>=deadline:
				get_tree().quit()
		elif launch:
			launch.update(delta)
			if test_drive and test_drive.update_launcher(ui.screen,game,get_viewport()):
				_close()
		return
	var packet := core.take()
	if core.finished() or (closing and Time.get_ticks_msec()>deadline):
		if core.received == 0 and not closing:
			push_error(core.diagnostic)
			ui.error = "比赛程序未能启动，请检查游戏数据是否完整。"
			ui.queue_redraw()
			core.stop()
			return
		get_tree().quit()
		return
	if not packet.is_empty():
		if packet[0] == 2:
			game.receive(packet)
			ui.show_race(game)
		elif packet[0]==4:
			ui.movie(packet)
		else:
			view.receive(packet)
			ui.show_menu(packet)
	if ui.screen == -1:
		game.tick(delta)
	elif ui.high_res_menu:
		game.preview(delta)
	if test_drive:
		test_drive.update(ui.screen,game,get_viewport())

func _input(event: InputEvent) -> void:
	if closing:
		return
	if event is InputEventKey:
		if event.keycode == KEY_F11 or (event.meta_pressed and event.keycode == KEY_F):
			if event.pressed and not event.echo:
				view.toggle_fullscreen()
			return
		if event.keycode == KEY_ESCAPE and ui.error:
			_close()
			return
		if event.meta_pressed and event.keycode == KEY_Q:
			_close()
			return
		if launch and core.pid<0:
			launch.input(event)
			return
		if ui.high_res_menu and ui.screen==15 and event.keycode==KEY_ESCAPE:
			if event.pressed and not event.echo:
				var target: Vector2 = ui.page.items[2].point
				core.send(2,int(target.x),int(target.y))
				core.send(3,int(target.x),int(target.y),1)
				core.send(3,int(target.x),int(target.y),0)
			return
		# Only the vector menus consume letter keys. Native text fields,
		# rebinding prompts and race controls still receive physical keys.
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		var alias: bool = key in [KEY_W,KEY_A,KEY_S,KEY_D] and not (event.meta_pressed or event.ctrl_pressed or event.alt_pressed or event.shift_pressed)
		if ui.high_res_menu and ui.screen<28 and event.pressed and (alias or key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]):
			var previous: bool = key in [KEY_UP,KEY_LEFT,KEY_W,KEY_A]
			if previous:
				core.send(1,225,1)
			core.send(1,43,1)
			core.send(1,43,0)
			if previous:
				core.send(1,225,0)
			return
		core.key(event,ui.screen == -1)
	elif event is InputEventMouse:
		if launch and core.pid<0:
			launch.input(event)
		else:
			ui.pointer(event)
