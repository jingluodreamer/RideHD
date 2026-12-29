extends RefCounted
const Trial := preload("trial.gd")
const Tour := preload("tour.gd")
const DEFAULT := "user://career.cfg"
var path: String
var money := 1200
var bike := 0
var paint := 0
var garage := {0:[0,0,0]}
var best := PackedInt32Array()
var times := PackedFloat64Array()
var records := PackedFloat64Array()
var trials := PackedFloat64Array()
var solo := false
var _replays: Dictionary[int,String] = {}
var _splits: Dictionary[String,PackedFloat32Array] = {}
var _lines: Dictionary[String,String] = {}
var volume := 70
var quality := 0
var blur := true
var fullscreen := false
var high_refresh := false
var map_enabled := true
var wide_view := false
var weather := true
var show_line := false
var steady_view := false
var auto_gas := false
var difficulty := 0
var save_error := false
var _using_backup := false

func _init(filename := DEFAULT) -> void:
	path = filename
	best.resize(Tour.STAGES)
	times.resize(Tour.STAGES)
	records.resize(Tour.RECORDS)
	trials.resize(Tour.RECORDS)
	var data := ConfigFile.new()
	if data.load(path)!=OK or not data.has_section_key("player","credits"):
		data.clear()
		if data.load(path+".bak")!=OK or not data.has_section_key("player","credits"):
			return
		_using_backup = true
	money = maxi(0,data.get_value("player","credits",money))
	paint = clampi(data.get_value("player","paint",0),0,Tour.PAINT.size()-1)
	for i in Tour.BIKES.size():
		var parts = data.get_value("garage",str(i),[])
		if parts is Array and parts.size()==3:
			garage[i] = [clampi(parts[0],0,3),clampi(parts[1],0,3),clampi(parts[2],0,3)]
	var equipped: int = data.get_value("player","bike",0)
	if garage.has(equipped):
		bike = equipped
	for i in Tour.STAGES:
		best[i] = clampi(data.get_value("career",str(i),0),0,9)
		times[i] = maxf(0.,data.get_value("time",str(i),0.))
	for i in records.size():
		records[i] = maxf(0.,data.get_value("arcade",str(i),0.))
		trials[i] = maxf(0.,data.get_value("trial",str(i),0.))
		if trials[i]>0.:
			var encoded = data.get_value("replay",str(i),"")
			if encoded is String and not encoded.is_empty():
				_replays[i] = encoded
	if data.has_section("splits"):
		for key in data.get_section_keys("splits"):
			var stamps = data.get_value("splits",key)
			if stamps is PackedFloat32Array:
				_splits[key] = stamps
	if data.has_section("lines"):
		for key in data.get_section_keys("lines"):
			var samples = data.get_value("lines",key)
			if samples is String:
				_lines[key] = samples
	volume = clampi(data.get_value("options","volume",volume),0,100)
	quality = clampi(data.get_value("options","quality",quality),0,2)
	blur = data.get_value("options","blur",true)
	fullscreen = data.get_value("options","fullscreen",false)
	high_refresh = data.get_value("options","high_refresh",false)
	map_enabled = data.get_value("options","map_enabled",true)
	wide_view = data.get_value("options","wide_view",false)
	weather = data.get_value("options","weather",true)
	show_line = data.get_value("options","show_line",false)
	steady_view = data.get_value("options","steady_view",false)
	auto_gas = data.get_value("options","auto_gas",false)
	solo = data.get_value("options","solo",false)
	difficulty = clampi(data.get_value("options","difficulty",0),0,2)

