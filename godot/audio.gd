extends Node
## Generate and loop short, seamless effects. The audio mixer handles pitch
## and playback independently of the graphics frame rate.
const Race := preload("race.gd")
const RATE := 22050
var clips := {}
var motor: AudioStreamPlayer
var wind: AudioStreamPlayer
var passing: AudioStreamPlayer
var siren: AudioStreamPlayer
var boost: AudioStreamPlayer
var effects: Array[AudioStreamPlayer] = []
var channel := 0

func _player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	return player

func _prepare(kind: String, length: float, loop := false) -> AudioStreamPlayer:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	var n := roundi(RATE*length)
	var pcm := PackedByteArray()
	pcm.resize(n*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 538
	var filtered := 0.
	for i in n:
		var t := i/float(RATE)
		var p := t*TAU
		var noise := rng.randf_range(-1.,1.)
		filtered += (noise-filtered)*.16
		var v := 0.
		match kind:
			"motor":
				var crank := 40.*p+.056*sin(5.*p)
				v = .39*sin(crank)+.25*sin(crank*2.)+.14*sin(crank*3.)+.1*sin(crank*5.)+.11*filtered
			"wind","swing": v = .85*filtered
			"siren": v = .44*sin(790.*p-95.*cos(2.*p))
			"boost": v = .52*filtered+.15*noise+.068*sin(425.*p+4.*sin(3.*p))
			"crash","hit":
				v = .4*noise+.3*filtered+.39*sin(p*64.+11.*sin(34.*t))
			"warning","count": v = .27*sin(470.*p)
			"go","escape": v = .29*sin(940.*p)
			"click": v = .30*sin(p*(720.-t*4200.))+.08*noise
			"select": v = .28*sin(p*(430.+t*2100.))+.06*filtered
		if not loop:
			v *= minf(1.,t*380.)*pow(1.-float(i)/n,1.65)
		pcm.encode_s16(i*2,roundi(clampf(v,-1.,1.)*32767.))
	stream.data = pcm
	clips[kind] = stream
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = n
		var output := _player()
		output.stream = stream
		return output
	return null

func _ready() -> void:
	motor = _prepare("motor",1.,true)
	siren = _prepare("siren",1.,true)
	wind = _prepare("wind",1.,true)
	passing = _player()
	passing.stream = wind.stream
	boost = _prepare("boost",1.,true)
	var durations := {"count":.23,"go":.48,"warning":.35,"hit":.21,"escape":.18,
		"crash":.72,"click":.07,"select":.12,"swing":.15}
	for key in durations:
		_prepare(key,durations[key])
	for i in 4:
		effects.append(_player())

func stop_all() -> void:
	for player: AudioStreamPlayer in get_children():
		player.stop()

func play(key: String) -> void:
	if not clips.has(key):
		return
	var player := effects[channel]
	channel = (channel+1)%effects.size()
	player.stream = clips[key]
	player.volume_db = -9. if key in ["hit","crash"] else -6.
	player.play()

func _loop(player: AudioStreamPlayer, active: bool, db: float, dt: float) -> void:
	if not active and not player.playing:
		return
	if not player.playing:
		player.volume_db = -60.
		player.play()
	var goal := db if active else -60.
	player.volume_db = lerpf(player.volume_db,goal,1.-exp(-dt*36.))
	if not active and player.volume_db< -59.:
		player.stop()

func _pass(r: Race, dt: float) -> void:
	var loudest := 0.
	var pitch := 1.
	for car in r.cars:
		var dz := car.z-r.hero.z
		if absf(dz)>29.:
			continue
		var closing := r.hero.v-car.v
		var separation := absf(r.hero.x-car.x)
		var gain := smoothstep(11.,63.,absf(closing))*(1.-smoothstep(1.1,9.,separation))
		gain *= 1.-smoothstep(1.,29.,absf(dz))
		if gain>loudest:
			loudest = gain
			pitch = 1.31+clampf(closing/165.,-.52,.52)*tanh(dz*.21)
	passing.pitch_scale = pitch
	_loop(passing,loudest>.02,lerpf(-40.,-14.,loudest),dt)

func update(r: Race, dt := 1./60.) -> void:
	var live := r!=null and not r.paused and r.outcome==""
	if not live:
		for loop: AudioStreamPlayer in [motor,wind,siren,boost,passing]:
			if loop.playing:
				loop.stop()
		return
	var speed := r.hero.v
	var gear := mini(5,int(speed/10.))
	var rpm := clampf((speed-gear*10.)*.1,0.,1.)
	var target := .86+minf(speed,55.)*.029+rpm*.88
	motor.pitch_scale = lerpf(motor.pitch_scale,target,1.-exp(-dt*15.))
	_loop(motor,true,-20.+minf(8.,speed*.17),dt)
	_loop(wind,speed>2.,-42.+minf(25.,speed*.42),dt)
	var gap := absf(r.grid[r.count].z-r.hero.z)
	_loop(siren,r.chase,-16.-smoothstep(4.,39.,gap)*18.,dt)
	_loop(boost,r.boosting,-13.,dt)
	_pass(r,dt)
	if r.sound!="":
		play(r.sound)
		r.sound = ""
