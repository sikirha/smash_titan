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
# Loaded on first use: preloading it here shifts resource ids for every other mode
# and changes their physics results (dino_play25).
const VILLAGE_PROPS_PATH:="res://scripts/village_props.gd"
var props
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
# Share of the giant's weight behind each kind of limb when it bumps a person (a driven
# limb carries more than its own mass), the bounce, and the speed change that floors one.
const LIMB_SHARE:={"legs":.35,"torso":.7,"head":.1,"arms":.15}
const BUMP_BOUNCE:=.2
const FALL_DV:=2.2
const CROWD_STEPS:=[500,1000,2000]
const MAX_DEFENDERS:=90
# Roles and moods for the crowd's reactions.
const VILLAGER:=0
const GUARD:=1
const SPEAR:=2
const ARCHER:=3
const KNIGHT:=4
const CALM:=0
const ALERT:=1
const FLEE:=2
const FIGHT:=3
const COWER:=4
const REFUGE:=5
const HELD:=6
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
var role:=PackedByteArray()
var mood:=PackedByteArray()
var mood_t:=PackedFloat32Array()
var next_mood:=PackedByteArray()
var courage:=PackedFloat32Array()
var cool:=PackedFloat32Array()
var villagers:=0
var sheltered:=0
var eaten:=0
var defenders_down:=0
var bodies:Array=[]
var physical:PackedInt32Array=PackedInt32Array()
var sweeping:PackedInt32Array=PackedInt32Array()
var pool_body:Array[RigidBody3D]=[]
var pool_capsule:Array[RigidBody3D]=[]
var mm_body:MultiMesh
var mm_head:MultiMesh
# Animated people (baked Quaternius characters); the capsules stay as a fallback.
const CrowdLook:=preload("res://scripts/crowd_look.gd")
var look:CrowdLook
var cloth_tint:=PackedColorArray()
var skin_tone:=PackedFloat32Array()
var hair_tone:=PackedFloat32Array()
var yaw:=PackedFloat32Array()
var anim_phase:=PackedFloat32Array()
var act_t:=PackedFloat32Array()
var act_kind:=PackedByteArray()
var draw_dt:=0.
# Animation last drawn for people in physics bodies (read by tests).
var last_anim:Dictionary={}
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
	_plant_fruit()
	if props==null:
		props=load(VILLAGE_PROPS_PATH).new()
		add_child(props)
	props.setup(self,world)
	if not world.building_fell.is_connected(_on_building_fell): world.building_fell.connect(_on_building_fell)
	world.update_live(player.global_position,live_radius())

func clear() -> void:
	for i in bodies.size():
		if bodies[i]!=null: _release_body(i)
	pos.clear(); vel.clear(); goal.clear(); tall.clear(); kg.clear(); tier.clear()
	down.clear(); think.clear(); turn_sign.clear(); bodies.clear()
	cloth_tint.clear(); skin_tone.clear(); hair_tone.clear(); yaw.clear(); anim_phase.clear(); act_t.clear(); act_kind.clear()
	role.clear(); mood.clear(); mood_t.clear(); next_mood.clear(); courage.clear(); cool.clear()
	_clear_threats()
	if food_layer!=null:
		food_layer.hide()
		food_glow.hide()
	physical.clear(); sweeping.clear()
	previous_joints.clear()
	swept=0
	swept_kg=0.
	crushed=0
	counts=[0,0,0,0,0]
	if mm_body!=null:
		mm_body.instance_count=0
		mm_head.instance_count=0
	if props!=null: props.clear()
	active=false

func live_radius() -> float:
	return 2.6*player.size_factor+2.

func giant_units() -> float:
	return player.size_factor*GIANT_UNITS

func height_meters() -> float:
	return giant_units()*UNIT_M

# Walking pace grows faster than leg length so a big giant still crosses the town
# quickly: v = PACE_M_S * (height / 1.8 m)^PACE_EXP.
# 1.8 m ≈ 3.8 m/s, 5 m ≈ 8.5 m/s, 12 m ≈ 17 m/s, 20 m ≈ 26 m/s, 50 m ≈ 54 m/s.
const PACE_M_S:=3.8
const PACE_EXP:=.8
# Time to reach that pace: 0.6 s at 1.8 m, 2 s at 20 m, 3.2 s at 50 m.
const ACCEL_S:=.6

func pace_scale() -> float:
	return maxf(1.,PACE_M_S*pow(height_meters()/1.8,PACE_EXP)/UNIT_M/player.TOP_SPEED)

func real_mass_kg() -> float:
	return 70.*pow(height_meters()/1.75,3.)

# --- Crowd -------------------------------------------------------------------

func _ensure_meshes() -> void:
	if mm_body!=null: return
	look=CrowdLook.new()
	add_child(look)
	if OS.get_environment("VILLAGE_NO_LOOK")=="1" or not look.load_assets():
		look.queue_free()
		look=null
	elif OS.get_environment("VILLAGE_NO_SPRITES")!="1": look.bake_sprites()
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
	villagers=n
	var total:=n+MAX_DEFENDERS
	mm_body.instance_count=0
	mm_head.instance_count=0
	mm_body.instance_count=total
	mm_head.instance_count=total
	var clothes:=[Color("7a5a3c"),Color("5f6b3a"),Color("8c3b2e"),Color("3f5670"),Color("b89a62"),Color("6b4a6e"),Color("d8ccb0"),Color("4a4a42")]
	var skins:=[Color("e2b896"),Color("c99a72"),Color("a87652"),Color("eac3a6")]
	var variants:=PackedInt32Array()
	for i in total:
		var at:=_free_spot()
		pos.append(Vector3(at.x,0.,at.y))
		vel.append(Vector3.ZERO)
		goal.append(_wander_goal(at))
		var metres:=rng.randf_range(1.55,1.85)
		tall.append(metres/UNIT_M)
		kg.append(70.*pow(metres/1.75,3.))
		tier.append(DRAWN if i<n else GONE)
		down.append(0.)
		think.append(rng.randf_range(0.,4.))
		turn_sign.append(1. if rng.randf()<.5 else -1.)
		bodies.append(null)
		role.append(VILLAGER)
		mood.append(CALM)
		mood_t.append(0.)
		next_mood.append(CALM)
		courage.append(pow(rng.randf(),1.6))
		cool.append(rng.randf_range(0.,1.5))
		mm_body.set_instance_color(i,clothes[rng.randi()%clothes.size()])
		mm_head.set_instance_color(i,skins[rng.randi()%skins.size()])
		cloth_tint.append(VILLAGE_CLOTHES[rng.randi()%VILLAGE_CLOTHES.size()])
		skin_tone.append(rng.randf())
		hair_tone.append(rng.randf())
		yaw.append(rng.randf()*TAU)
		anim_phase.append(rng.randf())
		act_t.append(0.)
		act_kind.append(0)
		if look!=null: variants.append((3 if rng.randf()<.7 else 4) if i>=n else [0,1,0,1,2][rng.randi()%5])
		if i>=n: _hide(i)
	if look!=null:
		look.assign(variants)
		mm_body.instance_count=0
		mm_head.instance_count=0
		for i in range(n,total): look.hide_person(i)
	counts=[n,0,0,0,total-n]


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
		if mood[i]==HELD: want=DRAWN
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
	# Walking is driven by setting velocity; ground friction would cancel it.
	# A tumbling body gets its friction back so it rolls to a stop.
	if b.physics_material_override!=null: b.physics_material_override.friction=0. if upright else .8

# --- Step ----------------------------------------------------------------------

func step(dt:float) -> void:
	if not active or player==null: return
	var started:=Time.get_ticks_usec()
	clock+=dt
	frame+=1
	world.heft_reference=player.mass
	world.absorb=RUBBLE_SHARE*growth_share()
	world.collider_floor=.85*player.size_factor
	world.giant_height_m=height_meters()
	var cam:Camera3D=game.camera
	var body_up:=Vector3.UP*giant_units()
	world.set_occluders(cam.global_position,[player.global_position+body_up*.15,player.global_position+body_up*.55,player.global_position+body_up*.95])
	_step_food_marks(cam)
	world.update_live(player.global_position,live_radius())
	_check_evacuation()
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
	if props!=null: props.step(dt,player,pose,speeds)
	_move_crowd(dt,g,hg)
	for i in physical: _touch_body(i,pose,speeds,hg)
	for i in sweeping: _sweep(i,pose)
	subdued=maxf(0.,subdued-dt)
	_restock_fruit(dt,g)
	_update_stars(dt)
	_step_moods(dt,g,hg)
	_step_defenders(dt)
	_step_missiles(dt,pose)
	_step_ballistae(dt,pose)
	_step_meals(dt)
	_step_absorb(dt)
	draw_dt=dt
	_draw_crowd()
	player.speed_scale=pace_scale()
	player.accel_time=ACCEL_S*sqrt(height_meters()/1.8)
	step_ms=lerpf(step_ms,(Time.get_ticks_usec()-started)/1000.,.1)
	if bench_stage>=0: _step_bench(dt)
	if shot_dir!="": _step_shots(dt)

func _process(dt:float) -> void:
	if active: frame_ms=lerpf(frame_ms,dt*1000.,.05)