func save() -> bool:
	var data := ConfigFile.new()
	data.set_value("player","credits",money)
	data.set_value("player","paint",paint)
	data.set_value("player","bike",bike)
	for i in garage:
		data.set_value("garage",str(i),garage[i])
	for i in Tour.STAGES:
		data.set_value("career",str(i),best[i])
		data.set_value("time",str(i),times[i])
	for i in records.size():
		data.set_value("arcade",str(i),records[i])
		if trials[i]>0.:
			data.set_value("trial",str(i),trials[i])
			if _replays.has(i):
				data.set_value("replay",str(i),_replays[i])
	for key in _splits:
		data.set_value("splits",key,_splits[key])
	for key in _lines:
		data.set_value("lines",key,_lines[key])
	for key in ["volume","quality","blur","fullscreen","high_refresh","map_enabled","wide_view","weather","show_line","solo","steady_view","auto_gas"]:
		data.set_value("options",key,get(key))
	data.set_value("options","difficulty",difficulty)
	# Never truncate the active career if the disk fills or the game is interrupted.
	save_error = true
	var file := ProjectSettings.globalize_path(path)
	if data.save(file+".new")!=OK:
		return false
	# A torn primary must not replace the last readable backup on recovery.
	var rotate := not _using_backup and FileAccess.file_exists(file)
	if rotate and DirAccess.rename_absolute(file,file+".bak")!=OK:
		return false
	if DirAccess.rename_absolute(file+".new",file)!=OK:
		if rotate:
			DirAccess.rename_absolute(file+".bak",file)
		return false
	_using_backup = false
	save_error = false
	return true

func cleared(stage: int) -> bool:
	return best[stage]>0 and best[stage]<=3

func next_stage() -> int:
	for stage in Tour.STAGES:
		if not cleared(stage):
			return stage
	return Tour.STAGES

func cost(part: int) -> int:
	var level: int = garage[bike][part]
	if level==3:
		return 0
	return [700,550,450][part]*(level+1)+bike*100

func equip(model: int) -> bool:
	if not garage.has(model):
		if money<Tour.PRICE[model]:
			return false
		money -= Tour.PRICE[model]
		garage[model] = [0,0,0]
	bike = model
	save()
	return true

func upgrade(part: int) -> bool:
	var price := cost(part)
	if price==0 or price>money:
		return false
	garage[bike][part] += 1
	money -= price
	save()
	return true

func best_time(stage: int, career: bool, trial := false) -> float:
	return times[stage] if career else (trials[stage] if trial else records[stage])

func replay(stage: int) -> PackedByteArray:
	return Marshalls.base64_to_raw(_replays[stage]) if _replays.has(stage) else PackedByteArray()

func _record_key(stage: int, career: bool, trial: bool) -> String:
	return ("career-" if career else ("trial-" if trial else "arcade-"))+str(stage)

func best_splits(stage: int, career: bool, trial := false) -> PackedFloat32Array:
	return _splits.get(_record_key(stage,career,trial),PackedFloat32Array())

func best_line(stage: int, career: bool, trial := false) -> PackedByteArray:
	var encoded: String = _lines.get(_record_key(stage,career,trial),"")
	return Marshalls.base64_to_raw(encoded) if not encoded.is_empty() else PackedByteArray()

func _remember(stage: int, career: bool, splits: PackedFloat32Array, line: PackedByteArray, trial := false) -> void:
	var key := _record_key(stage,career,trial)
	_splits[key] = splits
	if line.is_empty():
		_lines.erase(key)
	else:
		_lines[key] = Marshalls.raw_to_base64(line)

func settle(stage: int, career: bool, place: int, elapsed: float, outcome: String, hits: int, escapes: int,
		splits := PackedFloat32Array(), line := PackedByteArray(), trial: Trial = null) -> int:
	if not career:
		var best_time_s := best_time(stage,false,trial!=null)
		if outcome=="finish" and (best_time_s<=0. or elapsed<best_time_s):
			if trial:
				trials[stage] = elapsed
				if trial.recording.is_empty():
					_replays.erase(stage)
				else:
					_replays[stage] = Marshalls.raw_to_base64(trial.recording)
			else:
				records[stage] = elapsed
			_remember(stage,false,splits,line,trial!=null)
			save()
		return 0
	var prize := 0
	if outcome=="finish":
		var first := not cleared(stage) and place<=3
		var base: int = [0,1650,1350,1100,880,770,660,550,440,320][place]
		prize = base + 320*(stage/Tour.LEGS) + mini(6,hits)*60 + escapes*180
		if first:
			prize += 650
		if not best[stage] or place<best[stage]:
			best[stage] = place
		if not times[stage] or elapsed<times[stage]:
			times[stage] = elapsed
			_remember(stage,true,splits,line)
	elif outcome=="caught":
		prize = -mini(money,350+stage/Tour.LEGS*150)
	money += prize
	save()
	return prize
