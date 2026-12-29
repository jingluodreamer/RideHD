extends RefCounted
const Trim = preload("vehicle_trim.gd")
const Specs = preload("vehicle_specs.gd")
const Geometry = preload("geometry.gd")
const PAINT := Geometry.PAINT
const RUBBER := Geometry.RUBBER
const CHROME := Geometry.CHROME
const GLASS := Geometry.GLASS
const STEEL := Geometry.STEEL
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const TRIM := Color("17191b")
const GLINT := Color("c4c6c3")
const GLASS_TINT := Color("16252f")
const TYRE := Color("141515")
const WHITE := Color("d8d6c8")
const AMBER := Color("f88b1c")
const TAIL := Color("9b0b0a")
const BRAKE := Vector2(0.142,-2.0)
const PALETTE := [
	Color("7d2024"), Color("244368"), Color("ada693"), Color("205449"),
	Color("cccac0"), Color("342d42"), Color("35383f"), Color("955333")]

# Advance spokes only when the race moves a car. Project onto the vehicle's
# own Z axis so reversing, oncoming traffic and bends all roll correctly.
class RollingCar extends MeshInstance3D:
	const Road = preload("res://course/road.gd")
	var _last := Vector3.ZERO
	var _travel := 0.0
	var _last_speed := -1
	var _was_hit := false
	var _braking := false
	var _release := 0
	var _impact := 1.
	var _motion := Vector4.ZERO

	# Project the wheel onto the segment's two bounding cross-sections.
	# Its height is independent of lane at each end, including cross streets.
	func _surface(road: Road, i: int, point: Vector3) -> float:
		var a := Vector3(sin(road.angle[i]),0.,-cos(road.angle[i]))
		var b := Vector3(sin(road.angle[i+1]),0.,-cos(road.angle[i+1]))
		var left := (point-road.center[i]).dot(a)
		var right := (point-road.center[i+1]).dot(b)
		if left<0.:
			i -= 1
			right = left
			b = a
			a = Vector3(sin(road.angle[i]),0.,-cos(road.angle[i]))
			left = (point-road.center[i]).dot(a)
		elif right>0.:
			i += 1
			left = right
			a = b
			b = Vector3(sin(road.angle[i+1]),0.,-cos(road.angle[i+1]))
			right = (point-road.center[i+1]).dot(b)
		# Match the road mesh's lower-left to upper-right triangle diagonal.
		var start := road.center[i]+Vector3(-a.z,0.,a.x)*(road.tiles[i][5]*Road.LATERAL)
		var stop := road.center[i+1]+Vector3(-b.z,0.,b.x)*(road.tiles[i+1][6]*Road.LATERAL)
		var span := stop-start
		var rel := point-start
		var t := left/maxf(span.dot(a),.01) if span.x*rel.z>span.z*rel.x else 1.+right/maxf(span.dot(b),.01)
		return lerpf(road.center[i].y,road.center[i+1].y,clampf(t,0.,1.))


	func traffic_pose(road: Road, row: PackedInt32Array, dt: float) -> Transform3D:
		var lane := row[6]/256.
		var pose := road.at(row[5],lane)
		# Native heading is a signed 24-bit turn. At spawn it can still be
		# uninitialised, while the traffic direction is already known.
		var nominal := row[3]*PI*.5
		var steer := wrapf(row[8]*(TAU/16777216.)-nominal,-PI,PI)
		if absf(steer)>PI*.5:
			steer = 0.
		var angle := nominal+steer
		var yaw := atan2(sin(angle)*Road.LATERAL*256.,cos(angle)*Road.STEP)
		pose.basis *= Basis(Vector3.UP,-yaw)
		var i := clampi((row[5]-road.first)>>8,1,road.tiles.size()-3)
		var axles: Vector3 = mesh.get_meta(&"wheels")
		var half_track := pose.basis.x*axles.z
		var front := pose.origin+pose.basis.z*axles.x
		var back := pose.origin+pose.basis.z*axles.y
		# Fit one rigid plane to the four contact heights. This also accounts
		# for roll when a car crosses the player's road on a grade.
		var fl := _surface(road,i,front-half_track)
		var fr := _surface(road,i,front+half_track)
		var bl := _surface(road,i,back-half_track)
		var br := _surface(road,i,back+half_track)
		var across := pose.basis.x
		var along := pose.basis.z
		across.y = (fr+br-fl-bl)/maxf(4.*axles.z,.01)
		along.y = .5*(bl+br-fl-fr)/(axles.y-axles.x)
		pose.basis = Basis(across,along.cross(across),along).orthonormalized()
		pose.origin.y = .25*(fl+fr+bl+br)-.5*(axles.x+axles.y)*pose.basis.z.y+maxf(0.,row[7]*Road.HEIGHT/256.)
		# Turn the front wheels into a bend. The signed road curvature
		# reverses for oncoming traffic and vanishes on a cross street.
		var curve := cos(angle)*road.tiles[i][1]*Road.TURN/Road.STEP
		var turn := clampf((axles.y-axles.x)*curve+.31*steer,-.14,.14)
		var speed := absf(row[9]*.004472)
		if row[4] and not _was_hit and _last_speed>=0:
			_impact = 0.
		_impact = minf(1.,_impact+dt)
		var shock := .043*sin(_impact*22.)*exp(-_impact*9.3) if _impact<.85 else 0.
		var dive := -.009 if _braking and speed>.37 else 0.
		var roll := clampf(turn*speed*speed*.00026,-.024,.024)
		var k := 1.-exp(-dt*17.)
		var next := Vector4(lerpf(_motion.x,dive-shock,k),lerpf(_motion.y,roll,k),
			lerpf(_motion.z,turn,k),speed+1.)
		if _motion.distance_squared_to(next)>.00000001:
			_motion = next
			set_instance_shader_parameter(&"car_motion",_motion)
		return pose


	func set_traffic_state(hit: bool, speed: int) -> void:
		# The classic simulation latches bHit. Only react to its leading edge.
		var now := Time.get_ticks_msec()
		var pace := absi(speed)
		if hit and not _was_hit and _last_speed>=0:
			_release = now+347
		elif _last_speed>=0 and pace<_last_speed-32:
			_release = maxi(_release,now+148)
		_last_speed = pace
		_was_hit = hit
		var on := pace<78 or now<_release
		if on!=_braking:
			_braking = on
			set_instance_shader_parameter(&"braking",1.0 if on else 0.0)


	func _ready() -> void:
		_last = position
		_motion.w = 1.
		set_instance_shader_parameter(&"car_motion",_motion)
		set_notify_local_transform(true)

	func _notification(what: int) -> void:
		if what != NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
			return
		var step := position-_last
		_last = position
		if step.length_squared()>100.0:
			return
		_travel += step.dot(transform.basis.z.normalized())
		set_instance_shader_parameter(&"wheel_travel",_travel)


var g: Geometry
var kind: String
var paint: Color
var variant: int
var width := 0.94 # Half-width, excluding mirrors.
var nose := -2.37
var tail := 2.38
var wheel_front := -1.51
var wheel_back := 1.36
var radius := 0.331
var waist := 0.89
var roof := 1.424
var windscreen := -1.06
var rear_glass := 1.54
var roof_front := -0.26
var roof_end := 0.84
var chrome_bumper := false
var two_doors := false
var sport := false