func _desire(i:int,here:Vector2,g:Vector2,hg:float) -> Vector2:
	var away:=here-g
	var d:=away.length()
	var ratio:=hg/tall[i]
	var m:=int(mood[i])
	if m==CALM and ratio>1.5 and d<5.*hg+8.:
		# Something that big walking up the lane is alarming on its own.
		_alert(i,d)
		m=int(mood[i])
	match m:
		ALERT, COWER, HELD:
			return Vector2.ZERO
		FLEE:
			var out:=away/maxf(d,.01)
			# The one the giant is chasing to grab panics and stumbles: it cannot outrun it.
			var run:=minf(RUN,.55*PACE_M_S*pow(height_meters()/1.8,PACE_EXP)/UNIT_M) if game.village_chase==i else RUN
			return out.rotated(sin(clock*1.3+i)*.35)*run
		REFUGE:
			var gate:Vector2=world.CASTLE+Vector2(0,world.CASTLE_HALF+6.)
			var inside:Vector2=world.CASTLE
			var to:=(gate if here.distance_to(inside)>world.CASTLE_HALF+4. and absf(here.x-gate.x)>4. else inside)-here
			if goal[i].distance_to(world.CASTLE)>1.: to=goal[i]-here
			if to.length()<6.:
				sheltered+=1
				_hide(i)
				tier[i]=GONE
				return Vector2.ZERO
			return to.normalized()*RUN
		FIGHT:
			return _fight_move(i,here,g,hg,away,d)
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
		if mood[i]==HELD: continue
		if t>=CAPSULE:
			var b:RigidBody3D=bodies[i]
			if b==null: continue
			var bp:=b.global_position
			pos[i]=bp
			here=Vector2(bp.x,bp.z)
			vel[i]=b.linear_velocity
			if down[i]>0.:
				# Feet have no grip in a fall: slide to a stop on the ground (upright bodies
				# carry no friction so their walking speed is not eaten by it).
				if bp.y<tall[i]*.1:
					var slow:=b.linear_velocity
					var keep:=exp(-step_dt*3.5)
					b.linear_velocity=Vector3(slow.x*keep,slow.y,slow.z*keep)
				continue
			if not b.axis_lock_angular_x:
				# Back on its feet after a fall.
				b.global_transform=Transform3D(Basis(),Vector3(bp.x,maxf(0.,bp.y),bp.z))
				b.angular_velocity=Vector3.ZERO
				_lock(b,true)
			var want:=_steer(i,here,_desire(i,here,g,hg))
			var lv:=b.linear_velocity
			var flat:=Vector2(lv.x,lv.z).lerp(want,1.-exp(-step_dt*8.))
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
				act_kind[i]=ACT_FALL
				act_t[i]=.55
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
		b.global_position+=flat*(rj+RADIUS-dist)
		var lv:=b.linear_velocity
		# Momentum exchange between the limb (its share of the giant's weight) and the
		# person: an equal-size giant only shoves, a much heavier one sends them flying.
		var closing:=maxf(0.,(v-lv).dot(flat))
		var limb:float=player.mass*.7*float(LIMB_SHARE.get(str(j.part),.2))
		var own:float=kg[i]
		var dv:=closing*(1.+BUMP_BOUNCE)*limb/(limb+own)
		if dv>0.:
			lv+=flat*dv
			player.recoil-=Vector2(flat.x,flat.z)*dv*own/maxf(1.,player.mass*.7)
		# Hit hard for its own weight: off its feet.
		if dv*UNIT_M>FALL_DV:
			lv.y=maxf(lv.y,dv*.3)
			down[i]=rng.randf_range(1.4,2.6)
			act_kind[i]=ACT_FALL
			act_t[i]=0.
			if role[i]==VILLAGER:
				mood[i]=FLEE
				mood_t[i]=rng.randf_range(8.,14.)
			raise_heat(1.5,p,18.)
			if b.get_meta("full",false):
				_lock(b,false)
				b.angular_velocity=flat.cross(Vector3.UP)*-closing*.6
		elif closing>.4 and act_kind[i]!=ACT_FLINCH and down[i]<=0.:
			# A bump that does not floor them still makes them flinch.
			act_kind[i]=ACT_FLINCH
			act_t[i]=0.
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

func _hide(i:int) -> void:
	var gone:=Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(pos[i].x,-5,pos[i].z))
	if look!=null:
		look.hide_person(i)
		return
	mm_body.set_instance_transform(i,gone)
	mm_head.set_instance_transform(i,gone)

func _remove(i:int,collected:bool) -> void:
	if bodies[i]!=null: _release_body(i)
	tier[i]=GONE
	if role[i]!=VILLAGER: defenders_down+=1
	elif collected:
		swept+=1
		swept_kg+=kg[i]
	else: crushed+=1
	_hide(i)
	raise_heat(5.,Vector3(pos[i].x,0,pos[i].z),30.)

func _draw_crowd() -> void:
	if look!=null:
		_draw_people()
		return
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
		elif mood[i]==COWER:
			# Crouched, arms over the head.
			frame_basis=Basis.from_scale(Vector3(1.15,.55,1.15))
		elif mood[i]==HELD:
			# Kicking in the giant's grip.
			frame_basis=Basis(Vector3.FORWARD,sin(clock*14.+i)*.5)
		else:
			var speed:=Vector2(vel[i].x,vel[i].z).length()
			if speed>.3: origin.y+=absf(sin(clock*speed*1.6+i))*h*.025
		mm_body.set_instance_transform(i,Transform3D(frame_basis*Basis.from_scale(Vector3(w,h*.435,w*.8)),origin+frame_basis*Vector3(0,h*.435,0)))
		mm_head.set_instance_transform(i,Transform3D(frame_basis*Basis.from_scale(Vector3.ONE*h*.13),origin+frame_basis*Vector3(0,h*.935,0)))

# Animated people: pick an animation from mood, speed and action, turn toward the
# walking direction, and hang the defenders' weapons on their baked hand poses.
func _draw_people() -> void:
	var dt:=draw_dt
	look.begin_gear()
	look.begin_frame(game.camera)
	var cam:Camera3D=game.camera
	var eye:=cam.global_position
	var gear_reach:=90./UNIT_M+giant_units()*4.
	for i in pos.size():
		var t:=int(tier[i])
		if t==GONE: continue
		var h:=tall[i]
		var origin:=pos[i]
		var held_xf=props.held_pose(i) if mood[i]==HELD and props!=null else null
		if held_xf!=null: origin=held_xf.origin
		var body:RigidBody3D=bodies[i] if t>=CAPSULE else null
		var flat:=Vector2(vel[i].x,vel[i].z)
		var speed:=flat.length()*UNIT_M
		var anim:="idle"
		var phase:=0.
		var xf:Transform3D
		var tumbling:=false
		if body!=null:
			var bt:Transform3D=body.global_transform
			origin=bt.origin
			if bt.basis.y.dot(Vector3.UP)<.6:
				var head:=bt.basis.y
				if body.linear_velocity.length()*UNIT_M>1.2:
					# Still flying or rolling: the stiff body follows the physics tumble.
					tumbling=true
					xf=Transform3D(bt.basis*Basis(Vector3.UP,yaw[i]),bt.origin)
					anim="hit"
					phase=1.
				else:
					# Settled: lie on the ground along the body, head where it landed.
					yaw[i]=atan2(-head.x,-head.z)
					origin=Vector3(origin.x,maxf(0.,origin.y-RADIUS),origin.z)
					anim="death"
					phase=1.
				speed=0.
		if speed>.25 and not tumbling and down[i]<=0.: yaw[i]=lerp_angle(yaw[i],atan2(flat.x,flat.y),minf(1.,dt*8.))
		elif role[i]!=VILLAGER and mood[i]==FIGHT or act_kind[i]>0:
			var to:=Vector2(player.global_position.x-origin.x,player.global_position.z-origin.z)
			yaw[i]=lerp_angle(yaw[i],atan2(to.x,to.y),minf(1.,dt*6.))
		if not tumbling:
			xf=Transform3D(Basis(Vector3.UP,yaw[i]),origin)
			if held_xf!=null: xf=Transform3D((held_xf as Transform3D).basis.orthonormalized(),origin)
			if down[i]<=0. and act_kind[i]==ACT_FALL: act_kind[i]=0
			if anim=="death": pass
			elif origin.y>.05*h and body==null and mood[i]!=HELD:
				# Flung through the air.
				anim="hit"
				phase=1.
			elif down[i]>0. and act_kind[i]!=ACT_FLINCH:
				# Knocked flat: fall over once, then lie still until up again.
				anim="death"
				act_t[i]=minf(1.,act_t[i]+dt/look.anim_length("death")*1.6) if act_kind[i]==ACT_FALL else 1.
				phase=act_t[i]
			elif mood[i]==HELD:
				anim="hit"
				phase=fposmod(clock*2.5+i*.3,1.)
			elif act_kind[i]>0:
				var kind:String=ACT_ANIMS[act_kind[i]]
				act_t[i]+=dt/look.anim_length(kind)
				anim=kind
				phase=act_t[i]
				if act_t[i]>=1.: act_kind[i]=0
			elif mood[i]==COWER:
				anim="cower"
				anim_phase[i]+=dt/look.anim_length("cower")
				phase=anim_phase[i]
			elif speed>.25:
				anim="walk" if speed<2.2 else ("jog" if speed<4.2 else "sprint")
				anim_phase[i]+=dt*speed/(NOMINAL_SPEED[anim]*look.anim_length(anim))
				phase=anim_phase[i]
			else:
				anim_phase[i]+=dt/look.anim_length("idle")
				phase=anim_phase[i]
		if body!=null: last_anim[i]=anim
		var placed:Transform3D=look.show_person(i,xf,h,anim,phase,cloth_tint[i],skin_tone[i],hair_tone[i])
		if placed.basis.x==Vector3.ZERO: continue
		if role[i]==VILLAGER or origin.distance_to(eye)>gear_reach: continue
		var frame:=int(look.frames_for(anim,phase).x)
		var right:Transform3D=placed*look.hand(i,frame,0)
		var left:Transform3D=placed*look.hand(i,frame,1)
		var steel:=Color("9aa0a6")
		var wood:=Color("6b4a2e")
		var up:Vector3=placed.basis.y.normalized()
		var fwd:Vector3=placed.basis.z.normalized()
		if role[i] in [GUARD,SPEAR,KNIGHT]:
			# Helmet on the head.
			look.add_gear("helm",Transform3D(placed.basis.orthonormalized()*Basis.from_scale(Vector3(.26,.2,.28)/UNIT_M),placed.origin+up*h*.93),steel)
		if role[i]==SPEAR or role[i]==GUARD:
			# Spear upright beside the body, leveled forward while thrusting.
			var thrust:=anim=="attack"
			var along:=(fwd*.9+up*.15).normalized() if thrust else (up*.97+fwd*.12).normalized()
			var length:=(2.4 if role[i]==SPEAR else 1.9)/UNIT_M
			var grip:=right.origin
			var centre:=grip+along*length*(.25 if thrust else .1)
			look.add_gear("shaft",Transform3D(_aim_basis(along)*Basis.from_scale(Vector3(.035/UNIT_M,length,.035/UNIT_M)),centre),wood)
			look.add_gear("tip",Transform3D(_aim_basis(along)*Basis.from_scale(Vector3(.07/UNIT_M,.22/UNIT_M,.07/UNIT_M)),centre+along*(length*.5+.11/UNIT_M)),steel)
		elif role[i]==ARCHER:
			look.add_gear("bow",Transform3D(placed.basis.orthonormalized()*Basis.from_scale(Vector3.ONE*1.3/UNIT_M),left.origin),wood)
		elif role[i]==KNIGHT:
			var along:=(fwd*.85+up*.3).normalized() if anim=="attack" else (up*.9+fwd*.4).normalized()
			look.add_gear("shaft",Transform3D(_aim_basis(along)*Basis.from_scale(Vector3(.03,.9,.03)/UNIT_M),right.origin+along*.4/UNIT_M),steel)
			look.add_gear("shield",Transform3D(_aim_basis(fwd)*Basis.from_scale(Vector3(.6,.04,.6)/UNIT_M),left.origin+fwd*.12/UNIT_M),Color("7a2e26"))
	look.end_gear()
	look.end_frame()

