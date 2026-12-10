extends Node3D
# 중세 마을 모드: 거인은 마을 사람과 같은 키(1.8 m)로 섞여 있다가 커진다.
# 사람 수백 명을 거인과의 크기 차이·거리에 따라 네 단계로 다룬다.
#   몸체  : 가깝고 비슷한 크기. 강체 하나에 몸통 캡슐과 머리 구. 세게 맞으면 넘어져 구른다.
#   캡슐  : 중간 크기 차이. 회전을 잠근 캡슐 하나. 밀리고 휘청이지만 구르지 않는다.
#   범위  : 아주 작다. 물리 없이 관절 구가 지나간 자리의 사람을 쓸어 담고 질량만 더한다.
#   그림  : 멀리 있는 사람. 물리 없이 걷기만 하고 MultiMesh 한 번으로 그린다.
# 그림은 모든 단계가 같은 MultiMesh를 쓰므로 단계가 바뀌어도 모습이 튀지 않고,
# 바뀔 때 위치와 속도를 그대로 넘긴다. 물리 리소스는 처음 쓸 때 만든다(다른 모드의
# 물리 순서를 바꾸지 않도록 _ready에서는 아무것도 만들지 않는다).

const Duel:=preload("res://scripts/duel.gd")
const MODE:=9
const START_MASS:=100.
const UNIT_M:=1.8/3.248
const GIANT_UNITS:=3.248
const DRAWN:=0
const SWEEP:=1
const CAPSULE:=2
const BODY:=3
const GONE:=4
const TIER_NAMES:=["그림","범위","캡슐","몸체","없음"]
const BODY_CAP:=24
const CAPSULE_CAP:=120
const LAYER_PEOPLE:=32
const WALK:=1.3/UNIT_M
const RUN:=4.2/UNIT_M
const RADIUS:=.22/UNIT_M
const CROWD_STEPS:=[500,1000,2000]
const LIMBS:=["left_hand","right_hand","left_forearm","right_forearm","left_foot","right_foot","left_shin","right_shin"]

var game
var world
var player
var active:=false
var crowd_size:=500
var rng:=RandomNumberGenerator.new()
var clock:=0.
var frame:=0

var pos:=PackedVector3Array()
var vel:=PackedVector3Array()
var goal:=PackedVector2Array()
var tall:=PackedFloat32Array()
var kg:=PackedFloat32Array()
var tier:=PackedByteArray()
var down:=PackedFloat32Array()
var think:=PackedFloat32Array()
var turn_sign:=PackedFloat32Array()
var bodies:Array=[]
var physical:PackedInt32Array=PackedInt32Array()
var sweeping:PackedInt32Array=PackedInt32Array()
var pool_body:Array[RigidBody3D]=[]
var pool_capsule:Array[RigidBody3D]=[]
var mm_body:MultiMesh
var mm_head:MultiMesh
var tier_clock:=0.
var counts:=[0,0,0,0,0]
var swept:=0
var swept_kg:=0.
var crushed:=0
var previous_joints:Dictionary={}
var frame_ms:=16.7
var step_ms:=0.

# Automatic measurement (--village-bench): giant sizes and crowd sizes in turn.
var bench:Array=[]
var bench_stage:=-1
var bench_clock:=0.
var bench_samples:Array=[]
var bench_report:Array[String]=[]

func begin(owner_game,village_world,player_fighter) -> void:
	clear()
	game=owner_game
	world=village_world
	player=player_fighter
	active=true
	clock=0.
	rng.seed=20261210
	_ensure_meshes()
	_spawn_people(crowd_size)
	world.update_live(player.global_position,live_radius())

func clear() -> void:
	for i in bodies.size():
		if bodies[i]!=null: _release_body(i)
	pos.clear(); vel.clear(); goal.clear(); tall.clear(); kg.clear(); tier.clear()
	down.clear(); think.clear(); turn_sign.clear(); bodies.clear()
	physical.clear(); sweeping.clear()
	previous_joints.clear()
	swept=0
	swept_kg=0.
	crushed=0
	counts=[0,0,0,0,0]
	if mm_body!=null:
		mm_body.instance_count=0
		mm_head.instance_count=0
	active=false

func live_radius() -> float:
	return 2.6*player.size_factor+2.

func giant_units() -> float:
	return player.size_factor*GIANT_UNITS

