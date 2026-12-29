extends RefCounted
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
	check(r.paused,"pause")
	tap(KEY_ESCAPE)
	check(not r.paused,"resume")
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
	r.tick = 180
	r.hero.z = r.length_m-2.
	r.hero.v = 38.
	while ui.page=="race":
		await host.get_tree().process_frame
	check(ui.page=="result" and host.profile.next_stage()==1,"result")
	await snap("result")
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
	tap(KEY_LEFT)
	tap(KEY_ESCAPE)
	print("RideHD test complete, failures = ",failures)
	host.get_tree().quit(int(failures>0))
