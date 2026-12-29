extends RefCounted
## Both maps follow the same signed bends and section length as the road mesh.
const Tour := preload("tour.gd")
const Road := preload("course/road.gd")
const Race := preload("race.gd")
const GOLD := Color("ffc427")
const DARK := Color("07111de3")
const RED := Color("ff6c5e")
const MINT := Color("51edc2")
const LOOK := 175.
const SCALE := 1.12
var turn := Vector2i.ZERO
var _overview: Dictionary[int,PackedVector2Array] = {}
var _ahead := PackedVector2Array()
var _origin := Vector2.ZERO
var _right := Vector2.RIGHT
var _up := Vector2.UP
var _offset := Vector2.ZERO
var _road: Road

func _trace(track: int, league: int) -> PackedVector2Array:
	var distance := Tour.length_m(track,league)
	var pos := Vector2.ZERO
	var yaw := 0.
	var points := PackedVector2Array([pos])
	var box := Rect2()
	# Use the same midpoint headings, with the starting direction to the right.
	for i in ceili(distance/Road.STEP):
		var m := i*Road.STEP
		var turn := Tour.bend(track,m)*Road.TURN
		pos += Vector2.from_angle(yaw+turn*.5)*minf(Road.STEP,distance-m)
		yaw += turn
		if i%4==3 or m+Road.STEP>=distance:
			box = box.expand(pos)
			points.append(pos)
	var scale := minf(359./maxf(box.size.x,1.),87./maxf(box.size.y,1.))
	for i in points.size():
		points[i] = (points[i]-box.get_center())*scale
	return points

func preview(ui: Control, track: int, league: int) -> void:
	var slot := Tour.record_slot(track,league)
	if not _overview.has(slot):
		_overview[slot] = _trace(track,league)
	var line := _overview[slot]
	ui.draw_set_transform(Vector2(ui.size.x-272.,241.))
	ui.draw_polyline(line,DARK,11.,true)
	ui.draw_polyline(line,Color("e8eef4"),5.,true)
	ui.draw_circle(line[0],9.,DARK,true,-1.,true)
	ui.draw_circle(line[0],6.,MINT,true,-1.,true)
	ui.draw_rect(Rect2(line[-1]-Vector2.ONE*8.,Vector2(16,16)),DARK)
	ui.draw_rect(Rect2(line[-1]-Vector2.ONE*6.,Vector2(12,12)),GOLD)
	ui.draw_set_transform_matrix(Transform2D.IDENTITY)

func _point(z: float, lane: float = 0.) -> Vector2:
	var section := clampf((z-_road.first)/256.,0.,_road.center.size()-1.0001)
	var i := int(section)
	var k := section-i
	var p := _road.center[i].lerp(_road.center[i+1],k)
	var q := Vector2(p.x,p.z)-_origin
	if lane!=0.:
		var angle := lerpf(_road.angle[i],_road.angle[i+1],k)
		q += Vector2.from_angle(angle)*lane*1.78
	return _offset+Vector2(q.dot(_right),-q.dot(_up))*SCALE

func _dot(ui: Control, z: float, x: float, color: Color, radius: float) -> void:
	var p := _point(Road.TRACK_START+z*256./Road.STEP,x)
	ui.draw_circle(p,radius+1.65,DARK,true,-1.,true)
	ui.draw_circle(p,radius,color,true,-1.,true)

# Sample the emitted tiles rather than a second approximation of the road.
# Three consecutive sections suppress one-off peaks on gentle bends.
static func next_turn(road: Road, z: float, speed: float, finish: float) -> Vector2i:
	if speed<20.:
		return Vector2i.ZERO
	var base := (road.first-Road.TRACK_START)>>8
	var first := maxi(0,floori(z/Road.STEP)-base)
	var last := mini(road.tiles.size(),floori(minf(finish,z+minf(LOOK,2.2*speed))/Road.STEP)-base)
	for i in range(first,last-2):
		var curve := road.tiles[i][1]
		if absi(curve)<9:
			continue
		var side := signi(curve)
		if road.tiles[i+1][1]*side>=8 and road.tiles[i+2][1]*side>=8:
			var distance := (base+i)*Road.STEP-z
			return Vector2i(side,maxi(0,roundi(distance*.1))*10)
	return Vector2i.ZERO