const NOMINAL_SPEED:={"walk":1.35,"jog":3.,"sprint":5.2}
# One-shot actions drawn over the walk cycle (act_kind): 1 strike, 2 shoot or throw,
# 3 flinch from a light hit, 4 knocked over (falls once, then lies until up).
const ACT_STRIKE:=1
const ACT_SHOOT:=2
const ACT_FLINCH:=3
const ACT_FALL:=4
const ACT_ANIMS:=["","attack","shoot","hit","death"]

static func _aim_basis(along:Vector3) -> Basis:
	var y:=along.normalized()
	var x:=y.cross(Vector3.FORWARD if absf(y.z)<.9 else Vector3.RIGHT).normalized()
	return Basis(x,y,x.cross(y))

# --- HUD -------------------------------------------------------------------------

func status_line() -> String:
	var alive:=0
	for i in villagers:
		if tier[i]!=GONE: alive+=1
	var star_text:="★".repeat(stars)+"☆".repeat(5-stars)
	return "경계 %s · 마을 사람 %d/%d (피난 %d) · 먹음 %d · 밟힘 %d · 쓸어 담음 %d · 쓰러진 수비병 %d" % [star_text,alive,villagers,sheltered,eaten,crushed,swept,defenders_down]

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
	var name:="village-%d.png" % shot_stage if shot_stage<SHOT_MASSES.size() else "village-street-%d.png" % (shot_stage-SHOT_MASSES.size())
	image.save_png(shot_dir.path_join(name))
	shot_stage+=1
	shot_clock=0.
	if shot_stage<SHOT_MASSES.size():
		player.mass=SHOT_MASSES[shot_stage]
		player.refresh_size()
		return
	# Then eye-level views of the street with a small giant: a free camera at 1.7 m.
	var street:=shot_stage-SHOT_MASSES.size()
	if street>=2:
		get_tree().quit()
		return
	player.mass=START_MASS
	player.refresh_size()
	var cam:=get_node_or_null("ShotCamera") as Camera3D
	if cam==null:
		cam=Camera3D.new()
		cam.name="ShotCamera"
		cam.fov=70.
		add_child(cam)
	var g:Vector3=player.global_position
	var eye:Vector3=g+Vector3(-3.,1.7,7.)/UNIT_M if street==0 else g+Vector3(10.,6.,14.)/UNIT_M
	cam.look_at_from_position(eye,g+Vector3(0,1.4/UNIT_M,0)+Vector3(4.,0,-14.)/UNIT_M)
	cam.make_current()

# Reactions (GTA-style), alarm stars, defenders, fruit and eating
# =====================================================================================
# Every violent act raises "heat" at a point. People who see or hear it turn to look,
# then run, cower, fight back or make for the castle according to their courage and
# how big the giant is. A fleeing person may scream, which alarms people around them,
# so panic spreads street by street. Heat sets the alarm stars; the stars (and the
# giant's own size) call out defenders: guards, then spears and archers, knights,
# and ballistae once the giant is tall. Quiet time lets the heat fall back.

const STAR_HEAT:=[6.,22.,45.,70.,90.]
const STAR_SAYS:=["","경계 1단계 · 주민들이 비명을 지르며 흩어져","경계 2단계 · 경비병이 칼을 들고 달려와","경계 3단계 · 창병과 궁수가 나왔어","경계 4단계 · 성에서 기사단이 출격했어","경계 5단계 · 성문을 닫고 쇠뇌로 쏜다. 주민은 성으로 대피 중"]
const ROLE_COLORS:=[Color(), Color("8c2f2a"), Color("6f5a3a"), Color("3f6b3a"), Color("b8bcc2")]
const VILLAGE_CLOTHES:=[Color("7a5a3c"),Color("5f6b3a"),Color("8c3b2e"),Color("3f5670"),Color("b89a62"),Color("6b4a6e"),Color("d8ccb0"),Color("4a4a42"),Color("9a6b3a"),Color("556b7a")]
const ROLE_SPEED:=[1., 1.05, 1., 1., 1.45]
# Mass taken from the giant per blow, in game mass (100 = the 1.8 m start).
const ROLE_DAMAGE:=[.35, 1.6, 2.4, 0., 3.5]
const ARROW_DAMAGE:=.7
const BOLT_DAMAGE:=180.
const BOULDER_DAMAGE:=1400.
const FRUIT_GAIN:=6.
const PERSON_GAIN_SHARE:=.6
const EDIBLE_SHARE:=.07
const MIN_MASS:=70.

var heat:=0.
var stars:=0
var quiet:=0.
var scream_budget:=0.
var spawn_clock:=0.
var arrows:Array[Dictionary]=[]
var ballistae:Array[Dictionary]=[]
var fruit:Array[Dictionary]=[]
var meals:Array[Dictionary]=[]
var mm_arrow:MultiMesh
var mm_fruit:MultiMesh
var mm_tree:MultiMesh
var mm_crown:MultiMesh
var scream_stream:AudioStreamWAV
var voices:Array[AudioStreamPlayer3D]=[]
var voice_at:=0
var building_hooked:=false

func _clear_threats() -> void:
	evacuated=false
	pulls.clear()
	heat=0.
	stars=0
	quiet=0.
	sheltered=0
	eaten=0
	defenders_down=0
	spawn_clock=0.
	arrows.clear()
	for b in ballistae: if is_instance_valid(b.node): b.node.queue_free()
	ballistae.clear()
	fruit.clear()
	meals.clear()
	if mm_arrow!=null: mm_arrow.instance_count=0

# --- Heat and alarm --------------------------------------------------------------

func raise_heat(amount:float,at:Vector3,radius:float) -> void:
	heat=minf(100.,heat+amount)
	quiet=0.
	alarm_at(Vector2(at.x,at.z),radius,true)

func _size_floor() -> int:
	return clampi(floori((height_meters()-2.)/4.),0,4)

func _update_stars(dt:float) -> void:
	quiet+=dt
	if quiet>12.: heat=maxf(0.,heat-dt*(3. if quiet<30. else 6.))
	var from_heat:=0
	for s in STAR_HEAT.size():
		if heat>=STAR_HEAT[s]: from_heat=s+1
	var now:=maxi(from_heat,_size_floor() if heat>0. or height_meters()>6. else 0)
	if now>stars and game!=null: game.hud.say(STAR_SAYS[now],2.6)
	stars=now

# People within the radius notice: those with a clear view react after a beat.
func alarm_at(at:Vector2,radius:float,violent:bool) -> void:
	var r2:=radius*radius
	for i in villagers:
		if tier[i]==GONE or mood[i] in [HELD,REFUGE]: continue
		var d2:=Vector2(pos[i].x-at.x,pos[i].z-at.y).length_squared()
		if d2>r2: continue
		if mood[i]==CALM or (violent and mood[i]==ALERT): _alert(i,sqrt(d2))

func _alert(i:int,distance:float) -> void:
	var ratio:=giant_units()/tall[i]
	mood[i]=ALERT
	# Sound and sight take a moment to turn into action.
	mood_t[i]=.25+distance/60.+rng.randf()*.35
	var brave:=courage[i]
	var metres:=height_meters()
	# Only the defenders stand and fight a real giant. Townsfolk try their luck
	# against something their own size, scatter from anything taller than 2.5 m,
	# and leave town altogether once it is 10 m tall.
	if metres>=EVACUATE_M or stars>=5: _send_to_refuge(i)
	elif metres<=FLEE_ALL_M and ratio<1.7 and brave>.62: next_mood[i]=FIGHT
	elif brave<(.12 if metres<=FLEE_ALL_M else .04): next_mood[i]=COWER
	elif ratio>3. and rng.randf()<.35: _send_to_refuge(i)
	else: next_mood[i]=FLEE

const FLEE_ALL_M:=2.5
const EVACUATE_M:=10.

# Refuge is the castle for those near it, otherwise the nearest edge of town.
func _send_to_refuge(i:int) -> void:
	next_mood[i]=REFUGE
	var here:=Vector2(pos[i].x,pos[i].z)
	var castle_d:=here.distance_to(world.CASTLE)
	# Out past the last houses into the fields, away from the giant's side of town.
	var away:Vector2=here-player.planar_position()
	var dir:Vector2=(here.normalized()*.6+away.normalized()*.4).normalized() if here.length()>1. else away.normalized()
	var out:Vector2=dir*(float(world.CORE)+90.)
	goal[i]=world.CASTLE if castle_d<here.distance_to(out)*1.3 else out

var evacuated:=false

# Above EVACUATE_M the whole town hears it and heads for safety at once.
func _check_evacuation() -> void:
	if evacuated or height_meters()<EVACUATE_M: return
	evacuated=true
	for i in villagers:
		if tier[i]==GONE or mood[i] in [HELD,REFUGE]: continue
		mood[i]=ALERT
		mood_t[i]=.2+rng.randf()*1.5
		_send_to_refuge(i)
	if game!=null: game.hud.say("마을 전체 피난 · 종이 울리고 사람들이 성과 마을 밖으로 달아나",3.)

