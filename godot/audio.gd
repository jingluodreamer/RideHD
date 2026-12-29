extends Node
## Generate and loop short, seamless effects. The audio mixer handles pitch
## and playback independently of the graphics frame rate.
const Race := preload("race.gd")
const RATE := 22050
var clips := {}
var motor: AudioStreamPlayer
var wind: AudioStreamPlayer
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
	boost = _prepare("boost",1.,true)
	var durations := {"count":.23,"go":.48,"warning":.35,"hit":.21,"escape":.18,
		"crash":.72,"click":.07,"select":.12,"swing":.15}
	for key in durations:
		_prepare(key,durations[key])
	for i in 4:
		effects.append(_player())

func play(key: String) -> void:
	if not clips.has(key):
		return
	var player := effects[channel]
	channel = (channel+1)%effects.size()
	player.stream = clips[key]
	player.volume_db = -9. if key in ["hit","crash"] else -6.
	player.play()

func _loop(player: AudioStreamPlayer, active: bool, db: float) -> void:
	player.volume_db = db
	if active and not player.playing:
		player.play()
	elif not active and player.playing:
		player.stop()

func update(r: Race) -> void:
	var live := r!=null and not r.paused and r.outcome==""
	var speed := r.hero.v if live else 0.
	var gear := mini(5,int(speed/10.))
	motor.pitch_scale = .86+minf(speed,55.)*.029+minf(1.,(speed-gear*10.)*.1)*.88
	_loop(motor,live,-20.+minf(8.,speed*.17))
	_loop(wind,speed>2.,-42.+minf(25.,speed*.42))
	_loop(siren,live and r.chase,-15.)
	_loop(boost,live and r.boosting,-13.)
	if live and r.sound!="":
		play(r.sound)
		r.sound = ""