func height_meters() -> float:
	return giant_units()*UNIT_M

func real_mass_kg() -> float:
	return 70.*pow(height_meters()/1.75,3.)

# --- Crowd -------------------------------------------------------------------

func _ensure_meshes() -> void:
	if mm_body!=null: return
	var cloth:=StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo=true
	cloth.roughness=.95
	var capsule:=CapsuleMesh.new()
	capsule.radius=.5
	capsule.height=2.
	capsule.radial_segments=8
	capsule.rings=2
	capsule.material=cloth
	var head:=SphereMesh.new()
	head.radius=.5
	head.height=1.
	head.radial_segments=8
	head.rings=4
	head.material=cloth
	mm_body=MultiMesh.new()
	mm_head=MultiMesh.new()
	for pair in [[mm_body,capsule],[mm_head,head]]:
		var mm:MultiMesh=pair[0]
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=pair[1]
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)

func _spawn_people(n:int) -> void:
	mm_body.instance_count=0
	mm_head.instance_count=0
	mm_body.instance_count=n
	mm_head.instance_count=n
	var clothes:=[Color("7a5a3c"),Color("5f6b3a"),Color("8c3b2e"),Color("3f5670"),Color("b89a62"),Color("6b4a6e"),Color("d8ccb0"),Color("4a4a42")]
	var skins:=[Color("e2b896"),Color("c99a72"),Color("a87652"),Color("eac3a6")]
	for i in n:
		var at:=_free_spot()
		pos.append(Vector3(at.x,0.,at.y))
		vel.append(Vector3.ZERO)
		goal.append(_wander_goal(at))
		var metres:=rng.randf_range(1.55,1.85)
		tall.append(metres/UNIT_M)
		kg.append(70.*pow(metres/1.75,3.))
		tier.append(DRAWN)
		down.append(0.)
		think.append(rng.randf_range(0.,4.))
		turn_sign.append(1. if rng.randf()<.5 else -1.)
		bodies.append(null)
		mm_body.set_instance_color(i,clothes[rng.randi()%clothes.size()])
		mm_head.set_instance_color(i,skins[rng.randi()%skins.size()])
	counts=[n,0,0,0,0]

func _free_spot() -> Vector2:
	for attempt in 60:
		var r:float=sqrt(rng.randf())*(float(world.CORE)+40.)
		var at:Vector2=Vector2.RIGHT.rotated(rng.randf()*TAU)*r
		if not world.blocked(at.x,at.y) and (player==null or at.distance_to(player.planar_position())>6.): return at
	return world.SQUARE+Vector2(rng.randf_range(-20,20),rng.randf_range(-20,20))

func _wander_goal(from:Vector2) -> Vector2:
	for attempt in 8:
		var to:=from+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(15.,60.)
		if not world.blocked(to.x,to.y) and to.length()<world.CORE+50.: return to
	return world.SQUARE

func set_crowd(n:int) -> void:
	crowd_size=n
	if active: begin(game,world,player)

func next_crowd() -> int:
	var at:=CROWD_STEPS.find(crowd_size)
	set_crowd(CROWD_STEPS[(at+1)%CROWD_STEPS.size()])
	return crowd_size

# Debug growth for testing the tiers before real growth arrives.
func scale_giant(factor:float) -> void:
	player.mass=clampf(player.mass*factor,START_MASS,60000.)
	player.refresh_size()

# --- Tiers --------------------------------------------------------------------

