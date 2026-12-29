extends RefCounted
## One deterministic simulation. Distances in metres, speeds in m/s.
const Trial := preload("trial.gd")
const Tour := preload("tour.gd")
const Contact := preload("contact.gd")
const Vehicles := preload("scenery/vehicle_specs.gd")
const DT := 1./60.
const SPLIT_DISTANCE := 500.
const INPUT_WINDOW := .12
const SWING_TICKS := [21,21,25]
const IMPACT_TICKS := [11,11,13]
const RECOIL_TIME := .18
const REACH_X := [1.51,1.51,1.60]
const REACH_Z := [1.05,1.16,1.07]
const LANES := [0.,-1.8,1.6,-.55,2.12,-2.18,.75,-1.5,2.35]
const CITY_LANES := [0.,-1.8,4.56,-4.58,2.12,-5.96,.76,5.85,-2.25]
const SPRINT_PACE := [55.,35.,38.,41.,44.,47.]

class Rider:
	var previous := Vector2.ZERO
	var previous_bank := 0.
	var car_grace := 0.
	var last_car := -1
	var rail_time := 0.
	var line_x := 0.
	var x := 0.
	var z := 0.
	var v := 0.
	var bank := 0.
	var hp := 100.
	var stagger := 0.
	var fall := 0.
	var safe := 0.
	var cooldown := 0.
	var swing := 0.
	var recoil := 0.
	var recoil_left := 0.
	var action := 0
	var target := -1
	var finished := false
	var attacking := false

class Car:
	var previous_z := 0.
	var art := 0
	var half_size := Vector2.ZERO
	var contact := 0.
	var id: int
	var x: float
	var z: float
	var v: float

var grid: Array[Rider] = []
var cars: Array[Car] = []
var hero := Rider.new()
var track: int
var league: int
var model: int
var paint: int
var course: int
var length_m: int
var count: int
var trial: Trial
var width: float
var stats: PackedFloat32Array
var elapsed := -3.
var tick := 0
var queued_strike := -1
var _queued_target := -1
var paused := false:
	set(value):
		paused = value
		if value:
			queued_strike = -1
var place: int
var steer := 0.
var braking := false
var boosting := false
var charge := 100.
var durability := 100.
var outcome := ""
var line := PackedByteArray([128])
var splits := PackedFloat32Array()
var best_splits := PackedFloat32Array()
var split_gap := 0.
var split_until := -1.
var hits := 0
var escapes := 0
var chase := false
var risk := 0.
var target := -1
var banner := ""
var notice := 0.
var sound := ""
var _delay := 0.
var _patrol := 0
var _chase_time := 0.
var _next_car := 0.
var _car_id := 0
var _recover_charge := 0.

func _init(route: int, level: int, bike: int, color: int, parts: Array, solo := false) -> void:
	track = route
	league = level
	model = bike
	paint = color
	stats = Tour.stats(bike,parts)
	course = Tour.landscape(track)
	length_m = Tour.length_m(track,league)
	width = Tour.half_width(track)
	count = 6 if track==Tour.SPRINT else 9
	if solo:
		trial = Trial.new(model)
		count = 1
	place = count
	grid.append(hero)
	for i in range(1,count):
		var rider := Rider.new()
		rider.z = (i*5.-floori(i/2.)) if count==6 else i*3.65
		rider.line_x = CITY_LANES[i] if course==0 and track>=Tour.WORLD else LANES[i]
		if Tour.left_traffic(track):
			rider.line_x = -rider.line_x
		rider.x = rider.line_x
		rider.cooldown = 3.2+i*.3
		rider.previous = Vector2(rider.x,rider.z)
		grid.append(rider)
	grid.append(Rider.new()) # Police have no finishing position.
	_next_car = 185. if count==9 else INF

func announce(text: String, effect: String) -> void:
	banner = text
	notice = 1.28
	sound = effect

# The strike and the visual pose share one side and a bounded reach.
# A rider directly in front is out of reach even if the wheels overlap.
func _reachable(a: Rider, b: Rider, kind: int) -> bool:
	var gap := b.x-a.x
	var dz := absf(b.z-a.z)
	if absf(gap)<.29 or dz>REACH_Z[kind] or b.finished or b.fall>0. or b.safe>0.:
		return false
	# A glove reaches about 1.14 m, a boot about 1.17 m. Include the
	# other rider's body, and measure between the two leaning silhouettes.
	var closing := (a.bank-b.bank)*signf(gap)
	var dx := maxf(0.,absf(gap)-closing*(.63 if kind==2 else Contact.SHOULDER))
	var x: float = dx/REACH_X[kind]
	var z: float = dz/REACH_Z[kind]
	return x*x+z*z<=1.