func build(type: String, v: int, solid: Geometry) -> void:
	g = solid
	if Specs.MODELS.has(type):
		kind = Specs.MODELS[type][0]
		paint = Color(Specs.MODELS[type][1])*(1.0-0.055*v)
	else:
		kind = type
		paint = PALETTE[v%PALETTE.size()]
	if Specs.PROFILES.has(kind):
		var p: Array = Specs.PROFILES[kind]
		width = p[0]
		nose = -p[1]
		tail = p[1]
		wheel_front = p[2]
		wheel_back = p[3]
		radius = p[4]
		waist = p[5]
		roof = p[6]
		windscreen = p[7]
		rear_glass = p[8]
		roof_front = p[9]
		roof_end = p[10]
	sport = kind in ["roadster","convertible","rotary","wedge","fastback"]
	two_doors = sport or kind in ["compact","hatch"]
	variant = v
	match kind:
		"police":
			paint = Color("11151c")
			roof += 0.038
		"pickup":
			width = 1.0
			nose = -2.66
			tail = 2.66
			wheel_front = -1.78
			wheel_back = 1.55
			radius = 0.39
			waist = 1.14
			roof = 1.79
			windscreen = -1.41
			rear_glass = 0.29
			roof_front = -0.81
			roof_end = 0.21
			chrome_bumper = true
		"van":
			width = 1.004
			nose = -2.61
			tail = 2.62
			wheel_front = -1.86
			wheel_back = 1.37
			radius = 0.36
			waist = 1.11
			roof = 2.014
			windscreen = -2.03
			rear_glass = 2.52
			roof_front = -1.48
			roof_end = 2.46
		"truck":
			width = 1.045
			nose = -3.33
			tail = -0.16
			wheel_front = -2.43
			wheel_back = 2.18
			radius = 0.476
			waist = 1.41
			roof = 2.39
			windscreen = -2.12
			rear_glass = -0.28
			roof_front = -1.59
			roof_end = -0.36
			chrome_bumper = true
	bodywork()
	if kind=="roadster":
		Trim.roadster(g,width,waist,roof,windscreen,roof_front,paint)
	else:
		cabin()
	if kind=="taxi":
		Trim.cab_sign(g,width,waist,roof,wheel_back-wheel_front-radius*2.426)
	if kind in ["hatch","compact","liftback","van","pickup"]:
		rear_window()
	front_end()
	if kind == "truck":
		box_truck()
	else:
		rear_end()
	if kind == "pickup":
		load_bed()
	if kind == "police":
		lightbar()
	# The secondary UV holds the local steering pivot on wheel vertices.
	# Body vertices keep a zero X and the front seat's longitudinal centre.
	for side: float in [-1.0, 1.0]:
		doors(side)
	g.edges.resize(g.positions.size())
	g.edges.fill(Vector2(0.,lerpf(roof_front,roof_end,.23)))
	for side: float in [-1.0, 1.0]:
		for z: float in [wheel_front,wheel_back]:
			var start := g.positions.size()
			wheel(side,z)
			g.edges.resize(g.positions.size())
			var hub := Vector2(side*(width-.132),z)
			for i in range(start,g.positions.size()):
				g.edges[i] = hub


func shoulder(z: float) -> float:
	var hood := clampf((windscreen-z)/(windscreen-nose),0.0,1.0)
	var drop := 0.241 if sport else (0.076 if chrome_bumper or kind=="taxi" else 0.134)
	var line := waist*(1.0-drop*hood*hood)
	# Let the hood descend between the pronounced front wheel shoulders.
	var wheel := minf(absf(z-wheel_front),absf(z-wheel_back))
	if wheel<radius*1.129:
		var arch := radius+sqrt(pow(radius*1.129,2)-wheel*wheel)
		line = maxf(line,arch+0.063)
	return line


func edge(z: float) -> float:
	var end := minf(z-nose,tail-z)
	var rounding := clampf(1.0-end/(0.604 if sport else 0.397),0.0,1.0)
	return width-rounding*rounding*(0.183 if sport else 0.092)


func rocker() -> float:
	return radius*0.64


# Longitudinal stations follow the actual wheel arch. The inset return lip
# hides the wheel well from low rear and oncoming camera positions.
func bodywork() -> void:
	var stations: Array[Vector2] = []
	var bottom := rocker()
	var clearance := radius*1.129
	var tyres := [wheel_front] if kind=="truck" else [wheel_front,wheel_back]
	stations.append(Vector2(nose,bottom+0.059))
	stations.append(Vector2(nose+0.115,bottom+0.016))
	stations.append(Vector2(nose+0.28,bottom))
	for z: float in tyres:
		stations.append(Vector2(z-clearance-0.026,bottom))
		for i in 15:
			var theta := i*PI/14.0
			stations.append(Vector2(z-clearance*cos(theta),radius+clearance*sin(theta)))
		stations.append(Vector2(z+clearance+0.026,bottom))
	stations.append(Vector2(tail-0.30,bottom))
	stations.append(Vector2(tail-0.105,bottom+0.008))
	stations.append(Vector2(tail,bottom+0.057))
	for side: float in [-1.0,1.0]:
		var n := X*side
		var first := g.positions.size()
		for j in stations.size():
			var z := stations[j].x
			var y := stations[j].y
			var w := edge(z)
			var high := shoulder(z)
			var round_end := -clampf((edge(z+0.005)-edge(z-0.005))*100.0,-0.45,0.45)
			var outward := (n+Z*round_end).normalized()
			var lift := clampf((y-radius+0.047)*6.2,0.0,1.0)
			var low := Vector3(side*(w-0.045+lift*0.051),y,z)
			var top := Vector3(side*w,maxf(y+0.016,high-0.107),z)
			var roll := low.lerp(top,0.31)
			roll.x = side*(w+0.005)
			var tint := paint
			g.point(low-n*0.17,-Y,TRIM,RUBBER)
			g.point(low,(outward-Y*0.45).normalized(),tint*0.68,PAINT)
			g.point(roll,(outward-Y*0.05).normalized(),tint*0.92,PAINT)
			g.point(top,(outward+Y*0.184).normalized(),tint,PAINT)
			g.point(Vector3(side*(w-0.024),high-0.031,z),(outward+Y*0.48).normalized(),tint,PAINT)
			g.point(Vector3(side*(w-0.093),high,z),(outward*0.2+Y).normalized(),tint,PAINT)
			if j>0:
				var p := first+j*6
				for k in 5:
					g.join(p+k-6,p+k-5,p+k+1,p+k)
		var end_z := tail if kind!="pickup" else rear_glass
		var sections: Array[float] = []
		for station in stations:
			if station.x>=end_z:
				break
			sections.append(station.x)
		sections.append(end_z)
		first = g.positions.size()
		for j in sections.size():
			var z: float = sections[j]
			var high := shoulder(z)
			var up := (Y+Z*(shoulder(z-0.01)-shoulder(z))*100.0).normalized()
			var cowl := high+0.026
			var fender := 0.0
			if sport:
				fender = minf(1.0,absf(z-windscreen)*2.4)*clampf(1.0-absf(z-wheel_front)/0.581,0,1)
				if z<windscreen:
					cowl -= 0.044*fender
			g.point(Vector3(0,cowl,z),up,paint,PAINT)
			g.point(Vector3(side*edge(z)*0.59,cowl-0.007,z),(up+n*0.049).normalized(),paint,PAINT)
			g.point(Vector3(side*(edge(z)-0.152),high+0.012+fender*0.026,z),(up-n*fender*0.22).normalized(),paint,PAINT)
			g.point(Vector3(side*(edge(z)-0.093),high,z),(up+n*0.088).normalized(),paint,PAINT)
			if j>0:
				var p := first+j*4
				for k in 3:
					g.join(p+k-4,p+k-3,p+k+1,p+k)
	g.box(Vector3(0,bottom+0.111,(nose+tail)*0.5),Vector3(width*1.49,0.266,tail-nose-0.137),TRIM,RUBBER)
	for z: float in [nose,tail]:
		var h := shoulder(z)
		var n := -Z if z==nose else Z
		var w := edge(z)
		var base := bottom+0.057
		var high := h-0.107
		var rows := [Vector2(w-0.045,base),Vector2(w+0.005,lerpf(base,high,0.31)),
			Vector2(w,high),Vector2(w-0.024,h-0.031),Vector2(w-0.093,h)]
		for i in rows.size()-1:
			var a: Vector2 = rows[i]
			var b: Vector2 = rows[i+1]
			g.face(Vector3(-a.x,a.y,z),Vector3(a.x,a.y,z),Vector3(b.x,b.y,z),Vector3(-b.x,b.y,z),paint,n,PAINT)
		for side: float in [-1.0,1.0]:
			var j := g.point(Vector3(0,h,z),n,paint,PAINT)
			g.point(Vector3(side*(w-0.093),h,z),n,paint,PAINT)
			g.point(Vector3(0,h+0.026,z),n,paint,PAINT)
			g.join(j,j+1,j+2)


