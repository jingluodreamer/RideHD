extends RefCounted

# Sections run from the nose towards the tail, in metres. Each rigid part
# has one opaque surface with finish data in COLOR and UV2. The rider's
# windscreen has a separate transparent surface on the close-up chassis.
enum { FRAME, REAR_WHEEL, FRONT_WHEEL, STEERING, SWINGARM, FORK }
enum { FAR, ROAD, DETAIL }
enum { RAT, SPORT, SUPER, PATROL }
const Spec = preload("res://bike/models.gd")

const AXLE = 0.315
const REAR = 0.715
const HEAD = Vector3(0, 0.846, -0.483)
const PIVOT = Vector3(0, 0.385, 0.137)
const SIDES = [-1.0, 1.0]

# sRGB albedo, surface roughness, metalness, shader finish ID.
const RUBBER = [Color("1b1c21"), .78, .02, 0]
const VINYL = [Color("29282c"), .62, .05, 0]
const BLACK = [Color("181921"), .37, .42, 0]
const CHARCOAL = [Color("31353a"), .44, .53, 0]
const IRON = [Color("55575a"), .39, .71, 0]
const CAST = [Color("73767b"), .46, .76, 0]
const ALLOY = [Color("bdc3c7"), .29, .78, 0]
const CHROME = [Color("e3e1de"), .18, .89, 0]
const BRONZE = [Color("a58254"), .31, .80, 0]
const GOLD = [Color("df9d3b"), .27, .70, 0]
const IVORY = [Color("f5eedf"), .26, .20, 0]
const STRIPE = [Color("151a21"), .26, .42, 0]
const PLASTIC = [Color("121318"), .64, .07, 0]
const DARK = [Color("050507"), .98, 0., 16]
const LOWER = [Color.WHITE, .254, .29, 19]
const MIRROR = [Color("687c8d"), .231, .69, 20]
const TANK = [Color.WHITE, .216, .36, 18]
const PAINT = [Color.WHITE, .23, .33, 1]
const FAIRING = [Color.WHITE, .22, .32, 2]
const TREAD = [Color("2a292b"), .73, .04, 3]
const SIDEWALL = [Color("242326"), .70, .06, 4]
const BLUE = [Color("044bd6"), .21, .34, 7]
const RED = [Color("e0041b"), .21, .34, 8]
const DISC = [Color("bab6b0"), .34, .84, 9]
const AMBER = [Color("b8570d"), .32, .24, 10]
const GLASS = [Color("182332"), .12, .52, 11]
const PLATE = [Color("bdbcb1"), .71, .07, 12]
const TAIL = [Color.WHITE, .24, .25, 13]
const SEAT = [Color("222125"), .65, .04, 14]
const CAN = [Color("858583"), .35, .76, 15]
const CARBON = [Color("3f4143"), .26, .46, 17]
const COVER = [Color("555a5e"),.30,.77,21]
const REFLECTOR = [Color("851519"),.33,.31,0]
const DAY_LED = [Color("d7f5ff"),.137,.23,22]
const TAIL_LED = [Color("c81716"),.175,.18,23]

var _family: int
var _model: int
var _spec: Dictionary
var _detail: bool
var _far: bool
var _segments: int
var _offset := Vector3.ZERO
var _pos := PackedVector3Array()
var _norm := PackedVector3Array()
var _col := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _idx := PackedInt32Array()
var _windscreen := []
var _color: Color
var _finish: Vector2

func _material(m: Array) -> void:
	_color = m[0]
	_color.a = m[2]
	_finish = Vector2(m[1], m[3])

func _v(p: Vector3, n: Vector3, uv := Vector2.ZERO) -> void:
	_pos.append(p - _offset)
	_norm.append(n)
	_uv.append(uv)
	_col.append(_color)
	_uv2.append(_finish)

func _link(first: int, rings: int, cols: int) -> void:
	# Rings contain a repeated seam vertex for continuous texture coordinates.
	for r in range(rings - 1):
		var start := first + r * cols
		for j in range(start, start + cols - 1):
			_idx.append(j)
			_idx.append(j + cols)
			_idx.append(j + 1)
			_idx.append(j + 1)
			_idx.append(j + cols)
			_idx.append(j + cols + 1)

# Dome the lens over the actual bezel, whether it is circular or a swept
# rectangle. The cap UVs are centred inside the aperture, including raised
# tails. Their X range 2..4 is distinct from the housing's 0..1.
func _lens(first: int, count: int, normal: Vector3, back: bool) -> void:
	var center := Vector3.ZERO
	for j in count:
		center += _pos[first+j]
	center /= count
	var span := Vector2.ZERO
	for j in count:
		var v := _pos[first+j]-center
		span = span.max(Vector2(absf(v.x),absf(v.y)))
	span = span.max(Vector2(.001,.001))
	var depth := minf(.012,minf(span.x,span.y)*.24)
	var start := _pos.size()
	var rings := [1.,.88,.59,.19]
	for r: float in rings:
		for j in count+1:
			var rel := _pos[first+posmod(j if back else -j,count)]-center
			var q := Vector2(rel.x,rel.y)*r/span
			var n := (normal+Vector3(q.x/span.x,q.y/span.y,0.)*(depth*2.)).normalized()
			_v(center+rel*r+normal*depth*(1.-r*r)+_offset,n,q+Vector2(3.,0.))
	_link(start,rings.size(),count+1)
	var last := start+(rings.size()-1)*(count+1)
	for j in range(last+1,last+count-1):
		_idx.append(last)
		_idx.append(j+1)
		_idx.append(j)


func _cap(first: int, count: int, normal: Vector3, back: bool) -> void:
	if _detail and _finish.y==10. and absf(normal.z)>.99:
		_lens(first,count,normal,back)
		return
	var start := _pos.size()
	for j in count:
		_v(_pos[first + j] + _offset, normal, _uv[first + j])
	for j in range(start + 1, start + count - 1):
		_idx.append(start)
		_idx.append(j + 1 if back else j)
		_idx.append(j if back else j + 1)

func _mesh() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _pos
	data[Mesh.ARRAY_NORMAL] = _norm
	data[Mesh.ARRAY_TEX_UV] = _uv
	data[Mesh.ARRAY_TEX_UV2] = _uv2
	data[Mesh.ARRAY_COLOR] = _col
	data[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	if not _windscreen.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_windscreen)
		_windscreen = []
	_pos = PackedVector3Array()
	_norm = PackedVector3Array()
	_col = PackedColorArray()
	_uv = PackedVector2Array()
	_uv2 = PackedVector2Array()
	_idx = PackedInt32Array()
	return mesh

# Round and conical sections. Variable stations let pipes share one smooth skin
# while collars and bolt heads keep crisp end normals.
func _tube(a: Vector3, b: Vector3, radius: float, mat: Array, end := -1.0, steps := 0, caps := true, inside := false) -> void:
	if end < 0.0:
		end = radius
	var n := steps if steps else _segments
	var axis := (b - a).normalized()
	var right := (Vector3.RIGHT if absf(axis.y) > .96 else Vector3.UP).cross(axis).normalized()
	var up := axis.cross(right)
	var start := _pos.size()
	var taper := axis * ((radius - end) / a.distance_to(b))
	_material(mat)
	for r in 2:
		var center := b if r else a
		var size := end if r else radius
		for j in n + 1:
			var u := float(j) / n * (-1.0 if inside else 1.0)
			var out := right * cos(TAU * u) + up * sin(TAU * u)
			_v(center + out * size, (out + taper).normalized() * (-1.0 if inside else 1.0), Vector2(u, r))
	_link(start, 2, n + 1)
	if caps:
		_cap(start, n, -axis, false)
		_cap(start + n + 1, n, axis, true)

func _pipe(path: Array, radius: float, mat: Array, n := 8) -> void:
	var start := _pos.size()
	var up := Vector3.UP
	var initial: Vector3 = (path[1] - path[0]).normalized()
	if absf(initial.y) > .93:
		up = Vector3.RIGHT
	_material(mat)
	for i in path.size():
		var axis: Vector3 = (path[mini(i+1, path.size()-1)] - path[maxi(i-1, 0)]).normalized()
		var right := up.cross(axis).normalized()
		up = axis.cross(right)
		for j in n + 1:
			var angle := TAU * j / n
			var out := right * cos(angle) + up * sin(angle)
			_v(path[i] + out * radius, out)
	_link(start, path.size(), n + 1)

# Lathe the wheel around X. The profile is ordered from the left bead over
# the crown to the right bead. A closed profile can also form an annulus.
func _lathe(profile: Array, mat: Array, n: int, span := .1) -> void:
	var start := _pos.size()
	_material(mat)
	var dirs := PackedVector3Array()
	for j in n + 1:
		var angle := TAU * j / n
		dirs.append(Vector3(0, cos(angle), sin(angle)))
	for r in profile.size():
		var p: Vector2 = profile[r]
		var tangent: Vector2 = (profile[mini(r+1, profile.size()-1)] - profile[maxi(r-1, 0)]).normalized()
		for j in n + 1:
			_v(Vector3(p.x,0,0) + dirs[j] * p.y, dirs[j] * tangent.x - Vector3.RIGHT * tangent.y,
				Vector2(p.x / span, float(j) / n))
	_link(start, profile.size(), n + 1)

func _rim(x: float, radius: float, width: float, depth: float, mat: Array, n: int) -> void:
	# Keep the tyre at 80 stations. The smaller machined rings need fewer
	# subdivisions to reach the same arc length per edge.
	if _detail:
		n = mini(n,64 if radius>.18 else 52)
	var l := x - width * .5
	var r := x + width * .5
	var h := depth * .18
	_lathe([Vector2(l,radius-depth),Vector2(l,radius-h),Vector2(l+h,radius),
		Vector2(r-h,radius), Vector2(r,radius-h),Vector2(r,radius-depth),
		Vector2(r-h,radius-depth),Vector2(l,radius-depth)], mat, n)

func _pow_s(v: float, power: float) -> float:
	return signf(v) * pow(absf(v), power)

