extends RefCounted
# 성장 노드로 여는 스킬: 들이마시기(V), 붙잡고 박치기(잡은 채 F), 눈 레이저(C).
# 지면 내려찍기(F)는 main.gd의 기존 충격파를 그대로 쓴다.
# 모든 피해와 밀림은 기존 경로(absorb_impulse·imbalance·environment_hit·contact_structure)를 지나고,
# 레이저는 관절 구(contact_pose)와 소품 상자에 직접 광선을 맞혀 처음 닿는 곳만 태운다.

const Duel := preload("res://scripts/duel.gd")

const INHALE_COOLDOWN := 7.0
const INHALE_MIN := .45        # 이보다 짧게 누르면 내려찍지 않는다.
const INHALE_MAX := 1.8        # 계속 누르고 있어도 이 시간이 지나면 저절로 내려찍는다.
const INHALE_RANGE := 6.0      # 몸 크기 배수
const INHALE_CONE := .45       # 앞쪽 원뿔 (cos ≈ 63°)
const INHALE_TICK := .2
const INHALE_SLAM_RADIUS := 3.4
const INHALE_SLAM_POWER := 1.45

const HEADBUTT_COOLDOWN := 2.0

const LASER_COOLDOWN := 8.0
const LASER_TIME := 1.2
const LASER_RANGE := 9.0       # 몸 크기 배수
const LASER_TICK := .15
const LASER_COLOR := Color("#ff5a3c")

var game
var inhale_cd := 0.0
var inhaling := false
var inhale_time := 0.0
var inhale_tick := 0.0
var inhale_slam := false
var inhale_strength := 0.0
var headbutt_cd := 0.0
var laser_cd := 0.0
var laser_left := 0.0
var laser_tick := 0.0
var laser_end := Vector3.ZERO
var laser_hit := {}
var beam: MeshInstance3D
var glow: MeshInstance3D
var swirl: MeshInstance3D

func _init(owner_game) -> void:
	game=owner_game

func has(skill:String) -> bool:
	return game.growth_active() and game.growth.has_skill(skill)

func player():
	return game.fighters[0] if not game.fighters.is_empty() else null

func reset() -> void:
	inhale_cd=0.
	inhaling=false
	inhale_slam=false
	inhale_time=0.
	headbutt_cd=0.
	laser_cd=0.
	laser_left=0.
	laser_hit={}
	if beam!=null:
		beam.hide()
		glow.hide()
		swirl.hide()

func free_body(p) -> bool:
	return p!=null and not p.eliminated() and p.link_owner==null and p.grace<=0. and p.stun_left<=0. \
		and p.state in ["idle","run","brake","brace"] and game.carried_prop(p)==null


# --- Inhale ------------------------------------------------------------------

func begin_inhale() -> bool:
	var p=player()
	if not game.playing or p==null or not has("inhale") or inhaling or inhale_slam: return false
	if inhale_cd>0.:
		game.hud.say("들이마시기 재사용 대기  %.1f초" % inhale_cd,1.0)
		return false
	if not free_body(p): return false
	inhaling=true
	inhale_time=0.
	inhale_tick=0.
	inhale_strength=0.
	game.hud.say("들이마시는 중 · V를 떼면 내려찍어",1.2)
	game.play_sound(game.rumble,-12,1.6)
	return true

func end_inhale() -> void:
	if not inhaling: return
	inhaling=false
	var p=player()
	var cd:float=INHALE_COOLDOWN*game.growth.inhale_cooldown_scale()
	if inhale_time<INHALE_MIN or p==null or p.eliminated() or p.link_owner!=null:
		inhale_cd=minf(1.5,cd)
		return
	inhale_cd=cd
	p.slam_target=null
	p.enter_action("stomp")
	inhale_slam=true

func inhale_range(p) -> float:
	return INHALE_RANGE*p.size_factor*game.growth.inhale_range_scale()

func mouth(p) -> Vector3:
	return p.global_position+Vector3(p.facing.x,0,p.facing.y)*.45*p.size_factor+Vector3.UP*2.3*p.size_factor

func _in_cone(p,at:Vector3,reach:float) -> float:
	var offset:Vector2=Vector2(at.x,at.z)-p.planar_position()
	var d:float=offset.length()
	if d>reach: return -1.
	if d>.35*p.size_factor and p.facing.dot(offset/d)<INHALE_CONE: return -1.
	return d