func _step_moods(dt:float,g:Vector2,hg:float) -> void:
	scream_budget=minf(6.,scream_budget+dt*5.)
	for i in pos.size():
		if tier[i]==GONE: continue
		if role[i]!=VILLAGER:
			cool[i]=maxf(0.,cool[i]-dt)
			continue
		var m:=int(mood[i])
		if m==CALM or m==HELD: continue
		if m==REFUGE and (evacuated or height_meters()>FLEE_ALL_M): continue
		mood_t[i]-=dt
		if m==ALERT:
			if mood_t[i]>0.: continue
			mood[i]=next_mood[i]
			mood_t[i]=rng.randf_range(8.,16.) if mood[i]!=COWER else rng.randf_range(4.,9.)
			if mood[i] in [FLEE,COWER,REFUGE] and scream_budget>=1. and rng.randf()<.45:
				scream_budget-=1.
				_scream(pos[i])
				alarm_at(Vector2(pos[i].x,pos[i].z),22.,false)
			continue
		cool[i]=maxf(0.,cool[i]-dt)
		if mood_t[i]>0.: continue
		var d:=Vector2(pos[i].x-g.x,pos[i].z-g.y).length()
		var near:=d<4.*hg+30.
		if evacuated and m!=REFUGE:
			_send_to_refuge(i)
			mood[i]=REFUGE
		elif m==FIGHT and (hg/tall[i]>2.2 or height_meters()>FLEE_ALL_M): mood[i]=FLEE
		elif m==COWER: mood[i]=FLEE if near else CALM
		elif near and stars>0: mood_t[i]=rng.randf_range(5.,10.)
		else:
			mood[i]=CALM
			think[i]=0.

# --- Fighting back ---------------------------------------------------------------

func _reach(i:int,hg:float) -> float:
	return player.radius()+RADIUS+(1.9 if role[i]==SPEAR else 1.1)+hg*.05

func _fight_move(i:int,here:Vector2,g:Vector2,hg:float,away:Vector2,d:float) -> Vector2:
	var speed:float=RUN*ROLE_SPEED[role[i]]
	if role[i]==ARCHER:
		# Keep a shooting distance and loose when ready.
		var want_d:=maxf(22.,2.2*hg)
		if cool[i]<=0. and d<want_d*2.2: _shoot(i,hg)
		if d<want_d*.8: return away/maxf(d,.01)*speed
		if d>want_d*1.3: return -away/maxf(d,.01)*speed*.8
		return Vector2.ZERO
	var reach:=_reach(i,hg)
	if role[i]==VILLAGER and cool[i]<=0. and d>reach*2. and d<m(14.) and rng.randf()<.02:
		# A townsman closing in grabs a stone off the street and lets fly.
		_throw_stone(i,hg)
	if d>reach: return -away/maxf(d,.01)*speed
	if cool[i]<=0.: _melee(i,hg)
	return Vector2.ZERO

const STONE_DAMAGE:=.2

func _throw_stone(i:int,hg:float) -> void:
	cool[i]=rng.randf_range(1.8,3.)
	act_kind[i]=ACT_SHOOT
	act_t[i]=0.
	var from:=pos[i]+Vector3.UP*tall[i]*.9
	var j:=_nearest_joint(player.global_position+Vector3.UP*hg*.7,false)
	if j.is_empty(): return
	_launch(from,Vector3(j.center)+Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))*hg*.06,m(14.),STONE_DAMAGE,"stone")

func _nearest_joint(at:Vector3,legs_only:bool) -> Dictionary:
	var best:Dictionary={}
	var best_d:=INF
	for j in Duel.contact_pose(player):
		if legs_only and str(j.part)!="legs": continue
		var d:=Vector3(j.center).distance_squared_to(at)
		if d<best_d:
			best_d=d
			best=j
	return best

func _melee(i:int,hg:float) -> void:
	cool[i]=rng.randf_range(1.,1.6)*(1.4 if role[i]==VILLAGER else 1.)
	act_kind[i]=ACT_STRIKE
	act_t[i]=0.
	var at:=pos[i]+Vector3.UP*tall[i]*.6
	var j:=_nearest_joint(at,hg/tall[i]>2.)
	if j.is_empty(): return
	hit_giant(j,Vector3(j.center)-at,ROLE_DAMAGE[role[i]],"melee")

var debug_hits:=false
# Once the giant is beaten down to its least size the guards think it done for and
# draw back for a while, so a player is never pinned at the floor by an endless mob.
const SUBDUED_S:=30.
var subdued:=0.

func _stand_down() -> void:
	subdued=SUBDUED_S
	heat=0.
	quiet=0.
	for i in pos.size():
		if tier[i]==GONE or mood[i]!=FIGHT: continue
		mood[i]=FLEE
		mood_t[i]=rng.randf_range(10.,16.)
	if game!=null: game.hud.say("경비병들이 쓰러진 거인을 두고 물러났어. 조용히 다시 먹고 커져.",2.6)
var hit_log:Dictionary={}

func hit_giant(j:Dictionary,dir:Vector3,amount:float,kind:String) -> void:
	if player.eliminated() or amount<=0.: return
	amount=minf(amount,maxf(0.,player.mass-MIN_MASS))
	var point:Vector3=j.get("center",player.global_position)
	var axis:=Vector2(dir.x,dir.z)
	axis=axis.normalized() if axis.length_squared()>.0001 else -player.facing
	var lost:float=player.lose_mass(amount) if amount>0. else 0.
	if debug_hits: hit_log[kind]=float(hit_log.get(kind,0.))+lost
	player.record_joint_contact(str(j.get("id","chest")),point,dir.normalized(),.25 if kind=="melee" else .4)
	if kind=="bolt" or kind=="boulder": player.imbalance(axis,(.35 if kind=="bolt" else .5)*sqrt(START_MASS*20./maxf(player.mass,1.)*(8. if kind=="boulder" else 1.)),str(j.get("part","torso")))
	if player.mass<=MIN_MASS+.5 and subdued<=0.: _stand_down()
	if lost<=0.: return
	game.field.flesh_burst(point,-axis,lost*(2. if kind in ["bolt","boulder"] else 1.),player.size_factor*.5)
	game.hud.add_hit_notice(player,point,lost)

# --- Arrows and bolts ------------------------------------------------------------

func _missile_meshes() -> void:
	if mm_arrow!=null: return
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	var box:=BoxMesh.new()
	box.size=Vector3.ONE
	box.material=mat
	mm_arrow=MultiMesh.new()
	mm_arrow.transform_format=MultiMesh.TRANSFORM_3D
	mm_arrow.use_colors=true
	mm_arrow.mesh=box
	var node:=MultiMeshInstance3D.new()
	node.multimesh=mm_arrow
	add_child(node)

func _shoot(i:int,hg:float) -> void:
	cool[i]=rng.randf_range(2.2,3.4)
	act_kind[i]=ACT_SHOOT
	act_t[i]=0.
	var from:=pos[i]+Vector3.UP*tall[i]*.85
	var j:=_nearest_joint(player.global_position+Vector3.UP*hg*.6,false)
	if j.is_empty(): return
	_launch(from,Vector3(j.center)+Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))*hg*.04,55./UNIT_M,ARROW_DAMAGE,"arrow")

func _launch(from:Vector3,to:Vector3,speed:float,damage:float,kind:String) -> void:
	var g:=9.8/UNIT_M
	var flat:=Vector2(to.x-from.x,to.z-from.z)
	var t:=flat.length()/speed
	var v:=Vector3(flat.x/maxf(t,.01),(to.y-from.y+.5*g*t*t)/maxf(t,.01),flat.y/maxf(t,.01))
	arrows.append({"pos":from,"vel":v,"damage":damage,"kind":kind,"age":0.})

func _step_missiles(dt:float,pose:Array[Dictionary]) -> void:
	_missile_meshes()
	var g:=9.8/UNIT_M
	for n in range(arrows.size()-1,-1,-1):
		var a:Dictionary=arrows[n]
		a.age=float(a.age)+dt
		var v:Vector3=a.vel
		v.y-=g*dt
		var p:Vector3=a.pos
		var next:=p+v*dt
		var hit:={}
		for j in pose:
			var r:=float(j.radius)
			var c:Vector3=j.center
			var seg:=next-p
			var u:=clampf((c-p).dot(seg)/maxf(seg.length_squared(),.0001),0.,1.)
			if (p+seg*u).distance_squared_to(c)<r*r:
				hit=j
				break
		a.vel=v
		a.pos=next
		if not hit.is_empty():
			hit_giant(hit,v,float(a.damage),str(a.kind))
			arrows.remove_at(n)
		elif next.y<0. or a.age>6.:
			arrows.remove_at(n)
	mm_arrow.instance_count=arrows.size()
	for n in arrows.size():
		var a:Dictionary=arrows[n]
		var v:Vector3=a.vel
		var bolt:bool=a.kind=="bolt"
		var stone:bool=a.kind=="stone" or a.kind=="boulder"
		var length:=(2.2 if bolt else (.12 if stone else .8))/UNIT_M
		var width:=(.12 if bolt else (.1 if stone else .03))/UNIT_M
		if a.kind=="boulder":
			length=m(1.6)
			width=m(1.6)
		var look:=Basis.looking_at(v.normalized(),Vector3.UP if absf(v.normalized().y)<.98 else Vector3.RIGHT)
		mm_arrow.set_instance_transform(n,Transform3D(look*Basis.from_scale(Vector3(width,width,length)),a.pos))
		mm_arrow.set_instance_color(n,Color("4a3622") if bolt else (Color("8a857a") if stone else Color("6b5235")))

# --- Defenders -------------------------------------------------------------------

