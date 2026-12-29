extends Control
## HUD and menu layout in 1920×1080 logical coordinates.
const ACCENT := Color("ffc427")
const WHITE := Color("f6f6f3")
const INK := Color("101319")
const FAINT := Color("cbd1d6")
const RED := Color("ff685c")
const MINT := Color("51edc2")
const Tour := preload("tour.gd")
const Profile := preload("profile.gd")
const Race := preload("race.gd")
const Ride := preload("ride.gd")
const TITLES := {"home":"疾风公路","arcade":"街机快赛","career":"生涯锦标赛",
	"tracks":"选择赛道","shop":"车库","paint":"更换涂装","bikes":"选择赛车",
	"tune":"性能升级","options":"游戏设置","result":"比赛结果","pause":"已暂停"}
const GROUPS := ["新路线","经典地区 · 重绘路线"]
const QUALITY := ["均衡","流畅","超清"]
const MODES := ["新秀","精英","大师"]
var profile: Profile
var race: Race
var _ride: Ride
var page := "home"
var choice := 0
var career := false
var group := 0
var league := 0
var arcade_bike := 0
var notice := ""
var remaining := 0.
var reward := 0
var unlocked := false
var record := false
var rows: Array = []
var age := 0.
var _prev_place := 0
var _lead := 0.
var _gain := 0
var font_names := PackedStringArray(["PingFang SC","Microsoft YaHei UI","Microsoft YaHei","Hiragino Sans GB","Heiti SC","Noto Sans CJK SC","SimHei"])
var regular := SystemFont.new()
var bold := SystemFont.new()
var numbers := SystemFont.new()
var _gradient := GradientTexture2D.new()
var _shade := GradientTexture2D.new()
var _lower := GradientTexture2D.new()
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fallback := preload("res://fonts/RideSans.ttf")
	regular.fallbacks = [fallback]
	bold.fallbacks = [fallback]
	numbers.fallbacks = [fallback]
	regular.font_names = font_names
	regular.font_weight = 500
	bold.font_names = font_names
	bold.font_weight = 800
	numbers.font_names = PackedStringArray(["Avenir Next Condensed","Helvetica Neue","Arial"])
	numbers.font_weight = 900
	numbers.font_italic = true
	_gradient.gradient = Gradient.new()
	_gradient.gradient.offsets = PackedFloat32Array([0.,.26,.62,1.])
	_gradient.gradient.colors = PackedColorArray([Color("080d15f8"),Color("080f19df"),Color("111a2512"),Color("141a2100")])
	_gradient.fill_to = Vector2.RIGHT
	_shade.gradient = Gradient.new()
	_shade.gradient.colors = PackedColorArray([Color("060a11cf"), Color("060a1100")])
	_shade.fill_to = Vector2.DOWN
	_lower.gradient = _shade.gradient
	_lower.fill_from = Vector2.DOWN
	_lower.fill_to = Vector2.ZERO
func _text(value: String, pos: Vector2, height: int, color := WHITE, font: Font = null, align := 0., outline := 0, edge := Color("060d17c8")) -> void:
	if not font:
		font = regular
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	pos.x -= width*align
	if outline:
		draw_string_outline(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,outline,Color(edge,edge.a*color.a))
	draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)

