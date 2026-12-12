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

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	root.push_input(event, true)

func tap(code: Key) -> void:
	key(code, true)
	key(code, false)

func point(location: Vector3) -> void:
	var event := InputEventMouseMotion.new()
	event.position = g.camera.unproject_position(location)
	event.global_position = event.position
	event.relative = event.position - g.aim_screen
	root.push_input(event, true)

func right(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	event.position = g.aim_screen
	event.global_position = event.position
	root.push_input(event, true)

func frame_camera() -> void:
	var p=g.fighters[0]
	g.focus_point=p.position+Vector3.UP*v.giant_units()*.4
	g.camera.size=g.growth_view(p.size_factor)+2.5
	g.camera_pose()

# Stand beside a prop on a side with a clear reach to it (not behind its house).
func stand_clear_of(p,props,k:int) -> void:
	var at:Vector3=props.xf[k].origin
	for a in 8:
		var dir:=Vector3.RIGHT.rotated(Vector3.UP,TAU*a/8.)
		var spot:=at+dir*1.7
		if v.world.blocked(spot.x,spot.z): continue
		p.global_position=spot
		p.facing=Vector2(-dir.x,-dir.z)
		await steps(25)
		if props.node[k]!=null and g.reachable_prop(p,props.node[k]): return

# A crate the giant can stand beside, reach and see under the cursor.
func ready_crate(p,props) -> int:
	var order:Array=[]
	for k in props.piece.size():
		if props.piece[k]=="Prop_Crate" and props.alive[k]==1: order.append(Vector2(props.xf[k].origin.distance_to(p.global_position),k))
	order.sort_custom(func(a,b): return a.x<b.x)
	for e in order.slice(0,12):
		var k:=int(e.y)
		await stand_clear_of(p,props,k)
		if props.node[k]==null or not g.reachable_prop(p,props.node[k]): continue
		frame_camera()
		point(props.xf[k].origin+Vector3.UP*props.box[k].y*.6)
		await steps(1)
		var it=g.grab_selection(g.aim_screen).get("item")
		if it!=null and it.get_meta("village_prop",-1)>=0: return int(it.get_meta("village_prop"))
	return -1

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
	check(absf(at5-8.5)<1.4,"5 m giant walks about 8.5 m/s (%.1f)" % at5)
	check(absf(at20-26.)<3.5,"20 m giant walks about 26 m/s (%.1f)" % at20)
	check(absf(at50-54.)<7.,"50 m giant walks about 54 m/s (%.1f)" % at50)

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

	# 4. R picks up yard clutter, R throws it at the cursor; people go in the hand once small enough.
	await fresh()
	p=g.fighters[0]
	await steps(30)
	var props=v.props
	check(props.piece.size()>10,"yard crates near the start are loose props (%d props)" % props.piece.size())
	var crate:int=await ready_crate(p,props)
	check(crate>=0,"a crate can be pointed at from beside it")
	if crate>=0:
		tap(KEY_R)
		var got:=false
		for k in 90:
			await tick()
			if g.held_prop!=null and g.held_prop.get_meta("village_prop",-1)>=0:
				crate=g.held_prop.get_meta("village_prop")
				got=true
				break
		check(got,"R picks up the crate it points at")
		if got:
			await steps(20)
			var aim:Vector3=p.global_position+Vector3(-12.,0,4.)
			frame_camera()
			point(aim)
			await steps(1)
			tap(KEY_R)
			var flew:=false
			for k in 160:
				await tick()
				if g.held_prop==null and not g.flying_props.is_empty(): flew=true
			var landed:Vector3=props.xf[crate].origin
			check(flew and landed.distance_to(p.global_position)>4.,"R throws it toward the cursor (landed %.1f m away)" % (landed.distance_to(p.global_position)*v.UNIT_M))
	# Right-click spin then release.
	await fresh()
	p=g.fighters[0]
	await steps(30)
	props=v.props
	crate=await ready_crate(p,props)
	if crate>=0:
		var at:Vector3=props.xf[crate].origin
		tap(KEY_R)
		for k in 90:
			await tick()
			if g.held_prop!=null:
				crate=g.held_prop.get_meta("village_prop",crate)
				at=props.xf[crate].origin
				break
		await steps(10)
		right(true)
		await steps(80)
		right(false)
		var spun:=false
		for k in 120:
			await tick()
			if g.held_prop==null and not g.flying_props.is_empty(): spun=true
		check(spun and props.xf[crate].origin.distance_to(at)>3.,"holding right-click spins it and letting go throws it (%.1f m)" % (props.xf[crate].origin.distance_to(at)*v.UNIT_M))
	# Duel-style grab at the starting size: a person as heavy as the giant goes in both
	# hands with R, holding right-click spins them, letting go throws them.
	for use_key_1 in [false,true]:
		await fresh()
		p=g.fighters[0]
		p.global_position=Vector3(v.world.SQUARE.x+8.,0,v.world.SQUARE.y+8.)
		for i in v.world.buildings_near(p.global_position,40.): v.world.break_building(i,Vector3.ZERO,null,Vector2.RIGHT)
		await steps(5)
		var mate:=-1
		for i in v.villagers:
			if v.tier[i]!=v.GONE and v.kg[i]*100./70.<=p.mass*1.2:
				mate=i
				break
		v.pos[mate]=p.global_position+Vector3(p.facing.x,0,p.facing.y)*v.giant_units()*.3
		v.vel[mate]=Vector3.ZERO
		v.mood[mate]=v.COWER
		v.mood_t[mate]=99.
		await steps(2)
		frame_camera()
		point(v.pos[mate]+Vector3.UP*v.tall[mate]*.5)
		await steps(1)
		tap(KEY_1 if use_key_1 else KEY_R)
		var both:=false
		for k in 60:
			await tick()
			if g.held_prop!=null and v.mood[mate]==v.HELD and p.get_meta("two_hand",false):
				both=true
				break
		check(both,"%s takes a person of the giant's own weight in both hands at the start (%.0f kg vs %.0f kg)" % ["1" if use_key_1 else "R",v.kg[mate],p.mass*.7])
		if both and not use_key_1:
			await steps(40)
			var from:Vector3=g.held_prop.global_position
			right(true)
			var turned:=0.
			var last:Vector2=Vector2(from.x-p.global_position.x,from.z-p.global_position.z)
			for k in 240:
				await tick()
				if g.held_prop==null: break
				var now:=Vector2(g.held_prop.global_position.x-p.global_position.x,g.held_prop.global_position.z-p.global_position.z)
				turned+=absf(last.angle_to(now))
				last=now
			right(false)
			var thrown:=false
			for k in 90:
				await tick()
				if g.held_prop==null and v.mood[mate]!=v.HELD: thrown=true
			check(turned>TAU and thrown and v.pos[mate].distance_to(p.global_position)>v.giant_units(),"right-click spins the person in both hands (%.1f turns) and letting go throws them (%.1f m)" % [turned/TAU,v.pos[mate].distance_to(p.global_position)*v.UNIT_M])

	# As played: R on a fleeing villager 8 m off walks over, follows and takes them;
	# 1 does the same in both hands; R on empty ground does no duel reach.
	for use_key_1 in [false,true]:
		await fresh()
		p=g.fighters[0]
		p.global_position=Vector3(v.world.SQUARE.x+8.,0,v.world.SQUARE.y+8.)
		for i in v.world.buildings_near(p.global_position,60.): v.world.break_building(i,Vector3.ZERO,null,Vector2.RIGHT)
		await steps(5)
		var runner:=-1
		for i in v.villagers:
			if v.tier[i]!=v.GONE and v.kg[i]*100./70.<=p.mass*1.2:
				runner=i
				break
		v.pos[runner]=p.global_position+Vector3(p.facing.x,0,p.facing.y)*v.m(8.)
		v.vel[runner]=Vector3.ZERO
		v.mood[runner]=v.FLEE
		v.mood_t[runner]=99.
		await steps(2)
		frame_camera()
		point(v.pos[runner]+Vector3.UP*v.tall[runner]*.3)
		await steps(1)
		g.keys.erase(&"brake")
		tap(KEY_1 if use_key_1 else KEY_R)
		var caught:=false
		var reached:=false
		for k in 600:
			frame_camera()
			await tick()
			if p.state=="grab": reached=true
			if g.held_prop!=null and v.mood[runner]==v.HELD:
				caught=true
				break
		g.keys[&"brake"]=true
		check(caught and not reached and (p.get_meta("two_hand",false) or not use_key_1),"%s on a fleeing villager 8 m off walks over and takes them%s" % ["1" if use_key_1 else "R"," in both hands" if use_key_1 else ""])
	await fresh()
	p=g.fighters[0]
	for i in v.pos.size(): v.tier[i]=v.GONE
	await steps(3)
	frame_camera()
	point(p.global_position+Vector3(p.facing.x,0,p.facing.y)*v.m(3.))
	await steps(1)
	tap(KEY_R)
	var reached_empty:=false
	for k in 30:
		await tick()
		if p.state=="grab": reached_empty=true
	check(not reached_empty and g.village_chase<0,"R pointed at empty ground does no two-hand reach in the village")

	# Bumps follow weight: walking into a person at the starting size only shoves them;
	# a 5 m giant walking into one floors them.
	for metres in [1.8,5.]:
		await fresh()
		p=g.fighters[0]
		set_height(metres)
		p.global_position=Vector3(-200.,0,0)
		p.facing=Vector2.RIGHT
		for i in v.world.buildings_near(Vector3(-200,0,0),120.): v.world.break_building(i,Vector3.ZERO,null,Vector2.RIGHT)
		var who:=-1
		for i in v.villagers:
			if v.tier[i]!=v.GONE:
				if who<0: who=i
				else: v.tier[i]=v.GONE
		v.pos[who]=p.global_position+Vector3(v.giant_units()*1.5+v.m(3.),0,0)
		v.vel[who]=Vector3.ZERO
		v.mood[who]=v.COWER
		v.mood_t[who]=99.
		await steps(20)
		g.has_pointer_aim=true
		g.keys.erase(&"brake")
		var top:=0.
		var knocked:=false
		for k in 150:
			g.aim_world=Vector3(p.global_position.x+100.,0,0)
			await tick()
			if v.bodies[who]!=null:
				var bv:Vector3=v.bodies[who].linear_velocity
				top=maxf(top,Vector2(bv.x,bv.z).length()*v.UNIT_M)
			if v.down[who]>0.: knocked=true
		g.keys[&"brake"]=true
		print("bump %.1f m giant: person top speed %.1f m/s, floored %s, tier %d" % [metres,top,str(knocked),v.tier[who]])
		if metres<2.:
			check(not knocked and top<3.,"a 1.8 m giant walking into a person only shoves them (%.1f m/s)" % top)
		else:
			check(knocked,"a 5 m giant walking into a person knocks them over (%.1f m/s)" % top)

	# A person in the hand at 6 m, then key 3 eats them.
	await fresh()
	p=g.fighters[0]
	set_height(6.)
	p.global_position=Vector3(v.world.SQUARE.x+8.,0,v.world.SQUARE.y+8.)
	await steps(5)
	var who:=-1
	for i in v.villagers:
		if v.tier[i]!=v.GONE:
			who=i
			break
	v.pos[who]=p.global_position+Vector3(-v.giant_units()*.35,0,v.giant_units()*.35)
	v.vel[who]=Vector3.ZERO
	v.mood[who]=v.COWER
	v.mood_t[who]=99.
	await steps(2)
	frame_camera()
	point(v.pos[who]+Vector3.UP*v.tall[who]*.5)
	await steps(1)
	tap(KEY_R)
	var held:=false
	for k in 90:
		await tick()
		if g.held_prop!=null and v.mood[who]==v.HELD:
			held=true
			break
	check(held,"R lifts a person at 6 m")
	if held:
		var eaten1:int=v.eaten
		var m1:float=p.mass
		tap(KEY_3)
		for k in 120: await tick()
		check(v.eaten>eaten1 and p.mass>m1,"and 3 eats the person in the hand")
	await fresh()
	p=g.fighters[0]
	set_height(1.4)
	await steps(5)
	frame_camera()
	for i in v.villagers:
		if v.tier[i]!=v.GONE:
			point(v.pos[i]+Vector3.UP)
			break
	check(v.pick_person(g.camera,g.aim_screen)==null,"a 1.4 m giant cannot lift a grown person even with both hands")

	print("VILLAGE39 %d checks, %d failures" % [checks,failures])
	quit(1 if failures>0 else 0)