func opponent(index: int, kind := 2) -> int:
	var actor := grid[index]
	var closest := 9.
	var other := -1
	for i in count+int(chase):
		var b := grid[i]
		if i==index or not _reachable(actor,b,kind):
			continue
		var d := Vector2(b.x-actor.x,b.z-actor.z).length_squared()
		if d<closest:
			closest = d
			other = i
	return other

func can_target(kind: int) -> bool:
	return target>=0 and hero.stagger<=0. and hero.cooldown<=INPUT_WINDOW and _reachable(hero,grid[target],kind)

func strike(kind: int, index := 0) -> void:
	var a := grid[index]
	if trial or paused or elapsed<0. or outcome!="" or a.fall>0. or a.stagger>0.:
		return
	if a.cooldown>0.:
		if index==0 and a.cooldown<=INPUT_WINDOW:
			_queued_target = opponent(0,kind)
			queued_strike = kind if _queued_target>=0 else -1
		return
	a.target = opponent(index,kind) if index==0 else 0
	var right := steer>=0.
	if a.target!=-1:
		right = grid[a.target].x>a.x
	a.action = 22+2*kind+int(right)
	a.swing = SWING_TICKS[kind]*DT
	a.attacking = true
	a.cooldown = [.48,.62,.78][kind] if index==0 else 2.6+index*.18
	if index==0:
		sound = "swing"

func _fall(a: Rider) -> void:
	a.fall = 2.55
	a.recoil_left = 0.
	a.safe = 3.8
	a.swing = 0.
	a.attacking = false
	a.car_grace = 3.8
	a.last_car = -1
	a.stagger = 0.
	a.v *= .31
	a.bank = -.95 if a.x<0. else .95
	if a==hero:
		durability = maxf(0.,durability-21.*stats[3])
		announce("摔车了，正在扶车","crash")

func _hit(i: int) -> void:
	var a := grid[i]
	a.attacking = false
	if a.target<0 or a.target>=count+int(chase):
		return
	var b := grid[a.target]
	var gap := b.x-a.x
	var kind := (a.action-22)/2
	if not _reachable(a,b,kind) or (gap>0.)!=(a.action%2==1):
		return
	var damage: float = [29.,38.,48.][kind]
	if b==hero:
		damage *= stats[3]*.7
		b.safe = 1.35
		announce("遭到攻击","hit")
	elif i==0:
		hits += 1
		announce(["直拳命中","反手命中","踢中对手"][kind],"hit")
	b.hp = maxf(0.,b.hp-damage)
	b.stagger = .24+.05*kind
	b.recoil = signf(gap)*(.44+kind*.29)
	b.recoil_left = RECOIL_TIME
	b.v *= .88-kind*.05
	b.swing = 0.
	b.attacking = false
	if b.hp<=0.:
		_fall(b)
		if i==0:
			announce("击倒对手","crash")

func _timers(i: int) -> bool:
	var a := grid[i]
	if a.recoil_left>0.:
		var next := maxf(0.,a.recoil_left-DT)
		var shift := a.recoil*(a.recoil_left*a.recoil_left-next*next)/(RECOIL_TIME*RECOIL_TIME)
		a.x = clampf(a.x+shift,-width-.5,width+.5)
		a.recoil_left = next
	a.rail_time = maxf(0.,a.rail_time-DT)
	a.car_grace = maxf(0.,a.car_grace-DT)
	a.stagger = maxf(0.,a.stagger-DT)
	a.cooldown = maxf(0.,a.cooldown-DT)
	a.safe = maxf(0.,a.safe-DT)
	if a.swing>0.:
		a.swing = maxf(0.,a.swing-DT)
	if a.fall<=0.:
		return true
	a.fall = maxf(0.,a.fall-DT)
	a.v = maxf(0.,a.v-22.*DT)
	if a.fall<=0.:
		a.hp = 100.
		a.bank = 0.
		a.previous_bank = 0.
		a.x = clampf(a.x,-width+.4,width-.4)
	return false

