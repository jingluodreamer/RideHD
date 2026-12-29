extends RefCounted
## One deterministic simulation. Distances in metres, speeds in m/s.
const Tour := preload("tour.gd")
const DT := 1./60.
const LANES := [0.,-1.8,1.6,-.55,2.12,-2.18,.75,-1.5,2.35]
const SPRINT_PACE := [55.,35.,38.,41.,44.,47.]

class Rider:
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
	var action := 0
	var target := -1
	var finished := false
	var attacking := false

class Car:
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
var width: float
var stats: PackedFloat32Array
var elapsed := -3.
var tick := 0
var paused := false
var place: int
var steer := 0.
var braking := false
var boosting := false
var charge := 100.
var durability := 100.
var outcome := ""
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

func _init(route: int, level: int, bike: int, color: int, parts: Array) -> void:
	track = route
	league = level
	model = bike
	paint = color
	stats = Tour.stats(bike,parts)
	course = Tour.landscape(track)
	length_m = Tour.length_m(track,league)
	width = Tour.half_width(track)
	count = 6 if track==Tour.SPRINT else 9
	place = count
	grid.append(hero)
	for i in range(1,count):
		var rider := Rider.new()
		rider.z = (i*5.-floori(i/2.)) if count==6 else i*3.65
		rider.x = LANES[i]
		rider.cooldown = 3.2+i*.3
		grid.append(rider)
	grid.append(Rider.new()) # Police have no finishing position.
	_next_car = 185. if count==9 else INF

func announce(text: String, effect: String) -> void:
	banner = text
	notice = 1.28
	sound = effect

func opponent(index: int) -> int:
	var actor := grid[index]
	var closest := 9.
	var other := -1
	for i in count+int(chase):
		var b := grid[i]
		if i==index or b.fall>0. or b.safe>0. or absf(b.z-actor.z)>2.05:
			continue
		var d := Vector2(b.x-actor.x,b.z-actor.z).length_squared()
		if d<closest:
			closest = d
			other = i
	return other

func strike(kind: int, index := 0) -> void:
	var a := grid[index]
	if paused or elapsed<0. or outcome!="" or a.fall>0. or a.stagger>0. or a.cooldown>0.:
		return
	a.target = opponent(index) if index==0 else 0
	var right := steer>=0.
	if a.target!=-1:
		right = grid[a.target].x>a.x
	a.action = 22+2*kind+int(right)
	a.swing = .42
	a.attacking = true
	a.cooldown = [.48,.62,.78][kind] if index==0 else 2.6+index*.18
	if index==0:
		sound = "swing"

func _fall(a: Rider) -> void:
	a.fall = 2.55
	a.safe = 3.8
	a.swing = 0.
	a.stagger = 0.
	a.v *= .31
	a.bank = -.95 if a.x<0. else .95
	if a==hero:
		durability = maxf(0.,durability-21.*stats[3])
		announce("摔车了，正在扶车","crash")

func _hit(i: int) -> void:
	var a := grid[i]
	a.attacking = false
	if a.target<0:
		return
	var b := grid[a.target]
	var gap := b.x-a.x
	if b.safe>0. or absf(b.z-a.z)>2.65 or absf(gap)>3.2 or (gap>0.)!=(a.action%2==1):
		return
	var kind := (a.action-22)/2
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
	b.x = clampf(b.x+signf(gap)*(.44+kind*.29),-width-.5,width+.5)
	b.v *= .88-kind*.05
	b.swing = 0.
	if b.hp<=0.:
		_fall(b)
		if i==0:
			announce("击倒对手","crash")

func _timers(i: int) -> bool:
	var a := grid[i]
	a.stagger = maxf(0.,a.stagger-DT)
	a.cooldown = maxf(0.,a.cooldown-DT)
	a.safe = maxf(0.,a.safe-DT)
	if a.swing>0.:
		a.swing = maxf(0.,a.swing-DT)
		if a.swing<=.27 and a.attacking:
			_hit(i)
	if a.fall<=0.:
		return true
	a.fall = maxf(0.,a.fall-DT)
	a.v = maxf(0.,a.v-22.*DT)
	if a.fall<=0.:
		a.hp = 100.
		a.bank = 0.
		a.x = clampf(a.x,-width+.4,width-.4)
	return false