func _stations(path: Array, div: int) -> PackedVector4Array:
	var rings := PackedVector4Array()
	for i in path.size() - 1:
		var a: Vector4 = path[maxi(0, i-1)]
		var b: Vector4 = path[i]
		var c: Vector4 = path[i+1]
		var d: Vector4 = path[mini(i+2,path.size()-1)]
		for k in div:
			var u := float(k) / div
			rings.append(b + .5*u*((c-a) + u*((2*a - 5*b + 4*c - d) + u*(-a + 3*b - 3*c + d))))
	rings.append(path.back())
	return rings

# A pressed side panel is defined by longitudinal stations (z, lower edge,
# upper edge, outer x). A rolled return at either edge catches the light
# independently of the face. Profile coordinates are shared with the paint.
func _panel(s: float, sections: Array, mat: Array, depth := .065, sweep := .0) -> void:
	var stations := _stations(sections,3 if _detail else 1)
	var profile := PackedVector2Array([Vector2(.65,.0),Vector2(.284,.04),
		Vector2(.121,.143),Vector2(.017,.394),Vector2(.0,.59),
		Vector2(.032,.788),Vector2(.133,.924),Vector2(.28,.983),
		Vector2(.51,1.),Vector2(.91,.932),Vector2(1.,.241)])
	if not _detail:
		profile = PackedVector2Array([Vector2(.68,.0),Vector2(.13,.12),Vector2(0.,.58),
			Vector2(.11,.91),Vector2(.54,1.),Vector2(1.,.675)])
	if s<0.:
		profile.reverse()
	var n := profile.size()
	var start := _pos.size()
	_material(mat)
	for i in stations.size():
		var q := stations[i]
		var delta := stations[mini(i+1,stations.size()-1)]-stations[maxi(i-1,0)]
		var u := (q.x-stations[0].x)/(stations[-1].x-stations[0].x)
		for j in n+1:
			var p := profile[j%n]
			var across := profile[(j+1)%n]-profile[j-1]
			var tangent := Vector3(s*(sweep*across.y-depth*across.x),(q.z-q.y)*across.y,0.)
			var along := Vector3(s*delta.w,lerpf(delta.y,delta.z,p.y),delta.x)
			var x := q.w-depth*p.x+sweep*(p.y-.5)
			_v(Vector3(s*x,lerpf(q.y,q.z,p.y),q.x),tangent.cross(along).normalized(),Vector2(u,p.y*2.-1.))
	_link(start,stations.size(),n+1)
	_cap(start,n,Vector3.FORWARD,false)
	_cap(start+(stations.size()-1)*(n+1),n,Vector3.BACK,true)

# Sweep a bevelled lamp along its actual housing. Each point carries
# x, y, z and the local half-height. U follows the lens from centre to tip.
func _light_bar(s: float, path: Array, mat: Array, depth: float) -> void:
	var stations := _stations(path,3 if _detail else 1)
	var start := _pos.size()
	var n := 12 if _detail else 6
	_material(mat)
	for i in stations.size():
		var q := stations[i]
		var delta := stations[mini(i+1,stations.size()-1)]-stations[maxi(i-1,0)]
		var along := Vector3(delta.x*s,delta.y,delta.z).normalized()
		var across := Vector3.UP.cross(along).normalized()
		var up := along.cross(across)
		for j in n+1:
			var a := TAU*j/n
			var v := _pow_s(sin(a),.58)
			var out := across*_pow_s(cos(a),1.42)+up*_pow_s(sin(a),1.42)
			var p := Vector3(q.x*s,q.y,q.z)+up*(q.w*v)+across*(depth*_pow_s(cos(a),.58))
			_v(p,out.normalized(),Vector2(float(i)/(stations.size()-1),v))
	_link(start,stations.size(),n+1)
	_cap(start,n,Vector3.LEFT*s,false)
	_cap(start+(stations.size()-1)*(n+1),n,Vector3.RIGHT*s,true)

# Sweep a rounded section along a strut. Each vector contains z, centre Y,
# half width, half height. Derive normals from the curved neighbouring sections.
func _shell(path: Array, mat: Array, power := .72, offset := Vector3.ZERO, taper := 0., steps := 0, subdiv := 0) -> void:
	var n := steps if steps else (24 if _detail else (8 if _far else 12))
	var rings := _stations(path,subdiv if subdiv else (3 if _detail else 1))
	var profile := PackedVector2Array()
	for j in n:
		var angle := TAU * j / n
		var y := _pow_s(sin(angle), power)
		profile.append(Vector2(_pow_s(cos(angle),power) * (1.0 + y*taper),y))
	var start := _pos.size()
	_material(mat)
	for r in rings.size():
		var q := rings[r]
		var slope := rings[mini(r+1,rings.size()-1)] - rings[maxi(r-1,0)]
		var t := (q.x - rings[0].x)/(rings[-1].x - rings[0].x)
		for j in n + 1:
			var dir := profile[j % n]
			var delta := profile[(j+1) % n] - profile[j-1]
			var along := Vector3(slope.z*dir.x,slope.y+slope.w*dir.y,slope.x)
			var normal := Vector3(q.z*delta.x, q.w*delta.y,0).cross(along).normalized()
			_v(offset + Vector3(dir.x*q.z, q.y+dir.y*q.w, q.x),normal, Vector2(t,dir.y))
	_link(start, rings.size(), n + 1)
	_cap(start, n, Vector3.FORWARD, false)
	_cap(start + (rings.size()-1) * (n+1), n, Vector3.BACK, true)

func _spar(a: Vector3, b: Vector3, thickness: float, start_width: float, end_width: float, mat: Array, across := Vector3.RIGHT) -> void:
	var axis := (b-a).normalized()
	var vertical := axis.cross(across).normalized()
	var right := vertical.cross(axis)
	var n := 8 if _detail else 6
	var first := _pos.size()
	_material(mat)
	for k in 2:
		var width := end_width if k else start_width
		var center := b if k else a
		for j in n + 1:
			var v := (j+.5)*TAU/n
			var x := _pow_s(cos(v),.42)
			var y := _pow_s(sin(v),.42)
			var normal := right * _pow_s(cos(v),1.58) + vertical * _pow_s(sin(v),1.58)
			_v(center + right*x*thickness + vertical*y*width,normal.normalized(), Vector2(x,k))
	_link(first, 2, n + 1)
	_cap(first, n, -axis, false)
	_cap(first + n + 1, n, axis, true)

func _wheel(front: bool) -> void:
	var w := .062 if front else (.092 if _family == RAT else .099)
	if _model in [Spec.PICO,Spec.ZYX_250,Spec.GRANDE]:
		w *= .83
	elif not front and _family!=PATROL:
		w = .108 if _model in [Spec.SWALLOW,Spec.VIPERA,Spec.SUPER_SPORT] else .103
	var n := 80 if _detail else (16 if _far else 36)
	if _far:
		_lathe([Vector2(-w*.84, .203), Vector2(-w,.28),Vector2(0,AXLE),
			Vector2(w,.28),Vector2(w*.84,.203),Vector2(-w*.84,.203)], RUBBER, n)
		_tube(Vector3(-w*.62,0,0),Vector3(w*.62,0,0), .21, CHARCOAL,-1.,n)
		return
	# A convex cross-section keeps the tread in contact as the bike banks.
	var profile := []
	var steps := 18 if _detail else 10
	var drop := .068 if not front else .052
	for j in steps+1:
		var a := lerpf(-1.27,1.27, float(j)/steps)
		profile.append(Vector2(w*sin(a), AXLE - (1.-cos(a))*drop))
	_lathe(profile, TREAD, n, w)
	var bead := w * .78
	for s: float in SIDES:
		var side := [Vector2(s*bead,.207),Vector2(s*(bead+.009),.222),
			Vector2(s*w*.985,.242),Vector2(s*w,AXLE-.84*drop),Vector2(s*w*.955,AXLE-.704*drop)]
		if s > 0.:
			side.reverse()
		_lathe(side, SIDEWALL, n, w)
	# A deep channel, machined edge, contrasting rim tape and directional spokes.
	_lathe([Vector2(-bead,.223),Vector2(-bead+.012,.216),Vector2(bead-.012,.216),
		Vector2(bead,.223),Vector2(bead,.205),Vector2(0,.196),Vector2(-bead,.205),
		Vector2(-bead,.223)], BLACK, n)
	var satin: Array = [CHARCOAL,CAST,BRONZE,IVORY,PAINT][_spec.rim]
	var accent := CHROME if _spec.rim in [Spec.COLOR,Spec.SILVER] else PAINT
	for s: float in SIDES:
		_rim(s*bead,.221,.009,.013,satin,n)
		if _detail:
			_rim(s*(bead+.004),.217,.004,.0035,accent,n)
	var spokes: int = _spec.arms
	for k in spokes:
		var angle := TAU*k/spokes
		var axis := Vector3(0,cos(angle),sin(angle))
		var perp := Vector3.RIGHT.cross(axis)
		var y_branch := _model in [Spec.SWALLOW,Spec.SPORT_450,Spec.VIPERA,Spec.ASSASSINO,Spec.VAMPIRO,Spec.ZYX_750]
		var width := .027 if spokes==3 else (.012 if spokes>5 else .017)
		var hub := axis*.035
		var bend := -.009 if _model in [Spec.KILLER,Spec.M10] else .016
		var elbow := axis*.117+perp*bend
		var tip := axis*.208-perp*bend
		_spar(hub,elbow,.024,width*1.42,width,satin)
		_spar(elbow-axis*.012,tip,.024,width,width*.78,satin)
		if y_branch:
			_spar(elbow-axis*.003,tip+perp*.063,.021,width*.73,width*.51,satin)
		if _detail:
			for s: float in SIDES:
				var flat := Vector3.RIGHT*(s*.0236)
				_spar(flat+hub,flat+elbow,.0024,.007,.005,IRON)
				_spar(flat+elbow,flat+tip,.002,.005,.0025,CAST)
	_tube(Vector3(-w,0,0),Vector3(w,0,0),.057,IRON,-1.,n >> 1)
	for s: float in SIDES:
		var x := s*(.075 if front else (.119 if s<0. else .104))
		var sprocket := not front and s < 0.
		var radius := .151 if front else (.106 if sprocket else .114)
		var hub := Vector3(x,0,0)
		_tube(hub*.7,hub*1.07,.048,CHARCOAL,-1.,n >> 1)
		_tube(hub*1.05,hub*1.12,.029,ALLOY,-1.,n >> 1)
		_rim(x,radius,.007,.026,BRONZE if sprocket else DISC,n)
		for i in 6:
			var a := TAU*i/6.
			var dir := Vector3(0,cos(a),sin(a))
			var bolt := hub + dir*(radius-.027)
			_spar(hub + dir*.035,bolt+dir*.008,.006,.018,.014,IRON if sprocket else BLACK)
			if _detail:
				_tube(bolt,bolt+Vector3.RIGHT*s*.01,.006,BRONZE if front else ALLOY,-1.,8)
				if sprocket:
					for tooth in 6:
						var tooth_angle := a + TAU*tooth/36.
						var center := hub + Vector3(0,cos(tooth_angle),sin(tooth_angle))*radius
						_tube(center-Vector3.RIGHT*.004,center+Vector3.RIGHT*.004,.007,IRON,-1.,5)
		if _detail:
			_rim(x, radius-.026,.009,.004, CAST, n)
			_rim(x, radius-.002,.008,.0025, ALLOY, n)