func _drive(gas: bool, brake: bool, turn: float, boost: bool, throttle: float, pressure: float) -> void:
	var a := hero
	steer = move_toward(steer,turn,DT*5.7)
	var curve := Tour.bend(track,a.z)/13.
	var speed := a.v/52.
	var slip := curve*4.05*speed*speed/stats[2]
	var motion := 6.4*steer*stats[2]-slip
	a.x += DT*motion*smoothstep(0.,8.,a.v)*(.32 if a.stagger>0. else 1.)
	var edge := width+lerpf(.67,-.27,smoothstep(length_m-27.,length_m-4.,a.z))
	a.x = clampf(a.x,-edge,edge)
	a.bank = clampf(.74*steer+.46*curve*speed,-1.,1.)*smoothstep(0.,5.,a.v)
	var off := absf(a.x)>width
	braking = brake
	_recover_charge = maxf(0.,_recover_charge-DT)
	boosting = boost and gas and not brake and not off and charge>0. and _recover_charge==0.
	if boosting:
		charge = maxf(0.,charge-24.*DT)
		if charge<=0.:
			_recover_charge = 2.5
	else:
		charge = minf(100.,charge+DT*(6. if gas else 10.))
	var goal := 0.
	if gas and not brake:
		goal = 16. if off else stats[0]+(13. if boosting else 0.)
	var change := 23. if off else lerpf(5.,23.,pressure if brake else 0.)
	if a.v<goal:
		change = throttle*stats[1]*(1.-.42*minf(speed,1.))+(8. if boosting else 0.)
	a.v = move_toward(a.v,goal,DT*change)

func _rival(i: int) -> void:
	var a := grid[i]
	if a.stagger>0.:
		a.bank = move_toward(a.bank,0.,2.*DT)
		a.v = maxf(0.,a.v-4.*DT)
		return
	var target_x: float = a.line_x+.65*sin(elapsed*.74+i)
	var pace := 35.+i*1.51+8.8*league+.39*mini(track,9)
	if count==6:
		pace = SPRINT_PACE[i]
	else:
		pace += clampf((hero.z-a.z)/15.,-4.,6.)-absf(Tour.bend(track,a.z))*.22
		if absf(a.z-hero.z)<3. and absf(a.x-hero.x)<2.4 and hero.fall<=0. and hero.safe<=0.:
			if i%3!=0 and a.cooldown<=0. and absf(a.z-hero.z)<1.35:
				strike(i%3,i)
		for car in cars:
			if car.z>a.z-3. and car.z<a.z+53. and absf(car.x-target_x)<1.95:
				target_x = car.x-2.55*signf(car.x)
				break
	# Keep the passing line until the rear tyre clears the player. An AI
	# rider returning from a hit must not drag a stopped bike across lanes.
	if absf(a.z-hero.z)<2.25 and hero.fall<=0. and absf(a.x-hero.x)>.32:
		var side := signf(a.x-hero.x)
		if (target_x-hero.x)*side<.97:
			target_x = clampf(hero.x+side*.97,-width+.12,width-.12)
	var dx := clampf(target_x-a.x,-1.,1.)
	a.x += dx*3.9*DT
	a.bank = clampf(dx*.46+Tour.bend(track,a.z)*.036,-1.,1.)
	a.v = move_toward(a.v,pace,DT*(6.8+i*.32+league*.88))

func _spawn_car() -> void:
	if hero.z+345.>_next_car and _next_car<length_m-45.:
		var car := Car.new()
		car.id = _car_id
		car.art = (_car_id*3+track)%Vehicles.TRAFFIC_TYPES
		car.half_size = Vehicles.half_size(course,car.art)
		var incoming := (_car_id+track)%3==1
		car.x = (-1. if incoming!=Tour.left_traffic(track) else 1.)*(5.6 if course==0 and _car_id%2 else 1.92)
		car.z = _next_car
		car.previous_z = car.z
		car.v = (-1. if incoming else 1.)*(12.+_car_id%5*1.7)
		cars.append(car)
		_car_id += 1
		_next_car += (159. if track>=Tour.WORLD and course==0 else 221.)+(_car_id*109+track*23)%147-league*22

