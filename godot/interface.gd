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
	"tune":"性能升级","options":"游戏设置","result":"比赛结果","splits":"分段成绩","pause":"已暂停"}
const GROUPS := ["新路线","经典地区 · 重绘路线","世界巡回","中国巡回","洲际挑战"]
const QUALITY := ["均衡","流畅","超清"]
const MODES := ["新秀","精英","大师"]
var profile: Profile
var race: Race
var _ride: Ride
var navigation := preload("navigation.gd").new()
var page := "home"
var choice := 0
var career := false
var group := 0
var league := 0
var arcade_bike := 0
var using_pad := false:
	set(value):
		if using_pad!=value:
			using_pad = value
			queue_redraw()
var show_fps := false
var previous_best := 0.
var notice := ""
var remaining := 0.
var reward := 0
var unlocked := false
var record := false
var rows: Array = []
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
	if align!=0.:
		pos.x -= font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x*align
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
	queue_redraw()
	remaining = 2.3

func route() -> int:
	return Tour.GROUPS[group][mini(4,choice)]

func stage() -> int:
	return Tour.record_slot(route(),league)

func selected_bike() -> int:
	if page in ["shop","bikes"] and choice<6:
		return choice
	if page=="arcade" or (page=="tracks" and not career):
		return arcade_bike
	if page in ["pause","result","splits","options"] and race:
		return race.model
	return profile.bike

func refresh() -> void:
	queue_redraw()
	var p := profile
	rows = []
	match page:
		"home":
			var score := p.next_stage()
			rows = [["街机快赛","自由选车"],["生涯锦标赛","%02d / 30"%score],["车库","%d / 6"%p.garage.size()],["设置与操作","F11  全屏"],["退出游戏",""]]
		"arcade":
			rows = [["全新赛道","5 条"],["经典地区","5 条重绘路线"],["世界巡回","新增 5 条"],["中国巡回","新增 5 条"],["洲际挑战","新增 5 条"],["海岸试骑","1.20 km"],
				["选择赛车",Tour.BIKES[arcade_bike]],["比赛形式","‹  单人计时  ›" if p.solo else "‹  多车竞速  ›"],["难度","‹  "+MODES[p.difficulty]+"  ›"]]
			for g in Tour.GROUPS.size():
				var done := 0
				for track in Tour.GROUPS[g]:
					if p.best_time(Tour.record_slot(track,p.difficulty),false,p.solo)>0.:
						done += 1
				if done>0:
					rows[g][1] = "已完赛  %d / 5"%done
		"career","tracks":
			for i in 5:
				var k: int = Tour.GROUPS[group][i]
				var j := Tour.record_slot(k,league)
				var desc := "%.2f km"%(Tour.length_m(k,league)*.001)
				if career:
					if j>p.next_stage():
						desc = "未解锁"
					elif p.best[j]:
						desc = "最佳  第 %d 名"%p.best[j]
				elif p.best_time(j,false,p.solo)>0.:
					desc = Tour.time_text(p.best_time(j,false,p.solo))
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
				["动态模糊","开" if p.blur else "关"],["全屏","开" if p.fullscreen else "关"],["帧率上限","‹  120 FPS  ›" if p.high_refresh else "‹  60 FPS  ›"],["比赛小地图","开" if p.map_enabled else "关"],["跟车视角","远景" if p.wide_view else "标准"],
				["雨雪效果","开" if p.weather else "关"],["最佳走线","开" if p.show_line else "关"],
				["稳定镜头","开" if p.steady_view else "关"],["自动加速","开" if p.auto_gas else "关"],
				["返回暂停菜单" if race else "返回主菜单",""]]
		"pause": rows = [["继续比赛","Esc"],["重新开始",""],["设置与操作",""],["退出本场",""]]
		"result":
			if can_advance():
				rows.append(["下一场" if career else "下一站",Tour.TRACKS[next_track()]])
			rows.append(["再跑一次",""])
			rows.append(["返回选单",""])
			if can_compare():
				rows.append(["分段成绩",""])
			rows.append(["主菜单",""])
		"splits": rows = [["返回比赛结果",""]]

func can_compare() -> bool:
	return race.outcome=="finish" and not race.splits.is_empty()

func can_advance() -> bool:
	if race.outcome!="finish":
		return false
	if not career:
		return race.track>=Tour.WORLD
	return race.place<=3 and race.league*Tour.LEGS+race.track+1<Tour.STAGES

func next_track() -> int:
	if career:
		return (race.track+1)%Tour.LEGS
	return Tour.WORLD if race.track+1==Tour.TRACK_COUNT else race.track+1