func _saddle() -> void:
	var lift: float = _spec.rise
	var reach: float = _spec.reach
	var tail := Vector3(0,lift,reach)
	var end := .827+reach
	var high := .941+lift
	var tour: bool = _spec.shell==Spec.TOUR
	var wide := .019 if tour else 0.
	# The seat pocket and the saddle pivot are fixed to the original pose.
	_shell([Vector4(.007,.709,.109,.037),Vector4(.14,.692,.139,.069),
		Vector4(.29,.704,.151,.063),Vector4(.413,.761,.145,.078),
		Vector4(.53,.82+lift*.62,.136,.079),Vector4(.652+reach*.55,.862+lift,.125,.067),
		Vector4(end-.014,high-.056,.073,.018)],CARBON,.49,Vector3.ZERO,.14)
	_shell([Vector4(.016,.821,.083,.013),Vector4(.064,.788,.136,.032),
		Vector4(.155,.765,.153,.035),Vector4(.25,.765,.168,.032),
		Vector4(.326,.784,.165,.037),Vector4(.394,.827,.149,.048),
		Vector4(.437,.867+lift*.24,.133,.041),Vector4(.459,.884+lift*.35,.114,.017)],SEAT,.64)
	# Load-bearing wedge under the rider, flush join with the raised cowl.
	_shell([Vector4(.025,.707,.115,.036),Vector4(.132,.714,.148,.039),
		Vector4(.244,.723,.168,.035),Vector4(.35,.766,.175,.047),
		Vector4(.458,.843+lift*.37,.171,.084),Vector4(.536,.891+lift*.72,.162+wide,.092),
		Vector4(.63+reach*.45,high-.031,.155+wide,.074),
		Vector4(end-.095,high-.009,.144+wide,.051),Vector4(end-.028,high+.004,.121,.03),
		Vector4(end,high+.008,.092,.014)],TAIL,.52,Vector3.ZERO,.17)
	if tour:
		_shell([Vector4(.46,.923,.118,.03),Vector4(.514,.963,.158,.042),
			Vector4(.742,.982,.151,.043),Vector4(.836,.973,.112,.02)],SEAT,.59,tail)
	else:
		_shell([Vector4(.42,.861,.117,.034),Vector4(.482,.922+lift*.6,.139,.052),
			Vector4(.53,.954+lift*.82,.13,.057),Vector4(.607+reach*.23,high+.021,.121,.046),
			Vector4(end-.083,high+.011,.114,.029),Vector4(end-.015,high+.012,.078,.014)],TAIL,.69)
	# Undertray and inset lamp frame. Leave a clean, exposed rear slick.
	_shell([Vector4(end-.197,high-.094,.098,.032),Vector4(end-.131,high-.069,.131,.039),
		Vector4(end-.061,high-.05,.132,.04),Vector4(end-.01,high-.035,.114,.035),
		Vector4(end+.009,high-.033,.093,.019)],BLACK,.48,Vector3.ZERO,.22)
	for s: float in SIDES:
		var low := high-(.069 if _spec.tail==Spec.BLADE else .05)
		var gap := .003 if _spec.tail in [Spec.BAR,Spec.SINGLE] else .014
		_light_bar(s,[Vector4(gap,low,end+.014,.009),Vector4(.054,low+.007,end+.016,.012),
			Vector4(.098,high-.032,end+.004,.012),Vector4(.13,high-.017,end-.024,.005)],TAIL_LED,.008)
		if _far:
			continue
		_pipe([Vector3(s*.131,.801,.062),Vector3(s*.152,.784,.158),
			Vector3(s*.167,.779,.247),Vector3(s*.163,.8,.327),
			Vector3(s*.147,.849,.393),Vector3(s*.131,.902+lift*.16,.439)],.0023,CHARCOAL,6)
		_panel(s,[Vector4(.324,.731,.741,.169),Vector4(.414,.747,.794,.17),
			Vector4(.519,.79+lift*.72,.838+lift*.75,.158),
			Vector4(end-.124,high-.109,high-.072,.147),
			Vector4(end-.052,high-.058,high-.05,.141)],CARBON,.038,.008)
		if _spec.tail in [Spec.PAIR,Spec.BLADE,Spec.CIRCLES]:
			_light_bar(s,[Vector4(.036,low-.011,end+.013,.003),
				Vector4(.084,low+.001,end+.006,.005),Vector4(.112,high-.044,end-.009,.003)],TAIL_LED,.004)
		if _detail:
			_socket(Vector3(s*.169,.766,.389),s,.0064)
			_socket(Vector3(s*.152,.829+lift*.78,.571),s,.0056)
			for j in 3:
				var p := Vector3(s*(.120-.004*j),high-.011+j*.006,end-.125+.018*j)
				_spar(p,p+Vector3(s*.019,.011,.019),.003,.005,.003,CHARCOAL)
	if _family==PATROL:
		var base := Vector3(0,.574,1.008)
		_spar(Vector3(0,.813,.761),base,.081,.026,.013,PLASTIC)
		var a := Vector3(0,.738,.915)
		var b := Vector3(0,.619,.997)
		_spar(a,b,.103,.006,.006,BLACK)
		_spar(a+Vector3.BACK*.008,b+Vector3.BACK*.008,.095,.003,.003,PLATE)

func _exhaust(s: float, upper := false) -> void:
	var start := Vector3(.218*s,.302,.357)
	var finish := Vector3(.247*s,.501,.872)
	var size := .065
	var surface := CAN
	match _spec.exhaust:
		Spec.LOW_PAIR:
			start = Vector3(s*.217,.225,.306)
			finish = Vector3(s*.232,.339,.942)
			size = .067
		Spec.DOUBLE:
			var height := .092 if upper else 0.
			start = Vector3(.236,.258+height,.377)
			finish = Vector3(.261,.403+height,.783)
			if _model == Spec.ASSASSINO:
				finish += Vector3(0,.102,-.042)
			size = .044
			surface = CARBON if _model == Spec.ASSASSINO else IRON
		Spec.UNDERSEAT:
			start = Vector3(s*.164,.606,.483)
			finish = Vector3(s*.146,.808,.923)
			size = .053
			surface = CARBON
		Spec.TWINS:
			if _family != PATROL:
				start += Vector3(0,.042,.044)
				finish += Vector3(0,.103,-.004)
				surface = CARBON if _model == Spec.VAMPIRO else CAN
		Spec.HIGH:
			start += Vector3(.001,.082,.074)
			finish += Vector3(.004,.141,-.04)
			size = .053
			surface = CARBON
		Spec.SHORT:
			start = Vector3(.208,.338,.385)
			finish = Vector3(.242,.511,.706)
			size = .044 if _model == Spec.PICO else .062
			surface = BLACK if _model == Spec.PICO else CAN
		Spec.RACE_CAN:
			start = Vector3(.211,.281,.39)
			finish = Vector3(.242,.525,.709)
			size = .068
			surface = CARBON if _model==Spec.SUPER_SPORT else CAN
	if _far:
		_tube(start,finish,size,CAST,-1.,8)
		_tube(finish,finish+(finish-start)*.08,size*.58,BLACK,-1.,8)
		return
	# Exhaust collector bends pass inside the rearsets before rising to the can.
	var bend := Vector3(.182*s,.231,.267)
	var tube := size*.48
	if _model==Spec.ZYX_250:
		# Route behind the belly panel, then come up through the gap between
		# its trailing edge and the rearset, without piercing the paint.
		bend = Vector3(.178,.268,.267)
		var throat := Vector3(.091,.246,.069)
		_tube(Vector3(.049,.187,-.09),throat,.033,BRONZE,.044,14)
		_tube(throat,Vector3(.131,.267,.183),.044,IRON,tube,14)
		_pipe([Vector3(.114,.261,.154),Vector3(.131,.267,.182),bend,
			Vector3(.19,.278,.303),Vector3(.204,.326,.377),start],tube,CAST,14)
		if _detail:
			_tube(Vector3(.13,.267,.18),Vector3(.144,.267,.204),tube+.003,ALLOY,-1.,12)
	else:
		var mid := start.lerp(bend,.51)-Vector3(.009*s,.009,0.)
		_pipe([Vector3(.065*s,.189,-.054),Vector3(.118*s,.187,.091),
			Vector3(.161*s,.205,.175),bend,mid,start],tube,CAST,10)
		if _detail:
			for j in 4:
				var d := start-bend
				var p := bend.lerp(start,.14+j*.178)-Vector3(.007*s,.007,0.)
				_tube(p,p+d*.021,tube+.0025,BRONZE,-1.,16,false)
	if _model==Spec.PICO:
		_tube(Vector3(.096,.191,-.11),Vector3(.162,.199,.12),.031,BRONZE,.069)
		_tube(Vector3(.162,.199,.12),bend,.069,IRON,tube)
	if _spec.exhaust in [Spec.RACE_CAN,Spec.HIGH]:
		_race_can(start,finish,size,surface)
	else:
		_silencer(start,finish,size,surface,s,upper)

