extends SceneTree
# 도시 데모 성능 측정 (회귀 테스트 아님). 사용법:
#   godot --headless --path giant-demo -s res://tests/city_bench.gd
# 물리 엔진 비교는 giant-demo/override.cfg 에 [physics] 3d/physics_engine 를 적어 두고 다시 실행.

const DT := 1./60.
const CityWorld := preload("res://scripts/city_world.gd")
var g

func _initialize(): run.call_deferred()

func stats(samples:Array) -> String:
	samples.sort()
	var total:=0.
	for v in samples: total+=v
	var n:=samples.size()
	return "avg %.2f ms  p95 %.2f ms  max %.2f ms" % [total/n,samples[int(n*.95)],samples[n-1]]

func run() -> void:
	print("ENGINE physics/3d/physics_engine=%s" % ProjectSettings.get_setting("physics/3d/physics_engine"))
	# 1. City size: buildings generated and time to build.
	for half in [40.,70.,100.,130.]:
		var w:=CityWorld.new()
		w.configure(half)
		root.add_child(w)
		var chunk_instances:=0
		for mm in w.chunks: chunk_instances+=mm.instance_count
		print("CITY half=%.0f (%.1f km wide) buildings=%d instances=%d chunks=%d build=%d ms" % [half,half*2.*w.METERS_PER_UNIT/1000.,w.building_count,chunk_instances,w.chunks.size(),w.generation_msec])
		w.queue_free()
		await process_frame

	# 2. Full demo simulation with all waves, the giant charging and punching.
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.start_city()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.has_pointer_aim=true
	var p=g.fighters[0]
	var frame:Array=[]
	var city_only:Array=[]
	var peak:={"units":0,"shots":0,"live":0,"debris":0}
	for i in int(150./DT):
		var t:=i*DT
		g.aim_world=p.global_position+Vector3(cos(t*.35),0,sin(t*.35))*6.
		g.keys.erase(&"brake")
		if i%45==0: g.taps[&"jab"]=Vector2.ZERO
		if i%300==150: g.city.thrash()
		if i%420==200: g.try_quake()
		var start:=Time.get_ticks_usec()
		g._physics_process(DT)
		frame.append((Time.get_ticks_usec()-start)/1000.)
		var c0:=Time.get_ticks_usec()
		g.city.fx.step(0.)
		city_only.append((Time.get_ticks_usec()-c0)/1000.)
		peak.units=maxi(peak.units,g.city.units.size())
		peak.shots=maxi(peak.shots,g.city.shots.size())
		peak.live=maxi(peak.live,g.arena.live.size())
		peak.debris=maxi(peak.debris,g.arena.debris.size())
		if p.eliminated(): break
	print("DEMO 150 s script+game step: %s" % stats(frame))
	print("DEMO fx particle upload: %s" % stats(city_only))
	print("DEMO peak units=%d shots=%d live colliders=%d rigid debris=%d   broken=%d mass=%.0f kills=%s" % [peak.units,peak.shots,peak.live,peak.debris,g.arena.broken_count,p.mass,g.city.kills])

	# 3. Rigid debris stress: real physics frames while towers come down at once.
	g.set_physics_process(false)
	for limit in [150,400,800]:
		g.arena.debris_limit=limit
		var towers:=0
		for i in g.arena.building_count:
			if g.arena.kinds[i]==2 and g.arena.states[i]==g.arena.INTACT:
				g.arena.break_building(i,Vector3.ZERO,null,Vector2.RIGHT)
				towers+=1
				if g.arena.debris.size()>=limit: break
		var samples:Array=[]
		for n in 120:
			var start:=Time.get_ticks_usec()
			await physics_frame
			samples.append((Time.get_ticks_usec()-start)/1000.)
			g.arena.step_structures(DT)
		print("DEBRIS limit=%d bodies=%d awake=%d (towers %d): frame %s" % [limit,g.arena.debris.size(),g.arena.active_debris(),towers,stats(samples)])
	quit()
