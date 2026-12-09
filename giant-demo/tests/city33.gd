extends SceneTree
# 도시 파괴 데모: 수만 채 도시 생성, 걸어서 부수기, 고층 빌딩 저항, 미사일 살점·균형,
# 작살·그물 감속과 몸부림, 헬기 낚아채기, 탱크 밟기, 내려찍기, 성장 상한.

const DT := 1./60.
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func fresh() -> void:
	g.start_city()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	g.city.next_wave=1e9
	g.city.clear()
	g.city.active=true
	g.city.next_wave=1e9
	g.keys[&"brake"]=true

# Each step lets the physics server run too, so colliders that were moved
# (pooled city blocks) are where the next query expects them.
func tick() -> void:
	g._physics_process(DT)
	await physics_frame

func steps(n:int) -> void:
	for i in n: await tick()

func walk_to(target:Vector3, seconds:float) -> void:
	g.has_pointer_aim=true
	g.keys.erase(&"brake")
	for i in int(seconds/DT):
		g.aim_world=target
		await tick()
	g.keys[&"brake"]=true

func clear_lot(p, radius:float) -> void:
	for i in g.arena.buildings_near(p.global_position,radius): g.arena.break_building(i,Vector3.ZERO,null,Vector2.RIGHT)
	await steps(2)

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await fresh()
	var w=g.arena
	var p=g.fighters[0]
	print("CITY buildings=%d chunks=%d generated in %d ms" % [w.building_count,w.chunks.size(),w.generation_msec])
	check(w.building_count>=60000,"the city holds tens of thousands of buildings (%d)" % w.building_count)
	check(g.fighters.size()==1 and is_equal_approx(p.mass,100.),"one 100 kg giant starts the demo")
	var tallest:=0.
	for i in w.building_count: tallest=maxf(tallest,w.hh[i])
	var waist:float=p.size_factor*3.248*.5
	check(tallest>waist*.85 and tallest<waist*1.2,"the tallest towers reach about the giant's waist (%.2f vs waist %.2f)" % [tallest,waist])
	check(w.live.size()>0 and w.live.size()<1500,"only buildings near the giant become colliders (%d)" % w.live.size())

	# Walking into the low city crushes houses through body contact.
	var before:int=w.broken_count
	await walk_to(p.global_position+Vector3(-6,0,-6),3.)
	check(w.broken_count>before+5,"walking through houses knocks them down (%d)" % (w.broken_count-before))
	await steps(60)
	check(not g.field.rubble.is_empty() or p.mass>100.,"rubble is left to absorb (pieces %d, mass %.1f)" % [g.field.rubble.size(),p.mass])

	# A waist-high tower takes several punches from a standing giant.
	await fresh()
	p=g.fighters[0]
	var tower:=-1
	for i in w.building_count:
		if w.kinds[i]==2 and w.hh[i]>1.3 and w.states[i]==w.INTACT:
			tower=i
			break
	var at:=Vector3(w.px[tower],0,w.pz[tower])
	p.position=at-Vector3(w.sx[tower]*.5+.9,0,0)
	p.facing=Vector2.RIGHT
	await clear_lot(p,.75)
	w.update_live(p.global_position,3.5)
	check(w.live.has(tower),"the tower beside the giant is awake as a collider")
	var hits:=0
	for n in 12:
		g.taps[&"jab"]=Vector2.ZERO
		g.aim_world=at
		g.has_pointer_aim=true
		await steps(40)
		hits+=1
		if w.states[tower]!=w.INTACT: break
	print("TOWER punches=%d state=%d" % [hits,w.states[tower]])
	check(hits>=2 and w.states[tower]==w.BROKEN,"a tower survives the first punch and falls after a few (%d)" % hits)
	await steps(90)
	check(w.debris.size()>0 or w.debris_pool.size()>0,"a falling tower throws rigid debris")

	# Missiles take big chunks and rock the giant; a second one can floor it.
	await fresh()
	p=g.fighters[0]
	await clear_lot(p,3.)
	var mass0:float=p.mass
	var drops0:int=g.drops.size()
	var knee:Dictionary=p.joint_sample("left_knee")
	g.city.shots.append({"kind":"missile","pos":knee.center+Vector3(3,1,0),"vel":Vector3(-10,-3,0),"life":3.,"node":null,"target":"left_knee","trail":0.})
	var swayed:=0.
	for n in 90:
		await tick()
		swayed=maxf(swayed,p.lean.length())
	print("MISSILE mass %.2f -> %.2f lean %.2f state %s" % [mass0,p.mass,swayed,p.state])
	check(mass0-p.mass>1.5,"a missile blows off a large chunk of flesh (%.2f)" % (mass0-p.mass))
	check(g.drops.size()>drops0,"the chunk flies off as collectable pieces")
	check(swayed>.25,"a missile to the knee makes the giant sway (%.2f)" % swayed)
	var fell:=false
	for volley in 4:
		knee=p.joint_sample("left_knee")
		if knee.is_empty(): break
		g.city.shots.append({"kind":"missile","pos":knee.center+Vector3(3,.5,0),"vel":Vector3(-11,-2,0),"life":3.,"node":null,"target":"left_knee","trail":0.})
		for n in 18:
			await tick()
			if p.state=="down": fell=true
	for n in 60:
		await tick()
		if p.state=="down": fell=true
	check(fell,"missiles landing while it staggers knock the giant down")

	# Harpoon cables and nets slow the giant; thrashing tears them off.
	await fresh()
	p=g.fighters[0]
	await clear_lot(p,3.)
	var heli:Dictionary=g.city.spawn_heli(p.global_position+Vector3(4,2,0),"harpoon")
	heli.cool=0.
	await steps(60)
	check(g.city.tethers.size()==1 and g.city.tethers[0].kind=="cable","a harpoon helicopter tethers a cable to the giant")
	var net_target:Dictionary=p.joint_sample("chest")
	g.city.shots.append({"kind":"net","pos":net_target.center+Vector3(2,0,0),"vel":Vector3(-8,0,0),"life":1.,"node":null,"owner":{},"gravity":0.})
	await steps(20)
	var slow:float=g.city.speed_limit()
	print("SNARE tethers=%s speed %.2f / %.2f" % [g.city.tethers.map(func(t): return t.kind),slow,p.TOP_SPEED])
	check(g.city.tethers.size()==2 and slow<p.TOP_SPEED*.8,"cable and net slow the giant (%.2f)" % slow)
	g.city.thrash()
	await steps(80)
	check(g.city.tethers.is_empty(),"one thrash tears off cable and net")
	check(absf(p.lean.x)+absf(p.lean.y)>0. or p.tilt_velocity.length()>0.,"thrashing rocks the giant's own balance")

	# Snatch a helicopter out of the air with R, then throw it into another.
	await fresh()
	p=g.fighters[0]
	await clear_lot(p,3.)
	p.facing=Vector2.RIGHT
	var hand:Dictionary=p.joint_sample("right_hand")
	var near:Dictionary=g.city.spawn_heli(p.global_position+Vector3(1.6,1.75,.2),"gun")
	near.ring=0.
	near.cool=99.
	var other:Dictionary=g.city.spawn_heli(p.global_position+Vector3(6,1.6,0),"gun")
	other.cool=99.
	g._process(DT)
	var screen:Vector2=g.camera.unproject_position(near.pos)
	g.has_pointer_aim=true
	g.aim_screen=screen
	var started:bool=g.city.try_snatch(screen,g.camera)
	check(started,"R targets a helicopter within arm's reach")
	g.taps[&"jab"]=screen
	for n in 40:
		near.pos=near.pos.lerp(p.joint_sample("right_hand").center,.15) if g.city.snatch_left>0. else near.pos
		await tick()
		if g.city.holding(): break
	check(g.city.holding(),"the jab closes the hand on the helicopter")
	g.city.throw_held(other.pos)
	print("THROW from %s vel %s to %s (%s)" % [near.pos,near.vel,other.pos,other.state])
	for n in 90:
		await tick()
	check(g.city.kills.heli>=1,"the thrown helicopter takes another down (%d)" % g.city.kills.heli)

	# A tank under the sole is crushed; a ground slam clears tanks and buildings.
	await fresh()
	p=g.fighters[0]
	await steps(10)
	var foot:Dictionary=p.joint_sample("right_foot")
	var tank:Dictionary=g.city.spawn_tank(Vector2(foot.center.x,foot.center.z))
	tank.pos=Vector3(foot.center.x,0,foot.center.z)
	await steps(3)
	check(tank.state=="dead","a tank under the giant's foot is crushed")
	await fresh()
	p=g.fighters[0]
	for n in 5: g.city.spawn_tank(p.planar_position()+Vector2.RIGHT.rotated(n*1.2)*2.5)
	var broken0:int=w.broken_count
	check(g.try_quake(),"F starts the ground slam in the city")
	await steps(40)
	print("QUAKE broke %d buildings, tanks left %d" % [w.broken_count-broken0,g.city.count("tank")])
	check(w.broken_count-broken0>20,"the shockwave levels buildings around the giant (%d)" % (w.broken_count-broken0))
	check(g.city.count("tank")==0,"and flips every tank in reach")

	# Growth has no ceiling, and the HUD weighs the giant by its real size.
	p.mass=3000.
	p.refresh_size()
	var cost:=0
	for k in 30:
		var t0:=Time.get_ticks_usec()
		g._physics_process(DT)
		cost+=Time.get_ticks_usec()-t0
		await physics_frame
	cost/=30
	check(p.mass>=2999.,"growth is not capped (%.0f)" % p.mass)
	var real:float=p.mass*p.display_mass_scale
	print("GROWN height %.0f m real %s step %.1f ms" % [g.city.height_meters(),g.HUD.mass_units(real),cost/1000.])
	check(real>1.e9,"a kilometre-tall giant weighs billions of kg on the HUD")
	print("CITY33 %d checks / %d failures" % [checks,failures])
	quit(failures)