func draw(ui: Control, road: Road, r: Race) -> void:
	turn = Vector2i.ZERO
	if r.elapsed<=.78 or r.outcome!="" or r.length_m-r.hero.z<12.:
		return
	_road = road
	var z := lerpf(r.hero.previous.y,r.hero.z,r.blend())
	var stop := minf(z+LOOK,r.length_m)
	turn = next_turn(road,z,r.hero.v,r.length_m)
	var first := Road.TRACK_START+z*256./Road.STEP
	var here := road.at(first)
	_origin = Vector2(here.origin.x,here.origin.z)
	_right = Vector2(here.basis.x.x,here.basis.x.z)
	_up = Vector2(-here.basis.z.x,-here.basis.z.z)
	_offset = Vector2(ui.size.x-193.,395.)
	var count := ceili((stop-z)/Road.STEP)
	_ahead.resize(count+1)
	for i in count+1:
		_ahead[i] = _point(first+minf(i*256.,(stop-z)*256./Road.STEP))
	var width := r.width*3.92
	ui.draw_polyline(_ahead,DARK,width+5.,true)
	ui.draw_polyline(_ahead,Color("d6e5f3d9"),width+2.,true)
	ui.draw_polyline(_ahead,Color("36455b"),width-2.,true)
	if stop>=r.length_m:
		ui.draw_circle(_ahead[-1],9.,DARK,true,-1.,true)
		ui.draw_circle(_ahead[-1],6.,GOLD,true,-1.,true)
	for car in r.cars:
		var at := lerpf(car.previous_z,car.z,r.blend())
		if at>z-7. and at<stop:
			var color := RED if car.v<0. else Color("ffac63")
			var gap := at-z
			if gap>0. and gap<maxf(0.,r.hero.v-car.v)*1.18 and absf(car.x-r.hero.x)<car.half_size.x+.56:
				var ring := _point(Road.TRACK_START+at*256./Road.STEP,car.x)
				ui.draw_circle(ring,10.+sin(r.elapsed*13.)*1.7,color,false,2.5,true)
			if car.v<0.:
				var p := _point(Road.TRACK_START+at*256./Road.STEP,car.x)
				var arrow := PackedVector2Array([p+Vector2(-6.,-5.),p+Vector2(6.,-5.),p+Vector2(0.,7.),p+Vector2(-6.,-5.)])
				ui.draw_polyline(arrow,DARK,3.,true)
				arrow.resize(3)
				ui.draw_colored_polygon(arrow,color)
			else:
				_dot(ui,at,car.x,color,5.)
	if r.trial and r.trial.visible and r.trial.position.y>z-7. and r.trial.position.y<stop:
		_dot(ui,r.trial.position.y,r.trial.position.x,MINT,5.)
	for i in range(1,r.count+int(r.chase)):
		var a := r.grid[i]
		var pos := a.previous.lerp(Vector2(a.x,a.z),r.blend())
		if pos.y>z-12. and pos.y<stop and not a.finished:
			var color := Color("478eff") if i==r.count else Color.WHITE
			_dot(ui,pos.y,pos.x,color,4.)
	var tip := _offset+Vector2(lerpf(r.hero.previous.x,r.hero.x,r.blend())*1.78*SCALE,0.)
	var shape := PackedVector2Array([tip+Vector2(0,-11),tip+Vector2(9,9),tip+Vector2(0,5),tip+Vector2(-9,9),tip+Vector2(0,-11)])
	ui.draw_polyline(shape,DARK,5.,true)
	shape.resize(4)
	ui.draw_colored_polygon(shape,GOLD)
