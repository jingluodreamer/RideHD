extends Node3D
## A cutaway during the native three-second bust delay. Only the actors
## in this shot move. Nothing here sets the outcome or advances the race.
const Racer = preload("res://racer.gd")
const Body = preload("res://rider/rider_mesh.gd")
const Road = preload("res://course/road.gd")
const Driver = preload("res://rider/rider.gd")

var suspect := Racer.new()
var officer := Racer.new()
var lights: Array[OmniLight3D] = []
var bands: Array[MeshInstance3D] = []
var chain := MeshInstance3D.new()
var elapsed := 0.
var _first := 0
var _variant := 0

func begin(road: Road, packet: PackedInt32Array, frame: int, who: int) -> void:
	_first = frame
	_variant = packet[3]
	var z := float(packet[22])
	var i := clampi(floori((z-road.first)/256.),0,road.tiles.size()-2)
	var lane := (road.edge(i,-1)+road.edge(i,1))*.5
	transform = road.at(z,lane)
	add_child(suspect)
	add_child(officer)
	suspect.setup(0,true,false,who)
	officer.setup(15,true,true,0)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("c4cbd5")
	steel.metallic = .85
	steel.roughness = .28
	steel.emission_enabled = true
	steel.emission = Color("565b62")
	var ring := TorusMesh.new()
	ring.inner_radius = .046
	ring.outer_radius = .058
	ring.rings = 32
	ring.ring_segments = 10
	ring.material = steel
	for side in [-1.,1.]:
		var cuff := MeshInstance3D.new()
		cuff.mesh = ring
		add_child(cuff)
		bands.append(cuff)
		var light := OmniLight3D.new()
		light.position = Vector3(1.35+side*.39,1.18,.76)
		light.light_color = Color("ff2630") if side<0. else Color("286aff")
		light.omni_range = 4.
		light.light_specular = .36
		add_child(light)
		lights.append(light)
	var link := CylinderMesh.new()
	link.top_radius = .008
	link.bottom_radius = .008
	link.height = 1.
	link.radial_segments = 10
	link.material = steel
	chain.mesh = link
	add_child(chain)

func animate(dt: float, frame: int, camera: Camera3D) -> void:
	# Recover the phase after a skipped snapshot, with smooth in-between poses.
	elapsed = maxf(elapsed+dt,(frame-_first)/60.)
	var t := elapsed
	var approach := smoothstep(.03,1.48,t)
	var raise := smoothstep(.04,.74,t)
	var lower := smoothstep(1.21,2.25,t)
	var lock := smoothstep(2.07,2.40,t)
	var pan := smoothstep(.0,2.85,t)
	var pulse := sin(t*11.+15.*2.47)
	lights[0].light_energy = 1.4+1.35*pulse
	lights[1].light_energy = 2.4-2.28*pulse
	_park(suspect,_variant,Vector3(-1.15,0.,-.52),.46,dt,t)
	_park(officer,15,Vector3(1.53,0.,-.22),PI+.07,dt,t)
	_surrender(t,raise,lower,lock)
	_detain(t,approach,lower,lock)
	camera.fov = lerpf(36.,33.,pan)
	camera.position = transform*Vector3(-1.26+.75*pan,1.27-.09*pan,3.88-1.25*pan)
	camera.look_at(transform*Vector3(.08,.886+.173*pan,.12),transform.basis.y)

func _park(actor: Racer, model: int, point: Vector3, angle: float, dt: float, t: float) -> void:
	var pose := Transform3D(Basis(Vector3.UP,angle),point)
	actor.bike.transform = pose*Transform3D(Basis(Vector3.BACK,.107),Vector3.ZERO)
	actor._contact.transform = pose.translated_local(Vector3.UP*.012)
	actor.bike.pose(dt,{"time":t,"variant":model,"brake":.38})

func _torso(r: Driver, hip: Vector3, chest: Basis, head: Basis) -> void:
	r._joint(Body.HIPS,hip,Basis.IDENTITY)
	r._joint(Body.CHEST,hip,chest)
	r._joint(Body.HEAD,hip+chest*(r._fit*Vector3(0,.57,-.025))+head*Vector3(0,.106,-.021),head)