# Lathed tyre and wheel rim, with a recessed dark face behind the spokes.
func wheel(side: float, z: float) -> void:
	var axis := X*side
	var hub := Vector3(side*(width-0.023),radius,z)
	var segments := 28
	var first := g.positions.size()
	var spoke_color := Color("55595b") if kind=="police" else GLINT
	for j in segments:
		var angle := TAU*j/segments
		var n := Vector3(0.0,sin(angle),cos(angle))
		var p := hub + n*radius
		g.point(p-axis*0.232-n*0.026,(n-axis).normalized(),TYRE,RUBBER)
		g.point(p-axis*0.194,n,TYRE,RUBBER)
		g.point(p-axis*0.039,n,TYRE,RUBBER)
		g.point(p-axis*0.005-n*0.024,(n+axis).normalized(),TYRE,RUBBER)
		g.point(hub+n*radius*0.818+axis*0.004,axis,TYRE,RUBBER)
		g.point(hub+n*radius*0.651,axis,Color("272626"),RUBBER)
		g.point(hub+n*radius*0.64+axis*0.008,(axis+n*0.46).normalized(),GLINT,CHROME)
		g.point(hub+n*radius*0.59+axis*0.007,(axis-n*0.38).normalized(),GLINT,CHROME)
		g.point(hub+n*radius*0.541-axis*0.027,(axis-n*0.6).normalized(),Color("474a4b"),STEEL)
		var a := first + j*9
		var b := first + ((j+1)%segments)*9
		for k in 8:
			g.join(a+k,b+k,b+k+1,a+k+1)
	g.disk(hub-axis*0.026,axis,radius*0.553,Color("343538"),segments,STEEL)
	g.disk(hub-axis*0.232,-axis,radius*0.93,TRIM,segments,RUBBER)
	if z<tail:
		g.box(hub-axis*0.239+Y*radius*0.44,Vector3(0.023,radius*1.46,radius*2.28),TRIM,RUBBER)
	var spokes := 8 if chrome_bumper else 6
	for j in spokes:
		var n := Vector3(0.0,cos(j*TAU/spokes),sin(j*TAU/spokes))
		var along := n.cross(axis)
		var inner := hub+n*radius*0.17+axis*0.014
		var edge_point := hub+n*radius*0.592-axis*0.003
		var w := radius*0.103
		var spin := Vector2(-radius,z)
		var upper := inner + axis*0.003
		var outer := edge_point + axis*0.006
		g.face(upper-along*w,upper+along*w,outer+along*w*0.71,outer-along*w*0.71,
			spoke_color*0.89,(axis+n*0.124).normalized(),spin)
		for edge_side: float in [-1.0,1.0]:
			var offset := along*w*edge_side
			var normal := (axis*0.46+along*edge_side).normalized()
			g.face(upper+offset,outer+offset*0.71,edge_point+offset*0.97-axis*0.016,
				inner+offset*1.25-axis*0.023,spoke_color*0.59,normal,spin)
		var lug := hub+n*radius*0.172
		g.disk(lug+axis*0.023,axis,radius*0.035,TRIM,7,spin)
		g.disk(lug+axis*0.024,axis,radius*0.021,spoke_color,6,spin)
	g.tube(hub,hub+axis*0.022,radius*0.254,radius*0.216,spoke_color,14,CHROME,true)
	g.disk(hub+axis*0.024,axis,radius*0.122,Color("666665"),12,STEEL)
	g.disk(hub+axis*0.025,axis,radius*0.081,GLINT,10,CHROME)