# Tapered titanium race can. Slightly flattened on the inner face to
# leave space for the swingarm and riveted to an independent heat shield.
func _race_can(start: Vector3, finish: Vector3, radius: float, mat: Array) -> void:
	var axis := finish-start
	var dir := axis.normalized()
	var up := dir.cross(Vector3.RIGHT).normalized()
	var right := up.cross(dir)
	var first := _pos.size()
	var n := 32 if _detail else 12
	var rings := [Vector3(-.057,.49,.51),Vector3(.03,.698,.702),
		Vector3(.108,.855,.94),Vector3(.176,.89,1.091),Vector3(.56,.874,1.079),
		Vector3(.803,.815,1.026),Vector3(.881,.782,.963),Vector3(.942,.754,.804),
		Vector3(1.,.684,.671),Vector3(1.021,.656,.658)]
	_material(mat)
	for k in rings.size():
		var section:Vector3=rings[k]
		var c := start+axis*section.x
		var slope:Vector3=rings[mini(k+1,rings.size()-1)]-rings[maxi(0,k-1)]
		for j in n+1:
			var a := TAU*j/n
			var p := right*(cos(a)*section.y)+up*(sin(a)*section.z)
			var out := right*cos(a)*section.z+up*sin(a)*section.y
			var cone := radius*(slope.y*cos(a)*cos(a)+slope.z*sin(a)*sin(a))/(slope.x*axis.length())
			_v(c+p*radius,(out-dir*cone).normalized(),Vector2(float(j)/n,section.x))
	_link(first,rings.size(),n+1)
	var end := start+axis*1.022
	_tube(end-axis*.043,end,radius*.70,IRON,radius*.68,n,false)
	_tube(end,end+dir*.006,radius*.68,ALLOY,radius*.635,n,false)
	_tube(end+dir*.006,end+dir*.007,radius*.635,CHROME,radius*.589,n,false)
	_tube(end+dir*.007,end-dir*.051,radius*.59,BLACK,radius*.529,n,false,true)
	_tube(end-dir*.053,end-dir*.051,radius*.559,DARK,-1.,n)
	var anchor := start+axis*.558+up*(radius*.98)
	var upper := Vector3(.134,.756,.371)
	_spar(upper,anchor,.016,.032,.021,CHARCOAL)
	_spar(Vector3(.154,.582,.229),anchor,.015,.027,.019,IRON)
	_tube(anchor-right*.017,anchor+right*.019,.014,CAST,-1.,10)
	if not _detail:
		return
	for k in [3,4,5]:
		var sec:Vector3=rings[k]
		var center:=start+axis*sec.x
		var half := .013 if k==4 else .006
		var rim := _pos.size()
		_material(IRON if k==4 else BRONZE)
		for step:float in [-half,half]:
			for j in n+1:
				var a := TAU*j/n
				var p := right*(cos(a)*sec.y)+up*(sin(a)*sec.z)
				_v(center+dir*step+p*(radius+.0025),p.normalized())
		_link(rim,2,n+1)
		for j in 6:
			var a := TAU*j/6.
			var p := right*(cos(a)*sec.y)+up*(sin(a)*sec.z)
			_tube(center+p*(radius+.002),center+p*(radius+.005),.003,ALLOY,-1.,6)
	var f := start+right*.059
	_spar(f+axis*.224,f+axis*.771,.003,.035,.026,CARBON,right)
	for k:float in [.274,.462,.585,.689]:
		var p := f+axis*k+right*.003
		_spar(p-up*.014-dir*.009,p+up*.014+dir*.009,.0015,.005,.005,IRON,right)
	_socket(anchor+right*.021,1.,.008)

func _silencer(start: Vector3, finish: Vector3, size: float, surface: Array, side: float, upper: bool) -> void:
	var axis := finish-start
	var dir := axis.normalized()
	var n := 28 if _detail else 12
	var rim := IRON if _model in [Spec.KILLER,Spec.RAVEN,Spec.ASSASSINO] else CHROME
	_tube(start-axis*.067,start+axis*.084,size*.5,IRON,size,n)
	_tube(start+axis*.072,finish-axis*.03,size,surface,-1.,n,false)
	_tube(finish-axis*.045,finish,size,rim,size*.90,n,false)
	_tube(finish,finish+axis*.044,size*.90,IRON,size*.69,n,false)
	_tube(finish+axis*.044,finish+axis*.06,size*.69,rim,size*.60,n,false)
	_tube(finish+axis*.06,finish+axis*.061,size*.60,IRON,size*.52,n,false)
	if _detail:
		_tube(finish+axis*.06,finish+axis*.066,size*.54,CHARCOAL,size*.49,24,false)
		_tube(finish+axis*.066,finish+axis*.01,size*.49,BLACK,size*.43,24,false,true)
	_tube(finish+axis*.061,finish-axis*.055,size*.52,DARK,size*.48,20,false,true)
	_tube(finish-axis*.06,finish-axis*.047,size*.49,DARK,-1.,18)
	if _spec.exhaust==Spec.UNDERSEAT:
		_spar(_subframe_end(side),start+axis*.28,.017,.028,.029,IRON)
		_spar(_subframe_end(side),start+axis*.76,.018,.022,.025,CHARCOAL)
	elif _spec.exhaust!=Spec.DOUBLE or upper:
		var lug := start+axis*.53+Vector3(0,size-.004,0)
		var rail := Vector3(side*.121,.68,.15)
		var front_pin := rail.lerp(_subframe_end(side),.32)
		var back_pin := rail.lerp(_subframe_end(side),.68)
		_spar(front_pin,lug,.011,.023,.017,IRON)
		_spar(back_pin,lug,.012,.019,.017,IRON)
		if _detail:
			for pin: Vector3 in [front_pin,back_pin]:
				var bolt := pin+Vector3.RIGHT*side*.027
				_tube(pin,bolt,.017,CAST)
				_tube(bolt,bolt+Vector3.RIGHT*side*.003,.008,ALLOY,-1.,6)
		_tube(lug-Vector3.RIGHT*.023,lug+Vector3.RIGHT*.023,.017,ALLOY,-1.,6)
		if _detail:
			_tube(lug+Vector3.RIGHT*side*.022,lug+Vector3.RIGHT*side*.026,.008,IRON,-1.,6)
	if not _detail:
		return
	for t: float in [.082,.517,.912]:
		_tube(start+axis*t,start+axis*(t+.025),size+.0024,ALLOY,-1.,n,false)
		_tube(start+axis*(t-.004),start+axis*t,size+.004,IRON,-1.,n,false)
		_tube(start+axis*(t+.026),start+axis*(t+.03),size+.004,IRON,-1.,n,false)
		var radial := dir.cross(Vector3.UP).normalized()*side
		for j in 6:
			var out := radial.rotated(dir,TAU*j/6.)
			var p := start+axis*(t+.012)+out*(size+.001)
			_tube(p,p+out*.004,.004,CHROME,-1.,6)
	if _model == Spec.KILLER:
		var out := Vector3.RIGHT.slide(dir).normalized()
		_spar(start+out*size+axis*.16,start+out*size+axis*.81,.003,.021,.021,CAST,out)
		for j in 10:
			var hole := start+axis*(.192+j*.064)+out*(size+.001)
			_tube(hole,hole+out*.003,.009,DARK,-1.,8)

func _swingarm() -> void:
	# Deep bridge castings straddle the tyre. Keep the final drive on
	# the left and the brake caliper on the right of the wheel.
	for s: float in SIDES:
		var left := s<0.
		var width := .178 if left else .166
		var eye := Vector3(s*width,AXLE,REAR)
		var pivot := PIVOT+Vector3(s*.146,0,0)
		if _far:
			_spar(pivot,eye,.026,.076,.032,IRON)
			continue
		var satin := IRON if _family==SUPER else CAST
		_panel(s,[Vector4(.132,.342,.426,.166),Vector4(.224,.299,.443,width+.013),
			Vector4(.332,.269,.435,width+.018),Vector4(.471,.253,.405,width+.015),
			Vector4(.612,.259,.361,width+.012),Vector4(.719,.271,.351,width+.009),
			Vector4(.745,.289,.337,width)],satin,.048)
		_panel(s,[Vector4(.206,.363,.381,width+.015),Vector4(.272,.329,.401,width+.019),
			Vector4(.429,.309,.379,width+.022),Vector4(.557,.307,.341,width+.017),
			Vector4(.62,.319,.325,width+.012)],CARBON,.021)
		_spar(pivot+Vector3(s*.018,-.024,.045),eye+Vector3(s*.008,-.039,-.111),.016,.021,.011,CHARCOAL)
		_spar(pivot+Vector3(s*.029,.056,.12),eye+Vector3(s*.017,.058,-.232),.006,.008,.004,IRON)
		_tube(Vector3(0,AXLE,REAR),eye,.025,CHARCOAL)
		_tube(eye-Vector3.RIGHT*(.025*s),eye+Vector3.RIGHT*(.012*s),.039,satin)
		_spar(eye+Vector3(s*.009,0,-.087),eye+Vector3(s*.009,0,.026),.006,.028,.029,CHARCOAL)
		_tube(eye,eye+Vector3.RIGHT*(s*.019),.026,ALLOY,-1.,14)
		_socket(eye+Vector3.RIGHT*(s*.019),s,.018)
		if not left:
			var caliper := Vector3(.115,.231,.635)
			_spar(caliper+Vector3(0,.024,-.044),caliper+Vector3(0,-.037,.047),.023,.027,.021,BRONZE)
			_spar(caliper,eye,.014,.024,.033,IRON)
			_pipe([pivot+Vector3(0,.047,0),eye+Vector3(0,.091,-.315),eye+Vector3(.003,.059,-.14),
				eye+Vector3(.018,-.038,-.049),caliper],.0045,RUBBER,6)
		if not _detail:
			continue
		var axle := eye+Vector3(.014*s,-.024,-.048)
		for j in 8:
			var notch := axle+Vector3.BACK*(j*.005)
			_spar(notch,notch+Vector3.UP*(.009 if j%4==0 else .005),.0015,.001,.001,ALLOY)
		_tube(eye+Vector3(.008*s,.003,.028),eye+Vector3(.008*s,.003,.058),.005,ALLOY,-1.,6)
		var bobbin := eye+Vector3(.001*s,-.054,-.024)
		_tube(bobbin,bobbin+Vector3.RIGHT*(s*.022),.009,BLACK,.016)
		_tube(bobbin+Vector3.RIGHT*(s*.022),bobbin+Vector3.RIGHT*(s*.026),.014,BRONZE)
		_spar(eye,bobbin,.012,.02,.017,IRON)
		for step in 3:
			_socket(eye+Vector3(s*.019,.017-.007*step,-.22+.044*step),s,.0054)
	_tube(Vector3(-.17,PIVOT.y,PIVOT.z),Vector3(.17,PIVOT.y,PIVOT.z),.044,CHARCOAL)
	if _far:
		return
	_hugger()
	_chain()

