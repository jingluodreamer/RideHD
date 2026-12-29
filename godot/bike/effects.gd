extends Node3D

# The mounted node follows road pitch and steering, never bike roll. All live
# particles stay in world space, including the short streak of deposited rubber.
enum { DUST, SMOKE, GRIT, SPARK, MARK }
const FX = preload("res://bike/effects.gdshader")

class Particle:
	var kind: int
	var position: Vector3
	var velocity: Vector3
	var up: Vector3
	var floor_height: float
	var life: float
	var age: float
	var size: float
	var strength: float
	var seed: float

static var _quad: QuadMesh
var _batch: MultiMeshInstance3D
var _pool: Array[Particle] = []
var _live := 0
var _limit := 0
var _hero := false
var _random := RandomNumberGenerator.new()
var _credit := Vector3.ZERO
var _contact := Vector3.ZERO
var _rubber := Vector3.ZERO
var _tracking := false
var _marking := false
var _clock := 0.

func setup(hero: bool) -> void:
	_hero = hero
	_limit = 192 if hero else 68
	if not _quad:
		_quad = QuadMesh.new()
		var surface := ShaderMaterial.new()
		surface.shader = FX
		_quad.material = surface
	_reset()

func _activate() -> void:
	_random.seed = hash(global_position)
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = _quad
	instances.instance_count = _limit
	instances.visible_instance_count = 0
	_batch = MultiMeshInstance3D.new()
	_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_batch.multimesh = instances
	_batch.top_level = true
	add_child(_batch)

func _reset() -> void:
	if _batch:
		_batch.visible = false
		_batch.multimesh.visible_instance_count = 0
	_live = 0
	_credit = Vector3.ZERO
	_tracking = false
	_marking = false

func _spawn(kind: int, point: Vector3, speed: Vector3, up: Vector3, seconds: float,
		size: float, weight: float, lag := 0.) -> void:
	if _live == _limit:
		return
	if _live == _pool.size():
		_pool.append(Particle.new())
	var p := _pool[_live]
	_live += 1
	p.kind = kind
	p.position = point
	p.floor_height = point.dot(up)
	p.up = up
	p.velocity = speed
	p.age = -lag
	p.life = seconds
	p.size = size
	p.strength = weight
	p.seed = _random.randf()

func _emit(dt: float, state: Dictionary, speed: float, dust: float, smoke: float, scrape: float) -> void:
	var right := global_basis.x
	var up := global_basis.y
	var forward := -global_basis.z
	var lean := clampf(state.get("lean",0.),-1.,1.)
	var rear := global_position - forward*.715 + right*(lean*.075) + up*.023
	# Gaps in the simulation or a respawn must not draw a line across the road.
	if not _tracking or rear.distance_to(_contact) > 1.7 + speed*dt*2.:
		_contact = rear
		_marking = false
	_tracking = true
	var factor := 1. if _hero else .42
	var aerosol := maxf(dust,smoke)
	_credit += Vector3(aerosol*minf(185.,51.+speed*2.37),dust*55.,scrape*225.)*dt*factor
	var count := Vector3i(_credit)
	_credit -= Vector3(count)
	for j in count.x:
		var f := (j+.5)/count.x
		var p := _contact.lerp(rear,f)
		var side := _random.randf_range(-1.,1.)
		var v := right*(side*1.18 - lean*.74) + up*_random.randf_range(.66,1.83)
		v += forward*(speed*_random.randf_range(.18,.37))
		_spawn(DUST if dust>0. else SMOKE,p+right*side*.064+up*.049,v,up,
			_random.randf_range(.48,.79),_random.randf_range(.29,.55),aerosol*.43,f*dt)
	for j in count.y:
		var p := _contact.lerp(rear,(j+.5)/count.y)
		var v := right*_random.randf_range(-2.7,2.7)+up*_random.randf_range(.84,3.12)
		v += forward*speed*_random.randf_range(-.15,.46)
		_spawn(GRIT,p,v,up,_random.randf_range(.23,.48),_random.randf_range(.008,.026),.85)
	for j in count.z:
		var side := float(state.rail) if state.get("rail",0) else float(state.get("side",signf(lean)))
		var f := (j+.5)/count.z
		var p := _contact.lerp(rear,f)+right*(.53*side)+forward*_random.randf_range(-.02,.31)
		var v := right*_random.randf_range(-4.3,4.3)+up*_random.randf_range(.17,2.85)
		v += forward*speed*_random.randf_range(.12,.77)
		_spawn(SPARK,p,v,up,_random.randf_range(.115,.35),_random.randf_range(.007,.018),.97,f*dt)
	if smoke > .32:
		if not _marking:
			_rubber = _contact
		var track := rear-_rubber
		if track.length_squared() >= pow(clampf(speed*.024,.063,.86),2.):
			_spawn(MARK,_rubber+track*.5,track,up,1.23 if _hero else .75,.133,.53*smoke)
			_rubber = rear
	_marking = smoke > .32
	_contact = rear