func cabin() -> void:
	var low := waist + 0.031
	var high := roof - 0.094
	var hb := width-0.096
	var ht := width - (0.163 if kind=="van" or kind=="truck" else 0.235)
	var tint := WHITE if kind=="police" else paint
	if kind in ["convertible","wedge"]:
		tint = Color("242628")
	var a: Vector3
	var b: Vector3
	var c: Vector3
	var d: Vector3
	# The roof crown and the two curved windscreens share their outer edges.
	for side: float in [-1.0,1.0]:
		var front := side<0.0
		var axis := Z*side
		var pane := -1. if front else -1.25
		var z := windscreen if front else rear_glass
		var zt := roof_front if front else roof_end
		var first := g.positions.size()
		var normal := (axis + Y*absf(z-zt)/(high-low)).normalized()
		for j in 13:
			var f := j/6.0-1.0
			var arc := (1.0-f*f)
			var n := (normal+X*f*0.27).normalized()
			var sill := Vector3(hb*f,low,z+side*arc*0.087)
			var ridge := Vector3(ht*f,high,zt+side*arc*0.063)
			g.point(sill,n,TRIM,Vector2(0,pane))
			g.point(sill.lerp(ridge,0.061),n,GLASS_TINT,Vector2(0.061,pane))
			g.point(sill.lerp(ridge,0.928),n,Color("293d49"),Vector2(0.928,pane))
			g.point(ridge,n,TRIM,Vector2(1,pane))
			g.point(ridge+Vector3(-f*0.041,0.062,-side*0.029),(n*0.72+Y).normalized(),tint,PAINT)
			g.point(Vector3(f*(ht-0.059),roof-0.023*f*f,zt-side*0.073),(Y+X*f*0.14).normalized(),tint,PAINT)
			g.point(Vector3(f*(ht-0.059),roof-0.023*f*f,(roof_front+roof_end)*0.5),(Y+X*f*0.14).normalized(),tint,PAINT)
			if j>0:
				var p := first+j*7
				for k in 6:
					g.join(p+k-7,p+k-6,p+k+1,p+k)
		if front:
			Trim.wipers(g,hb,ht,low,high,z,zt)
		# Seal below the windshield and pick up the bright edge of the hood.
		g.box(Vector3(0,low-0.025,z),Vector3(hb*2,0.059,0.188),paint,PAINT)
		for s: float in [-1.0,1.0]:
			a = Vector3(hb*s,low,z)
			b = Vector3(ht*s,high,zt)
			g.tube(a,b,0.036,0.041,tint,7,PAINT,true)
			g.tube(a-X*s*0.045,b-X*s*0.043,0.015,0.015,TRIM,5,RUBBER)
	for side: float in [-1.0,1.0]:
		var n := (X*side+Y*(hb-ht)/(high-low)).normalized()
		a = Vector3(side*hb,low,windscreen)
		b = Vector3(side*ht,high,roof_front)
		c = Vector3(side*ht,high,roof_end)
		d = Vector3(side*hb,low,rear_glass)
		var broad_pillar := 0.325 if kind in ["sedan","police","taxi","notchback","hatch"] else 0.176
		if sport:
			broad_pillar = 0.389
		var e := d-Z*broad_pillar
		var f := c-Z*broad_pillar*0.61
		g.face(e,f,c,d,tint,n,PAINT)
		var side_frame := g.point(a,n,GLASS_TINT,Vector2(0,-3))
		g.point(b,n,GLASS_TINT,Vector2(1,-3))
		g.point(f,n,GLASS_TINT,Vector2(1,-3))
		g.point(e,n,GLASS_TINT,Vector2(0,-3))
		g.join(side_frame,side_frame+1,side_frame+2,side_frame+3)
		var head := minf(roof_end-0.161,0.517) if two_doors else 0.121
		if kind=="van":
			head = -0.46
		elif kind=="pickup" or kind=="truck":
			head = roof_end-0.14
		var pos := Vector3(side*hb,low,head)
		var top := Vector3(side*ht,high,head)
		g.tube(pos,top,0.048,0.046,TRIM,6,RUBBER)
		if kind=="van":
			g.tube(pos+Z*1.48,top+Z*1.48,0.057,0.057,TRIM,6,RUBBER)
			g.tube(a.lerp(b,0.27),d.lerp(c,0.27),0.019,0.019,TRIM,5,RUBBER)
		if kind=="truck" or kind=="van":
			g.tube(a,d,0.038,0.038,tint,6,PAINT)
		else:
			g.tube(a,d,0.028,0.028,TRIM,6,RUBBER)
		g.tube(a+X*side*0.012,d+X*side*0.012,0.017,0.017,GLINT,6,CHROME)
		g.tube(b,c,0.032,0.032,tint,6,PAINT,true)
		g.face(a,d,d-Y*0.063,a-Y*0.063,tint,X*side,PAINT)
		g.face(b,c,c+Y*0.071-X*side*0.059,b+Y*0.071-X*side*0.059,tint,n,PAINT)


func doors(s: float) -> void:
	var n := X*s
	var low := rocker()
	var edge_y := waist-0.109
	var start := wheel_front+radius*1.16
	var stop := wheel_back-radius*1.16
	var mid := -0.46 if kind=="van" else 0.121
	var long_body := not two_doors and kind not in ["pickup","truck"]
	if kind=="truck" or kind=="pickup":
		stop = rear_glass-0.126
	elif kind=="van":
		stop = 0.89
	var tint := WHITE if kind=="police" else paint
	var x := width+0.013
	var top := Vector3(x*s,edge_y,start)
	var foot := Vector3(s*(width-0.021),low+0.047,start)
	var roll := Vector3(s*(width+0.016),lerpf(low,edge_y,0.31),start)
	var length := stop-start
	if kind=="police":
		g.face(top,roll,roll+Z*length,top+Z*length,WHITE,n,PAINT)
		g.face(roll,foot,foot+Z*length,roll+Z*length,WHITE*0.85,n,PAINT)
		var center := top+Z*0.59-Y*0.154+n*0.009
		for i in 7:
			var t := i*TAU/7.0
			var tip := center+(Y*cos(t)+Z*sin(t))*0.129
			var shoulder1 := center+(Y*cos(t+0.52)+Z*sin(t+0.52))*0.075
			var shoulder2 := center+(Y*cos(t-0.52)+Z*sin(t-0.52))*0.075
			g.face(center,shoulder1,tip,shoulder2,Color("c49239"),n,STEEL)
		g.disk(center+n*0.003,n,0.065,Color("4e442f"),14,STEEL)
		g.disk(center+n*0.004,n,0.049,Color("c49c50"),14,STEEL)
	for z: float in ([start,mid,stop] if long_body else [start,stop]):
		var upper := top+Z*(z-start)
		var lower := foot+Z*(z-start)
		var ridge := roll+Z*(z-start)
		g.tube(lower,ridge,0.005,0.005,TRIM,4,RUBBER)
		g.tube(ridge,upper,0.005,0.005,TRIM,4,RUBBER)
		if z>start:
			var handle := upper-Z*0.156-Y*0.081
			g.box(handle,Vector3(0.022,0.052,0.176),TRIM,RUBBER)
			g.box(handle+n*0.011+Y*0.013,Vector3(0.016,0.025,0.163),GLINT,STEEL)
	var belt := Vector3(s*(width+0.005),low+0.195,start)
	var end := wheel_back-radius*1.16 if kind!="truck" else stop
	g.box(belt+Z*(end-start)*0.5,Vector3(0.026,0.064,end-start),TRIM,RUBBER)
	g.box(belt+Z*(end-start)*0.5+Y*0.021+n*0.016,Vector3(0.009,0.012,end-start),GLINT,STEEL)
	if kind=="pickup" or kind=="van":
		var strip := Color("ddc998") if variant%2 else Color("66351e")
		g.box(Vector3((width+0.006)*s,waist-0.147,0),Vector3(0.016,0.054,tail-nose-0.72),strip,PAINT)
		g.box(Vector3((width+0.006)*s,waist-0.19,0),Vector3(0.016,0.011,tail-nose-0.72),strip,PAINT)
	# Mirrors use a black base and sky-facing insert.
	var mount := Vector3(s*(width-0.108),waist+0.096,windscreen+0.24)
	var center := mount+n*(0.261 if kind=="truck" else 0.20)
	g.tube(mount,center-Y*0.016,0.043,0.026,TRIM,6,RUBBER)
	Trim.mirror(g,center,TRIM if chrome_bumper else tint,kind=="truck")