func _hugger() -> void:
	# Arc sampled around the rear axle so compression leaves clearance at
	# the tread. Flared edges end in two bolted stays, clear of the chain.
	var n := 18 if _detail else 9
	var rows := 14 if _detail else 6
	var rim := []
	var first := _pos.size()
	_material(CARBON)
	for k in rows+1:
		var u := float(k)/rows
		for j in n+1:
			var v := 1.-2.*j/n
			var angle := lerpf(-1.261,.327-.244*v*v,u)
			var radial := Vector3(0,cos(angle),sin(angle))
			var outer := Vector3.RIGHT*v
			var pos := Vector3(0,AXLE,REAR)+radial*(.348-.042*v*v-.025*pow(v,8.))
			pos += outer*(.127-.016*u*u)
			_v(pos,(radial+outer*.92).normalized(),Vector2(v,u))
			if k==rows:
				rim.append(pos)
	_link(first,rows+1,n+1)
	if _detail:
		_pipe(rim,.0032,CHARCOAL,6)
	for s:float in SIDES:
		var root := Vector3(s*.149,.422,.384)
		var cap := Vector3(s*.119,.567,.56)
		_spar(root,cap,.008,.045,.029,CARBON)
		_spar(Vector3(s*.15,.397,.473),cap,.008,.034,.027,CARBON)
		if _detail:
			_socket(root+Vector3(s*.013,0,.045),s,.0085)

func _chain() -> void:
	var lower := Vector3(-.119,.205,.715)
	var upper := Vector3(-.119,.425,.715)
	var neck := Vector3(-.119,.353,.034)
	for p: Vector3 in [lower,upper]:
		var q := neck+Vector3.UP*(-.052 if p==lower else .052)
		_spar(p,q,.009,.007,.007,IRON)
		if _detail:
			var step := (q-p)/40.
			for k in 40:
				var pin := p+step*k
				var edge := pin-Vector3.RIGHT*(.009 if k%2 else .012)
				_spar(edge-step*.21,edge+step*1.21,.0017,.006,.006,BRONZE if k%2 else CAST)
				_tube(pin-Vector3.RIGHT*.015,pin+Vector3.RIGHT*.011,.0038,ALLOY,-1.,6)
	_spar(Vector3(-.132,.452,.218),Vector3(-.131,.452,.684),.023,.016,.009,CARBON)
	if _detail:
		for k in 21:
			var angle := PI*k/20.
			var radial := Vector3(0.,cos(angle),sin(angle))
			var pin := Vector3(-.119,AXLE,REAR)+radial*.11
			_tube(pin-Vector3.RIGHT*.014,pin+Vector3.RIGHT*.008,.0046,BRONZE,-1.,6)
		_spar(Vector3(-.143,.229,.47),Vector3(-.121,.176,.642),.008,.011,.018,CARBON)

# Lower fork, mudguard and calipers follow the wheel. The upper stanchions and
# the bars follow the sprung mass, sliding on the same inclined steering axis.
func _fork(upper: bool) -> void:
	var axis := (HEAD - Vector3(0, AXLE, -REAR)).normalized()
	for s: float in SIDES:
		var root := Vector3(s*.105,AXLE,-REAR)
		if _far:
			if not upper:
				_tube(root, root+axis*.71,.025,ALLOY)
			continue
		if upper:
			var fork_coat := GOLD if _family==SUPER or _model in [Spec.SWALLOW,Spec.ZYX_750] else ALLOY
			_tube(root+axis*.172,root+axis*.657,.022,CHROME)
			_tube(root+axis*.451,root+axis*.683,.027,fork_coat)
			_tube(root+axis*.668,root+axis*.692,.029,BLACK)
			_tube(root+axis*.691,root+axis*.699,.019,BRONZE,-1.,6)
			continue
		_tube(root-axis*.034,root+axis*.291,.024,CAST,.03)
		_tube(root+axis*.272,root+axis*.306,.032,BLACK)
		_tube(root+axis*.304,root+axis*.311,.027,IRON)
		_tube(Vector3(0,AXLE,-REAR),root + Vector3.RIGHT*(s*.031),.03,IRON)
		_tube(root,root+Vector3.RIGHT*(s*.04),.021,ALLOY,-1.,6)
		# Deep moulded mudguard skirts bridge the axle mount to the arch.
		_panel(s,[Vector4(-.819,.594,.628,.088),Vector4(-.751,.537,.662,.099),
			Vector4(-.693,.463,.674,.119),Vector4(-.646,.435,.666,.125),
			Vector4(-.595,.51,.648,.12),Vector4(-.524,.587,.594,.079)],PAINT,.024,-.031)
		if _detail:
			_panel(s,[Vector4(-.717,.518,.532,.122),Vector4(-.661,.453,.553,.139),
				Vector4(-.606,.531,.576,.127),Vector4(-.569,.585,.591,.099)],CARBON,.014,-.007)
			for pin in [Vector3(s*.139,.492,-.66),Vector3(s*.13,.548,-.619)]:
				_socket(pin,s,.0055)
		var caliper := root+Vector3(-s*.018,.022,.134)
		_spar(caliper-Vector3(0,.054,0),caliper+Vector3(0,.058,-.024),.034,.033,.037,BRONZE)
		_spar(root+Vector3(0,.038,.013),caliper,.014,.028,.032,CAST)
		if _detail:
			var guard := root+Vector3(.027*s,.056,.082)
			_spar(guard,guard+Vector3(0,.121,.042),.006,.024,.032,CARBON)
			_socket(guard+Vector3(s*.007,.028,.012),s,.0075)
			_socket(guard+Vector3(s*.007,.09,.03),s,.0075)
		if _detail:
			for i in 2:
				var p := caliper+Vector3(0,-.019+.044*i,-.014*i)
				_tube(p,p+Vector3.RIGHT*s*.04,.019,BRONZE)
				_tube(p+Vector3.RIGHT*s*.04,p+Vector3.RIGHT*s*.044,.008,IRON,-1.,6)
			_pipe([caliper+Vector3(0,.046,0),root+Vector3(.016*s,.164,.135),
				root+Vector3(.013*s,.305,.169),root+Vector3(0,.492,.241)],.0045,RUBBER,6)
			_tube(root+Vector3(0,.157,.075),root+Vector3(.016*s,.157,.075),.01,ALLOY,-1.,6)
	if upper:
		_controls()
		return
	# The arch leaves room above the crown at full compression.
	_shell([Vector4(-.955,.532,.055,.008),Vector4(-.902,.59,.078,.016),
		Vector4(-.805,.641,.09,.024),Vector4(-.708,.655,.098,.022),
		Vector4(-.609,.639,.093,.021),Vector4(-.501,.565,.077,.013),
		Vector4(-.458,.517,.055,.009)],PAINT,.73,Vector3.ZERO,-.16)

func _controls() -> void:
	_spar(Vector3(-.122,.918,-.46),Vector3(.122,.918,-.46),.044,.017,.017,IRON,Vector3.BACK)
	_spar(Vector3(-.126,.812,-.502),Vector3(.126,.812,-.502),.045,.015,.015,CHARCOAL,Vector3.BACK)
	for s: float in SIDES:
		var hand := Vector3(.342*s,.96,-.43)
		var bar := Vector3(.091*s,.921,-.458)
		var out := Vector3(.97*s,-.085,.224).normalized()
		_tube(bar,hand-out*.113,.015,CHARCOAL)
		_tube(hand-out*.127,hand+out*.083,.014,ALLOY)
		_tube(hand-out*.064,hand+out*.061,.019,RUBBER)
		if _far:
			continue
		_tube(hand-out*.102,hand-out*.064,.031,CHARCOAL)
		_tube(hand-out*.069,hand-out*.062,.028,BLACK)
		_tube(hand+out*.061,hand+out*.084,.023,BLACK)
		var hinge := hand-out*.098+Vector3(0,.006,-.038)
		_spar(hinge+Vector3(0,0,.037),hinge,.016,.02,.012,IRON)
		_pipe([hinge,hinge+out*.05+Vector3(0,0,-.023),
			hinge+out*.121+Vector3(0,0,-.018),hinge+out*.185],.0065,ALLOY)
		if _detail:
			for k in 9:
				var p := hand + out*(.013*k-.052)
				_tube(p,p+out*.004,.0199,VINYL,-1.,10,false)
			_tube(hinge+out*.18,hinge+out*.193,.011,ALLOY)
			_tube(hinge,hinge+Vector3.UP*.026,.009,ALLOY,-1.,6)
			_pipe([hinge,hinge-out*.055+Vector3(0,0,-.07),
				bar+Vector3(0,-.022,-.121),bar+Vector3(0,-.174,-.07)],.005,RUBBER)
			var switch := hand-out*.086+Vector3(0,.016,.013)
			_tube(switch,switch+Vector3.UP*.012,.011,RED if _family==PATROL else PAINT)
			if s>0.:
				var pump := bar+Vector3(.115,.055,0)
				_tube(pump,pump+Vector3.UP*.039,.024,IVORY)
				_tube(pump+Vector3.UP*.036,pump+Vector3.UP*.047,.026,BLACK)