func _update(dt: float, camera: Basis) -> void:
	var origin := global_position
	var mm := _batch.multimesh
	_batch.global_position = origin
	var i := 0
	while i < _live:
		var p := _pool[i]
		var step := dt + minf(p.age,0.)
		p.age += dt
		if p.age >= p.life:
			_live -= 1
			_pool[i] = _pool[_live]
			_pool[_live] = p
			continue
		var t := p.age/p.life
		var x: Vector3
		var y: Vector3
		if p.kind == MARK:
			x = p.velocity.cross(p.up).normalized()*p.size
			y = p.velocity*1.015
		elif p.kind <= SMOKE:
			p.position += p.velocity*step
			p.velocity *= exp(-step*2.05)
			p.velocity.y += step*1.28
			var diameter := p.size + p.age*(2.88+2.04*p.seed)
			var angle := p.seed*TAU + (p.seed-.5)*t*1.34
			x = (camera.x*cos(angle)+camera.y*sin(angle))*diameter
			y = (camera.y*cos(angle)-camera.x*sin(angle))*diameter*.84
		else:
			p.velocity.y -= step*9.81
			p.position += p.velocity*step
			var height := p.position.dot(p.up)-p.floor_height
			if height < 0.:
				p.position -= p.up*height
				p.velocity = p.velocity.bounce(p.up)*.48
			if p.kind == SPARK:
				var streak := p.velocity.limit_length(16.)*(.006+.011*p.seed)
				var side := streak.cross(camera.z).normalized()
				x = side*p.size
				y = streak
			else:
				x = camera.x*p.size
				y = camera.y*p.size*.74
		var orientation := Basis(x,y,x.cross(y).normalized())
		mm.set_instance_transform(i,Transform3D(orientation,p.position-origin))
		mm.set_instance_custom_data(i,Color(p.kind,t,p.strength,p.seed))
		i += 1
	mm.visible_instance_count = _live
	_batch.visible = _live > 0

func pose(delta: float, state: Dictionary) -> void:
	if delta <= 0.:
		return
	var dt := minf(.1,delta)
	var speed := absf(float(state.get("speed",0.)))
	var mode := int(state.get("mode",0))
	var moving := smoothstep(1.5,12.,speed) if state.get("grounded",true) and mode < 3 else 0.
	var dirt := bool(state.get("offroad",false))
	var dust := moving*(.52+.48*smoothstep(4.,22.,speed)) if dirt else 0.
	var lockup := maxf(float(state.get("skid",0.)),.47*smoothstep(.76,1.,state.get("brake",0.))*smoothstep(12.,37.,speed))
	var smoke := moving*smoothstep(.08,.91,lockup) if not dirt and mode==0 else 0.
	var fall := smoothstep(.21,.51,state.get("phase",0.)) if mode==1 else (1. if mode==2 else 0.)
	var scrape := moving*maxf(fall,.65*float(state.get("hit",0.))) if not dirt else 0.
	if state.get("rail",false):
		scrape = maxf(scrape,moving*.36)
	var active := maxf(dust,maxf(smoke,scrape)) > .025
	if not active and not _live:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera or (not _hero and global_position.distance_squared_to(camera.global_position)>1600.):
		_reset()
		return
	var now := float(state.get("time",_clock + dt))
	if now < _clock or now-_clock > .32:
		_reset()
	_clock = now
	if active:
		if not _batch:
			_activate()
		_emit(dt,state,speed,dust,smoke,scrape)
	else:
		_tracking = false
		_marking = false
	if _live:
		_update(dt,camera.global_basis)
