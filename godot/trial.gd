extends RefCounted
## A replay belongs to the renderer, never to the traffic or combat grid.
const Tour := preload("tour.gd")
const INTERVAL := 6
const HZ := 60./INTERVAL
const MAX_SAMPLES := 18001
var recording := PackedByteArray()
var best := 0.
var model := 0
var enabled := true
var visible := false
var position := Vector2.ZERO
var lean := 0.
var speed := 0.
var _history := PackedByteArray()

func _init(bike: int) -> void:
	recording.append(bike)
	capture(0.,0.,0.,false)

# One model byte, then four bytes per 100 ms. The longest route is
# 6,700 m. Hide the ghost through a fall rather than replay a fake lean.
func capture(x: float, z: float, bank: float, fallen: bool) -> void:
	if recording.is_empty():
		return
	if recording.size()>=1+4*MAX_SAMPLES:
		# A bike can be left idling indefinitely. Keep the time and splits.
		recording.clear()
		return
	var offset := recording.size()
	recording.resize(offset+4)
	recording.encode_u16(offset,roundi(z*8.))
	recording[offset+2] = clampi(128+roundi(x*10.),0,255)
	recording[offset+3] = 0 if fallen else 128+roundi(clampf(bank,-1.,1.)*127.)

func load_best(seconds: float, samples: PackedByteArray) -> void:
	best = seconds
	if best<=0. or samples.size()<9 or samples.size()>1+4*MAX_SAMPLES:
		return
	if (samples.size()-1)%4!=0 or samples[0]>=Tour.BIKES.size():
		return
	if absf((samples.size()-5)/(4.*HZ)-best)>.101:
		return
	_history = samples
	model = samples[0]

func available() -> bool:
	return not _history.is_empty()

func seek(seconds: float, length_m: float) -> void:
	visible = false
	if not available() or seconds<=0.:
		position = Vector2.ZERO
		return
	if seconds>=best:
		position.y = length_m
		return
	var sample := seconds*HZ
	var i := mini(floori(sample),(_history.size()-5)/4)
	var index := 1+i*4
	var next := index+4
	if next>=_history.size():
		# The finish is generally between two samples.
		var start := _history.decode_u16(index)*.125
		position.y = lerpf(start,length_m,inverse_lerp(i/HZ,best,seconds))
		return
	var a := _history.decode_u16(index)*.125
	var b := _history.decode_u16(next)*.125
	var t := sample-i
	position.x = (lerpf(_history[index+2],_history[next+2],t)-128.)*.1
	position.y = lerpf(a,b,t)
	speed = (b-a)*HZ
	if not enabled or _history[index+3]==0 or _history[next+3]==0:
		return
	lean = (lerpf(_history[index+3],_history[next+3],t)-128.)/127.
	visible = true