func plate(height: float, z: float, s: float) -> void:
	var center := Vector3(0,height,z)
	var n := Z*s
	g.box(center,Vector3(0.342,0.163,0.019),TRIM,RUBBER)
	g.box(center+n*0.012,Vector3(0.319,0.145,0.01),Color("e5ddc7"),Geometry.MATTE)
	g.box(center+n*0.019+Y*0.052,Vector3(0.15,0.013,0.004),TAIL,Geometry.MATTE)
	var digits := [0x6d,0x66,0x5b,0x7d,0x6f,0x4f,0x3f]
	for j in 6:
		var digit: int = digits[(j+variant)%7]
		var p := center+n*0.019-Y*0.009+X*s*(j-2.5)*0.044
		var corners := [Vector2(0,2),Vector2(1,1),Vector2(1,-1),Vector2(0,-2),Vector2(-1,-1),Vector2(-1,1),Vector2(0,0)]
		for k in 7:
			if (digit & (1<<k)) == 0:
				continue
			var q: Vector2 = corners[k]
			var a := p+X*s*q.x*0.013 + Y*q.y*0.017
			var w := X*0.014 if q.x==0 else Y*0.017
			var h := Y*0.0038 if q.x==0 else X*0.0038
			g.face(a-w-h,a+w-h,a+w+h,a-w+h,Color("182b47"),n)


func bumper(z: float, s: float, y: float) -> void:
	var w := edge(z)
	var chrome := chrome_bumper or kind=="taxi"
	var shade := GLINT if chrome else (Color("29292b") if kind=="hatch" else paint)
	var finish := CHROME if chrome else PAINT
	# A rolled lip catches an unbroken highlight right around the corners.
	var profile := [Vector2(0,0.116),Vector2(0.55*w,0.112),Vector2(w-0.091,0.103),
		Vector2(w-0.002,0.077),Vector2(w+0.041,0.043),Vector2(width+0.006,-0.141),
		Vector2(width+0.005,-0.289)]
	for side: float in [-1.0,1.0]:
		var first := g.positions.size()
		for i in profile.size():
			var q: Vector2 = profile[i]
			var t: Vector2 = profile[mini(i+1,profile.size()-1)]-profile[maxi(0,i-1)]
			var n := Vector3(-side*t.y,0,s*t.x).normalized()
			var p := Vector3(q.x*side,y,z+q.y*s)
			g.point(p-Y*0.089-n*0.091,-Y,shade*0.744,finish)
			g.point(p-Y*0.083-n*0.012,(n-Y*0.469).normalized(),shade*0.856,finish)
			g.point(p-Y*0.024,n,shade,finish)
			g.point(p+Y*0.031,n,shade,finish)
			g.point(p+Y*0.081-n*0.008,(n+Y*0.469).normalized(),shade,finish)
			g.point(p+Y*0.09-n*0.139,Y,shade,finish)
			g.point(p+Y*0.037+n*0.008,n,TRIM,RUBBER)
			g.point(p-Y*0.024+n*0.008,n,TRIM,RUBBER)
			if i:
				var j := first+i*8
				for k in 5:
					g.join(j+k-8,j+k-7,j+k+1,j+k)
				g.join(j-2,j-1,j+7,j+6)


func front_end() -> void:
	if kind in ["hatch","taxi"]:
		round_lamps()
		return
	if sport:
		sport_front()
		return
	var top := shoulder(nose)
	var y := top-0.139
	var tall := (kind=="truck" or kind=="pickup")
	var lamp_h := 0.193 if tall else (0.11 if kind=="sport_sedan" else 0.141)
	var inset := Vector3(0,y,nose-0.023)
	var w := edge(nose)
	g.box(inset,Vector3(2*w-0.062,lamp_h+0.054,0.048),TRIM,RUBBER)
	var half := w-0.434
	var bars := 6 if tall else 4
	for j in bars:
		var yy := y+lamp_h*(j/float(bars-1)-0.5)
		g.box(Vector3(0,yy,nose-0.051),Vector3(half*2,0.014,0.019),GLINT,CHROME)
	if tall or kind=="police":
		for i in 7:
			g.box(inset-Z*0.04+X*(i-3)*0.116,Vector3(0.011,lamp_h,0.013),GLINT,CHROME)
	g.box(inset-Z*0.052,Vector3(0.091,0.064,0.028),Color("243149"),STEEL)
	g.box(inset-Z*0.072,Vector3(0.043,0.026,0.014),GLINT,CHROME)
	for s: float in [-1.0,1.0]:
		var center := Vector3(s*(w-0.252),y,nose-0.043)
		g.box(center,Vector3(0.336,lamp_h+0.015,0.035),GLINT,CHROME)
		for k in 2:
			var at := center+X*s*(k-0.5)*0.161-Z*0.018
			g.box(at,Vector3(0.149,lamp_h-0.005,0.01),Color("ffe8bd"),GLASS,0.92)
			for line in 4:
				g.box(at+X*(line-1.5)*0.033-Z*0.006,Vector3(0.005,lamp_h-0.008,0.008),WHITE,GLASS,0.19)
		g.box(Vector3(s*(w-0.049),y,nose-0.032),Vector3(0.069,lamp_h,0.059),AMBER,GLASS,0.37)
		var a := Vector3(s*(w-0.014),y,nose-0.062)
		var b := Vector3(s*(width-0.012),y,nose+0.178)
		var h := Y*lamp_h*0.5
		var m := Vector3(s*(width-0.041),y,nose+0.039)
		g.face(a-h,m-h,m+h,a+h,AMBER,(X*s-Z*0.53).normalized(),GLASS,0.16)
		g.face(m-h,b-h,b+h,m+h,AMBER,(X*s-Z*0.18).normalized(),GLASS,0.16)
	var bumper_y := rocker()+0.146
	bumper(nose,-1,bumper_y)
	var opening := maxf(0.022,y-bumper_y-0.123)
	g.box(Vector3(0,(bumper_y+y)*0.5,nose-0.026),Vector3(1.13,opening,0.029),TRIM,RUBBER)
	if opening>0.087:
		for i in 3:
			var p := Vector3(0,(bumper_y+y)*0.5+(i-1)*opening*0.25,nose-0.051)
			g.box(p,Vector3(1.107,0.013,0.013),Color("595b5c"),STEEL)
	plate(bumper_y,nose-0.144,-1.0)