func option_rect(i: int) -> Rect2:
	if page=="splits":
		return Rect2(size.x-552.,837.+(size.y-1080.)*.5,394.,81.)
	var compact := rows.size()>6 or (page=="result" and rows.size()>4)
	var step := 52 if rows.size()>10 else (62 if rows.size()>8 else (75 if compact else 93))
	var y := 536 if page=="result" else (298 if compact else 304)
	return Rect2(111.,y+step*i+(size.y-1080.)*.5,559.,step-10.)

# Match the actual width of the value, including its font fallback.
# The highlighted slab slides 20 px to the right on hover.
func adjust_at(i: int, x: float) -> int:
	var detail: String = rows[i][1]
	if not detail.begins_with("‹"):
		return 0
	var end := option_rect(i).end.x+(2. if choice==i else -18.)
	var span := regular.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
	if x<end-span-24.:
		return 0
	return -1 if x<end-span*.5 else 1

func _process(dt: float) -> void:
	if page=="race":
		_lead -= dt
		queue_redraw()
	elif remaining>0.:
		remaining -= dt
		if remaining<=0.:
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
	var caption := "RIDE  HD     /     2.1"
	var hint := ""
	var confirm := " A 键" if using_pad else "回车"
	var p := profile
	match page:
		"home":
			hint = ["选一辆赛车，在 %d 条路线中自由比赛。"%Tour.TRACKS.size(),"每场进前三，赢取奖金，解锁下一场。","买车、升级零件，或换上喜欢的涂装。","调整画质与音量，查看比赛按键。","生涯和设置会自动保存。"][choice]
		"arcade":
			caption = ("单人计时" if p.solo else "多车竞速")+"    /    "+Tour.LEVELS[0 if choice==Tour.SHORT_ROW else p.difficulty]
			hint = ["从港城出发，穿过山口、丘陵和海湾。","城市、山脉、半岛、山谷与太平洋海岸。","从东京湾岸到拉斯维加斯，挑战五条世界赛道。","从浦江夜色到敦煌沙海，挑战五条中国赛道。","穿过伦敦和迪拜，沿京都红叶林、冰岛火山和里约海湾竞速。","六车短赛，沿用 RideHD 1.0 的海岸路线。","六辆车都能试，街机模式不花生涯奖金。","单人计时没有对手、车流和巡警。再跑时可追赶自己的影子车手。","左右切换难度，海岸试骑固定为新秀。"][choice]
			if choice==Tour.SHORT_ROW:
				var sprint := p.best_time(Tour.STAGES,false,p.solo)
				if sprint>0.:
					hint = "海岸试骑最佳用时   "+Tour.time_text(sprint)
				elif p.solo:
					hint = "1.20 公里的海岸短赛，适合练习起步和过弯。"
		"career","tracks":
			caption = Tour.LEVELS[league]+"    /    "+GROUPS[group]
			hint = Tour.TIPS[route()]
			if not career and p.solo:
				caption += "    /    单人计时"
				if "来车" in hint or "慢车" in hint or "车辆" in hint:
					hint = "本场没有车流和巡警。先熟悉弯道，再挑战个人最佳。"
			if career and stage()>p.next_stage():
				hint = "先在上一场取得前三名，即可解锁。"
			if choice==5:
				hint = "用左右方向键或"+confirm+"切换赛区。"
			if career and p.next_stage()==Tour.STAGES:
				title = "全赛季通关"
		"shop","tune","bikes","paint":
			caption = "RIDE  HD     /     车队工坊"
			if page=="shop":
				hint = "按"+confirm+("购买并使用这辆车。" if not p.garage.has(choice) else "使用这辆车。")
				if choice>=6:
					hint = "改装当前生涯用车，或为车队换色。"
			elif page=="tune":
				hint = ["提高极速与加速能力。","提高转向响应，减轻弯道侧滑。","减轻撞车、摔车和遭受攻击时的损伤。"][choice]
			elif page=="paint": hint = "涂装免费，选中后按"+confirm+"保存。"
			else: hint = "街机用车和生涯车库各自独立。"
		"options":
			hint = "左右选择设置，修改后自动保存。"
			if choice==1 and p.quality!=2:
				hint = "均衡和流畅模式会根据帧率自动调整 3D 分辨率。"
			elif choice==4:
				hint = "高刷新率屏幕可选 120 FPS，实际帧率取决于设备。"
			elif choice==5:
				hint = "小地图提示急弯。红色三角是来车，橙点是慢车，蓝点是巡警。"
			elif choice==6:
				hint = "比赛中按 C 或手柄 LB 切换视角。"
			elif choice==7:
				hint = "东京和伦敦有雨，阿尔卑斯有雪。开关不影响轮胎抓地力。"
			elif choice==8:
				hint = "刷新个人最佳后，比赛中按 G 或按下右摇杆查看当时的走线。"
			elif choice==9:
				hint = "关闭镜头震动和过弯侧倾，加速时保持视野稳定。"
			elif choice==10:
				hint = "起步后自动给油。按住 S 或手柄 LT 刹车，松开后恢复加速。"
			_controls()
		"pause":
			caption = Tour.TRACKS[race.track]+"    /    "+Tour.time_text(race.elapsed)
			_controls()
		"splits":
			caption = Tour.LEVELS[race.league]+"    /    "+Tour.TRACKS[race.track]
			hint = "时间差按本场开始前的个人最佳计算。绿色表示更快，黄色表示更慢。" if previous_best>0. else "首次完赛。下次挑战时可以对比各段用时。"
			_split_table(mid)
		"result":
			title = "计时完成" if race.trial else "第 %d 名"%race.place
			if race.outcome!="finish":
				title = "被巡警拦下" if race.outcome=="caught" else "车辆损毁"
				accent = RED
			elif career and unlocked and p.next_stage()==Tour.STAGES:
				title = "全赛季通关"
			caption = Tour.LEVELS[race.league]+"    /    "+Tour.TRACKS[race.track]
			hint = "前三名可解锁下一场。" if career else "街机模式只记录最佳用时。"
			if race.trial:
				hint = "选「再跑一次」，挑战这条赛道的个人最佳。"
			elif not career and can_advance():
				hint = "选「下一站」沿用当前赛车和难度，继续挑战巡回赛道。"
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
		_text(rows[i][0],pos+Vector2(94.,0.),29 if rows.size()>10 else 32,fg,bold)
		var detail: String = "Start" if page=="pause" and using_pad and i==0 else rows[i][1]
		_text(detail,pos+Vector2(box.size.x-18.,-1.),25,fg if active else FAINT,regular,1.)
	if page in ["shop","bikes","tune","paint"]:
		_specs()
	if page in ["tracks","career"] and choice<5:
		_slab(size.x-484.,138.,413.,163.,12.,Color("081221ce"))
		_text("路线预览",Vector2(size.x-449.,176.),23,FAINT,bold)
		_text("%.2f km"%(Tour.length_m(route(),league)*.001),Vector2(size.x-95.,176.),24,ACCENT,numbers,1.)
		navigation.preview(self,route(),league)
		var t := p.best_time(stage(),career,p.solo)
		_text("最佳用时  "+Tour.time_text(t),Vector2(size.x-81.,size.y-122.),32,WHITE,bold,1.,4)
	if remaining>0.:
		hint = notice
	if p.save_error:
		hint = "存档写入失败，请检查磁盘空间和目录权限。"
	_text(hint,Vector2(110.,size.y-117.),27,ACCENT if remaining>0. or p.save_error else WHITE,bold,0.,3)
	draw_line(Vector2(105.,size.y-88.),Vector2(size.x-94.,size.y-88.),Color("e7f3fd66"),2.)
	var footer := "方向键   选择       A   确认" if using_pad else "↑ ↓   选择       回车   确认"
	if page=="career": footer += "       ← →   切换赛区"
	if page!="home": footer += "       B   返回" if using_pad else "       Esc   返回"
	_text(footer,Vector2(110.,size.y-42.),24,FAINT,bold,0.,2)
	_text("RIDE  HD     /     2.1",Vector2(size.x-95.,size.y-41.),25,WHITE,numbers,1.)

