extends RefCounted
## Data-free coastal sprint. Distances, speeds and elapsed time use SI units.
## Only the snapshot writer translates them to the native renderer's units.
const Core := preload("core.gd")
const Road := preload("course/road.gd")
const Racer := preload("racer.gd")
const LENGTH := 1200.0
const SCALE := 256.0 / Road.STEP
const GRID := 6
const SECTIONS := 85
const ROAD_OFFSET := Core.HEADER + GRID * Core.BIKE
const LANES := [0.,-1.8,1.6,-.55,2.12,-2.18]
const LIMITS := [55.,35.,38.,41.,44.,47.]
var distance := PackedFloat64Array([0.,5.,9.,14.,19.,24.])
var speed := PackedFloat64Array()
var lane := PackedFloat64Array(LANES)
var hit := PackedFloat64Array()
var time := -3.
var paused := false
var done := false
var place := GRID
var tilt := 0.
var _steer := 0.
var _swing := 0.
var _action := 0
var _target := -1
var _frame := 0
var _first := -1
var _words := PackedInt32Array()
var _phase := 0.

func _init() -> void:
	speed.resize(GRID)
	hit.resize(GRID)
	_words.resize(ROAD_OFFSET + SECTIONS * Core.TILE)
	_words[0] = 2
	_words[2] = 4
	_words[8] = GRID+1
	_words[9] = 1
	_words[12] = Road.TRACK_START + roundi(LENGTH*SCALE)
	_words[20] = GRID
	_words[22] = SECTIONS

func strike(key: int) -> void:
	if paused or done or time < 0 or _swing > 0:
		return
	var closest := 2.7
	_target = -1
	var side := 1
	for i in range(1,GRID):
		var gap := Vector2(lane[i]-lane[0],distance[i]-distance[0])
		if gap.length() < closest and absf(gap.y) < 1.65:
			closest = gap.length()
			side = int(gap.x>0.)
			_target = i
	_action = (26 if key==KEY_ENTER else (24 if key==KEY_SPACE else 22))+side
	_swing = .42

func _curve(m: float) -> int:
	return roundi((8.*sin(m*.020)+5.*sin(m*.041))*smoothstep(30.,110.,m))

func step(delta: float, gas: bool, brake: bool, turn: float) -> PackedByteArray:
	if not paused and not done:
		var dt := minf(.08,delta)
		time += dt
		if time >= 0.:
			_advance(minf(time,dt),gas,brake,turn)
		_frame += 1
	_words[1] = _frame
	_words[4] = maxi(0,ceili(-time*60.))
	_words[5] = int(paused)
	_words[17] = place
	for i in GRID:
		_bike(i,brake)
	var first := floori(distance[0]/Road.STEP)-12
	if first != _first:
		_first = first
		for i in SECTIONS:
			var p := ROAD_OFFSET+i*Core.TILE
			var m := (first+i)*Road.STEP
			_words[p] = Road.TRACK_START+(first+i)*256
			_words[p+1] = _curve(m)
			_words[p+2] = roundi(8.*cos(m*.026)+5.*sin(m*.042))
			_words[p+5] = -250
			_words[p+6] = 250
			_words[p+7] = -380
			_words[p+8] = 380
			_words[p+11] = 1
			_words[p+18] = 1
	return _words.to_byte_array()

func _advance(dt: float, gas: bool, brake: bool, turn: float) -> void:
	_steer = move_toward(_steer,turn,dt*4.8)
	var curve := _curve(distance[0])/13.
	var fast := speed[0]/LIMITS[0]
	var side_speed := 5.8*_steer-curve*4.9*fast*fast
	lane[0] = clampf(lane[0]+side_speed*dt*smoothstep(0.,9.,speed[0]),-4.6,4.6)
	tilt = clampf(_steer*.75+curve*fast*.53,-1.,1.)
	var limit: float = 16. if absf(lane[0])>3.82 else LIMITS[0]
	var goal := limit if gas and not brake else 0.
	var change := 11.2-4.8*fast if speed[0]<goal else (21. if brake or limit<20. else 4.1)
	speed[0] = move_toward(speed[0],goal,dt*change)
	if _swing>.26 and _swing-dt<=.26 and _target>0:
		hit[_target] = .53
		speed[_target] *= .52
	_swing = maxf(0.,_swing-dt)
	for i in range(1,GRID):
		hit[i] = maxf(0.,hit[i]-dt)
		speed[i] = move_toward(speed[i],LIMITS[i],dt*(6.7+i*.34))
		lane[i] = LANES[i]+.52*sin(time*.79+i)
		distance[i] += speed[i]*dt
		if absf(distance[i]-distance[0])<1.9 and absf(lane[i]-lane[0])<.95:
			var push := 1. if lane[0]>=lane[i] else -1.
			lane[0] = lane[i]+push*.95
			if distance[i]>distance[0] and hit[i]<=0.:
				speed[0] = minf(speed[0],speed[i]*.91)
	distance[0] = minf(LENGTH,distance[0]+speed[0]*dt)
	# Keep the bike clear of the finish gantry on the shoulders.
	var edge := lerpf(4.6,3.6,smoothstep(LENGTH-20.,LENGTH,distance[0]))
	lane[0] = clampf(lane[0],-edge,edge)
	place = 1
	for i in range(1,GRID):
		place += int(distance[i]>distance[0])
	done = distance[0]>=LENGTH

func _bike(i: int, brake: bool) -> void:
	var p := Core.HEADER+i*Core.BIKE
	var z := Road.TRACK_START+roundi(distance[i]*SCALE)
	var lean := tilt if i==0 else _curve(distance[i])*.041
	var gear := mini(5,int(speed[i]/9.2))
	_words[p] = i
	_words[p+1] = int(i==0)
	_words[p+3] = (i*2+1)%15
	_words[p+4] = z
	_words[p+5] = roundi(lane[i]*256./Road.LATERAL)
	_words[p+7] = roundi(speed[i]/Racer.SPEED)
	_words[p+8] = roundi(lean*100.)
	_words[p+9] = 100
	_words[p+10] = roundi(lean*.76/Racer.ANGLE)
	_words[p+11] = roundi(_steer*.09/Racer.ANGLE) if i==0 else 0
	_words[p+13] = -int(i==0 and brake)
	_words[p+14] = -1
	_words[p+15] = gear
	_words[p+16] = roundi(65535.*(.16+.30*minf(1.,speed[i]/15.)+.51*fmod(speed[i],9.2)/9.2))
	_words[p+22] = z
	_words[p+23] = _words[p+5]
	_words[p+26] = _action if i==0 and _swing>0. else (9 if hit[i]>0. else (8 if speed[i]<.5 else 0))
	_words[p+27] = int((.42-_swing)*7.)
	_words[p+29] = place
	_words[p+30] = 100
	_words[p+31] = 100
	_words[p+32] = i
	_words[p+37] = maxi(0,_words[12]-z)

# Generate exhaust pulses at the current engine speed, independent of the frame rate.
func sound(output: AudioStreamGeneratorPlayback, rate: float) -> void:
	var volume := 0. if paused or done else .031+.052*speed[0]/LIMITS[0]
	var frequency := 32.+104.*_words[Core.HEADER+16]/65535.
	for i in output.get_frames_available():
		_phase = fmod(_phase+frequency*TAU/rate,TAU)
		var pulse := sin(_phase)+.38*sin(_phase*2.)+.21*sin(_phase*4.)
		output.push_frame(Vector2.ONE*pulse*volume)