func _surrender(t: float, raised: float, lower: float, lock: float) -> void:
	var r := suspect.rider
	var hip := Vector3(-.124,.875-.045*lower+.009*sin(t*4.),-.012)
	var glance := smoothstep(.02,.57,t)*(1.-smoothstep(.86,1.66,t))
	var chest := Basis.from_euler(Vector3(-.085-.27*lower,-.18*glance,.04*glance))
	_torso(r,hip,chest,Basis.from_euler(Vector3(-.11-.45*lower,-1.09*glance,.08*glance)))
	r._model.set_blend_shape_value(0,raised*(1.-.77*lower))
	for j in 2:
		var side := Body.LEFT if j==0 else Body.RIGHT
		var x := -1. if j==0 else 1.
		var mirror := Vector3(x,1,1)
		var boot := Vector3(hip.x+.19*x,.086,.036+.115*x)
		r._limb(side,false,hip+Body.HIP*mirror,boot,Vector3(.12*x,0.,-1.),Basis(Vector3.UP,-.16*x))
		var shoulder := hip+chest*(r._shoulder*mirror)
		var up := shoulder+Vector3(.218*x,.364+.022*sin(t*6.+x),-.062)
		var behind := hip+Vector3((.087-.012*lock)*x,.154+.018*x,.226)
		var wrist := (shoulder+Vector3(.092*x,-.521,-.144)).lerp(up,raised)
		wrist = wrist.lerp(behind,lower)+Vector3(.244*x,.0,.128)*sin(lower*PI)
		var pole := Vector3(.87*x,-.63,.42).lerp(Vector3(.55*x,.145,.79),lower)
		var glove := Basis.from_euler(Vector3(2.98*raised,.16*x,-.19*x*raised))
		glove = glove.slerp(Basis.from_euler(Vector3(-.27,.45*x,-.96*x)),lower)
		r._limb(side,true,shoulder,wrist,pole,glove)
		var arm := r._rig.get_bone_pose(side+Body.FOREARM)
		var hand := r._rig.get_bone_pose(side+Body.HAND)
		bands[j].transform = Transform3D(arm.basis.scaled_local(Vector3(1.,1.83,1.)),hand.origin+arm.basis.y*.029)
		bands[j].visible = t>=2.07+j*.155
	chain.visible = bands[1].visible
	if chain.visible:
		var span := bands[1].position-bands[0].position
		var mid := (bands[1].position+bands[0].position)*.5
		var turn := Basis(Quaternion(Vector3.UP,span.normalized()))
		chain.transform = Transform3D(turn.scaled_local(Vector3(1.,span.length(),1.)),mid)

func _detain(t: float, approach: float, lower: float, lock: float) -> void:
	var r := officer.rider
	var first := smoothstep(.06,.56,t)
	var second := smoothstep(.53,1.07,t)
	var last := smoothstep(1.04,1.47,t)
	var left := (first+last)*.5
	var walk := (left+second)*.5
	var bend := smoothstep(1.15,2.12,t)-.36*smoothstep(2.38,2.97,t)
	var reach := smoothstep(1.10,1.86,t)
	r._model.set_blend_shape_value(0,1.-.86*reach)
	var yaw := .71+.49*approach
	var heading := Basis(Vector3.UP,yaw)
	var location := Vector3(.95,0.,1.49).lerp(Vector3(.36,0.,.53),walk)
	r.transform = Transform3D(heading,location)
	var hip := Vector3(0.,.836-.051*bend+.023*(1.-approach)*sin(t*12.),0.)
	var chest := Basis.from_euler(Vector3(-.18-.273*bend,.078*sin(t*7.),.04*bend))
	_torso(r,hip,chest,Basis(Vector3.RIGHT,-.09-.55*bend+.15*lock))
	for j in 2:
		var side := Body.LEFT if j==0 else Body.RIGHT
		var x := -1. if j==0 else 1.
		var mirror := Vector3(x,1,1)
		var step := left if j==0 else second
		var lift := sin(PI*first)+sin(PI*last) if j==0 else sin(PI*second)
		var boot := Vector3(.95,0.,1.49).lerp(Vector3(.36,0.,.53),step)
		boot += heading*Vector3(.134*x,.086+.093*lift,-.063*x)
		r._limb(side,false,hip+Body.HIP*mirror,r.transform.affine_inverse()*boot,
				Vector3(.24*x,0.,-1.),Basis(Vector3.RIGHT,-.27*lift))
		var shoulder := hip+chest*(r._shoulder*mirror)
		var command := Vector3(.13*x, .10 if j==0 else -.28, -.39 if j==0 else -.26)
		var contact := bands[1].position+Vector3(.042,.038,.049)
		if j==1:
			contact = Vector3(.14,1.38,.10)
		elif lock>0.:
			contact = contact.lerp(Vector3(.18,1.13,.246),lock)
		var goal := r.transform.affine_inverse()*contact
		var wrist := (shoulder+command).lerp(goal,reach)
		wrist.y += .048*sin(PI*lower)
		var glove := Basis(Vector3.RIGHT,lerpf(2.64 if j==0 else 1.16,1.32,reach))
		r._limb(side,true,shoulder,wrist,Vector3(.59*x,-.87,.51),glove)
