extends MeshInstance3D

const Geometry = preload("geometry.gd")
const Road = preload("res://course/road.gd")
const Finish = preload("road_finish.gdshader")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const WHITE := Color("ece6d7")
const BLACK := Color("151719")
const RED := Color("aa1a18")
const METAL := Color("858784")
const HEIGHT := 5.64
const BORDER := 0.871
var _material := ShaderMaterial.new()
var _width := 0.0


func _init() -> void:
	visible = false
	_material.shader = Finish
	var letters := SystemFont.new()
	letters.font_names = PackedStringArray(["PingFang SC","Microsoft YaHei UI","Microsoft YaHei","Hiragino Sans GB","Heiti SC","Noto Sans CJK SC","SimHei"])
	letters.font_weight = 900
	letters.fallbacks = [preload("res://fonts/RideSans.ttf")]
	var caption := Label3D.new()
	caption.font = letters
	caption.text = "终 点"
	caption.font_size = 156
	caption.pixel_size = 0.0085
	caption.position = Vector3(0,HEIGHT+0.037,0.217)
	caption.outline_size = 0
	caption.double_sided = false
	caption.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(caption)


# At a finish the native obstacles may occupy the same section as
# the gantry. Reserve room for a drum at the original collision point.
static func marker_clearance(t: PackedInt32Array, lane: float) -> float:
	if t[13]!=7 or not (t[12]&0x20):
		return 0.
	var gap := maxf(t[5]-lane,lane-t[6])*Road.LATERAL
	if gap<=0. or gap>=1.9:
		return 0.
	# Leave at least 0.6 m beyond the paint and 0.84 m between axes.
	return gap-.84 if gap>=1.44 else gap+.84


func place(road: Road, finish: int) -> void:
	var tile := (finish-road.first)/256.0
	visible = finish>0 and tile>=0.0 and tile<road.tiles.size()-1
	if not visible:
		return
	var i := int(tile)
	var f := tile-i
	var left := lerpf(road.edge(i,-1),road.edge(i+1,-1),f)
	var right := lerpf(road.edge(i,1),road.edge(i+1,1),f)
	var margin := Vector2(1.035,1.035)
	var t := road.tiles[i]
	if t[34]:
		for j in mini(4,t[29]):
			var lane := t[30+j]
			var clearance := marker_clearance(t,lane)
			if clearance>0.:
				margin[int(lane>right)] = clearance
	left -= margin.x/Road.LATERAL
	right += margin.y/Road.LATERAL
	var w := 0.5*(right-left)*Road.LATERAL
	position = road.at(finish,(left+right)*0.5).origin
	rotation.y = -lerpf(road.angle[i],road.angle[i+1],f)
	if absf(w-_width)>0.001:
		_width = w
		_build(w)


func _build(w: float) -> void:
	var g := Geometry.new()
	for s: float in [-1.0,1.0]:
		var foot := X*s*w
		g.box(foot+Y*0.129,Vector3(0.797,0.846,1.036),Color("696966"))
		g.box(foot+Y*1.268,Vector3(0.611,1.547,0.839),RED,Geometry.PAINT)
		for h: float in [0.758,1.721]:
			g.box(foot+Y*h,Vector3(0.621,0.185,0.851),WHITE)
		for dx: float in [-0.226,0.226]:
			for z: float in [-0.351,0.351]:
				var post := foot+X*dx+Z*z
				g.tube(post+Y*1.981,post+Y*6.758,0.063,0.063,METAL,8,Geometry.STEEL,true)
		for i in 8:
			var q := foot+Y*(2.003+0.583*i)
			var alt := -1.0 if i%2 else 1.0
			for j: float in [-1.0,1.0]:
				var front := q+Z*j*0.35
				var side := q+X*j*0.227
				var next := Y*0.583
				g.tube(front-X*alt*0.229,front+X*alt*0.229+next,0.026,0.026,METAL,5,Geometry.STEEL)
				g.tube(side-Z*alt*0.35,side+Z*alt*0.35+next,0.026,0.026,METAL,5,Geometry.STEEL)
		g.box(foot+Y*6.78,Vector3(0.597,0.109,0.816),BLACK,Geometry.STEEL)
		g.tube(foot+Y*6.841,foot+Y*7.054,0.133,0.102,Color("ff8a1e"),10,Geometry.GLASS,true,0.08)
	# Rigid truss just behind a slightly inset fabric panel.
	for y: float in [HEIGHT-BORDER-0.083,HEIGHT+BORDER+0.083]:
		g.tube(Vector3(-w,y,-0.223),Vector3(w,y,-0.223),0.076,0.076,METAL,8,Geometry.STEEL)
	var middle := Y*HEIGHT
	g.box(middle,Vector3(2*w,BORDER*2,0.241),RED)
	var half := w-0.291
	var count := maxi(3,roundi((half-2.158)/0.382))
	var delta := (half-2.158)/count
	for s: float in [-1.0,1.0]:
		for row in 4:
			var y := HEIGHT+(row-2)*0.372
			for i in count:
				var a := Vector3(s*(2.158+i*delta),y,0.134)
				var b := a+X*s*delta
				var h := Y*0.372
				g.face(a,b,b+h,a+h,WHITE if (i+row)%2==0 else BLACK,Z)
		var seam := Vector3(s*2.161,HEIGHT,0.154)
		var tip := X*s*0.424
		for top: float in [-1.0,1.0]:
			var h := Y*top*BORDER
			g.face(seam+h-X*s*0.022,seam+tip-X*s*0.022,seam+tip+X*s*0.097,seam+h+X*s*0.097,
				WHITE,Z)
			g.face(seam+h-X*s*0.033,seam+tip-X*s*0.033,seam-X*s*0.059,seam+h-X*s*0.059,RED,Z)
	g.box(middle+Z*0.143,Vector3(4.304,2*BORDER-0.013,0.038),RED)
	mesh = ArrayMesh.new()
	g.append_to(mesh,_material)
