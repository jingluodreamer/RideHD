extends SceneTree
const Race := preload("res://race.gd")
const Tour := preload("res://tour.gd")
const Profile := preload("res://profile.gd")
const Core := preload("res://core.gd")
var errors := 0

func expect(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		errors += 1

func _init() -> void:
	var path := OS.get_cache_dir().path_join("ridehd-test-%d.cfg"%OS.get_process_id())
	var profile := Profile.new(path)
	expect(profile.next_stage()==0 and not profile.equip(5),"new career")
	var frame := Core.new()
	for stage in Tour.STAGES+1:
		var short := stage==Tour.STAGES
		var track := Tour.SPRINT if short else stage%Tour.LEGS
		var league := 0 if short else stage/Tour.LEGS
		if stage==3:
			expect(profile.equip(2),"purchase")
			expect(profile.upgrade(0),"engine")
		if stage==Tour.LEGS:
			expect(profile.equip(5),"top class bike")
		if stage==Tour.LEGS+1:
			expect(profile.upgrade(1) and profile.upgrade(2),"wheels, armour")
		var r := Race.new(track,league,profile.bike,profile.paint,profile.garage[profile.bike])
		var best_speed := 0.
		while r.outcome=="" and r.elapsed<230.:
			var bend := Tour.bend(track,r.hero.z+3.)
			var turn := signf(-r.hero.x-r.steer*.54+bend*.03)
			r.step(1./30.,true,false,turn,r.charge>48. or r.chase)
			best_speed = maxf(best_speed,r.hero.v)
			if r.tick%100==0:
				var packet := frame.frame(r)
				expect(packet.size()==24+40*packet[20]+12*packet[21]+40*85,"packet size")
		print(stage," ",Tour.TRACKS[track]," ",r.outcome," #",r.place," ",Tour.time_text(r.elapsed)," chases ",r.escapes," vmax ",roundi(best_speed*3.6))
		expect(r.outcome=="finish" and r.place<=3 and (short or r.escapes>0),"finish %d"%stage)
		var cash := profile.money
		profile.settle(stage,not short,r.place,r.elapsed,r.outcome,r.hits,r.escapes)
		var reloaded := Profile.new(path)
		expect(reloaded.money==profile.money and reloaded.bike==profile.bike and not profile.save_error,"save")
		if short:
			expect(reloaded.records[stage]>0. and reloaded.money==cash,"arcade")
		else:
			expect(reloaded.next_stage()==stage+1,"progress")
		profile = reloaded
	var r := Race.new(3,0,0,0,[0,0,0])
	r.step(.05,true,false,0.,false)
	r.paused = true
	var before := r.tick
	r.step(.1,true,false,1.,false)
	expect(before==r.tick,"pause")
	r.paused = false
	r.tick = 180
	for i in 3:
		var b := r.grid[1]
		b.z = r.hero.z
		b.x = 1.5
		b.v = 0.
		b.cooldown = 10.
		r.elapsed = .01
		r.strike(i)
		for j in 50:
			r.step(Race.DT,false,true,0.,false)
	expect(r.hits==3 and r.grid[1].fall>0.,"fight")
	r.hero.z = r.length_m*.3
	r.hero.v = 41.
	r.step(Race.DT,true,false,0.,false)
	expect(r.chase,"pursuit")
	for i in 600:
		r.step(Race.DT,false,true,0.,false)
	expect(r.outcome=="caught","arrest")
	var old := profile.money
	profile.settle(0,true,9,r.elapsed,"caught",0,0)
	expect(old-profile.money==350,"fine")
	r = Race.new(1,0,0,0,[0,0,0])
	r.tick = 180
	r.hero.v = 56.
	var car := Race.Car.new()
	car.z = 2.
	car.v = -20.
	car.x = 0.
	r.cars.append(car)
	r.step(Race.DT,true,false,0.,false)
	expect(r.hero.fall>0. and r.durability<100.,"crash")
	for i in 180:
		r.step(Race.DT,true,false,0.,false)
	expect(r.hero.fall==0. and r.hero.v>0.,"remount")
	for suffix in ["",".bak",".new"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("RideHD failures = ",errors)
	quit(1 if errors else 0)
