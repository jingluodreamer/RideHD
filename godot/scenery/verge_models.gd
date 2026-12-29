extends RefCounted

const Geometry = preload("geometry.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const SPAN := 4.28
const STAKE := Color("8b6846")
const CORDON := Color("63472e")
const TRELLIS := Color("484440")

var random := RandomNumberGenerator.new()


func r(a: float, b: float) -> float:
	return random.randf_range(a,b)


func radial(angle: float) -> Vector3:
	return X*cos(angle)+Z*sin(angle)


func meadow(material: ShaderMaterial) -> ArrayMesh:
	random.seed = 369812
	var g := Geometry.new()
	# Dry annual grasses, oat spikes and a few California poppies. Each blade
	# has a curved spine, dark base and a narrow sunlit tip.
	for tuft in 9:
		var center := Vector3(r(-0.594,0.594),-0.044,r(-0.357,0.357))
		var height := r(0.217,0.442)
		for j in 9:
			var d := radial(r(0.0,TAU))
			var root := center + d*r(0.0,0.136)
			var tilt := d*r(0.074,0.245)
			var h := Y*height*r(0.73,1.171)
			var spine := root+tilt*0.325+h*0.684
			var tip := root+tilt+h
			var width := d.cross(Y)*r(0.009,0.017)
			var n := (d+Y*0.826).normalized()
			var c := Color("a6a45b").lerp(Color("e4cea3"),r(0.0,0.859))
			var i := g.point(root-width,n,Color("55432a"))
			g.point(root+width,n,Color("644f2a"))
			g.point(spine+width*0.692,n,c*0.842)
			g.point(spine-width*0.692,n,c*0.842)
			g.point(tip,(n+Y).normalized(),c)
			g.join(i,i+1,i+2,i+3)
			g.join(i+2,i+3,i+4)
		if tuft%2:
			for j in 3:
				var d := radial(r(0.0,TAU))
				var mid := center+d*0.086+Y*r(0.313,0.457)
				var end := mid+d*0.066+Y*0.142
				var across := d.cross(Y)*0.0067
				var n := (d+Y).normalized()
				g.face(center-across,center+across,mid+across*0.451,mid-across*0.451,Color("9e8651"),n)
				g.face(mid-across,mid+across,end+across,end-across,Color("e6c887"),n)
				for side: float in [-1.0,1.0]:
					var p := mid.lerp(end,r(0.178,0.641))
					var tip := p+across*side*4.032+Y*0.068
					var k := g.point(p,n,Color("997737"))
					g.point(tip,n,Color("e7cf8c"))
					g.point(tip+across*1.6+Y*0.022,n,Color("e5c378"))
					g.join(k,k+1,k+2)
	var flowers := g.positions.size()
	for j in 5:
		var center := radial(j*2.365)*r(0.127,0.515)
		var up := center+Y*r(0.294,0.466)+X*r(-0.057,0.091)
		g.tube(center-Y*0.074,up,0.005,0.004,Color("748039"),3)
		for k in 4:
			var n := radial(k*PI*0.5+0.683*j)
			var half := n.cross(Y)*0.028
			var tip := up+n*0.033+Y*r(0.031,0.049)
			var i := g.point(up,(n+Y).normalized(),Color("b34509"))
			g.point(tip+half,(n+Y).normalized(),Color("ff970f"))
			g.point(tip+n*0.013,(n+Y).normalized(),Color("ffcf36"))
			g.point(tip-half,(n+Y).normalized(),Color("ff9b0a"))
			g.join(i,i+1,i+2,i+3)
	for i in range(flowers,g.positions.size()):
		g.attributes[i] = Vector2(0,2.0)
	var mesh := ArrayMesh.new()
	g.append_to(mesh,material)
	return mesh


func trellis(solid: ShaderMaterial, foliage: ShaderMaterial, near := true) -> ArrayMesh:
	random.seed = 142953
	var g := Geometry.new()
	var green := Geometry.new()
	var end := X*SPAN
	# The forward end of a bay meets the next bay at the shared stake.
	g.tube(-Y*0.291,Y*1.873,0.062,0.047,STAKE,6,Geometry.MATTE,true,0.22)
	if near:
		g.tube(end-Y*0.254,end+Y*1.723,0.043,0.037,STAKE,5)
		g.tube(Y*1.794,Y*1.831,0.056,0.056,Color("8b8f85"),6,Geometry.STEEL)
		for y: float in [0.749,1.118,1.579]:
			g.tube(Y*y,Y*y+end,0.009,0.009,TRELLIS,4,Geometry.STEEL)
	for j in 3:
		var stem := X*SPAN*((j+0.475)/3.0)
		var elbow := stem+X*r(-0.117,0.135)+Y*0.472
		var fork := stem+X*r(-0.102,0.104)+Y*0.727
		g.tube(stem-Y*0.281,elbow,0.064,0.054,CORDON,5)
		g.tube(elbow,fork,0.055,0.041,CORDON,5)
		for s: float in [-1.0,1.0]:
			var tip := fork+X*s*0.571+Y*r(0.026,0.096)
			if near:
				g.tube(fork,tip,0.042,0.02,CORDON,5)
			for k in 3:
				var origin := fork.lerp(tip,(k+0.561)/3.0)
				var height := r(0.779,1.002)
				var direction := Vector3(r(-0.237,0.157),height,r(-0.215,0.227))
				if near:
					g.tube(origin,origin+direction*0.706,0.017,0.008,CORDON,3)
				for z: float in [-1.0,1.0]:
					var bottom := origin+Z*z*0.042-Y*r(0.016,0.232)
					var top := bottom+direction+Z*z*r(0.026,0.312)+Y*0.266
					var half := Vector3(r(0.327,0.638),r(-0.119,0.141),r(-0.34,0.36))
					_cluster(green,bottom,top,half,z)
				if near and (j+k)%2==0:
					g.tube(origin,origin+Z*s*0.182,0.009,0.007,CORDON,3)
					_grapes(green,origin+Z*s*0.182)
	var mesh := ArrayMesh.new()
	g.append_to(mesh,solid)
	green.append_to(mesh,foliage)
	return mesh


func _cluster(g: Geometry, base: Vector3, tip: Vector3, half: Vector3, side: float) -> void:
	var shade := Color("78903d").lerp(Color("afac49"),r(0.0,0.54))*r(0.926,1.192)
	var leaf := (Z*side+Y*0.687).normalized()
	var across := half.normalized()*0.463
	var p := g.point(base-half,(leaf-across-Y*0.516).normalized(),shade*0.542,Vector2(0,1))
	g.point(base+half,(leaf+across-Y*0.511).normalized(),shade*0.606,Vector2(1,1))
	g.point(tip+half,(leaf+across).normalized(),shade,Vector2(1,0))
	g.point(tip-half,(leaf-across).normalized(),shade,Vector2(0,0))
	g.join(p,p+1,p+2,p+3)


func _grapes(g: Geometry, origin: Vector3) -> void:
	var c := Color("42304b")
	for dir: Vector3 in [X,Z]:
		var w := dir*0.077
		var n := dir.cross(Y)
		var drop := Y*0.202
		var j := g.point(origin-w+Y*0.013,n,c,Vector2(-1,0))
		g.point(origin+w+Y*0.013,n,c,Vector2(-2,0))
		g.point(origin+w-drop,n,c,Vector2(-2,1))
		g.point(origin-w-drop,n,c,Vector2(-1,1))
		g.join(j,j+1,j+2,j+3)