func _wanted_defenders() -> Dictionary:
	var scale:=1.+height_meters()/10.
	var want:={GUARD:0,SPEAR:0,ARCHER:0,KNIGHT:0}
	if stars>=2: want[GUARD]=roundi(4*scale)
	if stars>=3:
		want[SPEAR]=roundi(5*scale)
		want[ARCHER]=roundi(6*scale)
	if stars>=4: want[KNIGHT]=roundi(5*scale)
	if stars>=5:
		want[ARCHER]=roundi(12*scale)
		want[SPEAR]=roundi(8*scale)
	return want

func _step_defenders(dt:float) -> void:
	spawn_clock-=dt
	if spawn_clock>0.: return
	spawn_clock=.35
	var have:={GUARD:0,SPEAR:0,ARCHER:0,KNIGHT:0}
	var free:=-1
	for i in range(villagers,pos.size()):
		if tier[i]==GONE:
			if free<0: free=i
		else: have[int(role[i])]+=1
	if free<0: return
	var want:=_wanted_defenders()
	for r in [GUARD,SPEAR,ARCHER,KNIGHT]:
		if have[r]<want[r]:
			_spawn_defender(free,r)
			break
	var h:=height_meters()
	var bolts:=0 if h<9. or stars<4 else (1 if stars==4 else 3)
	# A giant over 20 m draws more ballistae; over 30 m the castle wheels out trebuchets.
	if h>=20. and stars>=4: bolts=mini(8,bolts+2+int((h-20.)/6.))
	var throwers:=0 if h<30. or stars<4 else mini(4,2+int((h-30.)/10.))
	var have_b:=0
	var have_t:=0
	for b in ballistae:
		if b.get("trebuchet",false): have_t+=1
		else: have_b+=1
	if have_b<bolts: _spawn_ballista()
	elif have_t<throwers: _spawn_ballista(true)

func _spawn_point() -> Vector2:
	var gate:Vector2=world.CASTLE+Vector2(rng.randf_range(-6,6),world.CASTLE_HALF+8.)
	if rng.randf()<.5: return gate
	# Watch posts at the edge of town.
	var at:Vector2=Vector2.RIGHT.rotated(rng.randf()*TAU)*(float(world.CORE)-10.)
	for attempt in 10:
		if not world.blocked(at.x,at.y): return at
		at=at.move_toward(Vector2.ZERO,8.)
	return gate

func _spawn_defender(i:int,r:int) -> void:
	var at:=_spawn_point()
	pos[i]=Vector3(at.x,0,at.y)
	vel[i]=Vector3.ZERO
	role[i]=r
	mood[i]=FIGHT
	mood_t[i]=9999.
	down[i]=0.
	cool[i]=rng.randf_range(.5,1.5)
	var metres:=rng.randf_range(1.68,1.88)
	tall[i]=metres/UNIT_M
	kg[i]=(95. if r==KNIGHT else 80.)*pow(metres/1.75,3.)
	tier[i]=DRAWN
	if look==null: mm_body.set_instance_color(i,ROLE_COLORS[r])
	if look==null: mm_head.set_instance_color(i,Color("9aa0a6") if r in [GUARD,SPEAR,KNIGHT] else Color("c99a72"))
	cloth_tint[i]=ROLE_COLORS[r]
	act_kind[i]=0

func _ballista_mesh() -> Node3D:
	var root:=Node3D.new()
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("6b4a2e")
	for spec in [[Vector3(2.,.4,3.2),Vector3(0,.6,0)],[Vector3(3.6,.25,.3),Vector3(0,1.2,.9)],[Vector3(.3,.3,3.4),Vector3(0,1.05,0)],[Vector3(.25,1.,.25),Vector3(-.8,.5,1.2)],[Vector3(.25,1.,.25),Vector3(.8,.5,1.2)]]:
		var part:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=spec[0]/UNIT_M
		box.material=wood
		part.mesh=box
		part.position=spec[1]/UNIT_M
		root.add_child(part)
	add_child(root)
	return root

func _trebuchet_mesh() -> Node3D:
	var root:=Node3D.new()
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color("5e4128")
	var stone:=StandardMaterial3D.new()
	stone.albedo_color=Color("7d786d")
	for spec in [[Vector3(5.,.6,7.),Vector3(0,.3,0),wood],[Vector3(.5,7.,.5),Vector3(-1.8,3.5,0),wood],[Vector3(.5,7.,.5),Vector3(1.8,3.5,0),wood],[Vector3(4.,.4,.4),Vector3(0,6.8,0),wood]]:
		var part:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=spec[0]/UNIT_M
		box.material=spec[2]
		part.mesh=box
		part.position=spec[1]/UNIT_M
		root.add_child(part)
	# Throwing arm on its axle, counterweight at the short end.
	var arm:=Node3D.new()
	arm.name="Arm"
	arm.position=Vector3(0,6.8,0)/UNIT_M
	root.add_child(arm)
	for spec in [[Vector3(.5,.5,12.),Vector3(0,0,-3.),wood],[Vector3(2.2,2.,2.2),Vector3(0,-1.2,3.),stone]]:
		var part:=MeshInstance3D.new()
		var box:=BoxMesh.new()
		box.size=spec[0]/UNIT_M
		box.material=spec[2]
		part.mesh=box
		part.position=spec[1]/UNIT_M
		arm.add_child(part)
	arm.rotation.x=-.7
	add_child(root)
	return root

func _spawn_ballista(trebuchet:=false) -> void:
	var g:Vector2=player.planar_position()
	var at:Vector2=g+Vector2.RIGHT.rotated(rng.randf()*TAU)*maxf(60.,(6.5 if trebuchet else 4.)*giant_units())
	for attempt in 12:
		if not world.blocked(at.x,at.y): break
		at=at.move_toward(g,6.)
	var node:=_trebuchet_mesh() if trebuchet else _ballista_mesh()
	node.position=Vector3(at.x,0,at.y)
	ballistae.append({"node":node,"pos":at,"cool":rng.randf_range(2.,4.)+(3. if trebuchet else 0.),"trebuchet":trebuchet,"swing":-1.})

func _step_ballistae(dt:float,pose:Array[Dictionary]) -> void:
	var g:Vector2=player.planar_position()
	for n in range(ballistae.size()-1,-1,-1):
		var b:Dictionary=ballistae[n]
		var node:Node3D=b.node
		var at:Vector2=b.pos
		var to:=g-at
		node.rotation.y=atan2(to.x,to.y)
		# A foot or hand on it smashes it.
		var hit:=false
		for j in pose:
			if Vector2(j.center.x-at.x,j.center.z-at.y).length()<float(j.radius)+2./UNIT_M and float(j.center.y)<float(j.radius)+2./UNIT_M:
				hit=true
				break
		if hit:
			node.queue_free()
			ballistae.remove_at(n)
			raise_heat(4.,Vector3(at.x,0,at.y),30.)
			continue
		b.cool=float(b.cool)-dt
		var trebuchet:bool=b.get("trebuchet",false)
		if trebuchet:
			# Arm swings over in a second after release, then winds slowly back down.
			var arm:Node3D=node.get_node("Arm")
			if float(b.swing)>=0.:
				b.swing=float(b.swing)+dt
				arm.rotation.x=lerpf(-.7,2.3,smoothstep(0.,.45,float(b.swing)))
				if float(b.swing)>.45: b.swing=-1.
			else: arm.rotation.x=lerpf(arm.rotation.x,-.7,1.-exp(-dt*.6))
		if b.cool<=0. and to.length()<(14. if trebuchet else 10.)*giant_units()+80.:
			var j:=_nearest_joint(player.global_position+Vector3.UP*giant_units()*.55,false)
			if trebuchet:
				b.cool=rng.randf_range(9.,12.)
				b.swing=0.
				if not j.is_empty(): _launch(node.position+Vector3.UP*m(12.),j.center,m(55.),BOULDER_DAMAGE,"boulder")
			else:
				b.cool=rng.randf_range(5.,7.)
				if not j.is_empty(): _launch(node.position+Vector3.UP*1.2/UNIT_M,j.center,75./UNIT_M,BOLT_DAMAGE,"bolt")

# --- Fruit -------------------------------------------------------------------------
# Market stalls and orchard trees outside the walls hold a few handfuls each.

var mm_crate:MultiMesh
var food_glow:MeshInstance3D
var food_layer:CanvasLayer
var food_marks:FoodMarks
var food_target:=-1

func _food_mesh(mesh:Mesh) -> MultiMesh:
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	mm.mesh=mesh
	var node:=MultiMeshInstance3D.new()
	node.multimesh=mm
	add_child(node)
	return mm