func _traffic() -> void:
	_spawn_car()
	for j in range(cars.size()-1,-1,-1):
		var car := cars[j]
		car.previous_z = car.z
		car.contact = maxf(0.,car.contact-DT)
		car.z += car.v*DT
		if car.z<hero.z-70. or car.z>length_m+300.:
			cars.remove_at(j)
			continue
		if car.half_size==Vector2.ZERO:
			car.half_size = Vehicles.half_size(course,car.art)
		for i in count+int(chase):
			var a := grid[i]
			if a.finished or a.fall>0. or absf(a.z-car.z)>6. or absf(a.x-car.x)>2.4:
				continue
			_car_contact(a,car)

func _car_contact(a: Rider, car: Car) -> void:
	var from := a.previous-Vector2(car.x,car.previous_z)
	var to := Vector2(a.x-car.x,a.z-car.z)
	var side := signf(from.x)
	if side==0.:
		side = signf(to.x) if to.x!=0. else (-1. if car.x>=0. else 1.)
	var reach := Contact.bike_width(a.bank,-side)
	var old_reach := Contact.bike_width(a.previous_bank,-side)
	# Sweep the tyre and shoulder edges from their previous lean.
	# Reusing the final lean at both ends can catch a car already behind.
	var wheel := minf(reach,Contact.HALF_BAR)
	var wheel_from := from+Vector2(side*(wheel-minf(old_reach,Contact.HALF_BAR)),0.)
	var size := car.half_size+Vector2(wheel,Contact.REACH)
	var wheel_hit := Contact.sweep(wheel_from,to,size,Contact.END_RADIUS)
	if not wheel_hit:
		if maxf(reach,old_reach)<=Contact.HALF_BAR:
			return
		var body := car.half_size+Vector2(reach,Contact.BODY_REACH)
		var body_from := from+Vector2(side*(reach-old_reach),0.)
		if not Contact.sweep(body_from,to,body,Contact.SHOULDER_RADIUS):
			return
	var impact := absf(a.v-car.v)
	# A brush on the flank sheds speed without throwing a healthy rider.
	var overlap := size.x-minf(absf(wheel_from.x),absf(to.x))
	var brush := not wheel_hit or overlap<.19 or (absf(from.y)<size.y-Contact.END_RADIUS and absf(from.x)>=car.half_size.x)
	# A bumper-to-wheel impact with same-direction traffic separates
	# along the road. Snapping to a flank could move a bike 1.4 m in a tick.
	var bumper := not brush and car.v>=0. and impact<=55. and absf(from.y)>=size.y-Contact.END_RADIUS
	if bumper:
		var gap := Contact.span(to.x,Vector2(size.y,size.x),Contact.END_RADIUS)+.002
		var direction := signf(from.y)
		if to.y*direction<gap:
			a.z = car.z+direction*gap
	else:
		var room := maxf(size.x,Contact.car_span(to.y,car.half_size,reach))+.035
		if absf(car.x+side*room)>width+.25:
			side = -side
			room = car.half_size.x+Contact.bike_width(a.bank,-side)+.035
		if (a.x-car.x)*side<room:
			a.x = clampf(car.x+side*room,-width-.25,width+.25)
	a.recoil_left = 0.
	if a.car_grace>0. and (a.last_car<0 or a.last_car==car.id):
		if bumper:
			# Continuous pressure is one contact until the vehicles separate.
			a.v = move_toward(a.v,car.v,24.*DT)
			a.car_grace = maxf(a.car_grace,.12)
		return
	car.contact = .32
	a.last_car = car.id
	a.car_grace = .55 if brush else 1.3
	a.stagger = .11 if brush else .36
	a.safe = maxf(a.safe,a.car_grace)
	a.swing = 0.
	a.attacking = false
	# Follow the relative speed of a slow bump. A car catching the bike
	# from behind pushes it forward instead of cutting its speed in half.
	if not wheel_hit:
		# The upper body can glance off a flank with both wheels clear.
		# A shallow touch should not brake the bike like a bar-end hit.
		a.v -= minf(a.v*.036,impact*.06)
	elif brush:
		a.v -= minf(a.v*.11,impact*.19)
	elif car.v>a.v and from.y>0.:
		a.v += impact*.31
	else:
		a.v = maxf(a.v*.42,a.v-impact*.73)
	var severity := minf(12.,impact*.20) if brush else impact
	if not wheel_hit:
		severity = minf(4.,impact*.075)
	a.hp = maxf(0.,a.hp-severity*.84)
	if a==hero:
		durability = maxf(0.,durability-severity*.34*stats[3])
		announce("擦碰" if brush else "撞车了","hit" if brush else "crash")
	if severity>55. or a.hp<=0.:
		_fall(a)

