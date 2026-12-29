extends Node
const Tour := preload("tour.gd")
const Profile := preload("profile.gd")
const Race := preload("race.gd")
const TestDrive := preload("test_drive.gd")
var core := preload("core.gd").new()
var game := preload("ride.gd").new()
var ui := preload("interface.gd").new()
var view := preload("view_options.gd").new()
var audio := preload("audio.gd").new()
var profile: Profile
var race: Race
var check: TestDrive
var finish_delay := 0.
var _closing := false
var pad := preload("gamepad.gd").new()

func _ready() -> void:
	var test_dir := OS.get_environment("RIDEHD_TEST_DIR")
	if OS.get_cmdline_user_args().has("--test-drive") and test_dir.is_absolute_path():
		check = TestDrive.new()
		profile = Profile.new(test_dir.path_join("test-career.cfg"))
	else:
		profile = Profile.new()
	get_tree().auto_accept_quit = false
	Input.joy_connection_changed.connect(_controller)
	add_child(game)
	add_child(audio)
	add_child(ui)
	ui.profile = profile
	ui._ride = game
	ui.arcade_bike = profile.bike
	view.bind(get_window(),game,profile)
	_page("home")
	if check:
		check.run.call_deferred(self,test_dir)

func _controller(id: int, connected: bool) -> void:
	if not connected and id==pad.device:
		pad.reset()
		if ui.using_pad and ui.page=="race" and race.outcome=="":
			_page("pause")
		ui.using_pad = false

func shutdown(code := 0) -> void:
	if _closing:
		return
	_closing = true
	set_process(false)
	set_process_input(false)
	audio.stop_all()
	# The mixer runs on wall time even when simulation time is accelerated.
	var until := Time.get_ticks_msec()+120
	while Time.get_ticks_msec()<until:
		await get_tree().process_frame
	get_tree().quit(code)

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		shutdown()
		return
	if check or not is_node_ready():
		return
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		pad.reset()
		view.focus(false)
		if ui.page=="race" and race and race.outcome=="":
			_page("pause")
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN:
		view.focus(true)

func _page(name: String, index := 0) -> void:
	ui.page = name
	ui.choice = index
	var paused := name=="pause" or (name=="options" and race!=null and race.paused)
	view.pause(paused)
	ui.remaining = 0.
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if name=="race" else Input.MOUSE_MODE_VISIBLE
	if paused or name=="race":
		race.paused = paused
		if paused:
			game.sky.exposure(0.,Vector3.ZERO)
	elif name not in ["result","splits"]:
		race = null
		ui.race = null
	ui.refresh()
	_preview()

func _preview() -> void:
	var page := ui.page
	if page in ["race","splits"] or (race and race.paused):
		return
	var style := 9
	var landscape := 0
	var route := -1
	match page:
		"career","tracks":
			style = 10
			route = ui.route()
			landscape = Tour.landscape(route)
		"arcade":
			if ui.choice>=2 and ui.choice<=Tour.SHORT_ROW:
				style = 10
				route = Tour.SPRINT if ui.choice==Tour.SHORT_ROW else Tour.GROUPS[ui.choice][0]
				landscape = Tour.landscape(route)
		"bikes","shop","paint","tune": style = 20
		"result": style = 29 if race.outcome=="caught" else (30 if race.outcome=="finish" and race.place<=3 else 31)
	var color := ui.choice if page=="paint" else profile.paint
	game.showroom(style,landscape,Tour.MODELS[ui.selected_bike()],color,route)

func _career(stage: int) -> void:
	ui.career = true
	ui.group = stage%Tour.LEGS/5
	ui.league = stage/Tour.LEGS
	_page("career",stage%5)

func _start(track: int, level: int) -> void:
	var model := profile.bike if ui.career else ui.arcade_bike
	var parts: Array = profile.garage[model] if ui.career else [0,0,0]
	var solo := not ui.career and profile.solo
	race = Race.new(track,level,model,profile.paint,parts,solo)
	var slot := Tour.record_slot(track,level)
	race.best_splits = profile.best_splits(slot,ui.career,solo)
	if solo:
		race.trial.load_best(profile.trials[slot],profile.replay(slot))
	ui.race = race
	ui._prev_place = race.place
	ui._lead = 0.
	finish_delay = 0.
	_page("race")
	game.receive(core.frame(race))
	var samples := profile.best_line(slot,ui.career,solo)
	if samples.size()==floori(race.length_m/Tour.STEP)+1:
		game.road.record_line(samples,profile.show_line)
	game.tick(0.)
	audio.play("count")