func _tank() -> void:
	var v: float = _spec.volume
	# Pinched lower flanks follow the rider's knees. A broad shoulder feeds
	# into the steering head, with a flat filler land at the crown.
	_shell([Vector4(-.487,.808,.081,.047),Vector4(-.41,.859,.143*v,.095),
		Vector4(-.328,.89,.181*v,.114),Vector4(-.257,.886,.201*v,.129),
		Vector4(-.172,.874,.202*v,.14),Vector4(-.108,.854,.186*v,.144),
		Vector4(-.039,.818,.15*v,.109),Vector4(.034,.765,.128,.069),
		Vector4(.103,.721,.11,.038)],TANK,.64,Vector3.ZERO,.182)
	if _far:
		return
	for s: float in SIDES:
		_panel(s,[Vector4(-.241,.707,.733,.167*v),Vector4(-.185,.675,.796,.191*v),
			Vector4(-.103,.676,.839,.191*v),Vector4(-.022,.658,.824,.169*v),
			Vector4(.079,.65,.742,.145),Vector4(.13,.674,.702,.131)],CARBON,.061,.019)
		if _detail:
			for k in 4:
				var p := Vector3(s*(.184*v-.008*k),.73+.009*k,-.122+.028*k)
				_spar(p,p+Vector3(.006*s,.052,-.021),.002,.002,.003,RUBBER)
	var cap := Vector3(0,1.011,-.215)
	_tube(cap-Vector3.UP*.014,cap+Vector3.UP*.006,.053,BLACK,.051,24)
	_tube(cap+Vector3.UP*.006,cap+Vector3.UP*.008,.047,CAST,.046,24)
	_tube(cap+Vector3.UP*.008,cap+Vector3.UP*.009,.034,BLACK,-1.,24)
	if _detail:
		for i in 6:
			var pos := cap+Vector3(cos(TAU*i/6.)*.041,.008,sin(TAU*i/6.)*.041)
			_tube(pos,pos+Vector3.UP*.003,.0035,ALLOY,-1.,6)
		_spar(cap+Vector3(0,.011,-.019),cap+Vector3(0,.011,.025),.011,.003,.003,IRON)

func _tip() -> float:
	if _spec.shell==Spec.BARE:
		return .185
	if _spec.shell==Spec.BELLY:
		return .125
	if _spec.shell==Spec.BIKINI:
		return .067
	if _spec.nose in [Spec.WEDGE,Spec.PROJECTORS]:
		return -.027
	return 0.

func _cockpit() -> void:
	var tip := _tip()
	var high: float = _spec.screen
	var light := tip>.09
	var boxy: bool = _spec.nose in [Spec.RECTANGLE,Spec.TWIN]
	var form := .48 if boxy else .67
	var volume: float = _spec.volume
	var v := clampf(volume,.85,1.056)
	var nose := Vector3(0.,0.,tip)
	_shell([Vector4(-.994,.84,.059,.034),Vector4(-.967,.845,.122,.054),
		Vector4(-.901,.862,.182*v,.082),Vector4(-.827,.865,.212*v,.106),
		Vector4(-.733,.863,.218*v,.119),Vector4(-.608,.845,.195*v,.095),
		Vector4(-.531,.813,.119,.054)],PAINT,form,nose,.18)
	# Moulded carbon intake, central divider and a small rolled leading lip.
	_shell([Vector4(-1.004,.833,.061,.025),Vector4(-.987,.829,.081,.043),
		Vector4(-.932,.825,.108,.048),Vector4(-.839,.8,.127,.041)],CARBON,.51,nose,.23)
	_shell([Vector4(-1.006,.835,.052,.018),Vector4(-.989,.83,.067,.028)],DARK,.42,nose,.27)
	if not _far:
		_spar(nose+Vector3(0,.812,-1.007),nose+Vector3(0,.855,-1.006),.003,.005,.009,BLACK)
		for k in 3:
			var p := nose+Vector3(0,.823+k*.011,-1.007)
			_spar(p-Vector3.RIGHT*.041,p+Vector3.RIGHT*.041,.002,.001,.001,CHARCOAL,Vector3.BACK)
	for s: float in SIDES:
		var brow := .906 if boxy else (.885 if _spec.nose==Spec.WEDGE else .927)
		var flank := .195*v
		var optic := [Vector4(.061,.858,-.998+tip,.012),Vector4(.112,.863,-.976+tip,.022),
			Vector4(.153*v,.875,-.951+tip,.025),Vector4(flank,brow,-.878+tip,.013)]
		_light_bar(s,optic,BLACK,.018)
		var blade := [Vector4(.066,.866,-1.011+tip,.004),Vector4(.11,.866,-.995+tip,.0075),
			Vector4(.153*v,.882,-.966+tip,.008),Vector4(flank,brow+.006,-.886+tip,.003)]
		_light_bar(s,blade,DAY_LED,.005)
		if _detail:
			_light_bar(s,[Vector4(.099,.849,-.997+tip,.003),Vector4(.139,.856,-.98+tip,.004),
				Vector4(.172*v,.875,-.936+tip,.001)],DAY_LED,.003)
		if _family==PATROL:
			_shell([Vector4(-.861,.801,.021,.016),Vector4(-.795,.827,.034,.024),
				Vector4(-.731,.834,.028,.018)],BLUE if s>0 else RED,.61,Vector3(.217*s,0,0))
		if not light and _family!=PATROL:
			_wing(s,tip,v)
	_screen(high,tip)
	if not _far:
		# Compact dashboard ahead of the upper triple clamp.
		_spar(Vector3(-.092,.963,-.59),Vector3(.092,.963,-.59),.034,.041,.041,BLACK,Vector3.BACK)
		_spar(Vector3(-.081,.972,-.555),Vector3(.081,.972,-.555),.004,.03,.03,GLASS,Vector3.BACK)
		for i in 9:
			var p := Vector3((i-4)*.014,1.005,-.551)
			_tube(p,p+Vector3.BACK*.004,.003,DAY_LED if i<4 else GOLD,-1.,5)
	if _spec.shell==Spec.TOUR:
		for s: float in SIDES:
			var joint := Vector3(s*.325,1.053,-.612)
			_spar(Vector3(s*.175,.944,-.683),joint,.013,.017,.009,BLACK,Vector3.BACK)
			var off := joint+Vector3(s*.038,0,0)
			_shell([Vector4(-.055,.008,.036,.018),Vector4(-.012,.003,.071,.039),
				Vector4(.018,0,.069,.033)],BLACK,.68,off)
			_shell([Vector4(.018,.001,.061,.028),Vector4(.022,.002,.059,.026)],MIRROR,.69,off)

func _wing(s: float, tip: float, volume: float) -> void:
	var reach := .327 if _family==SUPER else .294
	if _model in [Spec.VIPERA,Spec.AGGRESSORE]:
		reach += .027
	var root := Vector3(.147*volume*s,.785,-.844+tip)
	var end := Vector3(reach*s,.78,-.76+tip)
	_spar(root,end,.066,.014,.007,CARBON,Vector3.BACK)
	if _far:
		return
	var lower := end+Vector3(-s*.016,-.057,.022)
	_spar(end,lower,.061,.008,.007,CARBON,Vector3.BACK)
	_spar(lower,Vector3(.195*s,.72,-.681+tip*.65),.056,.007,.011,CARBON,Vector3.BACK)
	if _detail:
		_spar(end+Vector3(s*.006,0,0),lower+Vector3(s*.006,0,0),.053,.003,.003,PAINT,Vector3.BACK)
		_spar(root+Vector3(0.,.009,-.058),end+Vector3(0.,.006,-.058),.005,.003,.002,PAINT,Vector3.BACK)

func _screen(high: float, tip: float) -> void:
	var short := tip>.1
	var span := .133 if short else .182
	var height := high+(-.069 if short else 0.)
	var n := 24 if _detail else (8 if _far else 14)
	var rows := 12 if _detail else 5
	var clearance := .018*smoothstep(.044,.066,high)
	var lip := []
	var first := _pos.size()
	_material(GLASS)
	for k in rows+1:
		var u := float(k)/rows
		for j in n+1:
			var a := -1.+2.*j/n
			var crown := 1.-a*a
			var z := lerpf(-.912+tip,-.534+tip*.14,u)+a*a*(.135-.061*u)-clearance*u*u
			var y := .908+u*(.061+height*.42)+crown*(.029+u*(.159+height)+.035*sin(u*PI))
			var x := a*span*(.764+.238*sin(u*PI*.91))
			var p := Vector3(x,y,z)
			var normal := Vector3(a*(.65+u),.92,-.69+.21*u).normalized()
			_v(p,normal,Vector2(a,u))
			if k==rows:
				lip.append(p)
	# Only the close model uses a transmissive sheet. Keep the rim,
	# fasteners and dashboard in the opaque chassis surface.
	var grid := _pos.slice(first)
	var faces := PackedInt32Array()
	for k in rows:
		for j in n:
			var a := k*(n+1)+j
			var b := a+n+1
			if _detail:
				faces.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1]))
			else:
				a += first
				b += first
				_idx.append_array(PackedInt32Array([a,a+1,b,b,a+1,b+1,a,b,a+1,b,b+1,a+1]))
	if _detail:
		_windscreen.resize(Mesh.ARRAY_MAX)
		_windscreen[Mesh.ARRAY_VERTEX] = grid
		_windscreen[Mesh.ARRAY_NORMAL] = _norm.slice(first)
		_windscreen[Mesh.ARRAY_TEX_UV] = _uv.slice(first)
		_windscreen[Mesh.ARRAY_TEX_UV2] = _uv2.slice(first)
		_windscreen[Mesh.ARRAY_COLOR] = _col.slice(first)
		_windscreen[Mesh.ARRAY_INDEX] = faces
		_pos.resize(first)
		_norm.resize(first)
		_uv.resize(first)
		_uv2.resize(first)
		_col.resize(first)
	if not _far:
		_pipe(lip,.003,BLACK,6)
		for s:float in SIDES:
			var trim := []
			for k in rows+1:
				var p := grid[k*(n+1)+(n if s>0 else 0)]+_offset
				trim.append(p)
				if _detail and k%4==1:
					_tube(p,p+Vector3.UP*.007,.005,IRON,-1.,7)
			_pipe(trim,.009,PLASTIC,7)