func rear_end() -> void:
	if kind in ["hatch","taxi","compact","liftback","small"]:
		hatch_rear()
		return
	if sport:
		sport_rear()
		return
	var w := edge(tail)
	var y := waist-0.175
	var tall := kind=="pickup" or kind=="van"
	var size := Vector3(0.159,0.339,0.056) if tall else Vector3(0.485,0.181,0.056)
	var n := Z
	var bar := Vector3(0,y,tail+0.008)
	var by := rocker()+0.138
	bumper(tail,1,by)
	if tall:
		y -= 0.053
		if kind=="van":
			g.box(Vector3(0,waist-0.31,tail+0.018),Vector3(0.016,0.634,0.025),TRIM,RUBBER)
			g.box(Vector3(0,waist+0.425,tail-0.012),Vector3(0.043,0.858,0.154),paint,PAINT)
			g.box(Vector3(0.122,waist-0.206,tail+0.024),Vector3(0.154,0.051,0.045),TRIM,RUBBER)
		else:
			g.box(bar,Vector3(0.304,0.077,0.028),TRIM,RUBBER)
			g.box(bar+Y*0.009+n*0.022,Vector3(0.236,0.026,0.021),GLINT,STEEL)
			g.box(Vector3(0,waist-0.493,tail+0.012),Vector3(1.37,0.012,0.024),TRIM,RUBBER)
		plate(by,tail+0.146,1.0)
	else:
		g.box(bar,Vector3(2*w-0.063,size.y+0.043,0.035),Color("342427"),RUBBER)
		g.box(bar+Y*(size.y*0.5+0.023),Vector3(2*w-0.062,0.018,0.055),GLINT,CHROME)
		g.box(bar-Y*(size.y*0.5+0.023),Vector3(2*w-0.062,0.018,0.055),TRIM,RUBBER)
		g.box(Vector3(0,waist+0.047,rear_glass-0.012),Vector3(0.35,0.032,0.041),TAIL,BRAKE,0.058)
		plate(y,tail+0.044,1.0)
	for s: float in [-1.0,1.0]:
		var p := Vector3(s*(w-size.x*0.5-0.043),y,tail+0.018)
		g.box(p,size+Vector3(0.019,0.019,0.0),TRIM,RUBBER)
		g.box(p+n*0.008,size,TAIL,BRAKE,0.13)
		var strip := Vector3(size.x*0.82,size.y*0.15,0.007) if tall else Vector3(size.x*0.115,size.y*0.76,0.007)
		var reverse := -Y*size.y*0.28 if tall else -X*s*size.x*0.383
		var turn_lens := Y*size.y*0.28 if tall else X*s*size.x*0.39
		g.box(p+n*0.041+reverse,strip,WHITE,GLASS)
		g.box(p+n*0.041+turn_lens,strip,AMBER,GLASS,0.072)
		var a := Vector3(s*(w-0.041),y,tail+0.055)
		var b := Vector3(s*(width-0.006),y,tail-0.225)
		var h := Y*size.y*0.42
		var m := Vector3(s*(width-0.044),y,tail-0.049)
		g.face(a-h,m-h,m+h,a+h,TAIL,(X*s+n*0.61).normalized(),BRAKE,0.112)
		g.face(m-h,b-h,b+h,m+h,TAIL,(X*s+n*0.19).normalized(),BRAKE,0.112)
		g.box(p+n*0.04,Vector3(size.x,0.012,0.008),Color("650808"),GLASS)
	var pipe := Vector3(-width*0.65,by-0.129,tail+0.04)
	g.tube(pipe-Z*0.42,pipe,0.046,0.047,GLINT,13,STEEL)
	g.disk(pipe,n,0.036,TRIM,13)


func load_bed() -> void:
	var front := rear_glass+0.145
	var length := tail-front
	var mid := (tail+front)*0.5
	var w := width-0.119
	var deck := waist-0.328
	var lining := Color("383734")
	g.box(Vector3(0,deck,mid),Vector3(w*2,0.043,length),lining,RUBBER)
	g.box(Vector3(0,waist-0.187,front),Vector3(w*2,0.37,0.147),paint,PAINT)
	g.box(Vector3(0,waist-0.189,tail-0.083),Vector3(1.695,0.37,0.158),paint,PAINT)
	for s: float in [-1.0,1.0]:
		g.box(Vector3(s*(w-0.028),waist-0.172,mid),Vector3(0.027,0.338,length-0.127),lining,RUBBER)
		g.box(Vector3(s*(w-0.143),deck+0.062,wheel_back),Vector3(0.224,0.171,0.866),lining,RUBBER)
		g.box(Vector3(s*w,waist,mid),Vector3(0.126,0.037,length-0.116),TRIM,RUBBER)
	for j in 11:
		g.box(Vector3((j-5)*0.135,deck+0.021,mid),Vector3(0.062,0.016,length-0.17),Color("514d45"),RUBBER)


func lightbar() -> void:
	var p := Vector3(0,roof+0.08,0.16)
	g.box(p,Vector3(1.43,0.051,0.324),TRIM,RUBBER)
	for s: float in [-1.0,1.0]:
		g.box(p+X*s*0.47-Y*0.039,Vector3(0.126,0.11,0.181),TRIM,RUBBER)
		var tint := Color("ea120c") if s<0 else Color("1965f1")
		g.box(p+X*s*0.473+Y*0.084,Vector3(0.463,0.121,0.296),tint,GLASS,0.91)
		g.box(p+X*s*0.174+Y*0.084,Vector3(0.109,0.113,0.296),WHITE,GLASS)
		g.box(p+X*s*0.469+Y*0.073,Vector3(0.025,0.12,0.299),Color("493b35"),STEEL)
	g.box(p+Y*0.066,Vector3(0.227,0.111,0.302),TRIM,RUBBER)
	g.tube(Vector3(-0.63,waist,tail-0.28),Vector3(-0.67,roof+0.53,tail-0.19),0.011,0.005,TRIM,5,STEEL)


func box_truck() -> void:
	var end := 3.55
	var length := 3.61
	var center := end-length*0.5
	var w := 1.155
	var low := 1.035
	var high := 3.39
	var h := high-low
	var y := (high+low)*0.5
	var white := Color("cfcfc6")
	var line := Color("bab8b0")
	g.box(Vector3(0,0.773,center-0.14),Vector3(1.55,0.35,length+0.417),TRIM,RUBBER)
	g.box(Vector3(0,y,center),Vector3(2*w,h,length),white,Geometry.MATTE)
	for s: float in [-1.0,1.0]:
		var side := Vector3(s*w,y,center)
		g.box(side+Y*h*0.5,Vector3(0.062,0.089,length+0.07),GLINT,STEEL)
		g.box(side-Y*h*0.5,Vector3(0.062,0.11,length+0.07),GLINT,STEEL)
		g.box(side+Y*0.049,Vector3(0.016,0.218,length),paint,PAINT)
		g.box(side-Y*0.121,Vector3(0.016,0.038,length),paint,PAINT)
		for j in 14:
			var z := length*(j/13.0-0.5)
			g.box(side+Z*z,Vector3(0.038,h,0.024),line,STEEL)
		g.box(side+Z*(length*0.5),Vector3(0.085,h,0.089),GLINT,STEEL)
		g.box(Vector3(s*0.949,0.54,0.49),Vector3(0.236,0.249,0.87),GLINT,STEEL)
		g.box(Vector3(s*0.87,0.471,wheel_back+0.51),Vector3(0.441,0.729,0.024),TRIM,RUBBER)
		g.box(Vector3(s*0.947,0.856,end),Vector3(0.321,0.165,0.151),TRIM,RUBBER)
		for j in 3:
			var color := AMBER if j==0 else TAIL
			g.disk(Vector3(s*(1.047-j*0.095),0.86,end+0.08),Z,0.042,color,12,GLASS,0.45)
		g.box(Vector3(s*0.194,y,end+0.045),Vector3(0.055,h-0.138,0.071),GLINT,STEEL)
		g.box(Vector3(s*0.25,low+0.35,end+0.091),Vector3(0.224,0.051,0.051),TRIM,RUBBER)
	g.box(Vector3(0,y,end+0.006),Vector3(0.025,h,0.019),TRIM,RUBBER)
	for j in 6:
		var z := Vector3(0,low+j*h*0.2,end+0.008)
		g.box(z,Vector3(2*w,0.024,0.022),line,STEEL)
	for j in 5:
		g.box(Vector3((j-2)*0.538,high-0.061,end+0.032),Vector3(0.081,0.041,0.051),TAIL,GLASS,0.51)
	g.box(Vector3(0,0.50,end-0.018),Vector3(2.169,0.179,0.164),GLINT,STEEL)
	for s: float in [-1.0,1.0]:
		g.box(Vector3(s*0.738,0.694,end-0.068),Vector3(0.107,0.52,0.124),TRIM,RUBBER)
	plate(0.824,end+0.016,1.0)