func _settle() -> void:
	var stage := Tour.record_slot(race.track,race.league)
	var best := profile.best_time(stage,ui.career,race.trial!=null)
	ui.previous_best = best
	ui.record = race.outcome=="finish" and (best==0. or best>race.elapsed)
	ui.unlocked = ui.career and race.outcome=="finish" and race.place<=3 and not profile.cleared(stage)
	ui.reward = profile.settle(stage,ui.career,race.place,race.elapsed,race.outcome,race.hits,race.escapes,race.splits,race.line,race.trial)
	finish_delay = 3. if race.outcome=="caught" else 1.18
	audio.play("go" if race.outcome=="finish" else "crash")

func _back() -> void:
	match ui.page:
		"home": _choose(4)
		"arcade": _page("home",0)
		"career": _page("home",1)
		"tracks": _page("arcade",ui.group)
		"shop": _page("home",2)
		"tune": _page("shop",6)
		"paint": _page("shop",7)
		"bikes": _page("arcade",Tour.BIKE_ROW)
		"options":
			if race and race.paused:
				_page("pause",2)
			else:
				_page("home",3)
		"pause": _page("race")
		"splits": _page("result",2+int(ui.can_advance()))
		"result": _leave()
		"race":
			if race.outcome=="":
				_page("pause")
			else:
				_page("result")

func _leave() -> void:
	if ui.career:
		_career(mini(profile.next_stage(),Tour.STAGES-1))
	elif race.track==Tour.SPRINT:
		_page("arcade",Tour.SHORT_ROW)
	else:
		ui.group = Tour.group_for(race.track)
		ui.league = race.league
		_page("tracks",Tour.GROUPS[ui.group].find(race.track))

func _choose(index: int) -> void:
	if ui.choice==index:
		return
	ui.choice = index
	ui.queue_redraw()
	ui.remaining = 0.
	_preview()
	audio.play("click")

func _move(dir: int) -> void:
	_choose(posmod(ui.choice+dir,ui.rows.size()))

func _adjust(dir: int) -> void:
	match ui.page:
		"career":
			var zone := posmod(ui.league*2+ui.group+dir,6)
			ui.group = zone%2
			ui.league = zone/2
			ui.refresh()
			_preview()
		"arcade":
			if ui.choice==Tour.LEVEL_ROW:
				profile.difficulty = posmod(profile.difficulty+dir,3)
				profile.save()
				ui.refresh()
			elif ui.choice==Tour.MODE_ROW:
				profile.solo = not profile.solo
				profile.save()
				ui.refresh()
			elif ui.choice==Tour.BIKE_ROW:
				ui.arcade_bike = posmod(ui.arcade_bike+dir,Tour.BIKES.size())
				ui.refresh()
				_preview()
			else:
				_move(dir)
		"options":
			match ui.choice:
				0: profile.volume = clampi(profile.volume+dir*10,0,100)
				1: profile.quality = posmod(profile.quality+dir,3)
				2: profile.blur = not profile.blur
				3: profile.fullscreen = not profile.fullscreen
				4: profile.high_refresh = not profile.high_refresh
				5: profile.map_enabled = not profile.map_enabled
				6: profile.wide_view = not profile.wide_view
				7: profile.weather = not profile.weather
				8: profile.show_line = not profile.show_line
				9: profile.steady_view = not profile.steady_view
				10: profile.auto_gas = not profile.auto_gas
				11:
					_back()
					return
			profile.save()
			view.apply()
			ui.refresh()
		_: _move(dir)

func _activate() -> void:
	var i := ui.choice
	if ui.page=="home" and i==4:
		shutdown()
		return
	audio.play("select")
	match ui.page:
		"home":
			match i:
				0:
					ui.career = false
					_page("arcade")
				1: _career(mini(profile.next_stage(),Tour.STAGES-1))
				2: _page("shop",profile.bike)
				3: _page("options")
		"arcade":
			match i:
				Tour.SHORT_ROW: _start(Tour.SPRINT,0)
				Tour.BIKE_ROW: _page("bikes",ui.arcade_bike)
				Tour.MODE_ROW,Tour.LEVEL_ROW: _adjust(1)
				_:
					ui.group = i
					ui.league = profile.difficulty
					_page("tracks")
		"tracks","career":
			if i==5:
				_adjust(1)
			elif ui.career and ui.stage()>profile.next_stage():
				ui.flash("先在上一场取得前三名。")
			else:
				_start(ui.route(),ui.league)
		"bikes":
			ui.arcade_bike = i
			_back()
		"shop":
			if i==6:
				_page("tune")
			elif i==7:
				_page("paint",profile.paint)
			elif profile.equip(i):
				ui.refresh()
				ui.flash("已选用 "+Tour.BIKES[i])
			else:
				ui.flash("还差 %d 币，参加生涯比赛赚取奖金。"%(Tour.PRICE[i]-profile.money))
		"paint":
			profile.paint = i
			profile.save()
			_back()
		"tune":
			if profile.upgrade(i):
				ui.flash(Tour.UPGRADES[i]+"已升至 %d 级。"%profile.garage[profile.bike][i])
				ui.refresh()
			else:
				ui.flash("已升至最高等级。" if not profile.cost(i) else "还差 %d 币。"%(profile.cost(i)-profile.money))
		"options": _adjust(-1 if i==0 and profile.volume==100 else 1)
		"pause":
			match i:
				0: _back()
				1: _start(race.track,race.league)
				2: _page("options",1)
				3: _leave()
		"result":
			if ui.can_advance() and i==0:
				var next_league := race.league+int(ui.career and race.track==Tour.LEGS-1)
				_start(ui.next_track(),next_league)
				return
			match i-int(ui.can_advance()):
				0: _start(race.track,race.league)
				1: _leave()
				2:
					if ui.can_compare():
						_page("splits")
					else:
						_page("home",1 if ui.career else 0)
				3: _page("home",1 if ui.career else 0)
		"splits": _back()

