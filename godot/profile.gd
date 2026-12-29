extends RefCounted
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
var volume := 70
var quality := 0
var blur := true
var fullscreen := false
var difficulty := 0
var save_error := false

func _init(filename := DEFAULT) -> void:
	path = filename
	best.resize(Tour.STAGES)
	times.resize(Tour.STAGES)
	records.resize(Tour.STAGES+1)
	var data := ConfigFile.new()
	if data.load(path)!=OK and data.load(path+".bak")!=OK:
		return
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
	volume = clampi(data.get_value("options","volume",volume),0,100)
	quality = clampi(data.get_value("options","quality",quality),0,2)
	blur = data.get_value("options","blur",true)
	fullscreen = data.get_value("options","fullscreen",false)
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
	for key in ["volume","quality","blur","fullscreen"]:
		data.set_value("options",key,get(key))
	data.set_value("options","difficulty",difficulty)
	# Never truncate the active career if the disk fills or the game is interrupted.
	save_error = true
	var file := ProjectSettings.globalize_path(path)
	if data.save(file+".new")!=OK:
		return false
	if FileAccess.file_exists(file):
		if DirAccess.rename_absolute(file,file+".bak")!=OK:
			return false
	if DirAccess.rename_absolute(file+".new",file)!=OK:
		if FileAccess.file_exists(file+".bak"):
			DirAccess.rename_absolute(file+".bak",file)
		return false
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

func settle(stage: int, career: bool, place: int, elapsed: float, outcome: String, hits: int, escapes: int) -> int:
	if not career:
		if outcome=="finish" and (records[stage]<=0. or elapsed<records[stage]):
			records[stage] = elapsed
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
	elif outcome=="caught":
		prize = -mini(money,350+stage/Tour.LEGS*150)
	money += prize
	save()
	return prize