func contact_shadow() -> Geometry:
	var ground := Geometry.new()
	var end := 3.55 if kind=="truck" else tail
	var center := (nose+end)*0.5
	patch(ground,0.0,center,width*1.26,(end-nose)*0.544,0.61)
	for z: float in [wheel_front,wheel_back]:
		for s: float in [-1.0,1.0]:
			patch(ground,(width-0.112)*s,z,radius*0.971,radius*1.401,0.79)
	return ground


func patch(ground: Geometry, x: float, z: float, w: float, d: float, opacity: float) -> void:
	var p := Vector3(x,0.024,z)
	var c := Color(opacity,0,0)
	var i := ground.point(p-X*w-Z*d,Y,c,Vector2(-1,-1))
	ground.point(p+X*w-Z*d,Y,c,Vector2(1,-1))
	ground.point(p+X*w+Z*d,Y,c,Vector2(1,1))
	ground.point(p-X*w+Z*d,Y,c,Vector2(-1,1))
	ground.join(i,i+1,i+2,i+3)


func rear_window() -> void:
	var low := Vector3(0,waist+0.046,rear_glass+0.096)
	var high := Vector3(0,roof-0.079,roof_end+0.073)
	if kind=="pickup":
		for s: float in [-1.0,1.0]:
			g.tube(low+X*s*0.239,high+X*s*0.239,0.014,0.014,TRIM,5,RUBBER)
		g.box(high,Vector3(0.279,0.064,0.059),TAIL,BRAKE,0.089)
		return
	var pivot := low+X*0.245
	var sweep := low.lerp(high,0.256)-X*0.158
	g.tube(pivot,sweep,0.011,0.016,TRIM,6,RUBBER)
	g.tube(sweep+X*0.181,sweep-X*0.204-Z*0.013,0.016,0.014,TRIM,6,RUBBER)
	if kind in ["compact","liftback"]:
		var strip := low.lerp(high,0.312)+Z*0.084
		g.box(strip,Vector3(width*1.762,0.051,0.193),TRIM,Geometry.RUBBER)


func sport_front() -> void:
	var top := shoulder(nose)
	var w := edge(nose)
	var bumper_y := rocker()+0.122
	var y := top-0.121
	var tint := paint*0.86
	# The low-valance coupes have no tall radiator grille above the bumper.
	g.box(Vector3(0,bumper_y,nose-0.017),Vector3(2*w+0.036,0.211,0.147),tint,PAINT)
	g.box(Vector3(0,bumper_y-0.014,nose-0.103),Vector3(1.027,0.112,0.021),TRIM,RUBBER)
	g.box(Vector3(0,rocker()+0.027,nose-0.064),Vector3(w*2+0.064,0.063,0.121),TRIM,RUBBER)
	for s: float in [-1.0,1.0]:
		var p := Vector3(s*(w-0.139),y,nose-0.017)
		if kind=="fastback":
			var point := Vector3(s*(w-0.067),top+0.038,nose+0.078)
			var n := Vector3(s*0.087,0.478,-1).normalized()
			g.tube(point+Z*0.369-Y*0.009,point+n*0.034,0.126,0.128,paint,16,PAINT,true)
			Trim.lens(g,point+n*0.041,n,0.117,0.119,TRIM,RUBBER)
			Trim.lens(g,point+n*0.054,n,0.106,0.108,Color("e4d9c0"),GLASS,0.46)
		elif kind in ["wedge","rotary","roadster"]:
			var height := shoulder(nose+0.132)
			var q := Vector3(s*(w-0.178),height+0.122,nose+0.154)
			var wiper := Z*0.231
			var half := X*0.138
			var inner := q+wiper-Y*0.024
			g.face(inner-half,inner+half,q+half,q-half,paint,Y,PAINT)
			g.face(q+half,q+half-Y*0.166,inner+half-Y*0.093,inner+half,tint,X,PAINT)
			g.face(q-half,q-half-Y*0.166,inner-half-Y*0.093,inner-half,tint,-X,PAINT)
			g.box(q-Y*0.066,Vector3(0.282,0.138,0.044),TRIM,RUBBER)
			if kind=="wedge":
				for j in [-1.0,1.0]:
					Trim.lens(g,q-Y*0.069-Z*0.028+X*j*0.065,-Z,0.053,0.051,WHITE,GLASS,0.63)
			else:
				Trim.lens(g,q-Y*0.072-Z*0.026,-Z,0.117,0.052,Color("ebe1c4"),GLASS,0.58,0.364)
		else:
			Trim.lens(g,p,-Z,0.175,0.078,TRIM,RUBBER,0,0.413)
			Trim.lens(g,p-Z*0.011,-Z,0.162,0.069,WHITE,GLASS,0.576,0.396)
		var marker := Vector3(s*(w-0.129),y-0.033,nose-0.106)
		if kind=="convertible":
			marker.y -= 0.075
		Trim.lens(g,marker,-Z,0.106,0.033,AMBER,GLASS,0.123,0.38)
		# Wrap the air dam into a beveled forward corner.
		var a := Vector3(w*s,bumper_y,nose-0.092)
		var b := Vector3(s*width,bumper_y,nose+0.396)
		var midpoint := a.lerp(b,0.337)+X*s*0.061
		var r := Y*0.106
		g.face(a-r,a+r,midpoint+r,midpoint-r,tint,(X*s-Z*0.87).normalized(),PAINT)
		g.face(midpoint-r,midpoint+r,b+r,b-r,tint,(X*s-Z*0.19).normalized(),PAINT)
	plate(bumper_y-0.018,nose-0.138,-1.0)


