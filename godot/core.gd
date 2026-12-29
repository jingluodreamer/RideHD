extends RefCounted
## Adapter between the fixed-step simulation and the scrolling 3D scene.
const Race := preload("race.gd")
const Tour := preload("tour.gd")
const Road := preload("course/road.gd")
const Racer := preload("racer.gd")
const HEADER := 24
const GHOST := -2
const BIKE := 40
const OBJECT := 12
const TILE := 40
const SECTIONS := 85
const SCALE := 256./Road.STEP
var _strips := PackedInt32Array()
var _first := -10000
var _route := -1
var _length := -1

func _tiles(r: Race) -> void:
	var first := floori(r.hero.z/Road.STEP)-12
	if first>=_first and first<_first+3 and _route==r.track and _length==r.length_m:
		return
	_first = first
	_route = r.track
	_length = r.length_m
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
		if not Tour.has_roadside(r.track,n,r.length_m):
			continue
		# The first Vegas crossing follows the wheel plaza. Include it in
		# the starting grid to prepare the junction shaders before launch.
		if (r.track==Tour.VEGAS and (n%78<4 or (n>=39 and n<43))) or (r.course==0 and r.track<Tour.WORLD and n%(42+r.track)<4):
			_strips[p+13] = 1
			_strips[p+14] = 32
		elif Tour.tunnel(r.track,n):
			_strips[p+11] = 3
			_strips[p+7] = -Tour.TUNNEL_HALF
			_strips[p+8] = Tour.TUNNEL_HALF
		else:
			var rail := Tour.rail(r.track,n,r.length_m)
			if rail:
				_strips[p+13] = 5
				_strips[p+15] = rail
				_strips[p+7] = -half-Tour.RAIL_OFFSET
				_strips[p+8] = half+Tour.RAIL_OFFSET

func _bike(w: PackedInt32Array, r: Race, i: int) -> void:
	var a := r.grid[i]
	var p := HEADER+i*BIKE
	var alpha := r.blend()
	var pos := a.previous.lerp(Vector2(a.x,a.z),alpha)
	var bank := lerpf(a.previous_bank,a.bank,alpha)
	var z := Road.TRACK_START+roundi(pos.y*SCALE)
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
			var duration: float = Race.SWING_TICKS[(a.action-22)/2]*Race.DT
			var phase := clampf(1.-(a.swing+Race.DT*(1.-alpha))/duration,0.,1.)
			w[p+27] = int(phase*3.)
			w[p+28] = 1+roundi(phase*10000.)
			w[p+33] = 1+a.target
		elif a.stagger>0.:
			action = 9
	w[p] = i
	w[p+1] = int(i==0)
	w[p+2] = int(i==r.count)
	w[p+3] = Tour.MODELS[r.model] if i==0 else (15 if i==r.count else (i*2+1)%15)
	w[p+4] = z
	w[p+5] = roundi(pos.x*256./Road.LATERAL)
	w[p+7] = roundi(a.v/Racer.SPEED)
	w[p+8] = roundi(bank*100.)
	w[p+9] = 100
	w[p+10] = roundi(bank*.76/Racer.ANGLE)
	w[p+11] = roundi(r.steer*.09/Racer.ANGLE) if i==0 else 0
	w[p+13] = -int(i==0 and r.braking)
	w[p+14] = -1
	w[p+15] = gear
	w[p+16] = roundi(65535.*(.16+.30*minf(1.,a.v/15.)+.51*minf(1.,(a.v-gear*10.)/10.)))
	w[p+18] = roundi(r.durability) if i==0 else 100
	w[p+19] = 100
	w[p+20] = 32 if i==0 and r.boosting else 0
	w[p+25] = int(signf(a.x)) if a.rail_time>.19 else 0
	w[p+21] = 70 if i==0 and r.braking and a.v>25. else 0
	w[p+23] = w[p+5]
	w[p+26] = action
	w[p+29] = r.place
	w[p+30] = roundi(a.hp)
	w[p+31] = 100
	w[p+32] = i
	w[p+37] = maxi(0,w[12]-z)

# This packet is display-only. Reserve a negative slot so neither
# pursuit, attacks nor race positions can ever address the ghost.
func _ghost(w: PackedInt32Array, r: Race, p: int) -> void:
	var trial := r.trial
	w[p] = GHOST
	w[p+3] = Tour.MODELS[trial.model]
	w[p+4] = Road.TRACK_START+roundi(trial.position.y*SCALE)
	w[p+5] = roundi(trial.position.x*256./Road.LATERAL)
	w[p+7] = roundi(trial.speed/Racer.SPEED)
	w[p+8] = roundi(trial.lean*100.)
	w[p+9] = 100
	w[p+10] = roundi(trial.lean*.76/Racer.ANGLE)
	w[p+15] = mini(5,int(trial.speed/10.))
	w[p+32] = trial.model

func frame(r: Race) -> PackedInt32Array:
	_tiles(r)
	var racers := r.count+int(r.chase)
	var ghost := r.trial!=null and r.trial.visible and r.outcome=="" and r.trial.position.y-r.hero.z<160. and r.trial.position.y>=r.hero.z-5.
	var bikes := racers+int(ghost)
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
	w[23] = r.track
	for i in racers:
		_bike(w,r,i)
	if ghost:
		_ghost(w,r,HEADER+racers*BIKE)
	var p := HEADER+bikes*BIKE
	for car in r.cars:
		w[p] = 16
		w[p+1] = car.id
		w[p+2] = car.art
		w[p+3] = 2 if car.v<0. else 0
		w[p+4] = int(car.contact>0.)
		w[p+5] = Road.TRACK_START+roundi(lerpf(car.previous_z,car.z,r.blend())*SCALE)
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
