extends SceneTree
const Pad := preload("res://gamepad.gd")
const Contact := preload("res://contact.gd")
const Vehicles := preload("res://scenery/vehicle_specs.gd")
const Race := preload("res://race.gd")
const Tour := preload("res://tour.gd")
const Profile := preload("res://profile.gd")
const Core := preload("res://core.gd")
var errors := 0

func expect(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		errors += 1

func _controls() -> void:
	var pad := Pad.new()
	var axis := InputEventJoypadMotion.new()
	axis.axis = JOY_AXIS_LEFT_X
	axis.axis_value = .12
	pad.read(axis,true)
	expect(pad.turn()==0.,"stick dead zone")
	axis.axis_value = .75
	expect(pad.read(axis,false)==KEY_RIGHT and pad.read(axis,false)==KEY_NONE,"single menu step")
	expect(pad.turn()>.46 and pad.turn()<.72,"analogue steering")
	axis.axis_value = -1.
	pad.read(axis,true)
	expect(is_equal_approx(pad.turn(),-1.),"full left lock")
	axis.axis = JOY_AXIS_TRIGGER_RIGHT
	axis.axis_value = .54
	pad.read(axis,true)
	expect(is_equal_approx(pad.throttle,.5),"half throttle")
	axis.axis = JOY_AXIS_TRIGGER_LEFT
	axis.axis_value = .54
	pad.read(axis,true)
	expect(is_equal_approx(pad.brake,.5),"half brake")
	pad.reset()
	expect(pad.turn()==0. and pad.throttle==0. and pad.brake==0.,"reset controller")

func _contact_tests() -> void:
	var small := Vehicles.half_size(0,0)
	var pickup := Vehicles.half_size(1,0)
	var van := Vehicles.half_size(1,1)
	expect(small.x<pickup.x and pickup.y>small.y and van.y>small.y,"traffic dimensions")
	var bounds := small+Vector2(Contact.HALF_BAR,Contact.REACH)
	expect(Contact.sweep(Vector2(0,-6),Vector2(0,6),bounds,Contact.END_RADIUS),"fast crossing")
	expect(Contact.sweep(Vector2(1.02,-3.1),Vector2(1.245,-1.83),bounds,Contact.END_RADIUS),"grazing sweep")
	expect(not Contact.sweep(Vector2(1.06,-3.4),Vector2(1.37,-2.08),bounds,Contact.END_RADIUS),"outside diagonal")
	expect(not Contact.sweep(Vector2(1.19,-3.),Vector2(1.187,-2.87),bounds,Contact.END_RADIUS),"clear corner")
	expect(not Contact.sweep(Vector2(1.21,-4),Vector2(1.21,4),bounds,Contact.END_RADIUS),"clear flank")
	expect(Contact.bike_width(-1.,-1.)>Contact.bike_width(-1.,1.),"inside shoulder")
	expect(Contact.pair_span(0.,1.5)>1.8 and Contact.pair_span(1.8,1.5)<.72,"counter-lean at bars only")
	expect(is_equal_approx(Contact.pair_span(0.,0.),.72),"same bank clearance")
	for sign_x: float in [-1.,1.]:
		var r := Race.new(1,0,3,0,[0,0,0])
		var vehicle := Race.Car.new()
		vehicle.half_size = van
		vehicle.v = -18.
		r.hero.v = 61.
		r.hero.x = sign_x*(van.x+.85)
		r.hero.bank = -sign_x
		r.hero.z = -van.y-.85
		r.hero.previous = Vector2(r.hero.x,r.hero.z-.5)
		r._car_contact(r.hero,vehicle)
		expect(r.durability==100.,"front tyre clears while leaning")
		r.hero.z = 0.
		r.hero.previous = Vector2(r.hero.x,-1.)
		r.hero.bank = sign_x
		r._car_contact(r.hero,vehicle)
		expect(r.durability==100.,"leaning away from van")
		r.hero.bank = -sign_x
		r._car_contact(r.hero,vehicle)
		expect(r.durability<100. and r.hero.hp>96. and r.hero.fall==0. and r.hero.v>58.,"knee scrape at speed")
		var hp := r.durability
		r.hero.x = sign_x*(van.x+.25)
		r.hero.previous = Vector2(r.hero.x,-1.)
		r.hero.last_car = -1
		r.hero.car_grace = .5
		r._car_contact(r.hero,vehicle)
		expect(r.durability==hp and absf(r.hero.x)>van.x+1.1,"protected rider still clears traffic")
	for kind in [0,1,2]:
		var r := Race.new(0,0,0,0,[0,0,0])
		r.tick = 180
		r.hero.v = 56.
		r.hero.x = [1.24,1.12,0.][kind]
		r.hero.safe = 1. # Combat immunity must not prevent a traffic crash.
		var car := Race.Car.new()
		car.z = 3.31
		car.v = -20.
		r.cars.append(car)
		r.step(Race.DT,true,false,0.,false)
		match kind:
			0: expect(r.durability==100.,"near miss")
			1:
				expect(r.hero.fall==0. and r.durability<100. and r.hero.v>45.,"light scrape")
				var saved := r.durability
				r.step(.05,true,false,-1.,false)
				expect(is_equal_approx(saved,r.durability),"single contact")
			2:
				expect(r.hero.fall>0. and absf(r.hero.x)>1.19,"head-on separation")
				var w := Core.new().frame(r)
				expect(w[Core.HEADER+w[20]*Core.BIKE+4]==1,"brake lamp response")
	var late := Race.new(0,0,5,0,[0,0,0])
	var hatch := Race.Car.new()
	hatch.half_size = small
	late.hero.v = 79.
	late.hero.x = 1.71
	late.hero.previous = Vector2(1.71,small.y+.15)
	late.hero.z = small.y+1.45
	late.hero.previous_bank = -.6
	late.hero.bank = -.68
	late._car_contact(late.hero,hatch)
	expect(late.durability==100.,"lean after passing a car")
	late.hero.previous_bank = -.68
	late.hero.bank = -.6
	late._car_contact(late.hero,hatch)
	expect(late.durability<100. and late.hero.x>=1.71,"clear a scrape without pulling back")

	var slow := Race.new(0,0,0,0,[0,0,0])
	var lead := Race.Car.new()
	lead.half_size = small
	lead.v = 14.
	lead.z = 2.84
	lead.previous_z = 2.85
	slow.hero.v = 15.
	slow._car_contact(slow.hero,lead)
	expect(slow.hero.v>=14. and slow.hero.v<15.,"matched speed nudge")
	expect(slow.hero.x==0. and lead.z-slow.hero.z>=small.y+Contact.REACH,"stay behind instead of teleporting sideways")
	var back := Race.new(0,0,0,0,[0,0,0])
	lead.z = -2.8
	lead.previous_z = -2.95
	back.hero.v = 7.
	back._car_contact(back.hero,lead)
	expect(back.hero.v>7. and back.hero.v<14.,"pushed from behind")
	expect(back.hero.x==0. and back.hero.z-lead.z>=small.y+Contact.REACH,"pushed along lane")
	var first_damage := slow.durability
	lead.z = slow.hero.z+small.y+Contact.REACH+.002
	for i in 180:
		slow.hero.previous = Vector2(0.,slow.hero.z)
		lead.previous_z = lead.z
		slow.hero.car_grace -= Race.DT
		slow.hero.v += .16
		slow.hero.z += slow.hero.v*Race.DT
		lead.z += lead.v*Race.DT
		slow._car_contact(slow.hero,lead)
	expect(slow.durability==first_damage and slow.hero.x==0. and lead.z-slow.hero.z>=small.y+Contact.REACH-.0001,"steady bumper pressure")
	var pack := Race.new(1,0,0,0,[0,0,0])
	pack.chase = true
	var police := pack.grid[pack.count]
	police.z = pack.hero.z
	police.x = pack.hero.x
	pack._separate()
	expect(absf(pack.hero.x-police.x)>=.719,"police separation")
	pack.hero.x = pack.width+.55
	police.x = pack.hero.x-.1
	pack._separate()
	expect(pack.hero.x<=pack.width+.55 and pack.hero.x-police.x>=.719,"edge separation")

	pack._fall(pack.hero)
	pack.risk = .38
	pack.tick = 180
	pack.step(.15,false,false,0.,false)
	expect(pack.risk<=.38 and pack.outcome=="","no arrest during recovery")
	var duel := Race.new(0,0,0,0,[0,0,0])
	duel.tick = 180
	duel.elapsed = 0.
	var other := duel.grid[1]
	other.x = 1.56
	other.z = .1
	duel.target = 1
	expect(not duel.can_target(0) and duel.can_target(2),"only reachable commands light up")
	expect(duel.opponent(0,0)==-1 and duel.opponent(0,2)==1,"different arm and leg reach")
	other.z = .97
	other.x = 1.5
	expect(duel.opponent(0,0)==-1,"no diagonal punch")
	other.z = 0.
	duel.hero.v = 50.
	other.v = 50.
	duel.strike(0)
	duel.step(10.*Race.DT,true,false,0.,false)
	expect(duel.hits==0,"no contact during wind-up")
	duel.step(Race.DT,true,false,0.,false)
	expect(duel.hits==1 and other.recoil_left==Race.RECOIL_TIME,"punch at full extension")
	var at_contact := other.x
	duel.step(Race.DT,true,false,0.,false)
	expect(other.x>at_contact and other.x-at_contact<.11,"gradual push on impact")

	for cancel in ["none","pause","stagger","opponent moved","too early"]:
		var chain := Race.new(0,0,0,0,[0,0,0])
		chain.tick = 240
		chain.elapsed = 1.
		chain.grid[1].z = 0.
		chain.grid[1].x = -1.25
		chain.hero.cooldown = .15 if cancel=="too early" else .075
		chain.strike(2)
		match cancel:
			"pause":
				chain.paused = true
				chain.paused = false
			"stagger": chain.hero.stagger = .05
			"opponent moved":
				chain.grid[1].z = 5.
				chain.grid[2].z = .1
		chain.step(.12,true,false,0.,false)
		expect(chain.hero.attacking==(cancel=="none") and chain.queued_strike==-1,"queued kick "+cancel)

	var coast := Race.new(4,0,0,0,[0,0,0])
	coast.hero.z = 55.*Tour.STEP
	coast.hero.v = 43.
	coast.hero.x = coast.width+.6
	coast._rails()
	expect(coast.hero.rail_time==0. and coast.durability==100.,"unprotected shoulder")
	coast.hero.x *= -1.
	coast._rails()
	var hp := coast.durability
	var packet := Core.new().frame(coast)
	var tile := packet.size()-Core.SECTIONS*Core.TILE+12*Core.TILE
	var rail_x := packet[tile+7]*Tour.LATERAL+.183
	expect(packet[tile+15]==1 and absf(coast.hero.x-Contact.HALF_BAR-rail_x)<.001,"guardrail matches mesh")
	coast.hero.x = -coast.width-.6
	coast._rails()
	expect(hp<100. and coast.durability==hp and packet[Core.HEADER+25]==-1,"rail contact cooldown")

	for direction: float in [-1.,1.]:
		var bore := Race.new(Tour.ALPS,0,4,0,[0,0,0])
		bore.hero.z = Tour.STEP*111.
		bore.hero.x = direction*(bore.width+.67)
		bore.hero.v = 48.
		bore.hero.bank = -direction
		bore._rails()
		expect(bore.durability==100.,"lean away from tunnel")
		bore.hero.bank = direction
		bore._rails()
		var gap := Tour.TUNNEL_HALF*Tour.LATERAL-absf(bore.hero.x)-Contact.bike_width(bore.hero.bank,direction)
		expect(absf(gap)<.0001 and bore.hero.v<48.,"tunnel side contact")
		bore.hero.z = Tour.STEP*132.5
		expect(is_inf(bore._barrier(bore.hero,direction)) or Tour.rail(Tour.ALPS,132,bore.length_m)!=0,"clear of portal")

	# The centre is outside the tunnel while the shoulder extends in.
		for entrance: bool in [true,false]:
			var boundary := Tour.STEP*(101. if entrance else 132.)
			var away := -1. if entrance else 1.
			bore.hero.z = boundary+.18*away
			bore.hero.x = direction*(bore.width+.67)
			bore._rails()
			expect(absf(absf(bore.hero.x)+Contact.FULL_WIDTH-Tour.TUNNEL_HALF*Tour.LATERAL)<.0001,"shoulder at tunnel end")
			bore.hero.z = boundary+.77*away
			bore.hero.x = direction*(bore.width+.67)
			bore._rails()
			expect(absf(bore.hero.x)>bore.width+.66,"front tyre clears portal")
	for boundary in [47.,76.]:
		coast.hero.z = boundary*Tour.STEP+(-.44 if boundary==47. else .44)
		coast.hero.x = -coast.width-.67
		coast._rails()
		expect(absf(absf(coast.hero.x)+Contact.HALF_BAR-coast.width-Tour.RAIL_FACE)<.0001,"vehicle overlaps rail end")
		coast.hero.z += -1.2 if boundary==47. else 1.2
		coast.hero.x = -coast.width-.67
		coast._rails()
		expect(absf(coast.hero.x)>coast.width+.66,"outside guardrail")
	var bridge := Race.new(Tour.TOKYO,2,4,0,[0,0,0])
	for section in [98,344,554,764,974]:
		bridge.hero.z = section*Tour.STEP
		bridge.hero.x = -bridge.width-.67
		bridge.hero.bank = -1.
		bridge._rails()
		expect(absf(bridge.hero.x+Tour.BRIDGE_FACE-Contact.FULL_WIDTH)<.0001,"parapet at %d"%section)
	bridge.hero.z = 179.*Tour.STEP
	expect(is_inf(bridge._barrier(bridge.hero,-1.)),"no rail between bridges")

	var squeeze := Race.new(0,0,0,0,[0,0,0])
	for i in 3:
		squeeze.grid[i].z = 0.
		squeeze.grid[i].x = i*.53
	squeeze._separate()
	expect(squeeze.grid[1].x-squeeze.hero.x>.71 and squeeze.grid[2].x-squeeze.grid[1].x>.71,"three bike pack")

	# Only the two rivals overlap initially. Their correction must not
	# leave the rider on the left inside the middle bike.
	for i in 3:
		squeeze.grid[i].x = [0.,.74,1.20][i]
	squeeze._separate()
	expect(squeeze.grid[1].x-squeeze.hero.x>.717 and squeeze.grid[2].x-squeeze.grid[1].x>.717,"late neighbour contact")

	var side := Race.new(Tour.XIAMEN,0,0,0,[0,0,0])
	var traffic := Race.Car.new()
	traffic.half_size = van
	traffic.x = 1.92
	traffic.z = 56.*Tour.STEP
	side.cars.append(traffic)
	var rider := side.grid[1]
	var flank := traffic.x-van.x-Contact.HALF_BAR
	side.hero.z = traffic.z
	side.hero.x = flank-.01
	rider.z = side.hero.z
	rider.x = side.hero.x-.65
	side._separate()
	expect(side.hero.x<=flank+.0001 and side.hero.x-rider.x>.719,"leave room alongside van")
	var rail := -side.width-Tour.RAIL_FACE+Contact.HALF_BAR
	side.hero.x = rail+.01
	rider.x = side.hero.x+.50
	side._separate()
	side._rails()
	expect(side.hero.x>=rail-.0001 and rider.x-side.hero.x>.719,"two abreast at rail")

func _starting_grid() -> void:
	for track in [Tour.TOKYO,Tour.VEGAS,Tour.KYOTO,Tour.SPRINT]:
		var r := Race.new(track,0,0,0,[0,0,0])
		for i in 180:
			r.step(Race.DT,true,false,0.,true)
		expect(r.elapsed==0. and r.hero.z==0.,"hold during countdown")
		if track==Tour.SPRINT:
			expect(r.cars.is_empty(),"no cars in sprint")
			continue
		expect(r.cars.size()==1 and r.cars[0].z==185. and r.cars[0].previous_z==185.,"prepare stationary traffic")
		var car := r.cars[0]
		r.step(Race.DT,true,false,0.,false)
		expect(is_equal_approx(car.z,185.+car.v*Race.DT) and r.cars[0]==car,"first tick of traffic")
		if track==Tour.VEGAS:
			var packet := Core.new().frame(r)
			var tile := packet.size()-Core.SECTIONS*Core.TILE+(12+39)*Core.TILE
			expect(packet[tile+13]==1 and packet[tile+14]==32,"first Vegas crossing visible at start")

func _photo_finish() -> void:
	for order in [1,2]:
		var r := Race.new(Tour.SPRINT,0,5,0,[0,0,0])
		r.tick = 6180
		r.hero.v = 30.
		r.hero.z = r.length_m-.1
		r.grid[1].v = 70.
		r.grid[1].z = r.length_m-(.4 if order==1 else .13)
		r.step(Race.DT,true,false,0.,false)
		expect(r.outcome=="finish" and r.place==order,"same-tick line crossing %d"%order)
		expect(absf(r.elapsed-100.-.1/r.hero.v)<.00001,"fractional finish time")
		expect((r.grid[1].z>r.length_m)==(order==2),"photo and score agree")
	var close := Race.new(Tour.SPRINT,0,5,0,[0,0,0])
	close.tick = 800
	close.hero.v = 65.
	close.hero.z = close.length_m-.18
	var other := close.grid[1]
	other.v = 58.
	other.z = close.hero.z-2.11
	other.x = close.hero.x
	close.step(Race.DT,true,false,0.,false)
	expect(close.hero.z-other.z>=2.*Contact.REACH,"no overlap in finish freeze")

func _strike_tests() -> void:
	for side: float in [-1.,1.]:
		for kind in 3:
			var reference := Vector3.ZERO
			for hz: int in [30,60,120,144]:
				var r := Race.new(1,0,0,0,[0,0,0])
				r.tick = 240
				r.elapsed = 1.
				# Start the duel without a stationary bike 7.3 m ahead.
				for j in range(2,r.count):
					r.grid[j].z += 100.
				var b := r.grid[1]
				b.z = 0.
				b.x = side*1.17
				b.v = 45.
				r.hero.v = b.v
				r.strike(kind)
				for i in hz/2:
					r.step(1./hz,true,false,0.,false)
					if r.tick-240<Race.IMPACT_TICKS[kind]:
						expect(r.hits==0,"wind-up is safe")
				var result := Vector3(b.x,b.z,b.hp)
				if hz==30:
					reference = result
				expect(r.hits==1 and result.is_equal_approx(reference),"strike at %d Hz"%hz)
			var limit := Race.new(0,0,0,0,[0,0,0])
			var b := limit.grid[1]
			b.x = side*1.73
			b.z = 0.
			expect(limit.opponent(0,kind)<0,"no strike across wide gap")
			limit.hero.bank = side*.4
			b.bank = -side*.25
			expect(limit.opponent(0,kind)==1,"reach between leaning bodies")

	# A third rider slows the target during the wind-up. The boot must
	# miss once the target has dropped behind the usable strike arc.
	var traffic := Race.new(1,0,0,0,[0,0,0])
	traffic.tick = 240
	traffic.elapsed = 1.
	traffic.hero.v = 45.
	traffic.grid[1].v = 45.
	traffic.grid[1].x = 1.17
	traffic.grid[1].z = 0.
	traffic.strike(2)
	traffic.step(Race.DT*13.,true,false,0.,false)
	expect(traffic.grid[1].v<40. and traffic.hits==0,"slowed target escapes kick")

func _cadence_tests() -> void:
	var reference := Vector3.ZERO
	for rate in [30,60,90,120,144]:
		var sim := Race.new(Tour.TOKYO,1,4,0,[0,0,0])
		for i in range(rate*17):
			sim.step(1./rate,true,false,0.,i<rate*7)
		var pos := Vector3(sim.hero.x,sim.hero.z,sim.hero.v)
		if rate==30:
			reference = pos
		expect(sim.tick==1020 and pos.is_equal_approx(reference),"fixed steps %d"%rate)
	var r := Race.new(Tour.SPRINT,0,0,0,[0,0,0])
	r.tick = 180
	r.hero.v = 48.
	r.step(Race.DT,true,false,0.,false)
	var core := Core.new()
	var a := core.frame(r)[Core.HEADER+4]
	r.step(Race.DT*.5,true,false,0.,false)
	var b := core.frame(r)[Core.HEADER+4]
	r.step(Race.DT*.5,true,false,0.,false)
	var c := core.frame(r)[Core.HEADER+4]
	expect(a<b and b<c and absi((b-a)-(c-b))<=1,"120 Hz half-tick motion")

func _trial_tests(profile: Profile) -> void:
	var records := profile.records.duplicate()
	var saved := Profile.new(profile.path)
	var times := profile.times.duplicate()
	var cash := profile.money
	var old_line := profile.best_line(Tour.STAGES,false)
	profile.solo = true
	for track in Tour.TRACKS.size():
		var league := 0 if track==Tour.SPRINT else 2
		var slot := Tour.record_slot(track,league)
		var r := Race.new(track,league,5,0,[0,0,0],true)
		var reference := Vector2.ZERO
		while r.outcome=="" and r.elapsed<200.:
			var bend := Tour.bend(track,r.hero.z+3.)
			r.step(Race.DT,true,false,signf(-r.hero.x-r.steer*.54+bend*.03),r.charge>48.)
			if r.tick==780:
				reference = Vector2(r.hero.x,r.hero.z)
				r.strike(0)
				expect(r.hero.swing==0. and r.target<0,"no attacks in time trial")
		expect(r.outcome=="finish" and r.count==1 and r.cars.is_empty() and r._patrol==0,"solo finish %d"%track)
		profile.settle(slot,false,1,r.elapsed,r.outcome,0,0,r.splits,r.line,r.trial)
		var slower := Race.Trial.new(0)
		profile.settle(slot,false,1,r.elapsed+1.,"finish",0,0,PackedFloat32Array(),PackedByteArray(),slower)
		expect(profile.best_time(slot,false,true)==r.elapsed and profile.best_line(slot,false,true)==r.line,"trial record")
		expect(profile.best_splits(slot,false,true)==r.splits and profile.replay(slot)==r.trial.recording,"fastest trial only")
		slower.load_best(profile.trials[slot],profile.replay(slot))
		slower.seek(10.,r.length_m)
		expect(slower.visible and slower.model==5 and slower.position.distance_to(reference)<.083,"ghost at 10 s")
		slower.seek(r.elapsed,r.length_m)
		expect(not slower.visible and slower.position.y==r.length_m,"ghost stops at finish")
	var loaded := Profile.new(profile.path)
	expect(loaded.solo and loaded.replay(Tour.STAGES)==profile.replay(Tour.STAGES),"load trial")
	expect(profile.records==records and loaded.best_line(Tour.STAGES,false)==old_line and loaded.records==saved.records,"separate arcade records")
	expect(loaded.money==cash and loaded.times==times and loaded.next_stage()==Tour.STAGES,"separate career")
	var invisible := Race.Trial.new(0)
	invisible.capture(0.,2.,.1,true)
	invisible.capture(0.,4.,.1,false)
	invisible.load_best(.2,invisible.recording)
	invisible.seek(.15,50.)
	expect(not invisible.visible,"hide ghost during fall")
	var damaged := Race.Trial.new(0)
	damaged.load_best(40.,PackedByteArray([5,0,0,0]))
	damaged.seek(9.,1200.)
	expect(not damaged.available() and not damaged.visible,"ignore incomplete ghost")
	print("Solo finishes ",Tour.TRACKS.size())

func _world_tests(profile: Profile) -> void:
	expect(Tour.record_slot(Tour.TOKYO,2)==41 and Tour.record_slot(Tour.SHANGHAI,0)==46 and Tour.record_slot(Tour.LONDON,0)==61,"preserve world record keys")
	var old := profile.records.slice(0,Tour.STAGES+1)
	var cash := profile.money
	var seen := {}
	for track in range(Tour.WORLD,Tour.TRACKS.size()):
		for league in 3:
			var slot := Tour.record_slot(track,league)
			expect(slot>Tour.STAGES and slot<Tour.RECORDS and not seen.has(slot),"independent record")
			seen[slot] = true
			var r := Race.new(track,league,5,0,[0,0,0])
			if r.course==0:
				var used := {}
				for i in range(1,r.count):
					var x := r.grid[i].x
					used[floori(x/3.85)] = true
					expect(absf(x)+Contact.HALF_BAR<r.width,"city rider on road")
				expect(used.size()==4,"four-lane grid")
			var frame := Core.new()
			var art := false
			while r.outcome=="" and r.elapsed<200.:
				var bend := Tour.bend(track,r.hero.z+3.)
				var turn := signf(-r.hero.x-r.steer*.54+bend*.03)
				r.step(1./30.,true,false,turn,r.charge>48. or r.chase)
				if not art and r.cars.size():
					var words := frame.frame(r)
					var car := r.cars[0]
					expect(words[23]==track and words[Core.HEADER+words[20]*Core.BIKE+2]==car.art,"visible traffic model")
					expect((car.x*car.v<0.)==(track in [Tour.TOKYO,Tour.LONDON,Tour.KYOTO]),"traffic direction")
					art = true
			print(Tour.TRACKS[track]," ",Tour.LEVELS[league]," ",r.outcome," #",r.place," ",Tour.time_text(r.elapsed))
			expect(r.outcome=="finish" and art,"world finish %d"%slot)
			profile.settle(slot,false,r.place,r.elapsed,r.outcome,r.hits,r.escapes,r.splits,r.line)
			profile.settle(slot,false,8,r.elapsed+3.,"finish",0,0)
			expect(profile.records[slot]==r.elapsed,"keep personal best")
			expect(r.splits.size()==int((r.length_m-100.)/Race.SPLIT_DISTANCE),"split count")
			expect(profile.best_splits(slot,false)==r.splits,"retain best splits")
			expect(r.line.size()==floori(r.length_m/Tour.STEP)+1,"one sample per section")
			expect(profile.best_line(slot,false)==r.line and profile.best_line(slot,true).is_empty(),"independent riding lines")
	var loaded := Profile.new(profile.path)
	expect(loaded.money==cash and loaded.next_stage()==Tour.STAGES,"arcade leaves career intact")
	expect(loaded.records.slice(0,Tour.STAGES+1)==old,"2.0 records preserved")
	for slot in seen:
		expect(is_equal_approx(loaded.records[slot],profile.records[slot]),"world records persisted")
		expect(loaded.best_splits(slot,false)==profile.best_splits(slot,false),"split times persisted")
		expect(loaded.best_line(slot,false)==profile.best_line(slot,false),"riding line persisted")
	var compare := Race.new(Tour.TOKYO,0,0,0,[0,0,0])
	compare.best_splits = PackedFloat32Array([12.])
	compare.hero.z = 499.8
	compare.hero.v = 42.
	compare.tick = 840
	compare.step(Race.DT,true,false,0.,false)
	expect(compare.split_gap<-.98 and compare.split_until>compare.elapsed,"compare at checkpoint")

func _legacy(path: String) -> void:
	var legacy := ConfigFile.new()
	legacy.set_value("player","credits",6800)
	legacy.set_value("player","bike",1)
	legacy.set_value("garage","1",[2,1,0])
	legacy.set_value("career","0",2)
	legacy.set_value("arcade","29",88.23)
	legacy.set_value("arcade","30",22.58)
	expect(legacy.save(path)==OK,"create 2.0 fixture")
	var old := Profile.new(path)
	expect(old.next_stage()==1 and old.bike==1 and old.garage[1]==[2,1,0],"load 2.0 career")
	expect(old.records[29]==88.23 and old.records[30]==22.58 and old.records[31]==0.,"load 2.0 records")
	expect(old.weather and not old.show_line and old.best_line(29,false).is_empty(),"legacy visual defaults")
	old.weather = false
	old.show_line = true
	old.settle(Tour.record_slot(Tour.TOKYO,0),false,1,56.25,"finish",0,0)
	var saved := Profile.new(path)
	expect(not saved.weather and saved.show_line,"save weather and line settings")
	expect(saved.records[31]==56.25 and saved.records[30]==22.58 and saved.money==6800,"new result alongside old records")
	var partial := FileAccess.open(path,FileAccess.WRITE)
	partial.close()
	var recovered := Profile.new(path)
	expect(recovered.records[30]==22.58 and recovered.money==6800,"empty file backup")
	recovered.money += 140
	expect(recovered.save() and Profile.new(path).money==6940 and Profile.new(path+".bak").money==6800,"preserve good backup")

func _init() -> void:
	_controls()
	_contact_tests()
	_starting_grid()
	_photo_finish()
	_strike_tests()
	_cadence_tests()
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
		profile.settle(stage,not short,r.place,r.elapsed,r.outcome,r.hits,r.escapes,r.splits,r.line)
		var reloaded := Profile.new(path)
		expect(reloaded.money==profile.money and reloaded.bike==profile.bike and not profile.save_error,"save")
		expect(r.line.size()==floori(r.length_m/Tour.STEP)+1,"last sample before finish")
		expect(reloaded.best_line(stage,not short)==r.line and reloaded.best_line(stage,short).is_empty(),"line save scope")
		if short:
			expect(reloaded.records[stage]>0. and reloaded.money==cash,"arcade")
		else:
			expect(reloaded.next_stage()==stage+1,"progress")
		profile = reloaded
	_world_tests(profile)
	_trial_tests(profile)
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
	_legacy(path)
	for suffix in ["",".bak",".new"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("RideHD failures = ",errors)
	quit(1 if errors else 0)
