extends SceneTree
# 중세 마을: 키에 비례한 걸음 속도, 가까운 물리 몸체 사람의 걷기 동작과 방향,
# 시민 도망·마을 전체 피난(싸우는 건 수비병만), F 땅울림, 잡기·던지기·먹기,
# 50 m 성장 목표와 자동 흡수.

const DT := 1./60.
const VillageMode := preload("res://scripts/village_mode.gd")
var g
var v
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func fresh(crowd:=500) -> void:
	if g.village!=null: g.village.crowd_size=crowd
	g.start_village()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	v=g.village
	g.keys[&"brake"]=true

func tick() -> void:
	g._physics_process(DT)
	g.village._process(DT)
	await physics_frame

func steps(n:int) -> void:
	for i in n: await tick()

func set_height(metres:float) -> void:
	var p=g.fighters[0]
	# Search the mass that gives this height (size law is monotonic).
	var lo:=50.
	var hi:=2000000.
	for k in 60:
		var mid:=sqrt(lo*hi)
		p.mass=mid
		p.refresh_size()
		if v.height_meters()<metres: lo=mid
		else: hi=mid
	p.mass=hi
	p.refresh_size()

func walk_speed_mps(metres:float) -> float:
	await fresh()
	set_height(metres)
	var p=g.fighters[0]
	# A cleared run east through the middle of town.
	var lane_z:=0.
	p.global_position=Vector3(-200.,0,lane_z)
	p.facing=Vector2.RIGHT
	for i in v.world.buildings_near(Vector3(0,0,0),500.): v.world.break_building(i,Vector3.ZERO,null,Vector2.RIGHT)
	for i in v.pos.size(): v.tier[i]=v.GONE
	await steps(30)
	g.has_pointer_aim=true
	g.keys.erase(&"brake")
	var mark:=Vector3.ZERO
	var states:={}
	var speed:=0.
	for i in 300:
		g.aim_world=Vector3(p.global_position.x+200.,0,lane_z)
		if i==240: mark=p.global_position
		var before:Vector3=p.global_position
		await tick()
		states[p.state]=true
		if i>=240: speed+=(p.global_position-before).length()/DT/60.
	g.keys[&"brake"]=true
	print("pace run %.0f m: states %s, move_speed %.1f, x %.0f" % [metres,str(states.keys()),p.move_speed,p.global_position.x])
	return speed*v.UNIT_M

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await fresh()
	check(v.active and v.pos.size()>=500,"village starts with its crowd (%d)" % v.pos.size())

	# 1. Pace follows leg length.
	var at5:=await walk_speed_mps(5.)
	var at20:=await walk_speed_mps(20.)
	var at50:=await walk_speed_mps(50.)
	print("VILLAGE pace 5m=%.1f 20m=%.1f 50m=%.1f m/s" % [at5,at20,at50])
	check(absf(at5-7.)<1.2,"5 m giant walks about 7 m/s (%.1f)" % at5)
	check(absf(at20-14.)<2.,"20 m giant walks about 14 m/s (%.1f)" % at20)
	check(absf(at50-22.)<3.,"50 m giant walks about 22 m/s (%.1f)" % at50)

	# 2. A person in a physics body walks with a walk cycle and faces where it goes.
	await fresh()
	var p=g.fighters[0]
	await steps(20)
	var body_i:=-1
	for i in v.pos.size():
		if v.tier[i]>=v.CAPSULE and v.bodies[i]!=null:
			body_i=i
			break
	check(body_i>=0,"people right beside a small giant get physics bodies")
	if body_i>=0:
		v.mood[body_i]=v.CALM
		var start:Vector3=v.bodies[body_i].global_position
		v.goal[body_i]=Vector2(start.x,start.z)+Vector2(30,0)
		v.think[body_i]=9999.
		await steps(45)
		var moved:float=(v.bodies[body_i].global_position-start).length()
		var fv:Vector3=v.vel[body_i]
		check(Vector2(fv.x,fv.z).length()*v.UNIT_M>.5,"a walking body reports its real speed (%.2f m/s, moved %.1f)" % [Vector2(fv.x,fv.z).length()*v.UNIT_M,moved*v.UNIT_M])
		var facing:=Vector2(sin(v.yaw[body_i]),cos(v.yaw[body_i]))
		check(facing.dot(Vector2(fv.x,fv.z).normalized())>.8,"and turns to face its way")
		check(v.last_anim.get(body_i,"")=="walk" or v.last_anim.get(body_i,"")=="jog","and plays the walk cycle (%s)" % v.last_anim.get(body_i,""))

	# 3. Townsfolk flee from a giant over 2.5 m; the town empties at 10 m.
	await fresh()
	set_height(4.)
	var fighters:=0
	for i in v.villagers:
		v.courage[i]=.99
		v._alert(i,5.)
		if v.next_mood[i]==v.FIGHT: fighters+=1
	check(fighters==0,"no villager fights a 4 m giant, however brave (%d)" % fighters)
	set_height(1.8)
	var small_fight:=0
	for i in v.villagers:
		v._alert(i,5.)
		if v.next_mood[i]==v.FIGHT: small_fight+=1
	check(small_fight>v.villagers/2,"the bravest still square up to someone their own size (%d)" % small_fight)
	await fresh()
	set_height(11.)
	await steps(5)
	var leaving:=0
	for i in v.villagers:
		if v.tier[i]!=v.GONE and (v.mood[i]==v.REFUGE or v.next_mood[i]==v.REFUGE): leaving+=1
	check(v.evacuated and leaving>v.villagers*.9,"at 10 m the whole town evacuates (%d of %d)" % [leaving,v.villagers])

	# 5. F ground slam from the start: knocks people over, cools down, raises the alarm.
	await fresh()
	p=g.fighters[0]
	await steps(10)
	var heat0:float=v.heat
	for i in v.pos.size():
		if v.tier[i]!=v.GONE and i<v.villagers and i%7==0:
			v.pos[i]=p.global_position+Vector3(2.,0,1.)
			v.vel[i]=Vector3.ZERO
	g.keys.erase(&"brake")
	var fired:bool=g.try_quake()
	check(fired,"F slams the ground in the village without any growth node")
	await steps(40)
	var floored:=0
	for i in v.pos.size():
		if v.tier[i]!=v.GONE and v.down[i]>0.: floored+=1
	check(floored>=3,"the slam knocks nearby people off their feet (%d)" % floored)
	check(v.heat>heat0+5.,"and raises the alarm (%.1f -> %.1f)" % [heat0,v.heat])
	check(not g.try_quake() and g.quake_cooldown>0.,"then needs to cool down (%.1f s)" % g.quake_cooldown)

	# 10. Key 3 only up to 5 m; above that, fruit trees, stalls and small people are pulled in by touch.
	await fresh()
	p=g.fighters[0]
	set_height(4.)
	var tree:Dictionary={}
	for f in v.fruit:
		if not f.stall:
			tree=f
			break
	p.global_position=Vector3(tree.pos.x+1.,0,tree.pos.z+1.)
	await steps(2)
	var before_eat:float=p.mass
	check(v.try_eat() and p.mass>before_eat,"a 4 m giant still picks fruit with 3")
	await fresh()
	p=g.fighters[0]
	set_height(7.)
	p.global_position=Vector3(tree.pos.x+1.,0,tree.pos.z+1.)
	check(not v.try_eat(),"over 5 m key 3 no longer picks fruit")
	var before_pull:float=p.mass
	await steps(70)
	var taken:=false
	for f in v.fruit:
		if f.get("taken",false): taken=true
	check(taken and p.mass>before_pull,"walking up to a fruit tree pulls it in (%.0f -> %.0f)" % [before_pull,p.mass])
	check(v.food_target<0,"and no '3' prompt shows over 5 m")
	var small:=-1
	for i in v.villagers:
		if v.tier[i]!=v.GONE:
			small=i
			break
	set_height(14.)
	v.pos[small]=p.global_position+Vector3(2.,0,0)
	v.vel[small]=Vector3.ZERO
	var eaten0:int=v.eaten
	var mass0:float=p.mass
	await steps(80)
	check(v.eaten>eaten0 and p.mass>mass0,"a person beside a 14 m giant is pulled in (%d)" % (v.eaten-eaten0))

	# 6. Siege engines grow with the giant: more ballistae over 20 m, trebuchets over 30 m.
	await fresh()
	p=g.fighters[0]
	set_height(32.)
	v.heat=95.
	v._update_stars(0.)
	for k in 30: v._step_defenders(1.)
	var bal:=0
	var treb:=0
	for b in v.ballistae:
		if b.get("trebuchet",false): treb+=1
		else: bal+=1
	check(bal>=5 and treb>=2,"a 32 m giant faces %d ballistae and %d trebuchets" % [bal,treb])
	for b in v.ballistae: b.cool=0.
	var hp0:float=p.mass
	await steps(420)
	check(p.mass<hp0,"and the siege fire takes mass off it (%.0f -> %.0f)" % [hp0,p.mass])
	# The countryside: woods and hamlets around the town, trees pulled in by a big giant.
	var w=v.world
	check(w.tree_pos.size()>1500 and w.building_count>700,"the town sits in countryside (%d trees, %d buildings)" % [w.tree_pos.size(),w.building_count])
	await fresh()
	p=g.fighters[0]
	set_height(15.)
	var k0:int=0
	for k in w.tree_pos.size():
		if w.tree_alive[k]==1:
			k0=k
			break
	p.global_position=Vector3(w.tree_pos[k0].x,0,w.tree_pos[k0].y)
	var m0:float=p.mass
	await steps(60)
	check(w.tree_alive[k0]==0 and p.mass>m0,"a 15 m giant pulls in the trees it walks into (%.0f -> %.0f)" % [m0,p.mass])

	print("VILLAGE39 %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