func _assign_tiers() -> void:
	var g:Vector2=player.planar_position()
	var hg:=giant_units()
	var body_r:=maxf(10.,2.2*hg)
	var capsule_r:=maxf(18.,2.6*hg)
	var sweep_r:=1.5*hg+6.
	var near:Array=[]
	for i in pos.size():
		if tier[i]==GONE: continue
		var d:=Vector2(pos[i].x-g.x,pos[i].z-g.y).length()
		if d<maxf(capsule_r,sweep_r)*1.2: near.append(Vector2(d,i))
		elif tier[i]!=DRAWN and down[i]<=0.: _set_tier(i,DRAWN)
	near.sort_custom(func(a,b): return a.x<b.x)
	var bodies_left:=BODY_CAP
	var capsules_left:=CAPSULE_CAP
	for entry in near:
		var i:=int(entry.y)
		var d:float=entry.x
		var ratio:=hg/tall[i]
		var now:=int(tier[i])
		# Hysteresis: keep a tier a little past its threshold so nothing flickers.
		var keep_body:=1.15 if now==BODY else 1.
		var keep_capsule:=1.15 if now>=CAPSULE else 1.
		var want:=DRAWN
		if ratio<2.5*keep_body and d<body_r*keep_body and bodies_left>0: want=BODY
		elif ratio<7.*keep_capsule and d<capsule_r*keep_capsule and capsules_left>0: want=CAPSULE
		elif ratio>=6. and d<sweep_r: want=SWEEP
		# A tumbling body finishes its fall before it changes tier.
		if down[i]>0. and now>=CAPSULE: want=now
		if want==BODY: bodies_left-=1
		elif want==CAPSULE: capsules_left-=1
		if want!=now: _set_tier(i,want)
	physical.clear()
	sweeping.clear()
	counts=[0,0,0,0,0]
	for i in pos.size():
		counts[tier[i]]+=1
		if tier[i]>=CAPSULE: physical.append(i)
		elif tier[i]==SWEEP: sweeping.append(i)

func _set_tier(i:int,to:int) -> void:
	var from:=int(tier[i])
	if from>=CAPSULE and to<CAPSULE: _release_body(i)
	elif from>=CAPSULE and to>=CAPSULE and from!=to: _release_body(i)
	tier[i]=to
	if to>=CAPSULE and bodies[i]==null: _take_body(i,to==BODY)

func _make_body(full:bool) -> RigidBody3D:
	var b:=RigidBody3D.new()
	b.gravity_scale=1./UNIT_M
	b.can_sleep=false
	b.center_of_mass_mode=RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var torso:=CollisionShape3D.new()
	torso.shape=CapsuleShape3D.new()
	(torso.shape as CapsuleShape3D).radius=RADIUS
	b.add_child(torso)
	if full:
		var head:=CollisionShape3D.new()
		head.shape=SphereShape3D.new()
		b.add_child(head)
	var damp:=PhysicsMaterial.new()
	damp.friction=.8
	damp.bounce=0.
	b.physics_material_override=damp
	add_child(b)
	return b

func _take_body(i:int,full:bool) -> void:
	var pool:Array[RigidBody3D]=pool_body if full else pool_capsule
	var b:RigidBody3D=pool.pop_back() if not pool.is_empty() else _make_body(full)
	var h:=tall[i]
	var torso:CapsuleShape3D=(b.get_child(0) as CollisionShape3D).shape
	torso.height=h*(.87 if full else 1.)
	(b.get_child(0) as CollisionShape3D).position=Vector3.UP*h*(.435 if full else .5)
	if full:
		var head:=b.get_child(1) as CollisionShape3D
		(head.shape as SphereShape3D).radius=h*.065
		head.position=Vector3.UP*h*.935
	b.center_of_mass=Vector3.UP*h*.5
	b.mass=kg[i]
	b.collision_layer=LAYER_PEOPLE
	b.collision_mask=1|16|LAYER_PEOPLE
	_lock(b,true)
	b.global_transform=Transform3D(Basis(),pos[i])
	b.linear_velocity=vel[i]
	b.angular_velocity=Vector3.ZERO
	b.freeze=false
	b.set_meta("full",full)
	bodies[i]=b

func _release_body(i:int) -> void:
	var b:RigidBody3D=bodies[i]
	if b==null: return
	if is_instance_valid(b):
		pos[i]=b.global_position
		pos[i].y=maxf(0.,pos[i].y)
		vel[i]=b.linear_velocity
		b.freeze=true
		b.collision_layer=0
		b.collision_mask=0
		b.global_position=Vector3(0,-50,0)
		(pool_body if b.get_meta("full",false) else pool_capsule).append(b)
	bodies[i]=null

func _lock(b:RigidBody3D,upright:bool) -> void:
	b.axis_lock_angular_x=upright
	b.axis_lock_angular_z=upright
	b.axis_lock_angular_y=upright

# --- Step ----------------------------------------------------------------------