func sport_rear() -> void:
	var w := edge(tail)
	var y := waist-0.141
	var low := rocker()+0.133
	var center := Vector3(0,y,tail+0.024)
	var panel := Color("2e1a1c")
	if kind=="fastback" or kind=="rotary":
		panel = Color("660f12")
	if kind=="wedge":
		panel = paint*0.927
	g.box(center,Vector3(2*w-0.021,0.197,0.043),panel,PAINT)
	g.box(Vector3(0,low,tail+0.052),Vector3(2*w+0.056,0.171,0.153),paint,PAINT)
	g.box(Vector3(0,low-0.092,tail+0.093),Vector3(2*w,0.061,0.053),TRIM,RUBBER)
	for s: float in [-1.0,1.0]:
		var x := X*s
		var p := center+x*(w-0.239)+Z*0.024
		if kind=="wedge" or kind=="rotary":
			for j in range(2):
				var lamp := p+x*(j-0.5)*0.188
				Trim.lens(g,lamp,Z,0.091,0.089,TRIM,RUBBER)
				Trim.lens(g,lamp+Z*0.016,Z,0.078,0.074,TAIL,BRAKE,0.164)
				Trim.lens(g,lamp+Z*0.028,Z,0.048,0.044,Color("c61912"),BRAKE,0.19)
		elif kind=="roadster":
			Trim.lens(g,p,Z,0.195,0.086,TRIM,RUBBER,0.0,0.934)
			Trim.lens(g,p+Z*0.013,Z,0.173,0.077,TAIL,BRAKE,0.149)
			Trim.lens(g,p+Z*0.029+x*0.078,Z,0.041,0.036,AMBER,GLASS,0.123)
		else:
			g.box(p,Vector3(0.398,0.131,0.041),TAIL,BRAKE,0.124)
			g.box(p+x*0.151+Z*0.023,Vector3(0.096,0.121,0.013),AMBER,GLASS,0.137)
			if kind=="convertible":
				for j in 4:
					g.box(p+Z*0.031+Y*(j-1.5)*0.034,Vector3(0.394,0.009,0.008),TRIM)
		var lip := Vector3(s*w,low,tail+0.13)
		var corner := Vector3(s*width,low,tail-0.379)
		var mid := lip.lerp(corner,0.49)+x*0.047
		var h := Y*0.089
		g.face(lip-h,lip+h,mid+h,mid-h,paint,(x+Z*0.617).normalized(),PAINT)
		g.face(mid-h,mid+h,corner+h,corner-h,paint,(x+Z*0.23).normalized(),PAINT)
		if kind=="wedge" or s<0.0:
			var pipe := Vector3(s*width*0.581,low-0.131,tail+0.112)
			g.tube(pipe-Z*0.32,pipe,0.047,0.052,GLINT,12,STEEL)
			g.disk(pipe,Z,0.038,TRIM,12)
	if kind in ["rotary","wedge"]:
		for side: float in [-1.0,1.0]:
			g.box(Vector3(side*0.467,waist+0.055,tail-0.158),Vector3(0.042,0.109,0.081),TRIM)
		g.box(Vector3(0,waist+0.122,tail-0.144),Vector3(1.53,0.044,0.183),paint,PAINT)
	if kind=="fastback":
		for j in 6:
			var top := Vector3(0,waist+0.029,tail-0.13-j*0.027)
			g.box(top,Vector3(0.759,0.011,0.016),TRIM,RUBBER)
		plate(low,tail+0.153,1.0)
	else:
		plate(y,tail+0.074,1.0)


func round_lamps() -> void:
	var y := shoulder(nose)-0.167
	var w := edge(nose)
	var small := kind=="hatch"
	var bumper_y := rocker()+0.138
	var p := Vector3(0,y,nose-0.038)
	g.box(p,Vector3(w*2.0-0.034,0.243,0.083),TRIM,RUBBER)
	var grille := 0.68 if small else 0.721
	for j in 6:
		g.box(p+Y*(j-2.5)*0.036-Z*0.051,Vector3(grille,0.012,0.017),
			Color("50535a") if small else GLINT,STEEL)
	if not small:
		for j in 7:
			g.box(p+X*(j-3)*0.113-Z*0.056,Vector3(0.012,0.225,0.017),GLINT,CHROME)
		g.box(p+Y*0.141-Z*0.045,Vector3(1.608,0.028,0.021),GLINT,CHROME)
	Trim.lens(g,p-Z*0.075,-Z,0.057,0.049,GLINT,CHROME)
	Trim.lens(g,p-Z*0.088,-Z,0.041,0.035,TRIM,RUBBER)
	for s: float in [-1.0,1.0]:
		var count := 1 if small else 2
		for j in count:
			var lamp := p+X*s*(w-0.142-0.196*j)-Z*0.058
			var size := 0.104 if small else 0.086
			Trim.lens(g,lamp,-Z,size+0.016,size+0.016,GLINT,CHROME)
			Trim.lens(g,lamp-Z*0.012,-Z,size,size,Color("e5dab9"),GLASS,0.527)
		var indicator := Vector3(s*(w-0.149),bumper_y,nose-0.145)
		Trim.lens(g,indicator,-Z,0.112,0.034,AMBER,GLASS,0.094,0.356)
		g.box(Vector3(s*0.379,bumper_y+0.083,nose-0.029),Vector3(0.367,0.069,0.048),TRIM)
	bumper(nose,-1,bumper_y)
	plate(bumper_y,nose-0.147,-1.0)


func hatch_rear() -> void:
	var w := edge(tail)
	var center := Vector3(0,waist-0.183,tail+0.022)
	var small := kind=="hatch"
	var taxi := kind=="taxi"
	var tall := taxi or small
	var lens_width := 0.208 if taxi else (0.294 if small else 0.441)
	var lens_height := 0.257 if taxi else 0.184
	if kind in ["compact","liftback"]:
		g.box(center,Vector3(w*2,0.191,0.053),Color("37151c"),RUBBER)
	elif taxi:
		g.box(center-Y*0.142,Vector3(2*w-0.114,0.037,0.042),GLINT,CHROME)
		g.box(center+Y*0.112,Vector3(0.862,0.019,0.043),GLINT,CHROME)
	else:
		g.box(center,Vector3(0.511,0.228,0.041),TRIM,RUBBER)
	for s: float in [-1.0,1.0]:
		var x := X*s
		var p := center+x*(w-0.042-lens_width*0.5)+Z*0.039
		g.box(p,Vector3(lens_width+0.022,lens_height+0.024,0.049),TRIM,RUBBER)
		Trim.lens(g,p+Z*0.031,Z,lens_width*0.5,lens_height*0.5,TAIL,BRAKE,0.184,0.24)
		if not taxi:
			var clear := p+Z*0.055+Y*lens_height*0.264
			g.box(clear,Vector3(lens_width*0.963,lens_height*0.296,0.011),AMBER,GLASS,0.079)
			g.box(clear-x*lens_width*0.339+Z*0.011,Vector3(lens_width*0.252,lens_height*0.29,0.006),WHITE,GLASS)
		else:
			for j in 3:
				g.box(p+Y*(j-1)*0.063+Z*0.049,Vector3(lens_width,0.012,0.007),GLINT,STEEL)
		var half := Y*lens_height*0.46
		var a := p+x*lens_width*0.5+Z*0.032
		var b := Vector3(s*(width-0.019),p.y,tail-0.081)
		var c := Vector3(s*width,p.y,tail-0.253)
		g.face(a-half,a+half,b+half,b-half,TAIL,(x+Z).normalized(),BRAKE,0.092)
		g.face(b-half,b+half,c+half,c-half,TAIL,x,BRAKE,0.092)
		if tall:
			var q := p-x*(lens_width*0.5+0.031)
			g.tube(q-half,q+half,0.008,0.008,TRIM,4)
	plate(center.y,tail+0.061,1.0)
	var bumper_y := rocker()+0.131
	bumper(tail,1,bumper_y)
	g.box(Vector3(0,waist+0.058,rear_glass+0.064),Vector3(0.302,0.042,0.084),TAIL,BRAKE,0.053)
	var pipe := Vector3(-width*0.644,bumper_y-0.132,tail+0.086)
	g.tube(pipe-Z*0.392,pipe,0.039,0.037,GLINT,12,STEEL)
	g.disk(pipe,Z,0.031,TRIM,12)