func _step_inhale(dt:float) -> void:
	var p=player()
	if p==null or p.eliminated() or p.link_owner!=null or p.state not in ["idle","run","brake","brace","stagger"]:
		inhaling=false
		inhale_cd=1.5
		return
	inhale_time+=dt
	inhale_strength=smoothstep(0.,.35,inhale_time)
	p.move_speed*=exp(-dt*5.)
	var reach:=inhale_range(p)
	var home:Vector3=p.global_position
	# Loose rubble and flesh drift into the mouth's stream; walking over them still collects as usual.
	for piece in game.field.rubble:
		if piece.age<piece.flight+.18: continue
		var d:=_in_cone(p,piece.landing,reach)
		if d<0.: continue
		var pull:float=(2.5+7.*(1.-d/reach))*p.size_factor*inhale_strength
		var target:=Vector3(home.x,piece.landing.y,home.z)
		piece.landing=piece.landing.move_toward(target,pull*dt)
		piece.node.position=piece.landing+Vector3.UP*(.15*p.size_factor*inhale_strength)
	for drop in game.drops:
		var node:Node3D=drop.node
		var d:=_in_cone(p,node.position,reach)
		if d<0. or drop.age<.4: continue
		var pull:float=(2.5+7.*(1.-d/reach))*p.size_factor*inhale_strength
		var target:=Vector3(home.x,node.position.y,home.z)
		node.position=node.position.move_toward(target,pull*dt)
	inhale_tick-=dt
	if inhale_tick>0.: return
	inhale_tick=INHALE_TICK
	# Lighter bodies are dragged in by their feet; much lighter ones lift off toward the mouth.
	for f in game.fighters:
		if f==p or f.eliminated() or f.link_owner!=null: continue
		var d:=_in_cone(p,f.global_position,reach+f.radius())
		if d<0.: continue
		var ratio:float=p.mass/maxf(.01,f.mass)
		if ratio<1.25: continue
		var toward:Vector2=(p.planar_position()-f.planar_position()).normalized()
		var near:=1.-clampf(d/reach,0.,1.)
		var speed:=clampf((1.2+3.2*near)*sqrt(ratio/1.25)*inhale_strength,.5,5.5)
		f.absorb_impulse(toward,speed,p.mass,false,p)
		f.imbalance(toward,.35*near*clampf(ratio/2.,.5,1.5),"legs")
	# Small props in the stream are wrenched loose bit by bit.
	for prop in game.arena.structures:
		if prop.broken or prop.collision_layer==0: continue
		var d:=_in_cone(p,prop.global_position,reach*.7)
		if d<0.: continue
		var toward:Vector2=p.planar_position()-Vector2(prop.global_position.x,prop.global_position.z)
		game.arena.contact_structure(prop,prop.global_position+Vector3.UP*.3*p.size_factor,toward.normalized(),2.4,p.mass*.6,p,"shove")

func _step_inhale_slam() -> void:
	var p=player()
	if p==null or p.state!="stomp" or p.eliminated():
		inhale_slam=false
		return
	if p.action_time<game.QUAKE_IMPACT_TIME: return
	inhale_slam=false
	var center:Vector3=p.global_position+Vector3(p.facing.x,0,p.facing.y)*.9*p.size_factor
	center.y=0.
	var radius:float=INHALE_SLAM_RADIUS*p.size_factor*sqrt(game.growth.inhale_range_scale())
	game.release_quake(p,center,radius,INHALE_SLAM_POWER,"흡입 내려찍기!")


# --- Headbutt ------------------------------------------------------------------

# Called on F while holding someone. Returns true when the held strike was queued.
func try_headbutt() -> bool:
	var p=player()
	if p==null or not has("headbutt") or p.state!="holding": return false
	if headbutt_cd>0.:
		game.hud.say("박치기 재사용 대기  %.1f초" % headbutt_cd,1.0)
		return true
	if not p.held_strike.is_empty(): return true
	game.taps[&"headbutt"]=true
	headbutt_cd=HEADBUTT_COOLDOWN
	return true


# --- Eye laser -------------------------------------------------------------------

func fire_laser() -> bool:
	var p=player()
	if not game.playing or p==null or not has("laser") or laser_left>0.: return false
	if laser_cd>0.:
		game.hud.say("눈 레이저 재사용 대기  %.1f초" % laser_cd,1.0)
		return false
	if p.eliminated() or p.state in ["down","launched","held","caught"]: return false
	laser_left=LASER_TIME
	laser_tick=0.
	laser_cd=LASER_COOLDOWN
	game.play_sound(game.ping,-6,.55)
	game.hud.say("눈 레이저!",.9)
	return true

func eye(p) -> Vector3:
	var head:Dictionary=p.joint_sample("head")
	var at:Vector3=head.get("center",p.global_position+Vector3.UP*2.65*p.size_factor)
	return at+Vector3(p.facing.x,0,p.facing.y)*float(head.get("radius",.25*p.size_factor))

func laser_length(p) -> float:
	return LASER_RANGE*p.size_factor*game.growth.laser_length_scale()