func _plant_fruit() -> void:
	if mm_fruit==null:
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.roughness=.55
		var ball:=SphereMesh.new()
		ball.radius=.5
		ball.height=1.
		ball.radial_segments=10
		ball.rings=5
		ball.material=mat
		var leaf:=SphereMesh.new()
		leaf.radius=.5
		leaf.height=1.
		leaf.radial_segments=12
		leaf.rings=6
		var leaf_mat:=mat.duplicate()
		leaf_mat.roughness=.95
		leaf.material=leaf_mat
		var trunk:=CylinderMesh.new()
		trunk.top_radius=.35
		trunk.bottom_radius=.5
		trunk.height=1.
		trunk.radial_segments=7
		trunk.material=mat
		var crate:=BoxMesh.new()
		crate.size=Vector3.ONE
		crate.material=mat
		mm_fruit=_food_mesh(ball)
		mm_tree=_food_mesh(trunk)
		mm_crown=_food_mesh(leaf)
		mm_crate=_food_mesh(crate)
		# Soft pulsing halo over the food the giant can reach right now.
		var glow_mat:=StandardMaterial3D.new()
		glow_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		glow_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		glow_mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		glow_mat.albedo_color=Color(1.,.82,.3,.35)
		glow_mat.cull_mode=BaseMaterial3D.CULL_FRONT
		var halo:=SphereMesh.new()
		halo.radius=.5
		halo.height=1.
		halo.material=glow_mat
		food_glow=MeshInstance3D.new()
		food_glow.mesh=halo
		food_glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		food_glow.hide()
		add_child(food_glow)
		food_layer=CanvasLayer.new()
		food_layer.layer=3
		food_marks=FoodMarks.new()
		food_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
		food_marks.mouse_filter=Control.MOUSE_FILTER_IGNORE
		food_layer.add_child(food_marks)
		add_child(food_layer)
	food_layer.show()
	fruit.clear()
	# Market stalls: three crates of fruit in front of each stall, facing the square.
	var crates:Array[Transform3D]=[]
	var crate_colors:Array[Color]=[]
	var square:Vector2=world.SQUARE
	for at in world.stall_spots:
		var spot:Vector2=at
		var front:=(square-spot).normalized()
		var side:=Vector2(-front.y,front.x)
		var base:=spot+front*m(2.3)
		var tops:Array[Vector3]=[]
		for c in 3:
			var p:=base+side*(c-1)*m(.75)
			var tilt:=Basis(Vector3.UP,atan2(front.x,front.y)+rng.randf_range(-.1,.1))
			crates.append(Transform3D(tilt*Basis.from_scale(Vector3(m(.65),m(.5),m(.5))),Vector3(p.x,m(.25),p.y)))
			crate_colors.append(Color("8a6440").lerp(Color("b08955"),rng.randf()))
			tops.append(Vector3(p.x,m(.5),p.y))
		fruit.append({"pos":Vector3(base.x,m(.6),base.y),"left":6,"stall":true,"tops":tops,"name":"노점 과일","crate":crates.size()-3,"stall_n":fruit.size()})
	# Orchard rows beside the square, fruit trees in garden lots, and a few wild ones outside.
	var trees:Array[Vector2]=[]
	var orchard:Vector2=world.ORCHARD
	var half:float=world.ORCHARD_HALF
	var step_:=m(5.5)
	var count:=int(half*2./step_)
	for i in count:
		for j in count:
			var at:=orchard+Vector2(-half+step_*(i+.5),-half+step_*(j+.5))+Vector2(rng.randf_range(-.6,.6),rng.randf_range(-.6,.6))
			if world.blocked(at.x,at.y) or world.on_lane(at.x,at.y): continue
			fruit.append(_tree_food(at,"과수원",trees.size()))
			trees.append(at)
	for at in world.garden_spots:
		var spot:Vector2=at
		if world.blocked(spot.x,spot.y): continue
		fruit.append(_tree_food(spot,"마당 과일나무",trees.size()))
		trees.append(spot)
	for t in 30:
		var at:Vector2=Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(float(world.CORE)+20.,float(world.TOWN_HALF)-20.)
		if world.blocked(at.x,at.y) or world.in_castle(at.x,at.y,20.): continue
		fruit.append(_tree_food(at,"과일나무",trees.size()))
		trees.append(at)
	mm_tree.instance_count=trees.size()
	mm_crown.instance_count=trees.size()*2
	for n in trees.size():
		var at:Vector2=trees[n]
		var tall:=rng.randf_range(.9,1.15)
		mm_tree.set_instance_transform(n,Transform3D(Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(Vector3(m(.3),m(2.4)*tall,m(.3))),Vector3(at.x,m(1.2)*tall,at.y)))
		mm_tree.set_instance_color(n,Color("5a4128"))
		var green:=Color("4f7a3a").lerp(Color("6b8f3e"),rng.randf())
		mm_crown.set_instance_transform(n*2,Transform3D(Basis.from_scale(Vector3(m(3.8),m(2.8),m(3.8))*tall),Vector3(at.x,m(3.3)*tall,at.y)))
		mm_crown.set_instance_color(n*2,green)
		var lump:=Vector2.RIGHT.rotated(rng.randf()*TAU)*m(.9)
		mm_crown.set_instance_transform(n*2+1,Transform3D(Basis.from_scale(Vector3(m(2.4),m(2.),m(2.4))*tall),Vector3(at.x+lump.x,m(4.1)*tall,at.y+lump.y)))
		mm_crown.set_instance_color(n*2+1,green.darkened(.08))
	mm_crate.instance_count=crates.size()
	for n in crates.size():
		mm_crate.set_instance_transform(n,crates[n])
		mm_crate.set_instance_color(n,crate_colors[n])
	_draw_fruit()

func m(metres:float) -> float:
	return metres/UNIT_M

func _tree_food(at:Vector2,label:String,tree:int) -> Dictionary:
	return {"pos":Vector3(at.x,m(3.2),at.y),"left":4,"stall":false,"name":label,"tree":tree}

const FRUIT_COLORS:=[Color("c0392b"),Color("d9a02b"),Color("b8321f"),Color("8db34a"),Color("e0662a")]

# Stalls restock and fruit trees bear again while the giant is away, so a small giant
# knocked back down is never left with nothing to eat.
const RESTOCK_S:=40.
var restock_clock:=0.

func _restock_fruit(dt:float,g:Vector2) -> void:
	restock_clock+=dt
	if restock_clock<RESTOCK_S/8.: return
	restock_clock=0.
	var changed:=false
	for f in fruit:
		if f.get("taken",false): continue
		var full:=6 if f.stall else 4
		if int(f.left)>=full or Vector2(f.pos.x,f.pos.z).distance_to(g)<giant_units()*6.+m(15.): continue
		if rng.randf()<1./8.:
			f.left=int(f.left)+1
			changed=true
	if changed: _draw_fruit()

func _draw_fruit() -> void:
	var balls:Array[Vector3]=[]
	for f in fruit:
		var left:=int(f.left)
		if f.stall:
			# Heaps on the crates: each handful is six pieces.
			var tops:Array=f.tops
			for k in left*6:
				var c:Vector3=tops[k%3]
				var layer:=k/18
				var a:=k*2.39996
				var r:=m(.2)*sqrt(float((k/3)%6)/6.)
				balls.append(c+Vector3(cos(a)*r,m(.05+.09*layer)+m(.04)*float((k/3)%2),sin(a)*r))
		else:
			# Fruit hangs on the outside of the crown, mostly on the lower half.
			var crown:Vector3=f.pos+Vector3.UP*m(.1)
			for k in left*5:
				var a:=k*2.39996
				var down:=lerpf(-.75,.35,fmod(k*.618,1.))
				var dir:=Vector3(cos(a)*sqrt(1.-down*down),down,sin(a)*sqrt(1.-down*down))
				balls.append(crown+dir*Vector3(m(1.9),m(1.4),m(1.9)))
	mm_fruit.instance_count=balls.size()
	for n in balls.size():
		mm_fruit.set_instance_transform(n,Transform3D(Basis.from_scale(Vector3.ONE*m(.16)),balls[n]))
		mm_fruit.set_instance_color(n,FRUIT_COLORS[n%FRUIT_COLORS.size()])

# The handful 3 would take right now, or -1.
func _fruit_in_reach() -> int:
	var me:Vector3=player.global_position
	var reach:float=2.6*player.size_factor+1.5
	var best:=-1
	var best_d:=INF
	for n in fruit.size():
		if int(fruit[n].left)<=0 or fruit[n].get("taken",false): continue
		var d:=Vector2(fruit[n].pos.x-me.x,fruit[n].pos.z-me.z).length()
		if d<reach+(m(2.2) if not fruit[n].stall else m(.8)) and d<best_d:
			best=n
			best_d=d
	return best

# Halo on the reachable food, and screen marks: a prompt over it, arrows to the nearest others.
func _step_food_marks(cam:Camera3D) -> void:
	food_target=_fruit_in_reach() if height_meters()<=AUTO_ABSORB_M else -1
	if food_target>=0:
		var f:Dictionary=fruit[food_target]
		var size:=Vector3(m(2.4),m(1.4),m(2.4)) if f.stall else Vector3(m(4.4),m(3.6),m(4.4))
		food_glow.position=f.pos
		food_glow.scale=size*(1.+.06*sin(Time.get_ticks_msec()*.006))
		food_glow.show()
	else: food_glow.hide()
	var me:Vector3=player.global_position
	var near:Array=[]
	for n in fruit.size():
		if int(fruit[n].left)<=0 or n==food_target: continue
		var d:=Vector2(fruit[n].pos.x-me.x,fruit[n].pos.z-me.z).length()
		near.append([d,n])
	near.sort_custom(func(a,b): return a[0]<b[0])
	var marks:Array=[]
	if food_target>=0:
		var f:Dictionary=fruit[food_target]
		var top:Vector3=f.pos+Vector3.UP*(m(1.) if f.stall else m(2.4))
		if not cam.is_position_behind(top): marks.append({"at":cam.unproject_position(top),"text":"3  훔쳐 먹기","main":true})
	# Only nudge toward food while the giant is still small enough to live on it.
	if height_meters()<=AUTO_ABSORB_M:
		var shown:={}
		for e in near:
			if marks.size()>=4: break
			var f:Dictionary=fruit[e[1]]
			if shown.has(f.name) and float(e[0])>m(25.): continue
			shown[f.name]=true
			var at:Vector3=f.pos+Vector3.UP*(m(1.) if f.stall else m(2.4))
			marks.append({"world":at,"behind":cam.is_position_behind(at),"at":cam.unproject_position(at),
				"text":"%s %d m" % [f.name,int(float(e[0])*UNIT_M)],"main":false})
	food_marks.marks=marks
	food_marks.queue_redraw()