func _fairings() -> void:
	var tip := _tip()
	var small: bool = _spec.shell in [Spec.BARE,Spec.BELLY]
	var half: bool = _spec.shell in [Spec.HALF,Spec.BIKINI]
	var v: float = (_spec.volume-1.)*.135
	var splay := .015 if _family==SUPER else 0.
	# A single undertray closes the crankcase at the collector and ends
	# ahead of the moving rear tyre.
	_shell([Vector4(-.386,.291,.103,.049),Vector4(-.338,.237,.177,.078),
		Vector4(-.248,.203,.19,.072),Vector4(-.126,.186,.189,.056),
		Vector4(.069,.169,.174,.038),Vector4(.184,.18,.131,.025),
		Vector4(.236,.194,.081,.012)],CARBON,.43,Vector3.ZERO,.069)
	for s: float in SIDES:
		if small:
			_panel(s,[Vector4(-.735,.768,.87,.176),Vector4(-.595,.651,.871,.201+v),
				Vector4(-.461,.591,.812,.221+v),Vector4(-.269,.653,.794,.214+v),
				Vector4(-.132,.67,.709,.19+v)],FAIRING,.067,.024)
			_panel(s,[Vector4(-.409,.355,.414,.18),Vector4(-.322,.205,.382,.209),
				Vector4(-.181,.151,.287,.197),Vector4(.108,.149,.219,.174),
				Vector4(.213,.189,.203,.105)],LOWER,.061,.043)
			continue
		# Upper shoulders carry the racing number. The rolled leading edge
		# steps over the radiator, leaving the front wheel free to turn.
		_panel(s,[Vector4(-.872+tip,.794,.894,.172+v),Vector4(-.765+tip,.749,.948,.213+v),
			Vector4(-.664+tip*.5,.66,.94,.244+v),Vector4(-.557,.574,.897,.255+v),
			Vector4(-.435,.513,.846,.256+v),Vector4(-.337,.536,.806,.245+v),
			Vector4(-.237,.586,.771,.224+v),Vector4(-.131,.652,.747,.208+v),
			Vector4(-.035,.691,.719,.179+v)],FAIRING,.078,.008)
		# Recessed radiator. The lower cowl curves away from its inlet
		# instead of overlapping two full fairing shells.
		var rear := -.177 if half else .045
		_panel(s,[Vector4(-.551,.549,.658,.217),Vector4(-.452,.389,.599,.229),
			Vector4(-.368,.283,.596,.226),Vector4(-.254,.244,.646,.213),
			Vector4(-.131,.311,.664,.202),Vector4(.022,.414,.66,.171)],CHARCOAL,.086,.012)
		if not _far:
			for k in 6:
				var z := -.384+.027*k
				_spar(Vector3(s*(.221-.002*k),.402+.015*k,z-.018),
					Vector3(s*(.234-.003*k),.55+.013*k,z+.019),.005,.009,.004,IRON)
		var rise := -.09 if half else 0.
		_panel(s,[Vector4(-.546,.585,.652,.231),Vector4(-.469,.411,.607,.249),
			Vector4(-.401,.296,.493,.249+splay),Vector4(-.32,.187,.414,.238+splay),
			Vector4(-.245,.146,.39+rise*.38,.224+splay),Vector4(-.129,.133,.365+rise,.223),
			Vector4(.017,.139,.325+rise*.72,.207),Vector4(.126,.161,.251,.191),
			Vector4(.217,.181,.205,.14)],LOWER,.083,.024)
		_panel(s,[Vector4(-.376,.505,.518,.246),Vector4(-.324,.464,.506,.244),
			Vector4(-.241,.458,.531,.235),Vector4(-.086,.525,.631,.203),
			Vector4(rear+.162,.641,.688,.173)],CARBON,.054,.012)
		if _far:
			continue
		# Intake guide and replaceable abrasion pads.
		_spar(Vector3(s*.252,.485,-.389),Vector3(s*.205,.571,-.107),.003,.011,.003,BLACK)
		_panel(s,[Vector4(-.34,.202,.221,.229),Vector4(-.225,.141,.202,.228),
			Vector4(-.103,.13,.177,.221),Vector4(.066,.148,.168,.19),
			Vector4(.16,.173,.186,.155)],CARBON,.041,.016)
		if _detail:
			for p:Vector3 in [Vector3(.248+v,.714,-.643),Vector3(.228+v,.674,-.249),
					Vector3(.239+splay,.274,-.32),Vector3(.202,.217,.042)]:
				p.x*=s
				_socket(p,s,.0057)

func _panniers() -> void:
	for s:float in SIDES:
		var side := Vector3(s*.241,0,0)
		_shell([Vector4(.451,.68,.052,.077),Vector4(.54,.663,.082,.124),
			Vector4(.84,.668,.091,.117),Vector4(.949,.702,.064,.077)],VINYL,.52,side)
		_shell([Vector4(.465,.729,.065,.035),Vector4(.569,.735,.084,.063),
			Vector4(.834,.747,.094,.058),Vector4(.951,.739,.066,.044)],FAIRING,.56,side)
		_tube(side+Vector3(s*.085,.715,.544),side+Vector3(s*.093,.719,.845),.007,ALLOY)
		_spar(side+Vector3(.001,.684,.947),side+Vector3(.001,.754,.949),.051,.009,.008,BLACK)
		_spar(side+Vector3(.001,.696,.955),side+Vector3(.001,.719,.956),.042,.006,.006,REFLECTOR)
		_spar(side+Vector3(.001,.723,.955),side+Vector3(.001,.748,.956),.042,.006,.006,AMBER)
		_spar(side+Vector3(0,.783,.609),side+Vector3(0,.806,.801),.018,.012,.012,CHARCOAL)
		_tube(side+Vector3(0,.711,.612),Vector3(0,.69,.609),.02,IRON)

func _socket(point: Vector3, s: float, size: float) -> void:
	var axis := Vector3.RIGHT*size*s
	_tube(point-axis*.22,point+axis*.19,size*1.32,IRON,size*1.26,8)
	_tube(point+axis*.17,point+axis*.72,size,ALLOY,size*.88,8)
	_tube(point+axis*.72,point+axis*.74,size*.49,DARK,-1.,6)


# The gasket and retaining lip follow the clutch case. The two covers have
# different centre details but fit inside the same original crank envelope.
func _cover(p: Vector3, s: float, radius: float) -> void:
	var out := Vector3.RIGHT*s
	_tube(p,p+out*.022,radius,CAST,radius*.98,32)
	_tube(p+out*.022,p+out*.026,radius,BLACK,radius*.98,32)
	_tube(p+out*.026,p+out*.038,radius*.982,IRON,radius*.965,36)
	_tube(p+out*.038,p+out*.044,radius*.965,ALLOY,radius*.93,36,false)
	_tube(p+out*.044,p+out*.046,radius*.93,CAST,radius*.889,36)
	_tube(p+out*.046,p+out*.052,radius*.697,BLACK,radius*.669,36)
	_tube(p+out*.052,p+out*.055,radius*.635,IRON,radius*.613,36,false)
	_tube(p+out*.055,p+out*.057,radius*.613,COVER,radius*.571,36)
	for j in 10:
		var a := TAU*j/10.
		_socket(p+out*.046+Vector3(0,cos(a),sin(a))*radius*.79,s,.0065)
	if s>0.:
		_tube(p+out*.057,p+out*.058,radius*.287,BLACK,-1.,26)
		_tube(p+out*.058,p+out*.06,radius*.239,ALLOY,radius*.218,24)
		_socket(p+out*.06,s,.010)
	else:
		for k in range(-1,2):
			var center := p+out*.057+Vector3.UP*(k*.013)
			_spar(center+Vector3.FORWARD*.034,center+Vector3.BACK*.034,.002,.003,.003,CAST)


func _engine() -> void:
	# Crankcase, cylinder bank, valve cover and radiator.
	var small := _model in [Spec.PICO,Spec.ZYX_250,Spec.GRANDE]
	var crank := .103 if small else .126
	_spar(Vector3(0,.293,-.109),Vector3(0,.683,-.194),.155,.194,.164,CHARCOAL)
	_spar(Vector3(0,.652,-.19),Vector3(0,.704,-.212),.163,.154,.14,IRON)
	_shell([Vector4(-.02,.586,.125,.093),Vector4(.105,.56,.145,.136),
		Vector4(.246,.59,.125,.108),Vector4(.323,.639,.111,.047)],BLACK,.64)
	_spar(Vector3(0,.345,-.339),Vector3(0,.649,-.418),.151,.036,.035,BLACK)
	_tube(Vector3(-.162,.381,-.111),Vector3(.162,.381,-.111),crank*1.14,CAST,-1.,40 if _detail else _segments)
	for s: float in SIDES:
		var p := Vector3(s*(.153 if _family==RAT else .136),.37,-.091)
		if _detail and _spec.shell!=Spec.TOUR:
			_cover(p,s,crank)
		else:
			_tube(p,p+Vector3(s*.047,0,0),crank,IRON,crank*.92,22)
			_tube(p+Vector3(s*.045,0,0),p+Vector3(s*.057,0,0),crank*.69,CHARCOAL,crank*.63,24)
			_tube(p+Vector3(s*.052,0,0),p+Vector3(s*.061,0,0),crank*.42,IRON,crank*.35,20)
		if _detail:
			if _family==RAT:
				var union := Vector3(.163*s,.546,-.18)
				_tube(union,union+Vector3.RIGHT*s*.028,.014,BRONZE,-1.,10)
				_socket(union+Vector3.RIGHT*s*.028,s,.008)
				var inlet := Vector3(s*.15,.64,-.306)
				_pipe([inlet,inlet+Vector3(s*.03,-.035,.048),
					inlet+Vector3(s*.031,-.126,.052),inlet+Vector3(.011*s,-.17,.009)],.009,RUBBER)
				for j in 3:
					var clip := inlet+Vector3(s*.031,-.043-.033*j,.051)
					_tube(clip,clip+Vector3.UP*.006,.0115,CAST,-1.,8)
				var pivot := Vector3(.179*s,.546,.088)
				_tube(pivot,pivot+Vector3.RIGHT*.023*s,.036,BLACK)
				_tube(pivot+Vector3.RIGHT*.023*s,pivot+Vector3.RIGHT*.029*s,.03,CAST,-1.,12)
				_socket(pivot+Vector3.RIGHT*.029*s,s,.014)
	_tube(Vector3(-.17,.365,.057),Vector3(.17,.365,.057),.103,CHARCOAL)
	if _far:
		return
	var fins := 9 if _detail else 4
	for j in fins:
		var center := Vector3(0,.497,-.168)+Vector3(0,.148,-.039)*(float(j)/fins)
		_spar(center,center+Vector3(0,.007,-.002),.168,.139,.14,CAST)
	var cylinders: int = _spec.cylinders
	for i in cylinders:
		var x := (i-(cylinders-1)*.5)*(.068 if cylinders==4 else .122)
		_pipe([Vector3(x,.58,-.245),Vector3(x,.543,-.348),Vector3(x,.485,-.371),
			Vector3(x,.379,-.348),Vector3(x,.241,-.285),Vector3(x,.202,-.225),
			Vector3(x*.88,.181,-.138),Vector3(x*.8,.186,.069)],.026,BRONZE,10)
	if _detail:
		for i in 13:
			var y := float(i)*.02
			_tube(Vector3(-.15,.372+y,-.381-y*.258),Vector3(.15,.372+y,-.381-y*.258),.005,IRON,-1.,6)

