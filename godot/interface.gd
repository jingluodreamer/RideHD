extends Control
## UI coordinates are in logical pixels, independent of the 3D scale.
const ACCENT := Color("ffc427")
const WHITE := Color("f6f6f3")
const INK := Color("101319")
const FAINT := Color("cbd1d6")
const TRACKS := ["城市","内华达山脉","半岛","纳帕谷","太平洋公路"]
const DISTANCES := [[53,84,115,135,163],[53,79,98,129,171],[53,80,110,150,168],[50,76,106,128,185],[55,81,110,126,161]]
const MenuData := preload("res://menu_data.gd")
var page := MenuData.new()
var high_res_menu := false
var home := false
var problem := ""
const Sprint := preload("res://sprint.gd")
var sprint: Sprint
const WEAPONS := ["拳击","短棍","铁链","踢腿"]
const Ride := preload("res://ride.gd")
const Core := preload("res://core.gd")
var font_names := PackedStringArray(["PingFang SC","Microsoft YaHei UI","Microsoft YaHei","Hiragino Sans GB","Heiti SC","Noto Sans CJK SC","SimHei"])
var regular := SystemFont.new()
var bold := SystemFont.new()
var numbers := SystemFont.new()
var screen := -10
var choice := -1
var error := ""
var picture: ImageTexture
var _film := TextureRect.new()
var _fade := 0.
var _cursor := -1
var _last_count := 0
var _go := 0.
var _course := 0
var _level := 0
var _source := PackedInt32Array()
var _ride: Ride
var _core: Core
var _gradient := GradientTexture2D.new()
var _shade := GradientTexture2D.new()
var _lower := GradientTexture2D.new()
var _notice := 0.
var _place := 0
var _change := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_film)
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_film.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_film.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://film.gdshader")
	_film.material = shader
	_film.hide()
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

func bind(core: Core, ride: Ride) -> void:
	_ride = ride
	_core = core

func movie(buf: PackedByteArray) -> void:
	screen = -2
	high_res_menu = false
	_ride.hide()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	var frame := Image.create_from_data(buf.decode_u32(4),buf.decode_u32(8),false,Image.FORMAT_RGBA8,buf.slice(12))
	if not _film.texture or _film.texture.get_size()!=Vector2(frame.get_size()):
		_film.texture = ImageTexture.create_from_image(frame)
	else:
		_film.texture.update(frame)
	_film.show()
	queue_redraw()

func show_menu(buf: PackedByteArray) -> void:
	_film.hide()
	var info := buf.slice(0,Core.MENU_HEADER).to_int32_array()
	if OS.has_feature("windows"):
		_film.material.set_shader_parameter("enhance", not (info[10] & 16))
	var next := info[3] if not info[5] else -3
	var end := Core.MENU_HEADER+info[1]*info[2]*4
	_level = clampi(info[6],0,4)
	var previous_bike := page.bike
	var previous_rider := page.character
	high_res_menu = page.decode(buf.slice(end),next,info[9])
	var next_choice := page.index
	if screen != next:
		_fade = 1.
		_cursor = -1
	if high_res_menu:
		var changed := previous_bike!=page.bike or previous_rider!=page.character
		if screen != next or choice != next_choice or changed or not _ride.visible:
			_ride.showroom(next,next_choice,page.bike,page.character)
		_ride.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif next in [0,1,2,3,4,5,8]:
		_ride.hide()
	else:
		_ride.hide()
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if next == -2 else Input.MOUSE_MODE_VISIBLE
		var im := Image.create_from_data(info[1],info[2],false,Image.FORMAT_RGBA8,buf.slice(Core.MENU_HEADER,end))
		if picture and picture.get_size() == Vector2(im.get_size()):
			picture.update(im)
		else:
			picture = ImageTexture.create_from_image(im)
	choice = next_choice
	screen = next
	queue_redraw()

func show_race(ride: Ride) -> void:
	_film.hide()
	if screen != -1:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		ride.show()
		_fade = .8
		_last_count = 0
		_place = 0
		_notice = 0.
		_go = 0.
	screen = -1
	high_res_menu = false
	_source = ride.data
	_course = ride.course
	if _last_count and not _source[4]:
		_go = .84
	_last_count = _source[4]

func _process(dt: float) -> void:
	if screen == -1 or high_res_menu or _fade > 0.:
		_fade = maxf(0.,_fade-dt*3.9)
		_go = maxf(0.,_go-dt)
		_notice = maxf(0.,_notice-dt)
		queue_redraw()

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

