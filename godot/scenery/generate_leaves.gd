extends SceneTree
# Offline atlas generator. From the Godot project, run with
# --headless --script res://scenery/generate_leaves.gd

const TILE := 1024
const OUT := "res://scenery/branches.png"
var atlas := Image.create(TILE*2, TILE*2, false, Image.FORMAT_RGBA8)
var offset: Vector2i
var random := RandomNumberGenerator.new()


func _initialize() -> void:
	random.seed = 99179
	for tile in 4:
		offset = Vector2i(tile%2, tile/2) * TILE
		if tile == 0:
			oak()
		elif tile == 1:
			pine()
		elif tile == 2:
			palm()
		else:
			sage()
	atlas.fix_alpha_edges()
	quit(atlas.save_png(OUT))


func r(a: float, b: float) -> float:
	return random.randf_range(a,b)


# Draw tapered, curved strokes directly into the atlas using subpixel steps.
func stroke(a: Vector2, b: Vector2, width: float, tint: Color,
	blade := false, bend := 0.0, lobes := 0.0) -> void:
	var n := (b-a).normalized().orthogonal()
	var steps := maxi(1,ceili(a.distance_to(b)*1.5))
	for j in range(steps):
		var t := float(j)/steps
		var mid := a.lerp(b,t) + n*bend*sin(t*PI)
		var w := width*(1.0-t*0.8)
		if blade:
			w = width*pow(sin(t*PI),0.68)*(1.0 + lobes*cos(t*21))
		var c := tint * (0.71 + t*0.29)
		c.a = 1.0
		var light := Color(c * 1.115,1.0)
		for k in range(-ceili(w*1.38),ceili(w*1.38)+1):
			var p := Vector2i(mid + n*(k*0.72))
			if p.x > 12 and p.x < TILE-12 and p.y > 12 and p.y < TILE-12:
				atlas.set_pixelv(p+offset,c if k < 0 else light)


func oak() -> void:
	for j in 8:
		var t := j/7.0
		var a := Vector2(513,987)
		var b := Vector2(185+655*t,145+abs(t-0.52)*555+r(-40,65))
		var joint := a.lerp(b,0.48)+Vector2(r(-58,58),r(-49,49))
		stroke(a, joint, r(5,11), Color("765948"))
		stroke(joint,b,5,Color("997956"))
		for k in 10:
			var origin := joint.lerp(b, r(-0.14,1.04))
			var cluster := origin+Vector2(r(-144,120),r(-108,52))
			stroke(origin,cluster,2.5,Color("998156"))
			for z in 18:
				var stem := cluster+Vector2(r(-38,38),r(-40,37))
				var tip := stem+Vector2.UP.rotated(r(-2.5,2.5))*r(28,75)
				var tint := Color("d8ddae").lerp(Color("f5ffd8"),r(0,1))*r(0.47,1.11)
				stroke(stem,tip,r(8,17),tint,true,r(-12,12),0.17)


func pine() -> void:
	var origin := Vector2(512,989)
	for j in 27:
		var t := j/26.0
		var side := 1.0 if j%2 == 0 else -1.0
		var a := origin-Vector2(0,t*763)
		var end := a + Vector2(side*(1.0-t*0.88)*r(201,440),-r(120,205))
		stroke(origin,end,7,Color("8d784b"),false,side*15)
		for k in 9:
			var f := k/9.0
			var b := origin.lerp(end,0.45+f*0.54)
			var c := b + Vector2(side*r(0,84),r(-107,-18))
			stroke(b,c,3,Color("989f72"))
			for w in range(28):
				var stem := b.lerp(c,w/29.0)
				var tip := stem + Vector2.UP.rotated(r(-1.45,1.45)+side*0.44)*r(29,61)
				stroke(stem,tip,r(2.0,4.8),Color("ecffd7")*r(0.47,1.0),true,r(-7,7))


func palm() -> void:
	var a := Vector2(512,987)
	var b := Vector2(512,41)
	for side in [-1.0,1.0]:
		for j in 84:
			var t := j/88.0
			var origin := a.lerp(b,t)
			var width := (sin(PI*t)*0.67+0.33)*(1.0-t*0.35)
			var end := origin + Vector2(side*width*r(433,550),-r(178,341)*(1.0-t))
			var tint := Color("e0ebb7").lerp(Color("f0ffd9"),r(0,1))*r(0.51,1.02)
			stroke(origin,end,r(6,12),tint,true,side*r(9,67))
	stroke(a,b,10,Color("ccbc7e"))


func sage() -> void:
	var a := Vector2(512,1002)
	for j in 73:
		var t := j/72.0
		var b := Vector2(60+902*t,112+abs(t-0.52)*641+r(-82,134))
		stroke(a,b,r(4,7),Color("a28358"))
		for k in 26:
			var p := a.lerp(b,r(0.36,1.0))
			var tip := p+Vector2.UP.rotated(r(-1.48,1.48))*r(50,122)
			var tint := Color("efeeaf") if k%7 == 0 else Color("bac6aa")
			stroke(p,tip,r(5,12),tint*r(0.69,1.05),true,r(-21,21))