func step(dt:float) -> void:
	if not active or player==null: return
	var started:=Time.get_ticks_usec()
	clock+=dt
	frame+=1
	world.heft_reference=player.mass
	world.collider_floor=.85*player.size_factor
	world.giant_height_m=height_meters()
	var cam:Camera3D=game.camera
	world.set_cutaway(player.global_position+Vector3.UP*giant_units()*.5,cam.global_basis.z,giant_units()*.9+3. if height_meters()<10. else 0.)
	world.update_live(player.global_position,live_radius())
	tier_clock-=dt
	if tier_clock<=0.:
		tier_clock=.15
		_assign_tiers()
	var pose:Array[Dictionary]=Duel.contact_pose(player)
	var speeds:={}
	for j in pose:
		var before:Vector3=previous_joints.get(j.id,j.center)
		speeds[j.id]=(Vector3(j.center)-before)/maxf(dt,.0001)
		previous_joints[j.id]=j.center
	var g:Vector2=player.planar_position()
	var hg:=giant_units()
	_move_crowd(dt,g,hg)
	for i in physical: _touch_body(i,pose,speeds,hg)
	for i in sweeping: _sweep(i,pose)
	_draw_crowd()
	step_ms=lerpf(step_ms,(Time.get_ticks_usec()-started)/1000.,.1)
	if bench_stage>=0: _step_bench(dt)
	if shot_dir!="": _step_shots(dt)

func _process(dt:float) -> void:
	if active: frame_ms=lerpf(frame_ms,dt*1000.,.05)

func _desire(i:int,here:Vector2,g:Vector2,hg:float) -> Vector2:
	var away:=here-g
	var d:=away.length()
	if hg/tall[i]>1.5 and d<5.*hg+8.:
		return (away/maxf(d,.01))*RUN
	var to:=goal[i]-here
	think[i]-=1.
	if to.length()<2. or think[i]<=0.:
		goal[i]=_wander_goal(here)
		think[i]=rng.randf_range(400.,1200.)
		to=goal[i]-here
	return to.normalized()*WALK

func _steer(i:int,here:Vector2,want:Vector2) -> Vector2:
	if want.is_zero_approx(): return want
	var ahead:=here+want.normalized()*(RADIUS+1.2)
	if not world.blocked(ahead.x,ahead.y): return want
	var side:=want.rotated(PI*.5*turn_sign[i])
	ahead=here+side.normalized()*(RADIUS+1.2)
	if not world.blocked(ahead.x,ahead.y): return side
	turn_sign[i]=-turn_sign[i]
	think[i]=0.
	return -want*.5

func _move_crowd(dt:float,g:Vector2,hg:float) -> void:
	var slice:=frame%4
	for i in pos.size():
		var t:=int(tier[i])
		if t==GONE: continue
		var here:=Vector2(pos[i].x,pos[i].z)
		var far:=t==DRAWN and here.distance_squared_to(g)>pow(maxf(120.,4.*hg),2)
		# Far walkers think and move every fourth frame.
		if far and i%4!=slice: continue
		var step_dt:=dt*(4. if far else 1.)
		down[i]=maxf(0.,down[i]-step_dt)
		if t>=CAPSULE:
			var b:RigidBody3D=bodies[i]
			if b==null: continue
			var bp:=b.global_position
			pos[i]=bp
			here=Vector2(bp.x,bp.z)
			if down[i]>0.: continue
			if not b.axis_lock_angular_x:
				# Back on its feet after a fall.
				b.global_transform=Transform3D(Basis(),Vector3(bp.x,maxf(0.,bp.y),bp.z))
				b.angular_velocity=Vector3.ZERO
				_lock(b,true)
			var want:=_steer(i,here,_desire(i,here,g,hg))
			var lv:=b.linear_velocity
			var flat:=Vector2(lv.x,lv.z).lerp(want,1.-exp(-step_dt*6.))
			b.linear_velocity=Vector3(flat.x,lv.y,flat.y)
			continue
		var v:=vel[i]
		var p:=pos[i]
		if p.y>0. or v.y>0.:
			v.y-=9.8/UNIT_M*step_dt
			p+=v*step_dt
			if p.y<=0.:
				p.y=0.
				v=Vector3.ZERO
				down[i]=maxf(down[i],.8)
			pos[i]=p
			vel[i]=v
			continue
		if down[i]>0.:
			vel[i]=Vector3.ZERO
			continue
		var want:=_steer(i,here,_desire(i,here,g,hg))
		var flat:=Vector2(v.x,v.z).lerp(want,1.-exp(-step_dt*5.))
		var next:=here+flat*step_dt
		if world.blocked(next.x,next.y):
			flat=Vector2.ZERO
			next=here
		vel[i]=Vector3(flat.x,0.,flat.y)
		pos[i]=Vector3(next.x,0.,next.y)

