extends SceneTree
# 마을 자동 플레이(성장 속도 맞추기용). 사람처럼 가장 가까운 먹이·건물·나무로 걸어가고,
# 5 m 이하에선 3으로 훔쳐 먹고(0.8초에 한 번), 건물 곁에선 F 땅울림을 쓴다.
#   Godot --headless --path giant-demo -s res://tools/village_bot.gd -- [시작 키 m] [게임 초] [growth share 무시=1]
# 시작 키마다 정해진 시간 동안 놀고 질량이 얼마나 늘었는지(초당)를 출력한다.

const DT:=1./60.
var g
var v
var eat_clock:=0.
var jab_clock:=0.
var target:=Vector3.ZERO
var retarget:=0.

func _initialize() -> void:
	run.call_deferred()

func set_height(metres:float) -> void:
	var p=g.fighters[0]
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

func pick_target() -> Vector3:
	var p=g.fighters[0]
	var me:Vector2=p.planar_position()
	var h:float=v.height_meters()
	var best:=Vector3.INF
	var best_d:=INF
	for f in v.fruit:
		if int(f.left)<=0 or f.get("taken",false): continue
		var d:=Vector2(f.pos.x,f.pos.z).distance_to(me)
		if d<best_d:
			best_d=d
			best=Vector3(f.pos.x,0,f.pos.z)
	if h>5.:
		var w=v.world
		# Buildings it can break by walking into them, trees once they can be pulled in.
		for i in w.buildings_near(p.global_position,min(400.,40.+v.giant_units()*6.)):
			if w.states[i]!=w.INTACT: continue
			if w.building_mass(i)>p.mass*6.: continue
			var d:float=Vector2(w.px[i],w.pz[i]).distance_to(me)*1.3
			if d<best_d:
				best_d=d
				best=Vector3(w.px[i],0,w.pz[i])
		if h>=v.TREE_PULL_M:
			for k in w.trees_near(me,min(500.,60.+v.giant_units()*5.)):
				var d:float=w.tree_pos[k].distance_to(me)
				if d<best_d:
					best_d=d
					best=Vector3(w.tree_pos[k].x,0,w.tree_pos[k].y)
	if best==Vector3.INF and h>5.:
		# Nothing close: head for the nearest standing house anywhere, as a player would.
		var w=v.world
		for i in w.px.size():
			if w.states[i]!=w.INTACT or w.building_mass(i)>p.mass*6.: continue
			var d:float=Vector2(w.px[i],w.pz[i]).distance_to(me)
			if d<best_d:
				best_d=d
				best=Vector3(w.px[i],0,w.pz[i])
	if best==Vector3.INF: best=Vector3(randf_range(-600,600),0,randf_range(-600,600))
	return best

var stuck_from:=Vector2.ZERO
var stuck_clock:=0.
var detour:=0.

