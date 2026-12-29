extends RefCounted
## Mirror of RRHDPanel. Native controls retain their enabled state, hit
## rectangles, ordering, language, bike prices and gameplay callbacks.
const BYTES := 4896
const OFFSET := 736
const ITEM := 160
const TITLES := {
	10:"选择赛道",14:"选择车手",15:"街道",16:"休息室",20:"奥利摩托车行",
	21:"入门摩托",22:"运动摩托",23:"超级摩托",24:"车辆详情",
	25:"装甲俱乐部",27:"选择赛道",28:"撞车退赛",29:"被捕",30:"赢得比赛",
	31:"比赛结束",32:"晋级",33:"赛后消息",34:"比赛成绩",
}
var mode := 0
var money := 0
var imperial := false
var index := -1
var character := 0
var bike := 0
var price := 0
var place := 0
var player := ""
var message := ""
var status := ""
var items: Array[Dictionary] = []

static func _read(data: PackedByteArray, first: int, length: int) -> String:
	var bytes := data.slice(first,first+length)
	var end := bytes.find(0)
	if end >= 0:
		bytes.resize(end)
	return bytes.get_string_from_utf8().strip_edges().replace("\r","")

# FormatRaceResultEntry and FormatRaceResultLine pad columns with spaces.
# Keep the native rank (the last row can skip places) and the full rider name.
static func _standing(label: String) -> Dictionary:
	var parts := label.split(")  ",true,1)
	if parts.size()!=2 or not parts[0].is_valid_int():
		return {}
	var rest := parts[1].strip_edges()
	var prize := ""
	if rest.begins_with("$"):
		var amount := rest.substr(1).strip_edges().split("  ",true,1)
		if amount.size()!=2:
			return {}
		prize = "$"+amount[0]
		rest = amount[1].strip_edges()
	var finish := rest.split("  ",true,1)
	return {"rank":parts[0],"prize":prize,"time":finish[0],"name":finish[1] if finish.size()>1 else ""}

func decode(data: PackedByteArray, screen: int, who: int) -> bool:
	items.clear()
	index = -1
	if data.size()!=BYTES or (screen!=9 and not TITLES.has(screen)):
		return false
	var header := data.slice(0,32).to_int32_array()
	mode = header[0]
	money = header[1]
	index = header[3]
	bike = header[4]
	price = header[5]
	place = header[6]
	imperial = header[7]==2
	character = who
	player = _read(data,32,64)
	message = _read(data,96,512)
	status = _read(data,608,128)
	if header[2]>26 or index<0 or index>=header[2]:
		return false
	for i in header[2]:
		var start := OFFSET+i*ITEM
		var meta := data.slice(start,start+32).to_int32_array()
		var label := _read(data,start+32,128)
		if label == "Options":
			label = "游戏选项"
		var point := Vector2(meta[2]+maxi(40,meta[4]/2),meta[3]+maxi(6,meta[5]/2))
		point = point.clamp(Vector2.ZERO,Vector2(639,479))
		items.append({"id":meta[0],"enabled":bool(meta[1]&1),"qualified":bool(meta[1]&2),"point":point,"label":label,
			"bike":meta[6],"price":meta[7]})
		if screen==34:
			items[i].standing = _standing(label)
	if screen in [28,29,30,31,32,33] and items.size()>0:
		var caption: String = items[0].label
		if not caption.is_empty() and caption!=message:
			message = (message+"\n"+caption).strip_edges()
	if screen==14:
		character = index+1
		bike = items[index].bike
	elif screen==20:
		bike = [1,6,11,bike][mini(index,3)]
	elif screen in [21,22,23] and items[index].price:
		bike = items[index].bike
		price = items[index].price
	return true