func _pursuit() -> void:
	var cop := grid[count]
	if not chase:
		if count==6 or _patrol>=(2 if length_m>=4000 else 1) or hero.v<30. or hero.z>length_m-240.:
			return
		if hero.z<length_m*(.22+.43*_patrol):
			return
		chase = true
		_patrol += 1
		_chase_time = 0.
		risk = 0.
		grid[count] = Rider.new()
		cop = grid[count]
		cop.z = hero.z-12.
		cop.x = -2. if hero.x>0. else 2.
		cop.v = hero.v+7.
		cop.previous = Vector2(cop.x,cop.z)
		sound = "warning" # The pursuit meter already gives the instruction.
	_chase_time += DT
	if _timers(count):
		var limit := 50.+league*8.5+minf(5.,track*.5)
		var aim := clampf(hero.v+(hero.z+1.4-cop.z)*1.6,0.,limit)
		if _chase_time>7.:
			aim = minf(aim,36.+league*5.)
		cop.v = move_toward(cop.v,aim,DT*(21. if aim<cop.v else 11.))
		var side := -1. if hero.x>0. else 1.
		var goal := hero.x+side*1.55
		cop.bank = clampf((goal-cop.x)*.36+Tour.bend(track,cop.z)*.033,-1.,1.)
		cop.x = move_toward(cop.x,goal,DT*4.)
	# Match speed when pulling alongside, including an emergency stop.
	cop.z = minf(hero.z+2.5,cop.z+cop.v*DT)
	if cop.z>=hero.z+2.5:
		cop.v = minf(hero.v,cop.v)
	var gap := hero.z-cop.z
	var boxed := absf(gap)<6. and absf(hero.x-cop.x)<3. and cop.fall<=0. and cop.stagger<=0.
	# The player cannot accelerate while the remount animation owns the bike.
	if boxed and hero.fall<=0. and hero.v<28.+league*3.:
		risk += DT*(.39 if hero.v<12. else .20)
	else:
		risk = maxf(0.,risk-DT*.28)
	if risk>=1.:
		outcome = "caught"
	elif gap>39. or (cop.fall>0. and gap>15.) or (_chase_time>16. and hero.v>36.):
		chase = false
		risk = 0.
		escapes += 1
		announce("已甩开巡警","escape")

# Each rail extends to the next cross-section. A tunnel wall, in
# contrast, only exists between two covered cross-sections.
func _barrier(a: Rider, side: float, offset := 0) -> float:
	var section := floori(a.z/Tour.STEP)+offset
	if side<0. and Tour.quay(track,section):
		return width+Tour.QUAY_OFFSET-.245
	if Tour.city_bridge(track,section):
		return Tour.BRIDGE_FACE
	if course==1 and Tour.has_roadside(track,section,length_m) and Tour.has_roadside(track,section+1,length_m):
		if Tour.tunnel(track,section) and Tour.tunnel(track,section+1):
			return Tour.TUNNEL_HALF*Tour.LATERAL
	if Tour.rail(track,section,length_m)==(1 if side<0. else 2):
		return width+Tour.RAIL_FACE
	return INF

# Return the centre limit and the face that imposed it. With a
# 4.88 m strip at most one end of a bike can straddle another strip.
func _edge_limit(a: Rider, side: float, reach: float) -> Vector2:
	var face := _barrier(a,side)
	var limit := face-reach
	var z := fposmod(a.z,Tour.STEP)
	var distance := minf(z,Tour.STEP-z)
	if distance<Contact.REACH:
		var adjacent := _barrier(a,side,-1 if z<Tour.STEP*.5 else 1)
		if adjacent<face:
			var candidate := adjacent-Contact.end_width(distance,reach)
			if candidate<limit:
				return Vector2(candidate,adjacent)
	return Vector2(limit,face)