func _drive(gas: bool, brake: bool, turn: float, boost: bool) -> void:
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
	var change := 23. if brake or off else 5.
	if a.v<goal:
		change = stats[1]*(1.-.42*minf(speed,1.))+(8. if boosting else 0.)
	a.v = move_toward(a.v,goal,DT*change)

func _rival(i: int) -> void:
	var a := grid[i]
	var target_x: float = LANES[i]+.65*sin(elapsed*.74+i)
	var pace := 35.+i*1.51+8.8*league+.39*track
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
	var dx := clampf(target_x-a.x,-1.,1.)
	a.x += dx*3.9*DT
	a.bank = clampf(dx*.46+Tour.bend(track,a.z)*.036,-1.,1.)
	a.v = move_toward(a.v,pace,DT*(6.8+i*.32+league*.88))

func _traffic() -> void:
	if hero.z+345.>_next_car and _next_car<length_m-45.:
		var car := Car.new()
		car.id = _car_id
		var incoming := (_car_id+track)%3==1
		car.x = (-1. if incoming else 1.)*(5.6 if course==0 and _car_id%2 else 1.92)
		car.z = _next_car
		car.v = (-1. if incoming else 1.)*(12.+_car_id%5*1.7)
		cars.append(car)
		_car_id += 1
		_next_car += 221.+(_car_id*109+track*23)%147-league*22
	for j in range(cars.size()-1,-1,-1):
		var car := cars[j]
		car.z += car.v*DT
		if car.z<hero.z-70. or car.z>length_m+300.:
			cars.remove_at(j)
			continue
		for i in count:
			var a := grid[i]
			if a.safe>0. or absf(a.z-car.z)>2.85 or absf(a.x-car.x)>1.24:
				continue
			var impact := absf(a.v-car.v)
			a.x = clampf(car.x+signf(a.x-car.x)*1.35,-width,width)
			a.v *= .42
			a.safe = 1.3
			a.stagger = .36
			a.hp = maxf(0.,a.hp-impact*.84)
			if i==0:
				durability = maxf(0.,durability-impact*.34*stats[3])
				announce("撞车了","crash")
			if impact>55. or a.hp<=0.:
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
		announce("巡警接近，加速甩开","warning")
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
	if boxed and hero.v<28.+league*3.:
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

func _separate() -> void:
	for i in count:
		var a := grid[i]
		if a.fall>0. or a.finished:
			continue
		for j in range(i+1,count):
			var b := grid[j]
			if b.fall>0. or b.finished or absf(b.z-a.z)>1.95 or absf(a.x-b.x)>.92:
				continue
			var push := (.93-absf(a.x-b.x))*.5*(1. if a.x>=b.x else -1.)
			a.x = clampf(a.x+push,-width-.55,width+.55)
			b.x = clampf(b.x-push,-width-.55,width+.55)
			if b.z>a.z and a.v>b.v:
				a.v = lerpf(a.v,b.v,.16)

func step(delta: float, gas: bool, brake: bool, turn: float, boost: bool) -> void:
	if paused or outcome!="":
		return
	_delay += minf(delta,.15)
	while _delay>=DT and outcome=="":
		_delay -= DT
		tick += 1
		elapsed = (tick-180)*DT
		if tick<=180:
			if tick%60==0:
				sound = "go" if tick==180 else "count"
			continue
		notice = maxf(0.,notice-DT)
		boosting = false
		for i in count:
			var a := grid[i]
			if _timers(i) and not a.finished:
				if i==0:
					_drive(gas,brake,turn,boost)
				else:
					_rival(i)
			a.z += a.v*DT
			if a.z>=length_m and i!=0:
				a.finished = true
		_traffic()
		_separate()
		_pursuit()
		place = 1
		for i in range(1,count):
			if grid[i].z>hero.z:
				place += 1
		target = opponent(0)
		if durability<=0.:
			outcome = "wreck"
		elif hero.z>=length_m:
			outcome = "finish"
			hero.z = length_m