func _logo(base: Vector2) -> void:
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT,Vector2(-.16,1.),base))
	_text("暴力摩托",Vector2(0,0),136,Color("121821"),bold,0.,18,Color("121821"))
	_text("暴力摩托",Vector2(0,0),136,WHITE,bold,0.,6,WHITE)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for i in 3:
		_slab(base.x+7.+17.*i,base.y-175.,10.,24.,7.,ACCENT)
	_text("经典版",base+Vector2(76,-152),27,WHITE,bold)
	_text("HD",base+Vector2(173,-152),34,ACCENT,numbers)

func _option_rect(i: int) -> Rect2:
	var count := page.items.size()
	var spacing := 96. if count<=4 else minf(88.,655./count)
	var width := 466. if screen==9 else 571.
	var y := size.y*.5 + (10. if count<6 else 62.) - count*spacing*.5
	if screen==9:
		y = size.y*.5-80.
	elif screen==16:
		y = size.y*.5-294.
	return Rect2(size.x*.067,y+spacing*i,width,spacing-clampf(spacing*.12,3.,11.))

func _footer() -> void:
	var x := size.x*.067
	var y := size.y-62.
	draw_line(Vector2(x,y-52.),Vector2(size.x-x,y-52.),Color(1,1,1,.26),2.)
	var action := "回车继续" if screen>=28 else "WASD 或方向键选择       回车确认"
	_text(action,Vector2(x,y),25,WHITE,bold)
	if screen<28:
		var escape := "Esc  休息室" if screen in [9,10] else "Esc  返回"
		if screen==15:
			escape = "Esc  退出游戏"
		if home:
			escape = "F2  选择原版目录"
		_text(escape,Vector2(x+474.,y),25,WHITE,regular)
	var quit_key := "Alt+F4" if OS.has_feature("windows") else "⌘ Q"
	_text("F11  全屏       "+quit_key+"  退出",Vector2(size.x-x,y),25,WHITE,regular,1.)

func _draw_detail() -> void:
	var hint := page.message
	if screen==9 or screen in [10,27]:
		return
	var x := size.x*.435
	var y := size.y-173.
	if screen==14:
		var lines := hint.split("\n",false)
		if lines.size()>=5:
			var facts := "%s    %s    %s    %s"%[lines[0],lines[1],lines[2],lines[3]]
			_text(facts,Vector2(x,y-57.),24,ACCENT,bold)
			hint = lines[4]
	elif screen==24:
		_text("$%d"%page.price,Vector2(x,y-65.),46,ACCENT,numbers)
		_text(page.status,Vector2(x+194.,y-68.),26,WHITE,bold)
	elif screen in [21,22,23] and page.items[page.index].price:
		_text(page.status.replace("     ","    "),Vector2(x,y-65.),25,ACCENT,bold)
	if not hint.is_empty():
		draw_multiline_string(regular,Vector2(x,y-14.),hint,HORIZONTAL_ALIGNMENT_LEFT,size.x*.49,26,2,WHITE)