# Only move a bike into clear space. Clamping it after separating
# the pair could push it straight back into the neighbouring rider.
func _room(a: Rider, side: float) -> float:
	var edge := width+.55
	var bar := Contact.bike_width(a.bank,side)
	if (course!=0 or track in [Tour.TOKYO,Tour.SHANGHAI,Tour.LONDON]) and side*a.x>width+Tour.RAIL_FACE-3.*Contact.FULL_WIDTH:
		edge = minf(edge,_edge_limit(a,side,bar).x)
	var room := edge-side*a.x
	for car in cars:
		var dx := (car.x-a.x)*side
		var dz := a.z-car.z
		if dx<=0. or dx>2.7 or absf(dz)>=car.half_size.y+Contact.REACH:
			continue
		room = minf(room,dx-Contact.car_span(dz,car.half_size,bar))
	return maxf(0.,room)

func _separate() -> void:
	# A second neighbour can push a bike back into the first. Resolve the
	# remaining penetration without applying the velocity impulse twice.
	for iteration in 6:
		# Even a single correction can close the gap to a pair that
		# was tested earlier in the loop.
		if _separate_pairs(iteration==0 and outcome=="")==0:
			break

func _separate_pairs(impulse: bool) -> int:
	var contacts := 0
	var total := count+int(chase)
	for i in total:
		var a := grid[i]
		if a.fall>0. or (a.finished and outcome!="finish"):
			continue
		for j in range(i+1,total):
			var b := grid[j]
			var dz := a.z-b.z
			var dx := a.x-b.x
			if b.fall>0. or (b.finished and outcome!="finish") or absf(dz)>=2.*Contact.REACH or absf(dx)>=2.*Contact.FULL_WIDTH:
				continue
			var side := 1. if dx>0. or (dx==0. and a.previous.x>=b.previous.x) else -1.
			var push := Contact.pair_span(dz,(b.bank-a.bank)*side)-absf(dx)
			if push<=.00001:
				continue
			contacts += 1
			var room_b := _room(b,-side)
			var split := minf(_room(a,side),maxf(push*.5,push-room_b))
			a.x += split*side
			b.x -= minf(room_b,push-split)*side
			var rear := a if dz<0. else b
			var front := b if dz<0. else a
			if impulse and rear.v>front.v and absf(dz)>.85:
				rear.v = lerpf(rear.v,front.v,.16)
	return contacts

func _rails() -> void:
	if (course==0 and track not in [Tour.TOKYO,Tour.SHANGHAI,Tour.LONDON]) or track==Tour.SPRINT:
		return
	for i in count+int(chase):
		var a := grid[i]
		if a.fall>0. or a.finished or absf(a.x)<width+Tour.RAIL_FACE-Contact.FULL_WIDTH:
			continue
		var side := signf(a.x)
		var end := _edge_limit(a,side,Contact.bike_width(a.bank,side))
		var limit := end.x
		if absf(a.x)<=limit:
			continue
		a.x = side*limit
		a.recoil_left = 0.
		if a.rail_time<=0. and a.v>19.:
			a.v *= .93
			if a==hero:
				durability = maxf(0.,durability-2.*stats[3])
				announce("擦到隧道壁" if is_equal_approx(end.y,Tour.TUNNEL_HALF*Tour.LATERAL) else "擦到护栏","hit")
		a.rail_time = .27

# Use the actual displacement. Contact may have changed the speed
# since the rider moved, including during the tick crossing the line.
func _crossing_time(a: Rider, mark: float) -> float:
	var travelled := a.z-a.previous.y
	if travelled<=0. or a.previous.y>=mark:
		return elapsed-DT
	return elapsed-DT*clampf((a.z-mark)/travelled,0.,1.)

# Freeze the whole field at the instant the player crosses. Clamping
# only the player can leave a trailing wheel inside the bike at the line.
func _finish(stamp: float) -> void:
	var alpha := clampf(1.-(elapsed-stamp)/DT,0.,1.)
	outcome = "finish"
	elapsed = stamp
	for i in count+int(chase):
		var a := grid[i]
		a.x = lerpf(a.previous.x,a.x,alpha)
		a.z = lerpf(a.previous.y,a.z,alpha)
		a.bank = lerpf(a.previous_bank,a.bank,alpha)
	hero.z = length_m
	for car in cars:
		car.z = lerpf(car.previous_z,car.z,alpha)
	if not trial:
		_separate()

