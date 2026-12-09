extends SceneTree
# City kicks: the swinging leg strikes the houses under its arc (several per
# kick), and what it breaks is thrown along the kick and smashes into the
# buildings it lands on.

const DT := 1./60.
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await process_frame
	g.start_city()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	g.city.clear()
	g.city.active=true
	g.city.next_wave=1e9
	g.keys[&"brake"]=true
	var w=g.arena
	var p=g.fighters[0]
	var sf:float=p.size_factor
	# Stand in a residential block facing more houses.
	var best:=-1
	var most:=0
	for i in range(0,w.building_count,97):
		var c:=Vector3(w.px[i],0,w.pz[i])
		var n:=0
		for j in w.buildings_near(c,1.6*sf):
			if w.kinds[j]==0: n+=1
		if n>most:
			most=n
			best=i
	p.global_position=Vector3(w.px[best],p.global_position.y,w.pz[best])
	for j in w.buildings_near(p.global_position,.9*sf): w.break_building(j,Vector3.ZERO,null,Vector2.RIGHT)
	p.facing=Vector2.RIGHT
	for k in 30:
		g._physics_process(DT)
		await physics_frame
	var before:int=w.broken_count
	var flew:=0
	var max_height:=0.
	p.enter_action("kick")
	for k in 50:
		g._physics_process(DT)
		flew=maxi(flew,w.thrown.size())
		for t in w.thrown: max_height=maxf(max_height,Vector3(t.pos).y)
		await physics_frame
	var kicked:int=w.broken_count-before
	for k in 180:
		g._physics_process(DT)
		await physics_frame
	print("KICK houses near %d broke %d flying %d peak %.2f later %d" % [most,kicked,flew,max_height,w.broken_count-before])
	check(kicked>=2,"one kick breaks several houses under the leg's arc (%d)" % kicked)
	check(flew>=2,"the kicked houses are thrown, not just flattened (%d)" % flew)
	check(max_height>.2*sf,"they fly up along the kick (%.2f)" % max_height)
	check(w.broken_count-before>kicked,"thrown houses smash the buildings they hit (%d more)" % (w.broken_count-before-kicked))
	check(w.thrown.is_empty(),"every thrown house lands and breaks up")
	print("KICK36 %d checks / %d failures" % [checks,failures])
	quit(failures)
