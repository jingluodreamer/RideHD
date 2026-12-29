extends RefCounted
const Tour := preload("tour.gd")
var host: Node
var folder: String
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Test failed: "+label)
	else:
		print("OK ",label)

func key(code: Key, down := true) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code)
	key(code,false)

func button(code: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 17
	e.button_index = code
	e.pressed = true
	host._input(e)
	e.pressed = false
	host._input(e)

func click_value(row: int, left: bool) -> void:
	var e := InputEventMouseButton.new()
	var box: Rect2 = host.ui.option_rect(row)
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(box.end.x-(85. if left else 2.),box.get_center().y)
	host._input(e)

func axis(code: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 17
	e.axis = code
	e.axis_value = value
	host._input(e)

func snap(label: String) -> void:
	for i in 3:
		await host.get_tree().process_frame
	RenderingServer.force_draw(false)
	var image := host.get_viewport().get_texture().get_image()
	check(image.save_png(folder.path_join(label+".png"))==OK,label)

func run(node: Node, directory: String) -> void:
	host = node
	folder = directory
	var ui = host.ui
	await snap("home")
	tap(KEY_ENTER)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(ui.page=="tracks" and ui.route()==5,"classic regions")
	await snap("regions")
	tap(KEY_UP)
	check(ui.route()==9,"coast")
	tap(KEY_ENTER)
	await snap("grid")
	key(KEY_W)
	var r = host.race
	while r.elapsed<1.1:
		await host.get_tree().process_frame
	check(r.hero.v>0.,"accelerate")
	tap(KEY_J)
	check(r.hero.swing>0.,"punch")
	key(KEY_W,false)
	tap(KEY_ESCAPE)
	await snap("pause")
	check(r.paused and OS.low_processor_usage_mode,"pause")
	host.view.focus(false)
	check(Engine.max_fps==12,"background frame cap")
	host.view.focus(true)
	check(Engine.max_fps==24 and r.paused,"preserve pause on refocus")
	var stop_tick: int = r.tick
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(ui.page=="options" and r.paused and host.race==r and not host.game.menu,"settings over race")
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(not host.profile.blur and not host.game.sky.motion_enabled,"change blur in race")
	await snap("race-options")
	tap(KEY_ENTER)
	tap(KEY_ESCAPE)
	check(ui.page=="pause" and r.tick==stop_tick and host.profile.blur,"keep race frozen")
	tap(KEY_ESCAPE)
	check(not r.paused and not OS.low_processor_usage_mode,"resume")
	key(KEY_W)
	while r.elapsed<5.1:
		await host.get_tree().process_frame
	await snap("coast")
	key(KEY_W,false)
	tap(KEY_ESCAPE)
	tap(KEY_BACKSPACE)
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(ui.page=="career","career")
	await snap("season")
	tap(KEY_ENTER)
	r = host.race
	key(KEY_W)
	while r.elapsed<.1:
		await host.get_tree().process_frame
	r.hero.z = r.length_m*.25
	r.hero.v = 48.
	await snap("pursuit")
	key(KEY_W,false)
	key(KEY_S)
	while r.outcome=="" and r.elapsed<12.:
		await host.get_tree().process_frame
	key(KEY_S,false)
	check(r.outcome=="caught","arrest")
	await snap("arrest")
	if r.outcome=="":
		host.get_tree().quit(1)
		return
	tap(KEY_ENTER)
	await snap("penalty")
	tap(KEY_ENTER)
	r = host.race
	r.tick = 180+48*60
	r.splits = PackedFloat32Array([13.5,24.1,34.6,45.7])
	r.hero.z = r.length_m-2.
	r.hero.v = 38.
	while ui.page=="race":
		await host.get_tree().process_frame
	check(ui.page=="result" and host.profile.next_stage()==1,"result")
	await snap("result")
	for i in 3:
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(ui.page=="splits" and ui.previous_best==0.,"first career split table")
	await snap("first-splits")
	tap(KEY_ENTER)
	check(ui.page=="result" and ui.choice==3,"return to career result")
	for i in 3:
		tap(KEY_UP)
	tap(KEY_ENTER)
	check(host.race.track==1,"next race")
	host.race.hero.z = 620.
	host.race.hero.v = 42.
	host.race.tick = 181
	await snap("mountain")
	tap(KEY_ESCAPE)
	tap(KEY_BACKSPACE)
	tap(KEY_ESCAPE)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(ui.page=="shop","garage")
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	await snap("shop")
	tap(KEY_UP)
	tap(KEY_UP)
	tap(KEY_UP)
	tap(KEY_ENTER)
	await snap("tune")
	tap(KEY_ENTER)
	check(host.profile.garage[1][0]==1 and not host.profile.save_error,"save upgrade")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	await snap("options")
	var volume: int = host.profile.volume
	click_value(0,true)
	check(host.profile.volume==volume-10,"left click lowers volume")
	click_value(0,false)
	check(host.profile.volume==volume,"right arrow restores volume")
	tap(KEY_DOWN)
	tap(KEY_RIGHT)
	var initial: float = host.get_window().scaling_3d_scale
	host.view.sample(.18)
	for i in 5:
		host.view.sample(1./30.)
	check(is_equal_approx(host.get_window().scaling_3d_scale,initial),"ignore isolated stall")
	host.view.sample(1./30.)
	var lowered: float = host.get_window().scaling_3d_scale
	check(lowered<initial,"early low fps scale")
	for i in 24:
		host.view.sample(1./30.)
	check(is_equal_approx(host.get_window().scaling_3d_scale,lowered),"avoid double drop")
	for i in 300:
		host.view.sample(1./60.)
	check(host.get_window().scaling_3d_scale<initial,"scale hysteresis")
	for i in 60:
		host.view.sample(1./60.)
	check(is_equal_approx(host.get_window().scaling_3d_scale,initial),"stable fps recovery")
	for i in 30:
		host.view.sample(1./30.)
	for i in 360:
		host.view.sample(1./60.)
	check(host.get_window().scaling_3d_scale<initial,"avoid repeated resolution switches")
	tap(KEY_LEFT)
	tap(KEY_UP)
	tap(KEY_LEFT)
	for i in 4:
		tap(KEY_DOWN)
	tap(KEY_RIGHT)
	check(Engine.max_fps==120,"refresh cap")
	tap(KEY_DOWN)
	tap(KEY_LEFT)
	check(not host.profile.map_enabled,"hide navigation")
	tap(KEY_RIGHT)
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_RIGHT)
	check(not host.profile.weather and not host.game.weather.enabled,"weather off")
	tap(KEY_LEFT)
	check(host.profile.weather and host.game.weather.enabled,"weather on")
	tap(KEY_DOWN)
	tap(KEY_DOWN)
	tap(KEY_RIGHT)
	check(host.game.steady_view and host.profile.steady_view,"steady camera")
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(host.profile.auto_gas,"auto throttle option")
	await snap("assists")
	tap(KEY_ENTER)
	tap(KEY_UP)
	tap(KEY_LEFT)
	check(not host.game.steady_view and not host.profile.auto_gas,"normal controls restored")
	tap(KEY_ESCAPE)
	await _tour()
	await _time_trial()
	print("RideHD test complete, failures = ",failures)
	host.shutdown(int(failures>0))

func _tour() -> void:
	var ui = host.ui
	for i in 3:
		tap(KEY_UP)
	button(JOY_BUTTON_A)
	button(JOY_BUTTON_DPAD_UP)
	button(JOY_BUTTON_DPAD_LEFT)
	check(host.profile.difficulty==2,"select master")
	for i in 3:
		button(JOY_BUTTON_DPAD_DOWN)
	button(JOY_BUTTON_A)
	check(ui.page=="tracks" and ui.route()==Tour.TOKYO,"world menu")
	await snap("world")
	for i in Tour.GROUP_SIZE:
		var id := Tour.WORLD+i
		if id==Tour.TOKYO:
			var trail := PackedByteArray()
			trail.resize(floori(Tour.length_m(id,2)/Tour.STEP)+1)
			for step in trail.size():
				trail[step] = 128+roundi(27.*sin(step*.2))
			host.profile.settle(Tour.record_slot(id,2),false,1,93.82,"finish",0,0,PackedFloat32Array(),trail)
		if i>0:
			tap(KEY_DOWN)
		tap(KEY_ENTER)
		var r = host.race
		check(r!=null and r.track==id and r.league==2,"world track %d"%id)
		if not r or r.track!=id:
			return
		if id==Tour.TOKYO:
			r.tick = 181
			axis(JOY_AXIS_TRIGGER_RIGHT,.69)
			axis(JOY_AXIS_LEFT_X,.51)
			for j in 9:
				await host.get_tree().process_frame
			check(r.hero.v>0. and r.steer>0. and r.steer<.5,"analogue driving")
			axis(JOY_AXIS_TRIGGER_RIGHT,0.)
			axis(JOY_AXIS_LEFT_X,0.)
			button(JOY_BUTTON_LEFT_SHOULDER)
			check(host.game.wide_view,"wide view")
			button(JOY_BUTTON_START)
			check(ui.page=="pause","pad pause")
			await snap("pad")
			axis(JOY_AXIS_LEFT_Y,.76)
			axis(JOY_AXIS_LEFT_Y,0.)
			check(ui.choice==1,"stick selects restart")
			button(JOY_BUTTON_START)
			check(ui.page=="race" and host.race==r,"pad resumes from any row")
			host._controller(17,false)
			check(ui.page=="pause" and host.pad.turn()==0.,"disconnect pause")
			tap(KEY_DOWN)
			tap(KEY_ENTER)
			check(host.race!=r and host.race.track==id and host.race.tick==0,"world restart")
			r = host.race
		r.tick = 468
		var distance: float = [28.,12.,8.,12.,44.][i]
		for j in r.count:
			r.grid[j].z = distance+j*4.9
			r.grid[j].v = 45.
		r._next_car = distance+114.
		key(KEY_W)
		for j in 10:
			await host.get_tree().process_frame
		await snap("world%d"%id)
		key(KEY_W,false)
		check(host.game.weather.visible==(id in [Tour.TOKYO,Tour.ALPS]),"outdoor weather %d"%id)
		if id==Tour.ALPS:
			for j in r.count:
				r.grid[j].z = 561.+j*4.9
			await snap("inside-alps")
			check(not host.game.weather.visible,"snow stops inside tunnel")
		if id==Tour.TOKYO:
			host.set_process(false)
			var rival = r.grid[1]
			rival.x = r.hero.x+1.56
			rival.z = r.hero.z
			r.hero.bank = 0.
			r.hero.previous_bank = 0.
			rival.bank = -.2
			r.target = r.opponent(0)
			check(r.can_target(0) and r.can_target(1),"lean brings gloves into range")
			rival.bank = 0.
			rival.previous_bank = 0.
			rival.previous = Vector2(rival.x,rival.z)
			r.target = r.opponent(0)
			host.game.receive(host.core.frame(r))
			host.game.tick(1./60.)
			check(r.target==1 and not r.can_target(0) and not r.can_target(1) and r.can_target(2),"kick range only")
			await snap("duel")
			tap(KEY_G)
			check(host.profile.show_line and host.game.road.material.get_shader_parameter("record_size")>0,"show personal line")
			await snap("best-line")
			button(JOY_BUTTON_RIGHT_STICK)
			check(not host.profile.show_line and host.game.road.material.get_shader_parameter("record_size")==0,"hide personal line")
			host.set_process(true)
			tap(KEY_C)
			tap(KEY_F3)
			r.hero.z = 499.9
			r.hero.v = 56.
			r.tick = 720
			r.best_splits = PackedFloat32Array([9.32])
			await snap("split")
			check(ui.show_fps and r.split_until>r.elapsed and r.split_gap<0.,"live split and fps")
			tap(KEY_F3)
			r.tick = 180+93*60
			r.splits = PackedFloat32Array([12.51,21.60,30.88,39.91,48.93,58.52,67.31,76.29,85.39])
			r.best_splits = PackedFloat32Array([12.42,21.88,30.97,40.23,49.04,58.18,67.55,76.29,85.01])
			r.hero.z = r.length_m-1.
			for j in 60:
				await host.get_tree().process_frame
				if r.outcome!="":
					break
			tap(KEY_ENTER)
			check(ui.page=="result" and host.profile.records[Tour.record_slot(id,2)]>0.,"world result")
			await snap("world-best")
			for k in 3:
				tap(KEY_DOWN)
			tap(KEY_ENTER)
			check(ui.page=="splits" and ui.record and ui.previous_best==93.82,"compare previous record")
			await snap("splits")
			button(JOY_BUTTON_B)
			check(ui.page=="result" and ui.choice==3,"return to arcade result")
			for k in 3:
				tap(KEY_UP)
			tap(KEY_ENTER)
			check(host.race.track==Tour.VEGAS and host.race.league==2 and host.race.model==r.model,"tour continuation")
			tap(KEY_ESCAPE)
			tap(KEY_BACKSPACE)
			check(ui.page=="tracks" and ui.route()==Tour.VEGAS,"next stop return")
			tap(KEY_UP)
		else:
			tap(KEY_ESCAPE)
			tap(KEY_BACKSPACE)
		check(ui.page=="tracks" and ui.route()==id,"return to track %d"%id)
	tap(KEY_ESCAPE)
	check(ui.page=="arcade" and ui.choice==2,"return to world menu")
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	for base: int in [Tour.CHINA,Tour.CHALLENGE]:
		var group := "china" if base==Tour.CHINA else "challenge"
		check(ui.page=="tracks" and ui.route()==base,group+" menu")
		await snap(group)
		for i in Tour.GROUP_SIZE:
			if i:
				tap(KEY_DOWN)
			tap(KEY_ENTER)
			var r = host.race
			var id := base+i
			check(r!=null and r.track==id and r.league==2,group+" track %d"%id)
			if not r or r.track!=id:
				return
			r.tick = 435
			var from := 17. if base==Tour.CHINA else 26.
			for j in r.count:
				r.grid[j].z = (80. if id==Tour.ZHANGJIAJIE else from)+j*5.6
				r.grid[j].v = 49.
			key(KEY_W)
			for j in 8:
				await host.get_tree().process_frame
			await snap(group+str(id))
			key(KEY_W,false)
			if id==Tour.ZHANGJIAJIE:
				var nav = ui.navigation
				var road = host.game.road
				check(nav.turn.x==1 and nav.turn.y>0,"right turn ahead")
				check(nav.next_turn(road,185.,53.,r.length_m).x==-1,"left turn ahead")
				check(nav.next_turn(road,185.,8.,r.length_m).x==0,"no low-speed cue")
				check(nav.next_turn(road,185.,53.,205.).x==0,"no cue beyond finish")
			if i==Tour.GROUP_SIZE-1:
				var destination := Tour.LONDON if id==Tour.XIAMEN else Tour.TOKYO
				await _next_group(destination)
				if not host.race or host.race.track!=destination:
					return
				id = destination
			tap(KEY_ESCAPE)
			tap(KEY_BACKSPACE)
			check(ui.page=="tracks" and ui.route()==id,"back to track %d"%id)
	tap(KEY_ESCAPE)
	for i in Tour.SHORT_ROW-2:
		tap(KEY_DOWN)
	tap(KEY_ENTER)
	check(host.race.track==Tour.SPRINT and host.race.league==0,"short ride retained")

func _next_group(destination: int) -> void:
	var old = host.race
	old.hero.z = old.length_m-1.
	old.hero.v = 55.
	old.tick = 180+92*60
	for j in 60:
		await host.get_tree().process_frame
		if old.outcome!="":
			break
	tap(KEY_ENTER)
	check(host.ui.page=="result" and host.ui.next_track()==destination,"tour result to %d"%destination)
	tap(KEY_ENTER)
	var next = host.race
	check(next!=null and next!=old and next.track==destination and next.league==old.league and next.model==old.model,"next group starts at %d"%destination)

func _time_trial() -> void:
	var ui = host.ui
	tap(KEY_ESCAPE)
	tap(KEY_BACKSPACE)
	for i in Tour.MODE_ROW-Tour.SHORT_ROW:
		tap(KEY_DOWN)
	button(JOY_BUTTON_DPAD_RIGHT)
	check(host.profile.solo and ui.choice==Tour.MODE_ROW,"solo mode")
	await snap("trial-menu")
	for i in Tour.MODE_ROW-2:
		tap(KEY_UP)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	var r = host.race
	if r==null or not r.trial:
		check(false,"start solo")
		return
	check(r.track==Tour.TOKYO and r.count==1 and r.grid.size()==2,"trial grid")
	host.set_process(false)
	host.profile.auto_gas = true
	r.tick = 180
	host._process(.1)
	var speed: float = r.hero.v
	axis(JOY_AXIS_TRIGGER_LEFT,1.)
	host._process(.1)
	check(speed>0. and r.hero.v<speed and r.braking,"auto throttle yields to brake")
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	host._process(.1)
	check(r.hero.v>0. and not r.braking,"resume after brake")
	host.profile.auto_gas = false
	host._start(r.track,r.league)
	r = host.race
	var slot := Tour.record_slot(r.track,r.league)
	var old: float = host.profile.records[slot]
	var cash: int = host.profile.money
	host.set_process(false)
	while r.outcome=="" and r.elapsed<190.:
		var bend := Tour.bend(r.track,r.hero.z+3.)
		r.step(1./60.,true,false,signf(-r.hero.x-r.steer*.54+bend*.03),r.charge>48.)
	check(r.outcome=="finish" and not r.chase and r.cars.is_empty(),"solo finish")
	host._settle()
	host._page("result")
	await snap("trial-result")
	check(host.profile.records[slot]==old and host.profile.money==cash and ui.record,"trial saves independently")
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	r = host.race
	check(r!=null and r.trial.available(),"load best ghost")
	while r.elapsed<9.:
		var bend := Tour.bend(r.track,r.hero.z+3.)
		r.step(1./60.,r.tick>189,false,signf(-1.25-r.hero.x-r.steer*.54+bend*.03),r.charge>48.)
	host.game.receive(host.core.frame(r))
	for i in 48:
		host.game.tick(1./60.)
	await snap("ghost")
	var slot_id := preload("core.gd").GHOST
	check(host.game.riders.has(slot_id) and host.game.riders[slot_id].visible and r.target<0,"ghost drawn without collision")
	button(JOY_BUTTON_X)
	r.step(1./60.,true,false,0.,false)
	host.game.receive(host.core.frame(r))
	check(not r.trial.enabled and not host.game.riders[slot_id].visible,"hide ghost with pad")
	tap(KEY_J)
	r.step(1./60.,true,false,0.,false)
	host.game.receive(host.core.frame(r))
	check(r.trial.visible and r.hero.swing==0.,"restore ghost with J")
	tap(KEY_ESCAPE)
	tap(KEY_BACKSPACE)
	await snap("trial-tracks")
	tap(KEY_ESCAPE)
	tap(KEY_ESCAPE)
	tap(KEY_DOWN)
	tap(KEY_ENTER)
	tap(KEY_ENTER)
	check(host.race!=null and not host.race.trial and host.race.count==9,"career ignores solo")
	host.set_process(true)