func _checkpoint() -> void:
	# At most 1.42 m per tick, so we cross at most one 4.88 m road
	# section. Store its lateral offset in one byte. Zero breaks the
	# trail at a crash instead of suggesting a line through recovery.
	var sample_z := line.size()*Tour.STEP
	if sample_z<=length_m and hero.z>=sample_z:
		var distance := maxf(.0001,hero.z-hero.previous.y)
		var t := clampf((sample_z-hero.previous.y)/distance,0.,1.)
		var x := lerpf(hero.previous.x,hero.x,t)
		line.append(0 if hero.fall>0. or absf(x)>width else 128+roundi(x*14.))
	var index := splits.size()
	var mark := (index+1)*SPLIT_DISTANCE
	if hero.z<mark or mark>length_m-100.:
		return
	# Interpolate the line crossing within the physics tick. Save the
	# entire sequence only when this run sets a new course record.
	var stamp := _crossing_time(hero,mark)
	splits.append(stamp)
	if index<best_splits.size():
		split_gap = stamp-best_splits[index]
		split_until = elapsed+2.5

func blend() -> float:
	return clampf(_delay/DT,0.,1.) if tick>180 and outcome=="" else 1.

func step(delta: float, gas: bool, brake: bool, turn: float, boost: bool, throttle := 1., pressure := 1.) -> void:
	if paused or outcome!="":
		return
	_delay += clampf(delta,0.,.25)
	while _delay+1.e-10>=DT and outcome=="":
		_delay -= DT
		tick += 1
		elapsed = (tick-180)*DT
		if tick<=180:
			# Queue the first vehicle after the background mesh builder has
			# had 1.5 s. The car only starts moving after the green light.
			if tick==90 and count==9:
				_spawn_car()
			if tick%60==0:
				sound = "go" if tick==180 else "count"
			continue
		notice = maxf(0.,notice-DT)
		boosting = false
		for i in count+int(chase):
			var actor := grid[i]
			actor.previous = Vector2(actor.x,actor.z)
			actor.previous_bank = actor.bank
		for i in count:
			var a := grid[i]
			if _timers(i) and not a.finished:
				if i==0:
					_drive(gas,brake,turn,boost,throttle,pressure)
				else:
					_rival(i)
			a.z += a.v*DT
			if a.z>=length_m:
				a.finished = true
		if not trial:
			_pursuit()
		if queued_strike>=0:
			# A tap just before recovery can finish the combo, but must
			# never turn into a strike against a different rider.
			if hero.stagger>0. or hero.fall>0. or hero.finished:
				queued_strike = -1
			elif hero.cooldown<=0.:
				if opponent(0,queued_strike)==_queued_target:
					strike(queued_strike)
				queued_strike = -1
		# Resolve at one instant, after every racer has moved. Otherwise
		# a higher grid index gets a full tick of extra reach at speed.
		for i in count+int(chase):
			var actor := grid[i]
			# Use the same filtered lean for the shoulder contacts and the
			# interpolated pose, even if several ticks run in one frame.
			if actor.fall<=0.:
				actor.bank = lerpf(actor.previous_bank,actor.bank,1.-exp(-DT*14.))
			if actor.attacking and not actor.finished:
				var kind := (actor.action-22)/2
				if actor.swing<=(SWING_TICKS[kind]-IMPACT_TICKS[kind])*DT+1.e-8:
					_hit(i)
		if not trial:
			_traffic()
		_rails()
		if trial:
			if (tick-180)%Trial.INTERVAL==0:
				trial.capture(hero.x,hero.z,hero.bank,hero.fall>0.)
		else:
			_separate()
		_checkpoint()
		place = 1
		var stamp := _crossing_time(hero,length_m) if hero.finished else elapsed
		for i in range(1,count):
			var b := grid[i]
			if hero.finished:
				if b.finished and _crossing_time(b,length_m)<stamp:
					place += 1
			elif b.z>hero.z:
				place += 1
		target = opponent(0) if not trial and hero.fall<=0. else -1
		if durability<=0.:
			outcome = "wreck"
		elif hero.finished:
			_finish(stamp)
	if trial and trial.best>0.:
		trial.seek(elapsed-DT*(1.-blend()),length_m)
