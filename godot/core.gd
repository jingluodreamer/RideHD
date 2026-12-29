extends RefCounted
## Adapter between the fixed-step simulation and the scrolling 3D scene.
const Race := preload("race.gd")
const Tour := preload("tour.gd")
const Road := preload("course/road.gd")
const Racer := preload("racer.gd")
const HEADER := 24
const BIKE := 40
const OBJECT := 12
const TILE := 40
const SECTIONS := 85
const SCALE := 256./Road.STEP
var _strips := PackedInt32Array()
var _first := -10000
var _route := -1

func _tiles(r: Race) -> void:
	var first := floori(r.hero.z/Road.STEP)-12
	if first==_first and _route==r.track:
		return
	_first = first
	_route = r.track
	_strips.resize(SECTIONS*TILE)
	_strips.fill(0)
	var half := roundi(r.width/Road.LATERAL)
	for i in SECTIONS:
		var p := i*TILE
		var n := first+i
		var m := n*Road.STEP
		_strips[p] = Road.TRACK_START+n*256
		_strips[p+1] = Tour.bend(r.track,m)
		_strips[p+2] = Tour.rise(r.track,m)
		_strips[p+5] = -half
		_strips[p+6] = half
		_strips[p+7] = -half-130
		_strips[p+8] = half+130
		_strips[p+11] = 0 if r.course==0 else 1
		_strips[p+18] = 1
		if m<60. or m>r.length_m-63. or r.track==Tour.SPRINT:
			continue
		if r.course==0 and n%(42+r.track)<4:
			_strips[p+13] = 1
			_strips[p+14] = 32
		elif r.course==1 and (n+13*r.track)%162>=134:
			_strips[p+11] = 3
			_strips[p+7] = -333
			_strips[p+8] = 333
		elif r.course!=0 and n%76>46:
			_strips[p+13] = 5
			_strips[p+15] = 1 if r.course==4 or _strips[p+1]>0 else 2
			_strips[p+16] = 70

func _bike(w: PackedInt32Array, r: Race, i: int) -> void:
	var a := r.grid[i]
	var p := HEADER+i*BIKE
	var z := Road.TRACK_START+roundi(a.z*SCALE)
	var gear := mini(5,int(a.v/10.))
	var action := 8 if a.v<.5 else 0
	if a.fall>0.:
		w[p+17] = 1 if a.fall>1.75 else (2 if a.fall>.62 else 3)
		var drift := clampf(minf(2.55-a.fall,a.fall-.62)*1.65,0.,1.)
		w[p+22] = z+roundi(drift*2.1*SCALE)
		w[p+24] = roundi(42.*256.*sin(PI*clampf((2.55-a.fall)/.75,0.,1.)))
		w[p+34] = int(signf(a.bank))
		w[p+38] = roundi(2.5/Racer.SPEED) if a.fall<1.25 else 0
		action = 36 if a.fall>1.25 else 37
	else:
		w[p+22] = z
		if a.swing>0.:
			action = a.action
			w[p+27] = int((.42-a.swing)*7.)
		elif a.stagger>0.:
			action = 9
	w[p] = i
	w[p+1] = int(i==0)
	w[p+2] = int(i==r.count)
	w[p+3] = Tour.MODELS[r.model] if i==0 else (15 if i==r.count else (i*2+1)%15)
	w[p+4] = z
	w[p+5] = roundi(a.x*256./Road.LATERAL)
	w[p+7] = roundi(a.v/Racer.SPEED)
	w[p+8] = roundi(a.bank*100.)
	w[p+9] = 100
	w[p+10] = roundi(a.bank*.76/Racer.ANGLE)
	w[p+11] = roundi(r.steer*.09/Racer.ANGLE) if i==0 else 0
	w[p+13] = -int(i==0 and r.braking)
	w[p+14] = -1
	w[p+15] = gear
	w[p+16] = roundi(65535.*(.16+.30*minf(1.,a.v/15.)+.51*minf(1.,(a.v-gear*10.)/10.)))
	w[p+18] = roundi(r.durability) if i==0 else 100
	w[p+19] = 100
	w[p+20] = 32 if i==0 and r.boosting else 0
	w[p+21] = 70 if i==0 and r.braking and a.v>25. else 0
	w[p+23] = w[p+5]
	w[p+26] = action
	w[p+29] = r.place
	w[p+30] = roundi(a.hp)
	w[p+31] = 100
	w[p+32] = i
	w[p+37] = maxi(0,w[12]-z)

func frame(r: Race) -> PackedInt32Array:
	_tiles(r)
	var bikes := r.count+int(r.chase)
	var w := PackedInt32Array()
	var starter := r.elapsed<.7
	w.resize(HEADER+bikes*BIKE+(r.cars.size()+int(starter))*OBJECT)
	w[0] = 2
	w[1] = r.tick
	w[2] = r.course
	w[3] = r.league
	w[4] = maxi(0,180-r.tick)
	w[5] = int(r.paused)
	w[6] = 4 if r.outcome=="caught" else 1
	w[8] = r.count+1
	w[12] = Road.TRACK_START+roundi(r.length_m*SCALE)
	w[17] = r.place
	w[18] = Tour.MODELS[r.model]
	w[19] = r.paint
	w[20] = bikes
	w[21] = r.cars.size()+int(starter)
	w[22] = SECTIONS
	for i in bikes:
		_bike(w,r,i)
	var p := HEADER+bikes*BIKE
	for car in r.cars:
		w[p] = 16
		w[p+1] = car.id
		w[p+2] = (car.id*3+r.track)%5
		w[p+3] = 2 if car.v<0. else 0
		w[p+5] = Road.TRACK_START+roundi(car.z*SCALE)
		w[p+6] = roundi(car.x*256./Road.LATERAL)
		w[p+8] = 8388608 if car.v<0. else 0
		w[p+9] = roundi(absf(car.v)/Racer.SPEED)
		p += OBJECT
	if starter:
		w[p] = 32
		w[p+2] = 10
		w[p+3] = 2
		w[p+5] = Road.TRACK_START+roundi(6.*SCALE)
		w[p+6] = roundi(-3.3*256./Road.LATERAL)
	w.append_array(_strips)
	return w