func play(seconds:float) -> void:
	var p=g.fighters[0]
	g.has_pointer_aim=true
	g.keys.erase(&"brake")
	for n in int(seconds/DT):
		retarget-=DT
		detour-=DT
		var me:Vector2=p.planar_position()
		# Walked into a wall: step around it for a moment, as a player would.
		stuck_clock+=DT
		if stuck_clock>1.2:
			if me.distance_to(stuck_from)<v.giant_units()*.25 and detour<=0. and p.state=="run":
				var to:=Vector2(target.x,target.z)-me
				var side:=to.orthogonal().normalized()*(1. if randf()<.5 else -1.)
				target=Vector3(me.x+side.x*v.giant_units()*5.-to.normalized().x*v.giant_units(),0,me.y+side.y*v.giant_units()*5.-to.normalized().y*v.giant_units())
				detour=1.6
				retarget=1.6
			stuck_from=me
			stuck_clock=0.
		if detour<=0. and (retarget<=0. or Vector2(target.x,target.z).distance_to(me)<v.giant_units()*.3):
			target=pick_target()
			retarget=1.5
		g.aim_world=target
		# Stomp the ground when mobbed, as a player would.
		jab_clock-=DT
		var foes:=0
		var foe:=-1
		var foe_d:=INF
		var reach:float=v.giant_units()*1.4+1.
		for i in v.pos.size():
			if v.tier[i]==v.GONE or v.mood[i]!=v.FIGHT: continue
			var d:=Vector2(v.pos[i].x,v.pos[i].z).distance_to(me)
			if d<reach*3.: foes+=1
			if d<reach and d<foe_d:
				foe=i
				foe_d=d
		if foes>=3 and g.quake_ready(): g.try_quake()
		# While small, a player slips away from a mob instead of standing in it.
		if v.height_meters()<4. and foes>=2:
			var away:=Vector2.ZERO
			for i in v.pos.size():
				if v.tier[i]==v.GONE or v.mood[i]!=v.FIGHT: continue
				var off:=me-Vector2(v.pos[i].x,v.pos[i].z)
				if off.length()<reach*3.: away+=off.normalized()
			if away.length()>.1:
				away=away.normalized()*v.giant_units()*12.
				target=Vector3(me.x+away.x,0,me.y+away.y)
				g.aim_world=target
				retarget=2.5
		eat_clock-=DT
		if v.height_meters()<=v.AUTO_ABSORB_M and eat_clock<=0. and v._fruit_in_reach()>=0:
			g.taps[KEY_3]=true
			eat_clock=.8
		if v.height_meters()>3. and g.quake_ready() and v.world.buildings_near(p.global_position,v.giant_units()*1.5).size()>2:
			g.try_quake()
		g._physics_process(DT)
		g.village._process(DT)
		await physics_frame

# One continuous game from 1.8 m: prints the game time at each height milestone.
func full(minutes:float) -> void:
	g.start_village()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	v=g.village
	v.debug_hits=true
	var p=g.fighters[0]
	var marks:=[5.,12.,20.,35.,50.]
	var t:=0.
	var t0:=Time.get_ticks_msec()
	while t<minutes*60. and not marks.is_empty():
		await play(10.)
		t+=10.
		if OS.get_environment("BOT_DEBUG")=="1": print("hits=%s " % str(v.hit_log),"dbg pos=%s target=%s state=%s speed=%.1f food=%d" % [str(p.global_position),str(target),p.state,p.move_speed,v._fruit_in_reach()])
		if int(t)%60==0: print("BOT t=%dmin h=%.1fm mass=%.0f broken=%d trees=%d eaten=%d wall=%ds" % [int(t/60.),v.height_meters(),p.mass,v.world.broken_count,v.world.trees_taken,v.eaten,(Time.get_ticks_msec()-t0)/1000])
		while not marks.is_empty() and v.height_meters()>=float(marks[0]):
			print("BOT reached %.0f m at %.1f min" % [marks[0],t/60.])
			marks.pop_front()
	quit()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()>0 and args[0]=="full":
		g=load("res://arena.tscn").instantiate()
		root.add_child(g)
		current_scene=g
		await full(float(args[1]) if args.size()>1 else 80.)
		return
	var heights:Array=[1.8,4.,7.,10.,15.,25.,40.] if args.size()<1 else [float(args[0])]
	var seconds:=60. if args.size()<2 else float(args[1])
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	for h in heights:
		g.start_village()
		await physics_frame
		g.set_process(false)
		g.set_physics_process(false)
		g.clear_input()
		v=g.village
		set_height(h)
		v.debug_hits=true
		v.hit_log.clear()
		var p=g.fighters[0]
		var m0:float=p.mass
		var t0:=Time.get_ticks_msec()
		await play(seconds)
		var share:float=v.growth_share()
		print("BOT start=%.1fm end=%.1fm mass %.0f -> %.0f rate=%.1f/s (share %.2f, raw %.1f/s) wall=%.1fs broken=%d eaten=%d" % [h,v.height_meters(),m0,p.mass,(p.mass-m0)/seconds,share,(p.mass-m0)/seconds/maxf(.01,share),(Time.get_ticks_msec()-t0)/1000.,v.world.broken_count,v.eaten]," hits ",v.hit_log)
	quit()