func _controls() -> void:
	var x := size.x-733.
	var y := size.y*.5-298.
	_slab(x,y,612.,592.,48.,Color("0b1423e9"))
	_text("比赛操作",Vector2(x+93.,y+79.),39,ACCENT,bold)
	var keys := [["加速  /  刹车","W  /  S"],["向左  /  向右","A  /  D"],["氮气加速","Shift + W"],["出拳  /  反手","J  /  空格"],["踢腿","回车"],["暂停  /  返回","Esc"],["切换视角","C"],["最佳走线","G"],["全屏  /  显示帧率","F11  /  F3"]]
	if using_pad:
		keys = [["加速  /  刹车","RT  /  LT"],["左右转向","左摇杆"],["氮气加速","RB + RT"],["出拳  /  反手","X  /  Y"],["踢腿","A"],["切换视角","LB"],["最佳走线","按下右摇杆"],["暂停  /  继续","Start"],["返回","B"]]
	for i in keys.size():
		var pos := Vector2(x+92.-i*5.,y+137.+51.*i)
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
		values[2] = Tour.time_text(profile.best_time(Tour.record_slot(r.track,r.league),false,r.trial!=null))
	if r.trial:
		labels[1] = "此前最佳"
		values[1] = Tour.time_text(previous_best)
	if record:
		_text("刷新纪录",Vector2(686.,mid+336.),26,MINT,bold,0.,3)
	for i in 3:
		_text(labels[i],Vector2(130.,mid+337.+i*62.),29,FAINT,bold)
		_text(values[i],Vector2(650.,mid+337.+i*62.),34,ACCENT if i==2 else WHITE,bold,1.,3)

