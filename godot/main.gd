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

func _ready() -> void:
	var test_dir := OS.get_environment("RIDEHD_TEST_DIR")
	if OS.get_cmdline_user_args().has("--test-drive") and test_dir.is_absolute_path():
		check = TestDrive.new()
		profile = Profile.new(test_dir.path_join("test-career.cfg"))
	else:
		profile = Profile.new()
	Engine.max_fps = 60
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

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not check and ui and ui.page=="race" and race and race.outcome=="":
		_page("pause")

func _page(name: String, index := 0) -> void:
	ui.page = name
	ui.choice = index
	ui.age = 0.
	ui.remaining = 0.
	if name=="pause" or name=="race":
		race.paused = name=="pause"
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if name=="race" else Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if name!="result":
			race = null
			ui.race = null
	ui.refresh()
	_preview()

func _preview() -> void:
	var page := ui.page
	if page in ["race","pause"]:
		return
	var style := 9
	var landscape := 0
	match page:
		"career","tracks":
			style = 10
			landscape = Tour.landscape(ui.route())
		"arcade":
			if ui.choice==2:
				style = 10
				landscape = 4
		"bikes","shop","paint","tune": style = 20
		"result": style = 29 if race.outcome=="caught" else (30 if race.outcome=="finish" and race.place<=3 else 31)
	var color := ui.choice if page=="paint" else profile.paint
	game.showroom(style,landscape,Tour.MODELS[ui.selected_bike()],color)

func _career(stage: int) -> void:
	ui.career = true
	ui.group = stage%Tour.LEGS/5
	ui.league = stage/Tour.LEGS
	_page("career",stage%5)

func _start(track: int, level: int) -> void:
	var model := profile.bike if ui.career else ui.arcade_bike
	var parts: Array = profile.garage[model] if ui.career else [0,0,0]
	race = Race.new(track,level,model,profile.paint,parts)
	ui.race = race
	ui._prev_place = race.place
	ui._lead = 0.
	finish_delay = 0.
	_page("race")
	game.receive(core.frame(race))
	game.tick(0.)
	audio.play("count")

func _settle() -> void:
	var stage := Tour.STAGES if race.track==Tour.SPRINT else race.league*Tour.LEGS+race.track
	var best := profile.times[stage] if ui.career else profile.records[stage]
	ui.record = race.outcome=="finish" and (best==0. or best>race.elapsed)
	ui.unlocked = ui.career and race.outcome=="finish" and race.place<=3 and not profile.cleared(stage)
	ui.reward = profile.settle(stage,ui.career,race.place,race.elapsed,race.outcome,race.hits,race.escapes)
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
		"bikes": _page("arcade",3)
		"options": _page("home",3)
		"pause": _page("race")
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
		_page("arcade",2)
	else:
		ui.group = race.track/5
		ui.league = race.league
		_page("tracks",race.track%5)

func _choose(index: int) -> void:
	if ui.choice==index:
		return
	ui.choice = index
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
			if ui.choice==4:
				profile.difficulty = posmod(profile.difficulty+dir,3)
				profile.save()
				ui.refresh()
			elif ui.choice==3:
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
				4:
					_back()
					return
			profile.save()
			view.apply()
			ui.refresh()
		_: _move(dir)

func _activate() -> void:
	var i := ui.choice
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
				4: get_tree().quit()
		"arcade":
			match i:
				0,1:
					ui.group = i
					ui.league = profile.difficulty
					_page("tracks")
				2: _start(Tour.SPRINT,0)
				3: _page("bikes",ui.arcade_bike)
				4: _adjust(1)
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
				2: _leave()
		"result":
			if ui.can_advance() and i==0:
				var next := race.league*Tour.LEGS+race.track+1
				_start(next%Tour.LEGS,next/Tour.LEGS)
				return
			match i-int(ui.can_advance()):
				0: _start(race.track,race.league)
				1: _leave()
				2: _page("home",1 if ui.career else 0)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse and ui.page!="race":
		if event is InputEventMouseButton and not event.pressed:
			return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_RIGHT:
			_back()
			return
		if event is InputEventMouseMotion and event.relative.length_squared()<1.:
			return
		for i in ui.rows.size():
			if ui.option_rect(i).has_point(event.position):
				_choose(i)
				if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
					_activate()
				break
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key==KEY_F11:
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
			KEY_J,KEY_INSERT: race.strike(0)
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
			var turn := float(_held(KEY_D,KEY_RIGHT))-float(_held(KEY_A,KEY_LEFT))
			race.step(dt,_held(KEY_W,KEY_UP),_held(KEY_S,KEY_DOWN),turn,Input.is_key_pressed(KEY_SHIFT))
			if race.outcome!="":
				_settle()
		else:
			finish_delay -= dt
			if race.outcome=="caught":
				race.tick += maxi(1,roundi(dt*60.))
			if finish_delay<=0.:
				_page("result")
		if ui.page=="race":
			game.receive(core.frame(race))
			game.tick(dt)
	elif ui.page!="pause":
		game.preview(dt)
	audio.update(race)