func laser_aim(p) -> Vector3:
	if game.has_pointer_aim:
		var flat:Vector2=Vector2(game.aim_world.x,game.aim_world.z)-p.planar_position()
		if flat.length()>.3*p.size_factor: return Vector3(game.aim_world.x,0,game.aim_world.z)
	var ahead:Vector2=p.planar_position()+p.facing*laser_length(p)*.8
	return Vector3(ahead.x,0,ahead.y)

static func ray_sphere(from:Vector3, dir:Vector3, center:Vector3, radius:float) -> float:
	var m:=from-center
	var b:=m.dot(dir)
	var c:=m.length_squared()-radius*radius
	if c>0. and b>0.: return -1.
	var disc:=b*b-c
	if disc<0.: return -1.
	return maxf(0.,-b-sqrt(disc))

static func ray_box(from:Vector3, dir:Vector3, lo:Vector3, hi:Vector3) -> float:
	var t0:=0.
	var t1:=INF
	for axis in 3:
		if absf(dir[axis])<1e-6:
			if from[axis]<lo[axis] or from[axis]>hi[axis]: return -1.
			continue
		var a:=(lo[axis]-from[axis])/dir[axis]
		var b:=(hi[axis]-from[axis])/dir[axis]
		t0=maxf(t0,minf(a,b))
		t1=minf(t1,maxf(a,b))
		if t0>t1: return -1.
	return t0

# First thing the beam meets: a joint sphere, a prop box or the ground.
func trace_laser(p, from:Vector3, dir:Vector3, length:float) -> Dictionary:
	var best:={"t":length,"kind":"air"}
	if dir.y<-1e-4:
		var ground:=-from.y/dir.y
		if ground<best.t: best={"t":ground,"kind":"ground"}
	for f in game.fighters:
		if f==p or f.eliminated(): continue
		if Vector2(f.global_position.x-from.x,f.global_position.z-from.z).length()>length+4.*f.size_factor: continue
		for joint in Duel.contact_pose(f):
			var t:=ray_sphere(from,dir,joint.center,float(joint.radius))
			if t>=0. and t<best.t:
				best={"t":t,"kind":"fighter","fighter":f,"joint":joint}
	for prop in game.arena.structures:
		if prop.broken or prop.collision_layer==0 or not "size_box" in prop: continue
		var local_from:Vector3=prop.to_local(from)
		var local_dir:Vector3=(prop.global_basis.inverse()*dir).normalized()
		var half:Vector3=prop.size_box*.5
		var t:=ray_box(local_from,local_dir,Vector3(-half.x,0,-half.z),Vector3(half.x,prop.size_box.y,half.z))
		if t>=0.:
			var world_t:float=(prop.to_global(local_from+local_dir*t)-from).length()
			if world_t<best.t: best={"t":world_t,"kind":"prop","prop":prop}
	best.point=from+dir*float(best.t)
	return best

func _duel_for(a,b):
	for pair in game.pairs:
		var first=game.fighters[pair.i]
		var second=game.fighters[pair.j]
		if (first==a and second==b) or (first==b and second==a): return pair.node
	return game.duel

func _step_laser(dt:float) -> void:
	var p=player()
	if p==null or p.eliminated() or p.state in ["down","launched","held","caught"]:
		laser_left=0.
		return
	laser_left-=dt
	var from:=eye(p)
	var aim:=laser_aim(p)
	var flat:Vector2=Vector2(aim.x,aim.z)-p.planar_position()
	if flat.length_squared()>.0001 and p.state in ["idle","run","brake","brace"]:
		var turn:=clampf(p.facing.angle_to(flat.normalized()),-dt*6.,dt*6.)
		p.facing=p.facing.rotated(turn)
	var dir:=(aim-from).normalized()
	var hit:=trace_laser(p,from,dir,laser_length(p))
	laser_hit=hit
	laser_end=hit.point
	_draw_beam(from,laser_end,p.size_factor)
	laser_tick-=dt
	if laser_tick>0.: return
	laser_tick=LASER_TICK
	var power:float=game.growth.laser_power()
	var axis:=Vector2(dir.x,dir.z).normalized()
	match str(hit.kind):
		"fighter":
			var f=hit.fighter
			var joint:Dictionary=hit.joint
			var normal:Vector3=(hit.point-joint.center).normalized()
			var contact:={"joint":joint.id,"point":hit.point,"normal":normal,"part":joint.part}
			_duel_for(p,f).environment_hit(f,axis,.32*power,str(joint.part),p,contact,maxf(1.,p.mass*.35*power))
		"prop":
			game.arena.contact_structure(hit.prop,hit.point,axis,3.6*power,p.mass*power,p,"laser")
	if str(hit.kind)!="air":
		game.field.burst(hit.point+Vector3.UP*.02,-axis,.55,false)
	if game.trial==game.CITY:
		game.arena.activate_around(hit.point,.6*p.size_factor)
		if game.arena.has_method("blast"): game.arena.blast(hit.point,.45*p.size_factor,p.combat_power()*1.2*power,p)
		game.city.quake(hit.point,.5*p.size_factor)