# Giant joints against people with physics: pushed aside, knocked flat, or stamped on.
func _touch_body(i:int,pose:Array[Dictionary],speeds:Dictionary,hg:float) -> void:
	var b:RigidBody3D=bodies[i]
	if b==null: return
	var p:=b.global_position
	var h:=tall[i]
	var ratio:=hg/h
	for j in pose:
		var c:Vector3=j.center
		var rj:float=j.radius
		if absf(c.x-p.x)>rj+RADIUS+h or absf(c.z-p.z)>rj+RADIUS+h: continue
		var q:=Vector3(p.x,clampf(c.y,p.y+RADIUS,p.y+h-RADIUS),p.z)
		var off:=q-c
		var dist:=off.length()
		if dist>=rj+RADIUS: continue
		var v:Vector3=speeds.get(j.id,Vector3.ZERO)
		if ratio>=3. and str(j.part)=="legs" and c.y>p.y+h*.35 and v.y<-.2:
			_remove(i,false)
			return
		var n:=off/dist if dist>.001 else Vector3.RIGHT
		var flat:=Vector3(n.x,0.,n.z)
		flat=flat.normalized() if flat.length_squared()>.0001 else Vector3(player.facing.x,0,player.facing.y)
		var closing:=maxf(0.,v.dot(flat))
		b.global_position+=flat*(rj+RADIUS-dist)
		var lv:=b.linear_velocity
		var push:=flat*maxf(closing*1.25,1.5)
		if Vector3(lv.x,0,lv.z).dot(flat)<push.length(): lv=Vector3(push.x,lv.y,push.z)
		# Hit hard relative to its own size: off its feet.
		if closing*ratio>6.:
			lv.y=maxf(lv.y,closing*.35)
			down[i]=rng.randf_range(1.4,2.6)
			if b.get_meta("full",false):
				_lock(b,false)
				b.angular_velocity=flat.cross(Vector3.UP)*-closing*.6
		b.linear_velocity=lv

# Tiny people: a limb passing through them takes them, no physics involved.
func _sweep(i:int,pose:Array[Dictionary]) -> void:
	var p:=pos[i]
	var mid:=p+Vector3.UP*tall[i]*.5
	for j in pose:
		if not (str(j.id) in LIMBS or str(j.part)=="legs"): continue
		var r:float=float(j.radius)+RADIUS+tall[i]*.5
		if Vector3(j.center).distance_squared_to(mid)<r*r:
			_remove(i,true)
			return

func _remove(i:int,collected:bool) -> void:
	if bodies[i]!=null: _release_body(i)
	tier[i]=GONE
	if collected:
		swept+=1
		swept_kg+=kg[i]
	else: crushed+=1
	mm_body.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(pos[i].x,-5,pos[i].z)))
	mm_head.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(pos[i].x,-5,pos[i].z)))

func _draw_crowd() -> void:
	var w:=RADIUS*2.
	for i in pos.size():
		var t:=int(tier[i])
		if t==GONE: continue
		var h:=tall[i]
		var frame_basis:=Basis()
		var origin:=pos[i]
		if t>=CAPSULE and bodies[i]!=null:
			var bt:Transform3D=bodies[i].global_transform
			frame_basis=bt.basis
			origin=bt.origin
		elif down[i]>0. and origin.y<=0.:
			# A fallen walker lies flat until it gets up.
			frame_basis=Basis(Vector3.RIGHT,PI*.5)
		else:
			var speed:=Vector2(vel[i].x,vel[i].z).length()
			if speed>.3: origin.y+=absf(sin(clock*speed*1.6+i))*h*.025
		mm_body.set_instance_transform(i,Transform3D(frame_basis*Basis.from_scale(Vector3(w,h*.435,w*.8)),origin+frame_basis*Vector3(0,h*.435,0)))
		mm_head.set_instance_transform(i,Transform3D(frame_basis*Basis.from_scale(Vector3.ONE*h*.13),origin+frame_basis*Vector3(0,h*.935,0)))

# --- HUD -------------------------------------------------------------------------

func status_line() -> String:
	var alive:int=pos.size()-int(counts[GONE])
	return "마을 사람 %d/%d · 쓸어 담음 %d명 (%s kg) · 밟힘 %d명" % [alive,pos.size(),swept,str(roundi(swept_kg)),crushed]