class FoodMarks extends Control:
	var marks:Array=[]
	func _draw() -> void:
		var font:=get_theme_default_font()
		var view:=get_viewport_rect().size
		var mid:=view*.5
		for mk in marks:
			var p:Vector2=mk.at
			if mk.main:
				var w:=150.
				draw_rect(Rect2(p-Vector2(w*.5,44),Vector2(w,30)),Color(.08,.07,.05,.72))
				draw_rect(Rect2(p-Vector2(w*.5,44),Vector2(w,30)),Color("ffd36b"),false,2.)
				draw_string(font,p-Vector2(w*.5,22),mk.text,HORIZONTAL_ALIGNMENT_CENTER,w,18,Color("fff1c2"))
				continue
			# Keep clear of the HUD panels at the top corners and the bar at the bottom.
			var top:=200.
			var bottom:=110.
			var margin:=46.
			var inside:bool=not mk.behind and p.x>margin and p.y>top and p.x<view.x-margin and p.y<view.y-bottom
			if inside:
				# On screen: a small falling marker with the distance.
				draw_colored_polygon(PackedVector2Array([p+Vector2(-8,-14),p+Vector2(8,-14),p+Vector2(0,-2)]),Color("ffcf5a"))
				draw_string_outline(font,p+Vector2(-80,-20),mk.text,HORIZONTAL_ALIGNMENT_CENTER,160,14,3,Color(0,0,0,.7))
				draw_string(font,p+Vector2(-80,-20),mk.text,HORIZONTAL_ALIGNMENT_CENTER,160,14,Color("fff1c2"))
				continue
			# Off screen: an arrow on the edge pointing at it.
			var dir:=p-mid
			if mk.behind: dir=-dir
			if dir.length()<1.: dir=Vector2.DOWN
			dir=dir.normalized()
			var band:=Vector2(mid.x-margin,(mid.y-top if dir.y<0. else view.y-bottom-mid.y))
			var reach:=minf(band.x/maxf(absf(dir.x),.001),band.y/maxf(absf(dir.y),.001))
			var tip:=mid+dir*reach
			var side:=Vector2(-dir.y,dir.x)
			draw_colored_polygon(PackedVector2Array([tip+dir*14,tip-dir*10+side*11,tip-dir*10-side*11]),Color("ffcf5a"))
			draw_polyline(PackedVector2Array([tip+dir*14,tip-dir*10+side*11,tip-dir*10-side*11,tip+dir*14]),Color(0,0,0,.6),2.)
			var label:=tip-dir*34-Vector2(80,-5)
			draw_string_outline(font,label,mk.text,HORIZONTAL_ALIGNMENT_CENTER,160,14,3,Color(0,0,0,.7))
			draw_string(font,label,mk.text,HORIZONTAL_ALIGNMENT_CENTER,160,14,Color("fff1c2"))

# --- Eating (key 3 with empty hands) -----------------------------------------------

func _mouth() -> Vector3:
	var rig=player.get_meta("joint_rig") if player.has_meta("joint_rig") else null
	if rig!=null and rig.has_method("mouth_point"): return rig.mouth_point()
	return player.global_position+Vector3.UP*giant_units()*.9

func try_eat() -> bool:
	if height_meters()>AUTO_ABSORB_M:
		game.hud.say("5 m가 넘으면 과일나무·노점·작은 사람 곁에 가기만 해도 저절로 빨아들여.",1.6)
		return false
	if not meals.is_empty(): return true
	var hg:=giant_units()
	var me:Vector3=player.global_position
	var reach:float=2.6*player.size_factor+1.5
	# Fruit first: a handful from the nearest stall or tree in reach.
	var best:=_fruit_in_reach()
	var best_d:=INF
	if best>=0:
		var f:Dictionary=fruit[best]
		f.left=int(f.left)-1
		_draw_fruit()
		player.gain_mass(FRUIT_GAIN*growth_share(),true)
		game.swallowed_food(_mouth(),player)
		if f.stall: raise_heat(2.5,f.pos,24.)
		return true
	# Then a person small enough to swallow whole.
	var pick:=-1
	best_d=INF
	for i in pos.size():
		if tier[i]==GONE or mood[i]==HELD: continue
		if kg[i]*100./70.>player.mass*EDIBLE_SHARE: continue
		var d:=Vector2(pos[i].x-me.x,pos[i].z-me.z).length()
		if d<reach and d<best_d:
			pick=i
			best_d=d
	if pick<0:
		game.hud.say("손 닿는 곳에 먹을 게 없어." if player.mass*EDIBLE_SHARE>=100. else "손 닿는 곳에 과일이 없어. 사람은 더 커야 먹을 수 있어.",1.4)
		return false
	if bodies[pick]!=null: _release_body(pick)
	tier[pick]=DRAWN
	mood[pick]=HELD
	meals.append({"i":pick,"t":0.,"from":pos[pick]})
	raise_heat(8.,pos[pick],40.)
	_scream(pos[pick])
	return true

# --- Absorbing by touch (over 5 m) ---------------------------------------------------
# A giant this big no longer picks fruit by hand: fruit trees, market stalls and people
# small enough to swallow are pulled into it when it comes within reach, shrinking as
# they fly to the mouth. The gain shows as the usual mass number over the giant.

const AUTO_ABSORB_M:=5.
# Base share of a fallen house's mass left as rubble to absorb (the world's own default).
const RUBBLE_SHARE:=.006
const TREE_GAIN:=30.
const STALL_GAIN:=45.
const MAX_PULLS:=8
# Trees are pulled in from this height; a share of their real mass is kept.
const TREE_PULL_M:=12.
const WOOD_SHARE:=.04
var pulls:Array[Dictionary]=[]
var pull_clock:=0.

# Multiplier on everything the giant takes in, by height. The village alone does not
# hold enough for 50 m at the base rate, and later stages should not drag: tuned with
# tools/village_bot.gd against 5 m at 10 min, 12 m 25, 20 m 40, 35 m 60, 50 m 80.
# Third bot pass (guards stand down at the floor, bot seeks far houses): 5 m 9.7-11.2 min,
# 12 m 22.5-23, 20 m 28-29, 35 m 43-44 with the old 12 m+ shares; those are scaled by the
# segment-time ratios below (trees make 12-20 m far too fast). Fifth pass: 5 m 10-11,
# 12 m 19-24, 20 m 31-35, 35 m 50-52, but every tree and house was gone by 45 m, so 40 m+
# takes in more of what is left.
const GROWTH_BANDS:=[[0.,1.],[2.5,.8],[5.,.5],[12.,.3],[13.,.13],[20.,.45],[30.,.95],[40.,2.2],[60.,3.]]

func growth_share() -> float:
	var h:=height_meters()
	for k in range(GROWTH_BANDS.size()-1,-1,-1):
		if h>=GROWTH_BANDS[k][0]:
			if k==GROWTH_BANDS.size()-1: return GROWTH_BANDS[k][1]
			var a:Array=GROWTH_BANDS[k]
			var b:Array=GROWTH_BANDS[k+1]
			return lerpf(a[1],b[1],(h-a[0])/(b[0]-a[0]))
	return 1.

func absorb_reach() -> float:
	return giant_units()*.42+m(1.5)

func _step_absorb(dt:float) -> void:
	_step_pulls(dt)
	if height_meters()<=AUTO_ABSORB_M: return
	pull_clock-=dt
	if pull_clock>0.: return
	pull_clock=.12
	var me:Vector2=player.planar_position()
	var reach:=absorb_reach()
	for n in fruit.size():
		if pulls.size()>=MAX_PULLS: return
		var f:Dictionary=fruit[n]
		if f.get("taken",false): continue
		var d:=Vector2(f.pos.x-me.x,f.pos.z-me.y).length()
		if d>reach+(m(1.5) if f.stall else m(2.2)): continue
		f.taken=true
		var gain:=(STALL_GAIN if f.stall else TREE_GAIN)+int(f.left)*FRUIT_GAIN
		f.left=0
		var parts:Array=[]
		if f.stall:
			for k in 3: parts.append([mm_crate,int(f.crate)+k,mm_crate.get_instance_transform(int(f.crate)+k)])
			var ids:Array=world.stall_ids.keys()
			var stall_n:=int(f.stall_n)
			if stall_n<ids.size(): world.break_building(int(ids[stall_n]),Vector3(f.pos),player,Vector2.RIGHT)
			raise_heat(2.,f.pos,30.)
		else:
			var t:=int(f.tree)
			parts.append([mm_tree,t,mm_tree.get_instance_transform(t)])
			parts.append([mm_crown,t*2,mm_crown.get_instance_transform(t*2)])
			parts.append([mm_crown,t*2+1,mm_crown.get_instance_transform(t*2+1)])
		pulls.append({"parts":parts,"t":0.,"gain":gain*growth_share()})
		_draw_fruit()
	# Woods and lone trees, once the giant stands well over them.
	if height_meters()>=TREE_PULL_M:
		for k in world.trees_near(me,reach+m(3.)):
			if pulls.size()>=MAX_PULLS: break
			world.take_tree(k)
			pulls.append({"parts":world.tree_transforms(k),"t":0.,"gain":world.tree_mass(k)*WOOD_SHARE*growth_share()})
	# People small enough to swallow whole.
	var share:float=player.mass*EDIBLE_SHARE
	var me3:Vector3=player.global_position
	for i in villagers:
		if meals.size()>=MAX_PULLS: return
		if tier[i]==GONE or mood[i]==HELD or kg[i]*100./70.>share: continue
		if absf(pos[i].x-me3.x)>reach or absf(pos[i].z-me3.z)>reach: continue
		if Vector2(pos[i].x-me3.x,pos[i].z-me3.z).length()>reach: continue
		if bodies[i]!=null: _release_body(i)
		tier[i]=DRAWN
		mood[i]=HELD
		meals.append({"i":i,"t":0.,"from":pos[i]})
		raise_heat(3.,pos[i],30.)

func _step_pulls(dt:float) -> void:
	if pulls.is_empty(): return
	var mouth:=_mouth()
	for n in range(pulls.size()-1,-1,-1):
		var pull:Dictionary=pulls[n]
		pull.t=float(pull.t)+dt
		var u:=clampf(pull.t/.7,0.,1.)
		var e:=u*u
		for part in pull.parts:
			var mm:MultiMesh=part[0]
			var xf:Transform3D=part[2]
			mm.set_instance_transform(int(part[1]),Transform3D(xf.basis*(1.-e*.95),xf.origin.lerp(mouth,e)+Vector3.UP*sin(PI*u)*giant_units()*.1))
		if u<1.: continue
		for part in pull.parts: (part[0] as MultiMesh).set_instance_transform(int(part[1]),Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(0,-50,0)))
		player.gain_mass(float(pull.gain),true)
		game.swallowed_food(mouth,player)
		pulls.remove_at(n)