func _split_table(mid: float) -> void:
	var columns := [245.,463.,683.,884.,1106.]
	var labels := ["里程","本段用时","累计用时","均速","累计时间差"]
	var last := race.splits.size()
	var y := mid+309.
	_slab(101.,y-39.,1041.,59.+43.*(last+1),0.,Color("081323e8"))
	for k in columns.size():
		_text(labels[k],Vector2(columns[k],y),25,FAINT,bold,1.)
	var previous := 0.
	for i in last+1:
		var finish := i==last
		var metres := race.length_m if finish else int((i+1)*Race.SPLIT_DISTANCE)
		var stamp := race.elapsed if finish else float(race.splits[i])
		var duration := stamp-previous
		var kmh := (metres-i*Race.SPLIT_DISTANCE)*3.6/maxf(.001,duration)
		var best := previous_best if finish else (float(race.best_splits[i]) if i<race.best_splits.size() else 0.)
		var gap := roundi((stamp-best)*100.)
		var gap_text := "—" if best<=0. else ("%+.2f 秒"%(gap*.01) if gap!=0 else "持平")
		var color := WHITE if best<=0. or gap==0 else (MINT if gap<0 else ACCENT)
		y += 43.
		var fields := ["终点" if finish else "%.2f km"%(metres*.001),Tour.time_text(duration),Tour.time_text(stamp),"%d km/h"%roundi(kmh),gap_text]
		if finish or i%2==0:
			draw_rect(Rect2(101.,y-33.,1041.,43.),Color("fbbe1c29" if finish else "8bafdc13"))
		for k in fields.size():
			var tint := color if k==4 else (ACCENT if finish and k==0 else WHITE)
			_text(fields[k],Vector2(columns[k],y),25,tint,bold,1.)
		previous = stamp

func _bend_cue(turn: Vector2i) -> void:
	var center := Vector2(size.x-193.,468.)
	_slab(center.x-108.,center.y-29.,207.,58.,10.,Color("091423e6"))
	var sign_x := turn.x
	var at := center+Vector2(-66.,0.)
	for i in 2:
		draw_polyline(PackedVector2Array([at+Vector2(-6*sign_x,-14),at+Vector2(6*sign_x,0),at+Vector2(-6*sign_x,14)]),ACCENT,6.,true)
		at.x += 15.
	var label := "%d m"%turn.y if turn.y>0 else ("右急弯" if sign_x>0 else "左急弯")
	_text(label,center+Vector2(31.,10.),29,WHITE,bold,.5)