func _draw_selection() -> void:
	draw_texture_rect(_gradient,Rect2(Vector2.ZERO,size),false)
	draw_texture_rect(_lower,Rect2(0.,size.y-368.,size.x,368.),false)
	var x := size.x*.067
	var base := Vector2(x,size.y*.5)
	var track := screen in [10,27]
	if screen == 9:
		_logo(base+Vector2(0,-175.))
	else:
		var top := _option_rect(0).position.y
		var name: String = MenuData.TITLES[screen]
		var group := "生涯模式" if page.mode==2 else "街机模式"
		if screen==16:
			group = "经典版    HD"
		_text(group,Vector2(x+4.,top-153.),28,ACCENT,bold)
		_text(name,Vector2(x,top-49.),77,WHITE,bold)
		if page.mode==2 and screen!=14:
			var summary := "%s      等级 %d       $%d"%[page.player,_level+1,page.money]
			var width := bold.get_string_size(summary,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x
			_slab(size.x-x-width-28.,40.,width+57.,66.,10.,Color("101722bd"))
			_text(summary,Vector2(size.x-x,84.),28,WHITE,bold,1.)
	for i in page.items.size():
		var item := page.items[i]
		var box := _option_rect(i)
		var selected := choice == i
		var label: String = item.label
		var fg := INK if selected else (WHITE if item.enabled else Color("80858b"))
		var a := box.position
		var font_size := 38 if screen==9 else clampi(int(box.size.y*.54),24,35)
		if selected:
			_slab(a.x-6.,a.y,box.size.x,box.size.y,14.,ACCENT)
			_slab(a.x-22.,a.y,7.,box.size.y,14.,ACCENT)
		var point := a+Vector2(32.,box.size.y*.5+font_size*.35)
		_text("%02d"%(i+1),point,mini(31,font_size),fg if selected or not item.enabled else ACCENT,numbers)
		_text(label,point+Vector2(66.,1.),font_size,fg,bold)
		if track and i < 5:
			if item.get("qualified",false):
				_text("已达标",point+Vector2(box.size.x-211.,-2.),24,fg if selected else ACCENT,bold,1.)
			var distance := "%.1f mi"%(DISTANCES[i][_level]*.1) if page.imperial else "≈ %.1f km"%(DISTANCES[i][_level]*.160934)
			_text(distance,point+Vector2(box.size.x-65.,-2.),28,fg if selected else FAINT,numbers,1.)
		elif screen in [21,22,23] and item.price:
			_text("$%d"%item.price,point+Vector2(box.size.x-65.,0.),31,fg if selected else FAINT,numbers,1.)
		elif selected:
			var pivot := point+Vector2(box.size.x-72.,-font_size*.35)
			draw_polyline(PackedVector2Array([pivot+Vector2(-8,-12),pivot+Vector2(4,0),pivot+Vector2(-8,12)]),INK,4.,true)
	if home:
		var help := ["1.2 公里  /  6 名车手     WASD 或方向键驾驶，J 出拳，回车踢腿。",
			"选择自己的 PC 版 Road Rash 文件夹，进入街机或生涯模式。","返回桌面。"]
		_text(problem if problem and choice==1 else help[choice],Vector2(x,size.y-163.),27,WHITE,bold)
	else:
		_draw_detail()
	_footer()

func _draw_standings(x: float, y: float) -> void:
	var career := page.mode==2
	var width := minf(size.x*.44,930.)
	var clock := width-158. if career else width
	_slab(x-23.,y-42.,width+36.,64.+72.*page.items.size(),10.,Color("08101c72"))
	_text("名次",Vector2(x+27.,y),25,FAINT,bold,.5)
	_text("车手",Vector2(x+94.,y),25,FAINT,bold)
	_text("用时",Vector2(x+clock,y),25,FAINT,bold,1.)
	if career:
		_text("奖金",Vector2(x+width,y),25,FAINT,bold,1.)
	draw_line(Vector2(x,y+18.),Vector2(x+width,y+18.),Color(1,1,1,.36),2.)
	for i in page.items.size():
		var item := page.items[i]
		var row: Dictionary = item.standing
		var base := y+70.+i*72.
		var fg := ACCENT if item.enabled else WHITE
		if item.enabled:
			_slab(x-23.,base-45.,width+36.,64.,10.,Color("101722bb"))
			_slab(x-23.,base-45.,6.,64.,10.,ACCENT)
		if row.is_empty():
			_text(item.label,Vector2(x,base),32,fg,bold)
			continue
		_text(row.rank,Vector2(x+27.,base),37,fg,numbers,.5)
		var name_width := bold.get_string_size(row.name,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
		var time_width := bold.get_string_size(row.time,HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
		var name_size := mini(32,floori(32.*(clock-126.-time_width)/maxf(name_width,1.)))
		_text(row.name,Vector2(x+94.,base+(name_size-32)*.35),name_size,fg,bold)
		_text(row.time,Vector2(x+clock,base),32,fg,bold,1.)
		if career:
			_text(row.prize,Vector2(x+width,base),35,fg,numbers,1.)

func _draw_results() -> void:
	draw_texture_rect(_gradient,Rect2(Vector2.ZERO,size),false)
	draw_texture_rect(_lower,Rect2(0.,size.y-280.,size.x,280.),false)
	var x := size.x*.067
	var y := size.y*.5-131.
	_text(TRACKS[clampi(_course,0,4)],Vector2(x,y-119.),32,ACCENT,bold)
	var title: String = "第%d名"%(page.place+1) if screen==30 and page.place>0 else MenuData.TITLES[screen]
	_text(title,Vector2(x,y),88,WHITE,bold)
	if screen==34:
		_draw_standings(x,y+69.)
	elif not page.message.is_empty():
		draw_multiline_string(regular,Vector2(x,y+99.),page.message,HORIZONTAL_ALIGNMENT_LEFT,size.x*.39,32,6,WHITE)
	if page.mode == 2 and screen in [33,34]:
		_text("余额  $%d"%page.money,Vector2(x,size.y-174.),34,ACCENT,bold)
	_footer()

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

func _draw_race() -> void:
	var racer := _ride.player
	if not racer or not _ride._bike_packets.has(racer.slot):
		return
	if _source[6]==Ride.BUSTED and not _source[5]:
		_draw_arrest()
		return
	var b: PackedInt32Array = _ride._bike_packets[racer.slot]
	var place := clampi(_source[17] if _source[17] else b[29],1,maxi(1,_source[8]-1))
	var racers := maxi(1,_source[8]-1)
	if _place != place:
		if _place:
			_notice = 1.05
			_change = _place-place
		_place = place
	var center := size*.5
	if _source[9] != 2:
		draw_texture_rect(_shade,Rect2(0.,0.,size.x,209.),false)
		draw_texture_rect(_lower,Rect2(0.,size.y-274.,size.x,274.),false)
		var margin := 57.
		var x := size.x-margin
		var y := size.y-margin
		_slab(margin,51.,8.,68.,11.,ACCENT)
		_text("%02d"%place,Vector2(margin+29,119),90,WHITE,numbers,0.,5)
		var place_width := 145. if place>=100 else 101.
		_text("/ %02d"%racers,Vector2(margin+29+place_width,116),40,FAINT,numbers,0.,4)
		_text("海岸试骑" if sprint else TRACKS[_course],Vector2(margin+21,158),24,WHITE,bold,0.,3)
		if _notice>0. and _change>0:
			_text("↑ %d"%_change,Vector2(margin+place_width+(150. if racers>=100 else 121.),104.-12.*(1.-_notice)),29,Color(1.,.82,.2,minf(1.,_notice*2.)),bold,0.,3)
		if _source[9] == 0:
			_bar(Vector2(x-298.,72.),"车手",float(b[30])/maxi(1,b[31]),ACCENT)
			_bar(Vector2(x-298.,112.),"车况",float(b[18])/maxi(1,b[19]),WHITE)
			_text(WEAPONS[clampi(b[25],0,3)],Vector2(x,156.),25,WHITE,bold,1.,3)
			if not _ride.rival_name.is_empty() and not _last_count and not _ride.message:
				var rival := Vector2(center.x,68.)
				_text(_ride.rival_name,rival,27,WHITE,bold,.5,3)
				_slab(rival.x-109.,rival.y+18.,218.,7.,3.,Color("080f1ac4"))
				_slab(rival.x-109.,rival.y+18.,maxf(2.,218.*_ride.rival_health),7.,3.,Color("ff7653"))
		var velocity := maxi(0,roundi(racer.speed*(2.236936 if _ride.imperial else 3.6)))
		var dial := Vector2(x-116.,y-78.)
		draw_circle(dial,138.,Color(0.027,0.048,0.081,.48),true,-1.,true)
		var begin := PI*.91
		var end := PI*2.07
		var ratio := clampf(b[16]/65535.,0.,1.)
		for i in 42:
			var ray := Vector2.from_angle(lerpf(begin,end,i/41.))
			var on := float(i)/42.<ratio
			var color := (ACCENT if i<34 else Color("ff5126")) if on else Color(1,1,1,.33)
			draw_line(dial+ray*112.,dial+ray*(130. if i%5==0 else 124.),color,5.,true)
		_text("%d"%velocity,dial+Vector2(-2.,19.),99,WHITE,numbers,.5)
		_text("mph" if _ride.imperial else "km/h",dial+Vector2(0.,57.),28,FAINT,numbers,.5)
		_text("%d"%(b[15]+1),dial+Vector2(96.,71.),40,ACCENT,numbers,.5)
		var done := maxf(0.,(racer.rider_z-12800.)*.0190625)
		var remain := maxf(0.,b[37]*.0190625)
		var progress := done/maxf(done+remain,1.)
		_text("距终点",Vector2(margin,y-47.),25,WHITE,bold,0.,3)
		var distance := "%.2f mi"%(remain/1609.344) if _ride.imperial else "%.2f km"%(remain/1000.)
		_text(distance,Vector2(margin+342.,y-45.),34,WHITE,numbers,1.,3)
		_slab(margin,y-14.,342.,7.,2.,Color(1.,1.,1.,.4))
		_slab(margin,y-14.,maxf(4.,342.*progress),7.,2.,ACCENT)
		if _source[11] > 0:
			_text("氮气",Vector2(margin,y-105.),24,ACCENT,bold,0.,3)
			_text(str(_source[23]),Vector2(margin+88.,y-104.),28,ACCENT,numbers,0.,3)
	if sprint and sprint.done:
		draw_rect(Rect2(Vector2.ZERO,size),Color("060a13b9"))
		_text("第 %d 名"%sprint.place,center-Vector2(0.,52.),90,WHITE,bold,.5)
		_text("海岸试骑   /   1.2 km   /   %.2f 秒"%sprint.time,center+Vector2(0.,25.),35,ACCENT,bold,.5)
		_text("回车  再跑一场     Esc  返回主菜单",center+Vector2(0.,125.),29,WHITE,regular,.5)
	elif _source[5]:
		draw_rect(Rect2(Vector2.ZERO,size),Color("060a13b9"))
		_text("比赛暂停",center-Vector2(0.,34.),82,WHITE,bold,.5)
		_text("Esc  继续比赛       退格键  退出本场",center+Vector2(0.,58.),32,ACCENT,bold,.5)
		# AcknowledgeRaceResult charges a tenth of the bike's price for an
		# abandoned career race. Use the bulletin's last native quote.
		if _source[6]==1 and page.mode==2 and page.bike==_source[18] and page.price>0:
			var repair := int(page.price/10.)
			var fee := "退赛维修费  $%d       当前余额  $%d"%[repair,page.money]
			_text(fee,center+Vector2(0.,131.),29,WHITE,bold,.5)
			if page.money<repair:
				_text("余额不足，退赛将重置当前角色的生涯",center+Vector2(0.,186.),31,Color("ffb696"),bold,.5)
	elif not _ride.message.is_empty():
		var lines := _ride.message.count("\n")
		var height := 42 if lines else 55
		var pos := Vector2(size.x*.08,size.y*.27-lines*26.)
		draw_multiline_string_outline(bold,pos,_ride.message,HORIZONTAL_ALIGNMENT_CENTER,size.x*.84,height,-1,6,INK)
		draw_multiline_string(bold,pos,_ride.message,HORIZONTAL_ALIGNMENT_CENTER,size.x*.84,height,-1,WHITE)
	elif _last_count or _go>0.:
		var text := str(ceili(_last_count/60.)) if _last_count else "出发"
		var anchor := Vector2(center.x,size.y*(.294-.099*_ride.grid_view))
		_text(text,anchor,153 if _last_count else 92,WHITE if _last_count else ACCENT,numbers if _last_count else bold,.5,12,Color("13191ed8"))
	elif racer.mode == 3 and _source[6]==1:
		_slab(center.x-324.,size.y-139.,636.,62.,12.,Color("080f19cb"))
		_text("WASD 或方向键移动　松开自动跑回",Vector2(center.x,size.y-96.),34,WHITE,bold,.5)

func picture_rect() -> Rect2:
	var factor := minf(size.x/640.,size.y/480.)
	var extent := Vector2(640.,480.)*factor
	return Rect2((size-extent)*.5,extent)

func _draw() -> void:
	if error:
		draw_rect(Rect2(Vector2.ZERO,size),INK)
		draw_multiline_string(regular,Vector2(100,230),error,HORIZONTAL_ALIGNMENT_LEFT,size.x-200,36,-1,WHITE)
	elif screen == -1:
		_draw_race()
	elif high_res_menu:
		if screen>=28:
			_draw_results()
		else:
			_draw_selection()
	elif screen in [0,1,2,3,4,5,8,-10]:
		draw_rect(Rect2(Vector2.ZERO,size),INK)
		_logo(size*.5+Vector2(-278.,52.))
		if screen == -10:
			_text("正在载入比赛…",size*.5+Vector2(0.,151.),29,FAINT,regular,.5)
	elif screen == -2:
		draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
	elif picture:
		draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
		draw_texture_rect(picture,picture_rect(),false)
	if _fade>0.:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.,0.,0.,_fade*.51))

func pointer(event: InputEventMouse) -> void:
	if screen == -1 or screen == -2:
		return
	var pos := event.position
	var point := Vector2.ZERO
	if high_res_menu and screen>=28:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			_core.send(1,40,int(event.pressed))
		return
	if high_res_menu:
		var n := -1
		for i in page.items.size():
			if _option_rect(i).has_point(pos):
				n = i
		if n == -1:
			_cursor = -1
			return
		if n == _cursor and event is InputEventMouseMotion:
			return
		_cursor = n
		if not page.items[n].enabled:
			return
		point = page.items[n].point
	else:
		var box := picture_rect()
		if not box.has_point(pos):
			return
		point = (pos-box.position)*Vector2(640,480)/box.size
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_core.send(3,int(point.x),int(point.y),int(event.pressed))
	else:
		_core.send(2,int(point.x),int(point.y))