func _subframe_end(s: float) -> Vector3:
	return Vector3(s*.122,.832+_spec.rise*.81,.552+_spec.reach*.42)

func _frame() -> void:
	var naked: bool = _spec.shell in [Spec.BARE,Spec.BELLY]
	for s: float in SIDES:
		var head := HEAD+Vector3(s*.089,0,0)
		var middle := Vector3(s*.162,.621,-.135)
		var pivot := PIVOT+Vector3(s*.163,0,0)
		var end := _subframe_end(s)
		var stay := Vector3(s*.121,.68,.15)
		var material := CHARCOAL if naked else CAST
		if _model in [Spec.KILLER,Spec.VAMPIRO]:
			material = BRONZE if _model==Spec.KILLER else PAINT
			_tube(pivot,stay,.024,material)
			_tube(middle,pivot.lerp(stay,.57),.014,material)
		if naked:
			_pipe([head,middle,pivot],.028,material)
			var lower := Vector3(s*.12,.253,.047) if _model==Spec.ZYX_250 else Vector3(s*.156,.207,.047)
			_pipe([head,Vector3(s*.145,.66,-.378),Vector3(s*.138,.32,-.349),
				Vector3(s*.146,.205,-.241),lower,pivot],.023,CHARCOAL)
			_tube(middle,stay,.021,material)
			_tube(HEAD,stay,.022,CHARCOAL)
		else:
			_spar(head,middle,.034,.064,.056,material)
			_spar(middle,pivot,.028,.061,.073,material)
			_spar(pivot,stay,.029,.061,.059,material)
		_spar(stay,end,.028,.049,.036,CHARCOAL)
		if not _far:
			var lift: float = _spec.rise
			_panel(s,[Vector4(.141,.52,.653,.149),Vector4(.231,.495,.674,.155),
				Vector4(.344,.551,.712,.159),Vector4(.439,.656,.743+lift*.5,.15),
				Vector4(.557,.735+lift*.6,.808+lift*.7,.132)],CARBON,.035,.003)
			_panel(s,[Vector4(.185,.584,.605,.156),Vector4(.269,.55,.642,.159),
				Vector4(.378,.644,.66,.156)],BLACK,.015)
			if _detail:
				_socket(Vector3(s*.155,.633,.221),s,.006)
				_socket(Vector3(s*.151,.693,.376),s,.006)
		_spar(pivot,stay,.031,.066,.049,CAST)
		_spar(pivot+Vector3(0,.071,.007),end,.019,.043,.019,IRON)
		_spar(stay+Vector3(0,-.128,.002),end-Vector3(0,.077,.098),.015,.034,.023,CARBON)
		_tube(pivot,pivot+Vector3.RIGHT*(s*.026),.051,CHARCOAL)
		if not _far:
			_panel(s,[Vector4(.091,.421,.533,.183),Vector4(.166,.399,.569,.194),
				Vector4(.229,.416,.516,.19),Vector4(.289,.475,.491,.162)],CARBON,.022)
			for j in 3:
				var stud := Vector3(.195*s,.474,.135+.035*j)
				_spar(stud+Vector3(0.,-.025,.018),stud+Vector3(0.,.034,-.022),.002,.006,.004,IRON)
		if _far:
			continue
		_tube(pivot+Vector3.RIGHT*(s*.024),pivot+Vector3.RIGHT*(s*.031),.029,ALLOY)
		if _detail:
			_socket(pivot+Vector3.RIGHT*(s*.031),s,.016)
		else:
			_tube(pivot+Vector3.RIGHT*(s*.031),pivot+Vector3.RIGHT*(s*.036),.018,IRON,-1.,6)
		# Rearset, footpeg and toe controls.
		var foot := Vector3(.24*s,.36,.20)
		_spar(pivot+Vector3(0,.111,-.063),foot-Vector3.RIGHT*.05*s,.013,.028,.018,CAST)
		_spar(pivot,foot-Vector3.RIGHT*.04*s,.018,.029,.02,CAST)
		_tube(foot-Vector3.RIGHT*.058*s,foot+Vector3.RIGHT*.048*s,.016,RUBBER)
		_tube(foot+Vector3.RIGHT*.048*s,foot+Vector3.RIGHT*.055*s,.018,ALLOY)
		var pedal := Vector3(s*.236,.331,.052)
		_tube(foot-Vector3.RIGHT*.011*s,pedal,.009,ALLOY)
		_tube(pedal,pedal+Vector3.RIGHT*.033*s,.011,BLACK)
		if _detail:
			_pipe([Vector3(s*.173,.321,.087),Vector3(s*.188,.338,-.01),
				Vector3(s*.181,.485,-.036),Vector3(s*.185,.546,-.18)],.007,RUBBER,6)
			_socket(middle+Vector3.RIGHT*s*.027,s,.009)
			for i in 7:
				var p := foot+Vector3.RIGHT*s*(-.036+.012*i)
				_tube(p,p+Vector3.RIGHT*s*.005,.0169,VINYL,-1.,8,false)
	if _far:
		return
	if _model==Spec.PICO:
		for s:float in SIDES:
			_spring(Vector3(.153*s,.336,.646),_subframe_end(s)-Vector3(0,.0,.104),.67)
	else:
		_spring(Vector3(0,.373,.347),Vector3(0,.696,.127),1.)

func _spring(shock: Vector3, top: Vector3, scale: float) -> void:
	_tube(shock,top,.034*scale,CHROME)
	_tube(shock.lerp(top,.51),top,.045*scale,CHARCOAL)
	_tube(shock,shock.lerp(top,.14),.056*scale,IRON)
	_tube(shock.lerp(top,.86),top,.057*scale,IRON)
	if _detail:
		var winding := []
		for j in 84:
			var t := float(j)/83.
			var radial := Vector3.RIGHT.rotated((top-shock).normalized(),TAU*6.*t)
			winding.append(shock.lerp(top, .14+.73*t)+radial*.057*scale)
		_pipe(winding,.008*scale,GOLD,7)

func _patrol() -> void:
	for s: float in SIDES:
		var offset := Vector3(s*.247,0,0)
		_shell([Vector4(.438,.69,.054,.082),Vector4(.511,.686,.079,.109),
			Vector4(.829,.693,.088,.117),Vector4(.902,.693,.077,.098)],
			IVORY,.47,offset,.072)
		_shell([Vector4(.434,.778,.055,.023),Vector4(.512,.783,.081,.037),
			Vector4(.824,.793,.092,.038),Vector4(.904,.782,.08,.027)],
			BLACK,.53,offset)
		var lamp := Vector3(s*.26,.816,.771)
		_tube(lamp,lamp+Vector3.UP*.03,.055,IRON)
		_tube(lamp+Vector3.UP*.026,lamp+Vector3.UP*.121,.051,BLUE if s>0. else RED,.039,16)
		_tube(lamp+Vector3.UP*.12,lamp+Vector3.UP*.13,.04,CHROME)
		var latch := offset + Vector3(0,.722,.899)
		_spar(latch,latch+Vector3.UP*.045,.023,.013,.013,IRON)
		_tube(latch+Vector3.UP*.025,latch+Vector3(0,.025,.019),.012,ALLOY)
		_spar(offset+Vector3(0,.623,.899),offset+Vector3(0,.653,.899),.054,.011,.011,BLACK)
		_spar(offset+Vector3(0,.629,.906),offset+Vector3(0,.648,.906),.047,.009,.009,REFLECTOR)
		var badge := Vector3(.331*s,.682,.696)
		_tube(badge,badge+Vector3.RIGHT*s*.008,.063,BLACK,-1.,16)
		_tube(badge+Vector3.RIGHT*s*.008,badge+Vector3.RIGHT*s*.011,.054,BRONZE,-1.,16)
		_tube(badge+Vector3.RIGHT*s*.01,badge+Vector3.RIGHT*s*.013,.042,BLACK,-1.,6)
		_tube(badge+Vector3.RIGHT*s*.013,badge+Vector3.RIGHT*s*.016,.028,BRONZE,-1.,5)
	if not _far:
		_tube(Vector3(-.251,.801,.546),Vector3(-.263,1.385,.686),.006,BLACK,.0025)

static func family_for(model: int) -> int:
	if model == Spec.COP:
		return PATROL
	return RAT if model < 5 else (SUPER if model < 10 else SPORT)

func build(family: int, tier: int, model := -1) -> Array:
	_family = family
	_detail = tier == DETAIL
	_model = model if _detail and model>=0 else [Spec.SPORT_450,Spec.ZYX_750,Spec.SUPER_SPORT,Spec.COP][family]
	_spec = Spec.DATA[_model]
	_far = tier == FAR
	_segments = 12 if _detail else (6 if _far else 8)
	var parts := []
	_offset = Vector3.ZERO
	_engine()
	_frame()
	_saddle()
	_tank()
	_cockpit()
	_fairings()
	_exhaust(1.)
	if _spec.exhaust in [Spec.TWINS,Spec.LOW_PAIR,Spec.UNDERSEAT]:
		_exhaust(-1.)
	elif _spec.exhaust==Spec.DOUBLE:
		_exhaust(1.,true)
	if family == PATROL:
		_patrol()
	elif _model==Spec.M10:
		_panniers()
	if not _far:
		parts.append(_mesh())
	_offset = Vector3(0,-AXLE,-REAR) if _far else Vector3.ZERO
	_wheel(false)
	if not _far:
		parts.append(_mesh())
	_offset = Vector3(0,-AXLE,REAR) if _far else Vector3.ZERO
	_wheel(true)
	if not _far:
		parts.append(_mesh())
	_offset = Vector3.ZERO if _far else HEAD
	_fork(true)
	if not _far:
		parts.append(_mesh())
	_offset = Vector3.ZERO if _far else PIVOT
	_swingarm()
	if not _far:
		parts.append(_mesh())
	_offset = Vector3.ZERO if _far else Vector3(0,AXLE,-REAR)
	_fork(false)
	parts.append(_mesh())
	return parts