func _combat(mid: float, y: float) -> void:
	var opponent := race.grid[race.target]
	var tag: String = "巡警" if race.target==race.count else Tour.RIDERS[race.target]
	_slab(mid-178.,y-88.,350.,48.,8.,Color("091423e0"))
	_bar(Vector2(mid-144.,y-54.),tag,opponent.hp*.01,RED)
	var side := 1. if opponent.x>race.hero.x else -1.
	var point := Vector2(mid+side*192.,y-64.)
	draw_colored_polygon(PackedVector2Array([point+Vector2(17.*side,0.),point+Vector2(-side*2.,-13.),point+Vector2(-side*2.,13.)]),ACCENT)
	var buttons := ["X   出拳","Y   反手","A   踢腿"] if using_pad else ["J   出拳","空格   反手","回车   踢腿"]
	for kind in 3:
		var center := mid+164.*(kind-1)
		var ready := race.can_target(kind)
		var queued := race.queued_strike==kind
		_slab(center-80.,y-30.,153.,45.,8.,ACCENT if queued else Color("091423de"))
		var color := INK if queued else (WHITE if ready else Color("8795a9"))
		_text(buttons[kind],Vector2(center,y),24,color,bold,.5)
		if ready and not queued:
			_slab(center-82.,y+12.,153.,3.,1.,ACCENT)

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
	if r.trial:
		_text("单人计时",Vector2(87.,111.),53,WHITE,bold,0.,4)
		if r.trial.best>0.:
			_text("最佳   "+Tour.time_text(r.trial.best),Vector2(87.,53.),26,MINT,bold,0.,3)
	else:
		_text("%02d"%r.place,Vector2(87.,119.),90,WHITE,numbers,0.,5)
		_text("/ %02d"%r.count,Vector2(194.,116.),39,FAINT,numbers,0.,4)
	_text(Tour.TRACKS[r.track],Vector2(74.,161.),26,WHITE,bold,0.,3)
	if show_fps:
		_text("%d FPS    /    3D  %d%%"%[Engine.get_frames_per_second(),roundi(get_window().scaling_3d_scale*100.)],Vector2(75.,202.),26,MINT,numbers,0.,3)
	if r.elapsed>0. and r.elapsed<r.split_until and r.outcome=="":
		var pos := Vector2(74.,253. if show_fps else 216.)
		var difference := roundi(absf(r.split_gap)*100.)
		var text := "与最佳持平" if difference==0 else ("比最佳快" if r.split_gap<0. else "比最佳慢")+"  %.2f 秒"%(difference*.01)
		var color := MINT if r.split_gap<=0. else ACCENT
		_slab(61.,pos.y-35.,320.,49.,9.,Color("0b1424dc"))
		_text(text,pos,26,color,bold)
	if _lead>0. and _gain>0:
		_text("↑ %d"%_gain,Vector2(295.,95.+_lead*25.),32,MINT,bold,0.,3)
	_text(Tour.time_text(r.elapsed) if r.elapsed>0. else "00:00.00",Vector2(size.x-60.,102.),54,WHITE,numbers,1.,4)
	_text("剩余  %.2f km"%((r.length_m-a.z)/1000.),Vector2(size.x-62.,148.),26,WHITE,bold,1.,3)
	_slab(mid-255.,62.,510.,9.,3.,Color("061123ad"))
	_slab(mid-255.,62.,510.*a.z/r.length_m,9.,3.,ACCENT)
	for i in range(1,r.count):
		draw_circle(Vector2(mid-255.+510.*minf(1.,r.grid[i].z/r.length_m),66.),6.,WHITE)
	if r.trial and r.trial.available() and r.trial.enabled:
		draw_circle(Vector2(mid-255.+510.*r.trial.position.y/r.length_m,66.),8.,MINT)
		if r.elapsed>.78 and r.outcome=="":
			var gap := roundi(a.z-r.trial.position.y)
			var gap_text := "与影子车手并排" if gap==0 else ("领先影子车手" if gap>0 else "落后影子车手")+"  %d 米"%absi(gap)
			_text(gap_text,Vector2(mid,120.),28,MINT if gap>=0 else ACCENT,bold,.5,3)
	draw_circle(Vector2(mid-255.+510.*a.z/r.length_m,66.),10.,ACCENT)
	if profile.map_enabled:
		navigation.draw(self,_ride.road,r)
		if navigation.turn.x!=0:
			_bend_cue(navigation.turn)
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
		var controls := "按住 RT 加速     ·     左摇杆转向     ·     RB 使用氮气" if using_pad else "按住 W 加速     ·     A / D 转向     ·     Shift 使用氮气"
		if profile.auto_gas:
			controls = "自动加速     ·     LT 刹车     ·     RB 使用氮气" if using_pad else "自动加速     ·     S 刹车     ·     Shift 使用氮气"
		_text(controls,Vector2(mid,y-16.),29,WHITE,bold,.5,4)
	elif r.notice>0.:
		_text(r.banner,Vector2(mid,size.y*.26),43,ACCENT,bold,.5,5)
	elif absf(a.x)>r.width:
		_text("驶回路面",Vector2(mid,size.y*.26),34,ACCENT,bold,.5,4)
	if r.trial and r.trial.available() and r.elapsed>=.78 and r.outcome=="":
		var key := "X" if using_pad else "J"
		_text(key+("  隐藏影子车手" if r.trial.enabled else "  显示影子车手"),Vector2(mid,y-16.),25,FAINT,bold,.5,3)
	if r.target>=0 and r.elapsed>=.78 and r.outcome=="":
		_combat(mid,y)