func _slab(x: float, y: float, w: float, h: float, slant: float, color: Color) -> void:
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2(-slant/h,1.),Vector2(x+slant,y)))
	draw_rect(Rect2(0.,0.,w,h),color,true,-1.,true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _bar(point: Vector2, name: String, value: float, color: Color) -> void:
	_text(name,point,23,WHITE,bold,0.,3)
	var origin := point+Vector2(70,-17)
	_slab(origin.x-2.,origin.y-2.,226.,20.,5.,Color("060d1788"))
	for i in 15:
		_slab(origin.x+15.*i,origin.y,12.,16.,4.,color if value*15.>i else Color(1.,1.,1.,.22))

func _draw_arrest() -> void:
	var t := _ride.arrest.elapsed if _ride.arrest else 0.
	var slide := smoothstep(.0,.235,t)
	var mid := size.x*.5
	var y := size.y-96.+19.*(1.-slide)
	draw_texture_rect(_lower,Rect2(0.,size.y-300.,size.x,300.),false)
	_slab(mid-286.,y-86.,556.,119.,17.,Color("09111ee6"))
	_slab(mid-292.,y-86.,12.,119.,17.,Color("ff3e43"))
	_slab(mid+262.,y-86.,12.,119.,17.,Color("398eff"))
	for i in 3:
		var extent := 27.+slide*87.
		var pulse := .28+.72*pow(.5+.5*cos(t*9.-i*.58),2.)
		_slab(mid-292.-extent,y-67.+i*37.,extent-12.,11.,4.,Color(1.,.13,.16,pulse))
		_slab(mid+297.,y-67.+i*37.,extent-12.,11.,4.,Color(.14,.49,1.,1.28-pulse))
	_text("你被捕了",Vector2(mid,y),79,WHITE,bold,.5)

func flash(message: String) -> void:
	notice = message
	remaining = 2.3

func route() -> int:
	return group*5+mini(4,choice)

func stage() -> int:
	return league*Tour.LEGS+route()

func selected_bike() -> int:
	if page in ["shop","bikes"] and choice<6:
		return choice
	if page=="arcade" or (page=="tracks" and not career):
		return arcade_bike
	if page in ["pause","result"] and race:
		return race.model
	return profile.bike

func refresh() -> void:
	var p := profile
	rows = []
	match page:
		"home":
			var score := p.next_stage()
			rows = [["街机快赛","自由选车"],["生涯锦标赛","%02d / 30"%score],["车库","%d / 6"%p.garage.size()],["设置与操作","F11  全屏"],["退出游戏",""]]
		"arcade":
			rows = [["全新赛道","5 条"],["经典地区","5 条重绘路线"],["海岸试骑","1.20 km"],
				["选择赛车",Tour.BIKES[arcade_bike]],["难度","‹  "+MODES[p.difficulty]+"  ›"]]
		"career","tracks":
			for i in 5:
				var k := group*5+i
				var j := k+league*Tour.LEGS
				var desc := "%.2f km"%(Tour.length_m(k,league)*.001)
				if career:
					if j>p.next_stage():
						desc = "未解锁"
					elif p.best[j]:
						desc = "最佳  第 %d 名"%p.best[j]
				rows.append([Tour.TRACKS[k],desc])
			if career:
				rows.append(["切换赛区","‹  %d / 6  ›"%(league*2+group+1)])
		"shop","bikes":
			for i in Tour.BIKES.size():
				var detail := "%d km/h"%roundi(Tour.TOP[i]*3.6)
				if page=="shop":
					detail = ("使用中" if i==p.bike else "已拥有") if p.garage.has(i) else "%d 币"%Tour.PRICE[i]
				rows.append([Tour.BIKES[i],detail])
			if page=="shop":
				rows.append(["性能升级",Tour.BIKES[p.bike]])
				rows.append(["更换涂装",Tour.PAINT[p.paint]])
		"paint":
			for i in Tour.PAINT.size():
				rows.append([Tour.PAINT[i],"已选" if i==p.paint else ""])
		"tune":
			for i in 3:
				var price := p.cost(i)
				rows.append([Tour.UPGRADES[i],"等级 %d   ·   %d 币"%[p.garage[p.bike][i],price] if price else "已满级"])
		"options":
			rows = [["音量","‹  %d%%  ›"%p.volume],["画质","‹  "+QUALITY[p.quality]+"  ›"],
				["动态模糊","开" if p.blur else "关"],["全屏","开" if p.fullscreen else "关"],["返回主菜单",""]]
		"pause": rows = [["继续比赛","Esc"],["重新开始",""],["退出本场",""]]
		"result":
			if can_advance():
				rows.append(["下一场",Tour.TRACKS[(race.track+1)%Tour.LEGS]])
			rows.append(["再跑一次",""])
			rows.append(["返回选单",""])
			rows.append(["主菜单",""])

func can_advance() -> bool:
	return career and race.outcome=="finish" and race.place<=3 and race.league*Tour.LEGS+race.track+1<Tour.STAGES

func option_rect(i: int) -> Rect2:
	var compact := rows.size()>6
	var step := 75 if compact else 93
	var y := 298 if compact else (304 if page!="result" else 536)
	return Rect2(111.,y+step*i+(size.y-1080.)*.5,559.,step-10.)

func _process(dt: float) -> void:
	age += dt
	remaining -= dt
	_lead -= dt
	queue_redraw()

func _draw() -> void:
	if page=="race":
		_hud()
		return
	var mid := size.y*.5-540.
	draw_texture_rect(_gradient,Rect2(0.,0.,size.x,size.y),false)
	draw_texture_rect(_lower,Rect2(0.,size.y-227.,size.x,227.),false)
	draw_texture_rect(_shade,Rect2(0.,0.,size.x,180.),false)
	var accent := ACCENT
	var title: String = TITLES[page]
	var caption := "RIDE  HD     /     2.0"
	var hint := ""
	var p := profile
	match page:
		"home":
			hint = ["选一辆赛车，在 11 条路线中自由比赛。","每场进前三，赢取奖金，解锁下一场。","买车、升级零件，或换上喜欢的涂装。","调整画质与音量，查看比赛按键。","生涯和设置会自动保存。"][choice]
		"arcade":
			hint = ["从港城出发，穿过山口、丘陵和海湾。","城市、山脉、半岛、山谷与太平洋海岸。","六车短赛，沿用 RideHD 1.0 的海岸路线。","六辆车都能试，街机模式不花生涯奖金。","左右切换难度，海岸试骑固定为新秀。"][choice]
			if choice==2 and p.records[Tour.STAGES]>0.:
				hint = "海岸试骑最佳用时   "+Tour.time_text(p.records[Tour.STAGES])
		"career","tracks":
			caption = Tour.LEVELS[league]+"    /    "+GROUPS[group]
			hint = Tour.TIPS[route()]
			if career and stage()>p.next_stage():
				hint = "先在上一场取得前三名，即可解锁。"
			if choice==5:
				hint = "用左右方向键或回车切换赛区。"
			if career and p.next_stage()==Tour.STAGES:
				title = "全赛季通关"
		"shop","tune","bikes","paint":
			caption = "RIDE  HD     /     车队工坊"
			if page=="shop":
				hint = "回车购买并使用这辆车。" if not p.garage.has(choice) else "回车使用这辆车。"
				if choice>=6:
					hint = "改装当前生涯用车，或为车队换色。"
			elif page=="tune":
				hint = ["提高极速与加速能力。","提高转向响应，减轻弯道侧滑。","减轻撞车、摔车和遭受攻击时的损伤。"][choice]
			elif page=="paint": hint = "涂装免费，选中后按回车保存。"
			else: hint = "街机用车和生涯车库各自独立。"
		"options":
			hint = "左右选择设置，修改后自动保存。"
			_controls()
		"pause":
			caption = Tour.TRACKS[race.track]+"    /    "+Tour.time_text(race.elapsed)
			_controls()
		"result":
			title = "第 %d 名"%race.place
			if race.outcome!="finish":
				title = "被巡警拦下" if race.outcome=="caught" else "车辆损毁"
				accent = RED
			elif career and unlocked and p.next_stage()==Tour.STAGES:
				title = "全赛季通关"
			caption = Tour.LEVELS[race.league]+"    /    "+Tour.TRACKS[race.track]
			hint = "前三名可解锁下一场。" if career else "街机模式只记录最佳用时。"
			if unlocked:
				hint = "下一场已解锁。" if can_advance() else "你已跑完三个组别的全部赛事！"
			_results(mid)
	for i in 3:
		_slab(114.+i*17.,mid+80.,10.,24.,7.,accent)
	_text(caption,Vector2(183.,mid+104.),27,accent,bold)
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2(-.13,1.),Vector2(104.,mid+238.)))
	_text(title,Vector2.ZERO,126 if page=="home" else 96,WHITE,bold,0.,5,Color("141a24"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	_slab(size.x-484.,57.,413.,64.,12.,Color("0b121ee0"))
	_text(Tour.BIKES[selected_bike()],Vector2(size.x-445.,100.),27,WHITE,bold)
	_text("%d 币"%p.money,Vector2(size.x-91.,100.),27,ACCENT,bold,1.)
	for i in rows.size():
		var box := option_rect(i)
		var active := i==choice
		var fg := INK if active else WHITE
		var dx := 20. if active else 0.
		var pos := box.position+Vector2(dx,box.size.y*.5+11.)
		_slab(box.position.x+dx,box.position.y,box.size.x,box.size.y,13.,accent if active else Color("0a1422cf"))
		_slab(box.position.x-11.+dx,box.position.y,6.,box.size.y,13.,accent if active else Color("c9d6ea52"))
		_text("%02d"%(i+1),pos+Vector2(31.,-1.),29,fg if active else Color("8b9aad"),numbers)
		_text(rows[i][0],pos+Vector2(94.,0.),32,fg,bold)
		_text(rows[i][1],pos+Vector2(box.size.x-18.,-1.),25,fg if active else FAINT,regular,1.)
	if page in ["shop","bikes","tune","paint"]:
		_specs()
	if page in ["tracks","career"] and choice<5:
		var t := p.times[stage()] if career else p.records[stage()]
		_text("%.2f km     /     最佳用时  %s"%[Tour.length_m(route(),league)*.001,Tour.time_text(t)],Vector2(size.x-81.,size.y-122.),32,WHITE,bold,1.,4)
	if remaining>0.:
		hint = notice
	if p.save_error:
		hint = "存档写入失败，请检查磁盘空间和目录权限。"
	_text(hint,Vector2(110.,size.y-117.),27,ACCENT if remaining>0. or p.save_error else WHITE,bold,0.,3)
	draw_line(Vector2(105.,size.y-88.),Vector2(size.x-94.,size.y-88.),Color("e7f3fd66"),2.)
	var footer := "↑ ↓   选择       回车   确认"
	if page=="career": footer += "       ← →   切换赛区"
	if page!="home": footer += "       Esc   返回"
	_text(footer,Vector2(110.,size.y-42.),24,FAINT,bold,0.,2)
	_text("RIDE  HD     /     02",Vector2(size.x-95.,size.y-41.),25,WHITE,numbers,1.)

func _controls() -> void:
	var x := size.x-733.
	var y := size.y*.5-298.
	_slab(x,y,612.,592.,48.,Color("0b1423e9"))
	_text("比赛操作",Vector2(x+93.,y+79.),39,ACCENT,bold)
	var keys := [["加速  /  刹车","W  /  S"],["向左  /  向右","A  /  D"],["氮气加速","Shift + W"],["出拳  /  反手","J  /  空格"],["踢腿","回车"],["暂停  /  返回","Esc"],["切换全屏","F11"]]
	for i in keys.size():
		var pos := Vector2(x+92.-i*5.,y+149.+63.*i)
		_text(keys[i][0],pos,28,FAINT)
		_text(keys[i][1],pos+Vector2(445.,0.),29,WHITE,bold,1.)

func _specs() -> void:
	var id := selected_bike()
	var parts: Array = [0,0,0] if page=="bikes" else profile.garage.get(id,[0,0,0])
	var stats := Tour.stats(id,parts)
	var pos := Vector2(size.x-494.,size.y-257.)
	_slab(pos.x-40.,pos.y-42.,441.,200.,23.,Color("081323de"))
	for i in 3:
		var label := ["极速","操控","减伤"][i] as String
		var value: String = ["%d km/h"%roundi(stats[0]*3.6),"%d%%"%roundi(stats[2]*100.),"%d%%"%roundi(100.-stats[3]*100.)][i]
		_text(label,pos+Vector2(8.,i*57.+9.),26,FAINT)
		_text(value,pos+Vector2(360.,i*57.+9.),30,WHITE,bold,1.)
		for k in 3:
			_slab(pos.x+100.+k*28.,pos.y+i*57.-11.,22.,19.,5.,ACCENT if parts[i]>k else Color("47545e"))

func _results(mid: float) -> void:
	var r := race
	var labels := ["比赛用时","命中  /  逃脱","本场奖金" if reward>=0 else "本场罚款"]
	var values := [Tour.time_text(r.elapsed),"%d  /  %d"%[r.hits,r.escapes],"%+d 币"%reward]
	if not career:
		labels[2] = "个人最佳"
		values[2] = Tour.time_text(profile.records[Tour.STAGES if r.track==Tour.SPRINT else r.league*Tour.LEGS+r.track])
	if record:
		_text("刷新纪录",Vector2(686.,mid+336.),26,MINT,bold,0.,3)
	for i in 3:
		_text(labels[i],Vector2(130.,mid+337.+i*62.),29,FAINT,bold)
		_text(values[i],Vector2(650.,mid+337.+i*62.),34,ACCENT if i==2 else WHITE,bold,1.,3)

func _hud() -> void:
	var r := race
	if r.outcome=="caught":
		_draw_arrest()
		return
	var mid := size.x*.5
	var a := r.hero
	if r.place!=_prev_place:
		_gain = _prev_place-r.place
		_prev_place = r.place
		_lead = .85
	draw_texture_rect(_shade,Rect2(0.,0.,size.x,235.),false)
	draw_texture_rect(_lower,Rect2(0.,size.y-285.,size.x,285.),false)
	_slab(55.,51.,8.,68.,11.,ACCENT)
	_text("%02d"%r.place,Vector2(87.,119.),90,WHITE,numbers,0.,5)
	_text("/ %02d"%r.count,Vector2(194.,116.),39,FAINT,numbers,0.,4)
	_text(Tour.TRACKS[r.track],Vector2(74.,161.),26,WHITE,bold,0.,3)
	if _lead>0. and _gain>0:
		_text("↑ %d"%_gain,Vector2(295.,95.+_lead*25.),32,MINT,bold,0.,3)
	_text(Tour.time_text(r.elapsed) if r.elapsed>0. else "00:00.00",Vector2(size.x-60.,102.),54,WHITE,numbers,1.,4)
	_text("剩余  %.2f km"%((r.length_m-a.z)/1000.),Vector2(size.x-62.,148.),26,WHITE,bold,1.,3)
	_slab(mid-255.,62.,510.,9.,3.,Color("061123ad"))
	_slab(mid-255.,62.,510.*a.z/r.length_m,9.,3.,ACCENT)
	for i in range(1,r.count):
		draw_circle(Vector2(mid-255.+510.*minf(1.,r.grid[i].z/r.length_m),66.),6.,WHITE)
	draw_circle(Vector2(mid-255.+510.*a.z/r.length_m,66.),10.,ACCENT)
	if r.chase:
		_slab(mid-209.,94.,413.,55.,11.,Color("091225dd"))
		for i in 2:
			_slab(mid-211.+i*417.,94.,7.,55.,11.,RED if int(r.elapsed*6+i)%2 else Color("329dff"))
		_text("巡警追捕    ·    加速拉开距离",Vector2(mid,132.),27,WHITE,bold,.5)
		_slab(mid-209.,149.,413.*clampf(r.risk,0.,1.),8.,2.,RED)
	var y := size.y-63.
	_bar(Vector2(62.,y-94.),"体力",a.hp*.01,RED if a.hp<34. else MINT)
	_bar(Vector2(62.,y-47.),"车况",r.durability*.01,RED if r.durability<34. else ACCENT)
	_bar(Vector2(62.,y),"氮气",r.charge*.01,Color("44cbff"))
	_text("%03d"%roundi(a.v*3.6),Vector2(size.x-177.,y),112,ACCENT if r.boosting else WHITE,numbers,1.,6)
	_text("km/h",Vector2(size.x-58.,y-2.),33,FAINT,bold,1.,3)
	_slab(size.x-138.,y-93.,69.,44.,8.,ACCENT)
	_text("D%d"%mini(6,1+int(a.v/10.)),Vector2(size.x-99.,y-60.),31,INK,numbers,.5)
	if r.outcome!="":
		_text("冲线" if r.outcome=="finish" else "车辆损毁",Vector2(mid,size.y*.35),94,ACCENT,bold,.5,7)
	elif r.elapsed<.78:
		_text(str(ceili(-r.elapsed)) if r.elapsed<0. else "出发",Vector2(mid,size.y*.37),142,ACCENT,bold,.5,9)
		_text("按住 W 加速     ·     A / D 转向     ·     Shift 使用氮气",Vector2(mid,y-16.),29,WHITE,bold,.5,4)
	elif r.notice>0.:
		_text(r.banner,Vector2(mid,size.y*.26),43,ACCENT,bold,.5,5)
	elif absf(a.x)>r.width:
		_text("驶回路面",Vector2(mid,size.y*.26),34,ACCENT,bold,.5,4)
	if r.target>=0 and r.elapsed>=.78:
		var name_tag: String = "巡警" if r.target==r.count else Tour.RIDERS[r.target]
		_bar(Vector2(mid-144.,y-54.),name_tag,r.grid[r.target].hp*.01,RED)
		_text("J   出拳        空格   反手        回车   踢腿",Vector2(mid,y),25,WHITE,bold,.5,3)