func _ensure_meshes() -> void:
	if beam!=null and is_instance_valid(beam): return
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=LASER_COLOR
	mat.emission_enabled=true
	mat.emission=LASER_COLOR
	beam=MeshInstance3D.new()
	var tube:=CylinderMesh.new()
	tube.top_radius=1.
	tube.bottom_radius=1.
	tube.height=1.
	tube.radial_segments=8
	tube.rings=1
	beam.mesh=tube
	beam.material_override=mat
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(beam)
	glow=MeshInstance3D.new()
	var ball:=SphereMesh.new()
	ball.radius=1.
	ball.height=2.
	ball.radial_segments=10
	ball.rings=5
	glow.mesh=ball
	var hot:=mat.duplicate()
	hot.albedo_color=Color("#ffd27a")
	hot.emission=Color("#ffd27a")
	glow.material_override=hot
	glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(glow)
	swirl=MeshInstance3D.new()
	var ring:=TorusMesh.new()
	ring.inner_radius=.82
	ring.outer_radius=1.
	ring.rings=16
	ring.ring_segments=6
	swirl.mesh=ring
	var air:=StandardMaterial3D.new()
	air.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	air.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	air.albedo_color=Color(.85,.95,1.,.35)
	swirl.material_override=air
	swirl.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(swirl)
	beam.hide()
	glow.hide()
	swirl.hide()

func _draw_beam(from:Vector3,to:Vector3,sz:float) -> void:
	_ensure_meshes()
	var span:=to-from
	var length:=span.length()
	if length<.001:
		beam.hide()
		return
	var flicker:=1.+.25*sin(Time.get_ticks_msec()*.05)
	var width:=.05*sz*flicker
	var y:=span/length
	var x:=y.cross(Vector3.UP if absf(y.y)<.95 else Vector3.RIGHT).normalized()
	var z:=x.cross(y)
	beam.global_transform=Transform3D(Basis(x*width,y*length,z*width),from+span*.5)
	beam.show()
	glow.global_transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.16*sz*flicker),to)
	glow.show()

func _draw_swirl(p) -> void:
	_ensure_meshes()
	var reach:=inhale_range(p)
	var phase:=fposmod(inhale_time*1.6,1.)
	var at:=mouth(p)
	var ahead:=Vector3(p.facing.x,0,p.facing.y)
	var radius:=lerpf(.45*reach,.06*reach,phase)
	var center:=at+ahead*reach*lerpf(.7,.05,phase)
	center.y=lerpf(.35*p.size_factor,at.y,phase)
	var y:=ahead
	var x:=y.cross(Vector3.UP).normalized()
	var z:=x.cross(y)
	swirl.global_transform=Transform3D(Basis(x*radius,y*radius,z*radius),center)
	(swirl.material_override as StandardMaterial3D).albedo_color.a=.5*inhale_strength*(1.-phase*.6)
	swirl.show()


# --- Frame -------------------------------------------------------------------------

func step(dt:float) -> void:
	inhale_cd=maxf(0.,inhale_cd-dt)
	headbutt_cd=maxf(0.,headbutt_cd-dt)
	if laser_left<=0.: laser_cd=maxf(0.,laser_cd-dt)
	if inhaling:
		_step_inhale(dt)
		if inhaling and inhale_time>=INHALE_MAX: end_inhale()
	if inhale_slam: _step_inhale_slam()
	if laser_left>0.: _step_laser(dt)
	if beam!=null:
		if laser_left<=0.:
			beam.hide()
			glow.hide()
		if inhaling and player()!=null: _draw_swirl(player())
		else: swirl.hide()

# Slots for the HUD skill bar, in key order. Locked skills are left out.
func slots() -> Array:
	var list:=[]
	if has("quake"):
		var full:float=game.QUAKE_COOLDOWN*game.growth.quake_cooldown_scale()
		list.append({"key":"F","name":"내려찍기","left":game.quake_cooldown,"full":full,"active":game.quake_pending})
	if has("inhale"):
		list.append({"key":"V","name":"들이마시기","left":inhale_cd,"full":INHALE_COOLDOWN*game.growth.inhale_cooldown_scale(),"active":inhaling or inhale_slam})
	if has("headbutt"):
		list.append({"key":"잡고 F","name":"박치기","left":headbutt_cd,"full":HEADBUTT_COOLDOWN,"active":false})
	if has("laser"):
		list.append({"key":"C","name":"눈 레이저","left":laser_cd if laser_left<=0. else 0.,"full":LASER_COOLDOWN,"active":laser_left>0.})
	return list