func _step_meals(dt:float) -> void:
	for n in range(meals.size()-1,-1,-1):
		var meal:Dictionary=meals[n]
		meal.t=float(meal.t)+dt
		var i:int=meal.i
		var u:=clampf(meal.t/.75,0.,1.)
		var mouth:=_mouth()-Vector3.UP*tall[i]*.5
		pos[i]=Vector3(meal.from).lerp(mouth,smoothstep(0.,1.,u))+Vector3.UP*sin(PI*u)*giant_units()*.15
		if u<1.: continue
		meals.remove_at(n)
		tier[i]=GONE
		mood[i]=CALM
		_hide(i)
		if role[i]==VILLAGER: eaten+=1
		else: defenders_down+=1
		player.gain_mass(kg[i]*100./70.*PERSON_GAIN_SHARE*growth_share(),true)
		game.swallowed_food(_mouth(),player)

# --- Screams -----------------------------------------------------------------------

func _scream_sound() -> AudioStreamWAV:
	if scream_stream!=null: return scream_stream
	var rate:=22050
	var frames:=int(rate*.7)
	var data:=PackedByteArray()
	data.resize(frames*2)
	var phase:=0.
	var noise:=RandomNumberGenerator.new()
	noise.seed=7
	for n in frames:
		var t:=float(n)/rate
		var f:=lerpf(780.,1180.,smoothstep(0.,.18,t))*(1.+.04*sin(t*38.))-260.*smoothstep(.45,.7,t)
		phase+=TAU*f/rate
		var env:=smoothstep(0.,.04,t)*(1.-smoothstep(.5,.7,t))
		var s:=(sin(phase)*.6+sin(phase*2.)*.25+sin(phase*3.)*.12+noise.randf_range(-.08,.08))*env
		data.encode_s16(n*2,int(clampf(s,-1.,1.)*12000.))
	scream_stream=AudioStreamWAV.new()
	scream_stream.format=AudioStreamWAV.FORMAT_16_BITS
	scream_stream.mix_rate=rate
	scream_stream.data=data
	return scream_stream

func _scream(at:Vector3) -> void:
	if voices.is_empty():
		for v in 5:
			var p:=AudioStreamPlayer3D.new()
			p.stream=_scream_sound()
			p.unit_size=30.
			p.max_db=-2.
			add_child(p)
			voices.append(p)
	var p:=voices[voice_at]
	voice_at=(voice_at+1)%voices.size()
	p.position=at+Vector3.UP*2.
	p.pitch_scale=rng.randf_range(.85,1.25)
	p.volume_db=rng.randf_range(-12.,-6.)
	p.play()

# --- Ground slam (F) ------------------------------------------------------------------
# Reach and force follow the giant's size: the radius is set by the caller from
# size_factor, people are thrown by how much smaller they are, the very small near
# the impact are crushed, and houses take a share of the giant's own power.

const QUAKE_COOLDOWN:=5.

func quake(center:Vector3,radius:float) -> void:
	var flat:=Vector2(center.x,center.z)
	var hg:=giant_units()
	raise_heat(10.,center,radius*3.+40.)
	for i in pos.size():
		if tier[i]==GONE or mood[i]==HELD: continue
		var off:=Vector2(pos[i].x,pos[i].z)-flat
		var d:=off.length()
		if d>radius: continue
		var falloff:=1.-d/radius
		var ratio:=hg/tall[i]
		if ratio>=6. and falloff>.65:
			_remove(i,false)
			continue
		var away:=off/d if d>.01 else Vector2.RIGHT.rotated(rng.randf()*TAU)
		# Thrown by the weight ratio: a heavy knight moves less than a child.
		var kick:=m((1.2+3.8*falloff)*pow(clampf(player.mass*.7/kg[i],.125,729.),1./6.))
		var push:=Vector3(away.x*kick,kick*(.45+.4*falloff),away.y*kick)
		down[i]=maxf(down[i],rng.randf_range(1.2,2.2)*(.6+falloff))
		act_kind[i]=ACT_FALL
		act_t[i]=0.
		if role[i]==VILLAGER and mood[i]!=REFUGE:
			mood[i]=FLEE
			mood_t[i]=rng.randf_range(8.,14.)
		var b:RigidBody3D=bodies[i]
		if b!=null:
			b.linear_velocity+=push
			if b.get_meta("full",false) and falloff>.3:
				_lock(b,false)
				b.angular_velocity=Vector3(away.y,0,-away.x)*kick*.5
		else:
			vel[i]=push
			pos[i].y=maxf(pos[i].y,.01)
	for n in range(ballistae.size()-1,-1,-1):
		var at:Vector2=ballistae[n].pos
		if at.distance_to(flat)<radius*.8:
			ballistae[n].node.queue_free()
			ballistae.remove_at(n)
	world.blast(center,radius,3.5*pow(player.mass/100.,.48)*QUAKE_HOUSE_SHARE,player)

# Share of the giant's own strength a slam puts into each house in reach: a
# 1.8 m giant only cracks walls, from about 5 m small houses near the impact fall.
const QUAKE_HOUSE_SHARE:=.55

func _on_building_fell(point:Vector3,_height:float,kind:int) -> void:
	if not active: return
	raise_heat(3.+2.*kind,point,45.)
	# A slab of wall to pick up, once the giant is big enough to lift one.
	if props!=null and height_meters()>=6. and kind<2:
		var i:=_building_at(point)
		if i>=0: props.add_chunk(point,Vector2(world.sx[i],world.sz[i]),world.hh[i],world.building_mass(i),world.colors[i])

func _building_at(point:Vector3) -> int:
	for i in world.buildings_near(point,1.):
		if is_equal_approx(world.px[i],point.x) and is_equal_approx(world.pz[i],point.z): return i
	return -1

# --- People in the hand (R on a small enough person) ------------------------------------

# The person under the cursor that the giant could lift (one hand for the light ones,
# both hands up to VILLAGE_PERSON_SHARE of its weight), as a carry body.
func pick_person(cam:Camera3D,screen:Vector2):
	var i:=person_at(cam,screen)
	if i<0 or not person_near(i): return null
	return take_person(i)

# How far off the giant R still picks a person (the giant walks over to them).
const PICK_REACH_M:=15.
const PICK_PIXELS:=40.

# The liftable person under the cursor (-1 if none): the nearest on screen to the
# cursor, measured to the line from feet to head, within PICK_REACH_M plus the giant's reach.
func person_at(cam:Camera3D,screen:Vector2,quiet:=false) -> int:
	if props==null: return -1
	var share:float=player.mass*game.VILLAGE_PERSON_SHARE
	var best:=-1
	var best_d:=PICK_PIXELS
	var heavy_d:=PICK_PIXELS
	var reach:=giant_units()*1.6+m(PICK_REACH_M)
	for i in pos.size():
		if tier[i]==GONE or mood[i]==HELD: continue
		var mid:=_person_point(i)
		if mid.distance_to(player.global_position)>reach: continue
		if cam.is_position_behind(mid): continue
		var feet:=cam.unproject_position(mid-Vector3.UP*tall[i]*.5)
		var head:=cam.unproject_position(mid+Vector3.UP*tall[i]*.5)
		var d:=Geometry2D.get_closest_point_to_segment(screen,feet,head).distance_to(screen)
		if kg[i]*100./70.>share:
			heavy_d=minf(heavy_d,d)
			continue
		if d<best_d:
			best_d=d
			best=i
	if best<0 and heavy_d<PICK_PIXELS and not quiet: game.hud.say("너무 무거워서 잡을 수 없어. 조금 더 커져야 해.",1.2)
	return best

func _person_point(i:int) -> Vector3:
	if bodies[i]!=null: return bodies[i].global_position+Vector3.UP*tall[i]*.5
	return pos[i]+Vector3.UP*tall[i]*.5

# Close enough for the hands: one more step and the giant has them.
func person_near(i:int) -> bool:
	var p:=_person_point(i)
	return Vector2(p.x-player.global_position.x,p.z-player.global_position.z).length()<=player.size_factor*2.

func person_liftable(i:int) -> bool:
	return i>=0 and i<pos.size() and tier[i]!=GONE and mood[i]!=HELD and kg[i]*100./70.<=player.mass*game.VILLAGE_PERSON_SHARE

func person_spot(i:int) -> Vector3:
	return _person_point(i)

func take_person(best:int):
	if props==null: return null
	if bodies[best]!=null:
		pos[best]=bodies[best].global_position
		_release_body(best)
	tier[best]=DRAWN
	mood[best]=HELD
	act_kind[best]=0
	_scream(pos[best])
	raise_heat(6.,pos[best],35.)
	return props.grab_person(best)

func release_person(i:int,at:Vector3,_speed:float) -> void:
	if tier[i]==GONE: return
	pos[i]=Vector3(at.x,maxf(0.,at.y),at.z)
	vel[i]=Vector3.ZERO
	mood[i]=FLEE
	mood_t[i]=rng.randf_range(8.,14.)
	down[i]=rng.randf_range(1.6,2.6)
	act_kind[i]=ACT_FALL
	act_t[i]=.3
	tier[i]=DRAWN
	if role[i]!=VILLAGER: mood[i]=FIGHT

func person_swallowed(i:int) -> void:
	if tier[i]==GONE: return
	tier[i]=GONE
	mood[i]=CALM
	_hide(i)
	if role[i]==VILLAGER: eaten+=1
	else: defenders_down+=1
	raise_heat(5.,pos[i],40.)

# Hit by something thrown, kicked or dropped: knocked flying, or crushed if it is heavy.
func struck_by(i:int,v:Vector3,mass:float) -> void:
	var own:=kg[i]*100./70.
	if mass>own*4. and v.length()>m(6.):
		_remove(i,false)
		return
	var push:=v*clampf(mass/(mass+own),.2,.9)
	down[i]=maxf(down[i],rng.randf_range(1.4,2.4))
	act_kind[i]=ACT_FALL
	act_t[i]=0.
	if role[i]==VILLAGER and mood[i]!=REFUGE:
		mood[i]=FLEE
		mood_t[i]=rng.randf_range(8.,14.)
	var b:RigidBody3D=bodies[i]
	if b!=null:
		b.linear_velocity+=push+Vector3.UP*push.length()*.3
		if b.get_meta("full",false): _lock(b,false)
	else:
		vel[i]=push+Vector3.UP*push.length()*.3
		pos[i].y=maxf(pos[i].y,.01)
	raise_heat(2.,pos[i],25.)