func village_line() -> String:
	return "무너진 건물 %d / %d채" % [world.broken_count,world.building_count]

func perf_line() -> String:
	return "FPS %d · 프레임 %.1f ms · 마을 계산 %.2f ms · 몸체 %d · 캡슐 %d · 범위 %d · 그림 %d · 충돌 건물 %d" % [Engine.get_frames_per_second(),frame_ms,step_ms,counts[BODY],counts[CAPSULE],counts[SWEEP],counts[DRAWN],world.live.size()]

# --- Bench -----------------------------------------------------------------------

func begin_bench() -> void:
	bench=[]
	for crowd in CROWD_STEPS:
		for mass in [100.,700.,4000.,43000.]:
			bench.append({"crowd":crowd,"mass":mass})
	bench_stage=-1
	_next_bench_stage()

func _next_bench_stage() -> void:
	bench_stage+=1
	if bench_stage>=bench.size():
		_bench_log("VILLAGE_BENCH done")
		bench_stage=-1
		get_tree().quit()
		return
	var s:Dictionary=bench[bench_stage]
	if int(s.crowd)!=crowd_size:
		crowd_size=int(s.crowd)
		begin(game,world,player)
		bench_stage=bench.find(s)
	player.mass=float(s.mass)
	player.refresh_size()
	player.global_position=Vector3(world.SQUARE.x,0,world.SQUARE.y+12.)
	# Fresh crowd around the giant for each stage, so every tier has members.
	var g:Vector2=player.planar_position()
	for i in pos.size():
		if tier[i]==GONE: continue
		if bodies[i]!=null: _release_body(i)
		tier[i]=DRAWN
		var at:=_free_spot()
		if i%3==0:
			for attempt in 10:
				var near:=g+Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(4.,maxf(20.,3.*giant_units()))
				if not world.blocked(near.x,near.y):
					at=near
					break
		pos[i]=Vector3(at.x,0,at.y)
		vel[i]=Vector3.ZERO
		down[i]=0.
	tier_clock=0.
	bench_clock=0.
	bench_samples=[]
	_bench_log("VILLAGE_BENCH stage %d playing=%s" % [bench_stage,str(game.playing)])

func _step_bench(dt:float) -> void:
	bench_clock+=dt
	if bench_clock>1.5: bench_samples.append([frame_ms,step_ms,Engine.get_frames_per_second()])
	if bench_clock<6.: return
	var f:=0.
	var s:=0.
	var worst:=0.
	for x in bench_samples:
		f+=x[0]
		s+=x[1]
		worst=maxf(worst,x[0])
	var n:=maxf(1.,bench_samples.size())
	var line:="VILLAGE_BENCH crowd=%d height=%.1fm frame=%.2fms worst=%.1fms village=%.2fms body=%d capsule=%d sweep=%d drawn=%d gone=%d live=%d" % [pos.size(),height_meters(),f/n,worst,s/n,counts[BODY],counts[CAPSULE],counts[SWEEP],counts[DRAWN],counts[GONE],world.live.size()]
	_bench_log(line)
	bench_report.append(line)
	_next_bench_stage()

# Written line by line and flushed, so a killed run still leaves its results.
func _bench_log(line:String) -> void:
	print(line)
	var path:=OS.get_executable_path().get_base_dir().path_join("village-bench.log")
	var file:=FileAccess.open(path,FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if file==null: return
	file.seek_end()
	file.store_line(line)
	file.close()

# --- Screenshots (VILLAGE_SHOT_DIR=...): one picture per detail level, then quit. ---

var shot_dir:=""
var shot_stage:=0
var shot_clock:=0.
const SHOT_MASSES:=[100.,1860.,18300.]

func begin_shots(dir:String) -> void:
	shot_dir=dir
	shot_stage=0
	shot_clock=0.
	player.mass=SHOT_MASSES[0]
	player.refresh_size()

func _step_shots(dt:float) -> void:
	shot_clock+=dt
	if shot_clock<3.: return
	var image:=get_viewport().get_texture().get_image()
	image.save_png(shot_dir.path_join("village-%d.png" % shot_stage))
	shot_stage+=1
	shot_clock=0.
	if shot_stage>=SHOT_MASSES.size():
		get_tree().quit()
		return
	player.mass=SHOT_MASSES[shot_stage]
	player.refresh_size()