func _input(event: InputEvent) -> void:
	if event is InputEventMouse and ui.page!="race":
		if event is InputEventMouseButton and not event.pressed:
			return
		if event is InputEventMouseButton:
			ui.using_pad = false
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
			_back()
			return
		if event is InputEventMouseMotion and event.relative.length_squared()<1.:
			return
		for i in ui.rows.size():
			if ui.option_rect(i).grow_side(SIDE_RIGHT,24. if ui.choice==i else 0.).has_point(event.position):
				if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
					var direction := ui.adjust_at(i,event.position.x)
					_choose(i)
					if direction:
						_adjust(direction)
					else:
						_activate()
				elif event is InputEventMouseMotion:
					_choose(i)
				break
		return
	var key := KEY_NONE
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		key = pad.read(event,ui.page=="race",ui.page=="pause")
		if key!=KEY_NONE or (event is InputEventJoypadMotion and absf(event.axis_value)>.4):
			ui.using_pad = true
		if key==KEY_NONE:
			return
	elif event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
		ui.using_pad = false
	else:
		return
	if key==KEY_F3:
		ui.show_fps = not ui.show_fps
	elif key==KEY_F11:
		profile.fullscreen = not profile.fullscreen
		view.apply()
		profile.save()
		ui.refresh()
	elif key==KEY_ESCAPE or key==KEY_BACKSPACE:
		if key==KEY_BACKSPACE and ui.page=="pause":
			_leave()
		else:
			_back()
	elif ui.page=="race":
		if race.outcome!="":
			if key in [KEY_ENTER,KEY_KP_ENTER]:
				_page("result")
			return
		match key:
			KEY_C:
				profile.wide_view = not profile.wide_view
				game.wide_view = profile.wide_view
				profile.save()
			KEY_G:
				if game.road.display_line(not profile.show_line):
					profile.show_line = not profile.show_line
					profile.save()
					race.announce("显示最佳走线" if profile.show_line else "隐藏最佳走线","click")
				else:
					race.announce("刷新个人最佳后可查看走线","click")
			KEY_J,KEY_INSERT:
				if race.trial and race.trial.available():
					race.trial.enabled = not race.trial.enabled
					race.announce("显示影子车手" if race.trial.enabled else "隐藏影子车手","click")
				else:
					race.strike(0)
			KEY_SPACE: race.strike(1)
			KEY_ENTER,KEY_KP_ENTER: race.strike(2)
	else:
		match key:
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: _activate()
			KEY_W,KEY_UP: _move(-1)
			KEY_S,KEY_DOWN: _move(1)
			KEY_A,KEY_LEFT: _adjust(-1)
			KEY_D,KEY_RIGHT: _adjust(1)

func _held(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

func _process(dt: float) -> void:
	if ui.page=="race":
		if race.outcome=="":
			if race.elapsed>0.:
				view.sample(dt)
			var turn := float(_held(KEY_D,KEY_RIGHT))-float(_held(KEY_A,KEY_LEFT))
			if turn==0.:
				turn = pad.turn()
			var throttle := 1. if _held(KEY_W,KEY_UP) else pad.throttle
			var pressure := 1. if _held(KEY_S,KEY_DOWN) else pad.brake
			if profile.auto_gas:
				throttle = 1. if pressure==0. else 0.
			race.step(dt,throttle>0.,pressure>0.,turn,Input.is_key_pressed(KEY_SHIFT) or pad.boost,throttle,pressure)
			if race.outcome!="":
				_settle()
		else:
			finish_delay -= dt
			if race.outcome=="caught":
				race.tick = roundi((race.elapsed+6.-finish_delay)*60.)
			if finish_delay<=0.:
				_page("result")
		if ui.page=="race":
			game.receive(core.frame(race))
			game.tick(dt)
	elif game.menu:
		game.preview(dt)
	audio.update(race,dt)
