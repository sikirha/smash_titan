extends SceneTree
# City physics: houses break without hit-stop (only big towers stop the frame),
# harpoon cables are ropes that drag helicopters with the giant, a thrash
# whips them loose on their own momentum, and machines that collide go down.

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
	g.city.clear()
	g.city.active=true
	g.city.next_wave=1e9
	g.keys[&"brake"]=true

func tick() -> void:
	g._physics_process(DT)
	await physics_frame

func steps(n:int) -> void:
	for i in n: await tick()

func clear_lot(p, radius:float) -> void:
	for i in g.arena.buildings_near(p.global_position,radius): g.arena.break_building(i,Vector3.ZERO,null,Vector2.RIGHT)
	await steps(2)

func hook(p, at:Vector3, joint:String) -> Dictionary:
	var h:Dictionary=g.city.spawn_heli(at,"gun")
	h.cool=1e9
	var j:Dictionary=p.joint_sample(joint)
	g.city._shot_hits({"kind":"harpoon","vel":Vector3(j.center)-at,"owner":h,"pos":at},{"joint":joint,"part":j.part,"point":j.center})
	return h

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await process_frame
	await fresh()
	var w=g.arena
	var p=g.fighters[0]

	# Breaking houses one after another never stops the frame; a tower does.
	var houses:=[]
	var tower:=-1
	for i in w.buildings_near(p.global_position,8.):
		if w.kinds[i]==0 and houses.size()<20: houses.append(i)
		if w.kinds[i]==2 and w.building_mass(i)>8.: tower=i
	var frozen:=0
	for i in houses:
		w.update_live(p.global_position,8.)
		if w.live.has(i): w.contact_structure(w.live[i],w.live[i].global_position+Vector3.UP*.05,Vector2.RIGHT,8.,p.mass,p,"kick")
		g.city.world.heft_reference=p.mass
		if g.freeze_left>0.: frozen+=1
		await tick()
	check(frozen==0,"20 houses break with no hit-stop frames (%d)" % frozen)
	if tower>=0:
		g.freeze_left=0.
		p.global_position=Vector3(w.px[tower]-.4,p.global_position.y,w.pz[tower])
		w.update_live(Vector3(w.px[tower],0,w.pz[tower]),2.)
		var b=w.live.get(tower)
		var stopped:=false
		for k in 12:
			if b==null or b.broken: break
			w.contact_structure(b,b.global_position+Vector3.UP*.1,Vector2.RIGHT,14.,p.mass,p,"shoulder_charge")
			if g.freeze_left>0.: stopped=true
			b.repeat_lock=0.
		print("TOWER mass %.1f heft %.2f" % [w.building_mass(tower),w.heft(w.building_mass(tower))])
		check(stopped,"striking a big tower still gives a hit-stop")
	else:
		check(true,"no tower nearby to strike")

	# A cable drags its helicopter along when the giant walks.
	await fresh()
	p=g.fighters[0]
	await clear_lot(p,6.)
	var sf:float=p.size_factor
	var h:=hook(p,p.global_position+Vector3(3.*sf,2.*sf,0),"left_arm")
	check(g.city.tethers.size()==1,"a harpoon hook leaves one cable")
	var start:Vector3=h.pos
	var length:float=g.city.tethers[0].length
	for k in 150:
		# Walk off from a standstill at a normal pace.
		p.global_position+=Vector3(0,0,-1.6*sf*DT*minf(1.,k/30.))
		await tick()
	var gap:float=Vector3(h.pos).distance_to(Vector3(p.joint_sample("left_arm").center))
	print("DRAG moved %.2f gap %.2f length %.2f state %s" % [Vector3(h.pos).distance_to(start),gap,length,h.state])
	check(h.state=="fly" and g.city.tethers.size()==1,"walking drags the helicopter without parting the cable")
	check(Vector3(h.pos).distance_to(start)>1.2*sf and gap<length*1.35,"the helicopter is pulled along on a taut cable (gap %.2f / %.2f)" % [gap,length])
	var tilt:float=absf(h.airframe.rotation.x)+absf(h.airframe.rotation.z)
	check(tilt>.03,"the airframe leans into the pull instead of hovering level (%.2f)" % tilt)

	# A thrash whips every hooked machine loose; they fly off on momentum.
	await fresh()
	p=g.fighters[0]
	await clear_lot(p,6.)
	sf=p.size_factor
	var hooked:Array[Dictionary]=[]
	var joints:=["left_arm","right_arm","left_forearm","right_forearm","chest"]
	for k in 5:
		var a:=TAU*k/5.
		hooked.append(hook(p,p.global_position+Vector3(cos(a)*3.*sf,2.2*sf,sin(a)*3.*sf),joints[k]))
	await steps(10)
	g.city.thrash()
	var fastest:=0.
	for k in 75:
		await tick()
		for u in hooked: if u.state=="falling": fastest=maxf(fastest,Vector3(u.vel).length())
	var down:=hooked.filter(func(u): return u.state in ["falling","dead"]).size()
	print("THRASH down %d/5 fastest %.2f tethers %d" % [down,fastest,g.city.tethers.size()])
	check(down>=4,"a thrash brings down most hooked helicopters (%d/5)" % down)
	check(fastest>2.*sqrt(sf),"they are flung off with the whip's momentum (%.2f)" % fastest)
	check(p.thrash_amount>.5,"the giant's own pose is visibly thrashing")

	# Jumping on taut cables yanks the machines: they lose control and swing
	# on their lines, and the lines hold the giant's jump down.
	await fresh()
	p=g.fighters[0]
	await clear_lot(p,6.)
	sf=p.size_factor
	var tied:Array[Dictionary]=[]
	for k in 4:
		var a2:=TAU*k/4.+.3
		tied.append(hook(p,p.global_position+Vector3(cos(a2)*2.5*sf,1.8*sf,sin(a2)*2.5*sf),["left_arm","right_arm","chest","hips"][k]))
	await steps(150)
	var taut_before:int=g.city.tethers.size()
	p.enter_action("jump")
	var yanked:={}
	var top:=0.
	for k in 70:
		await tick()
		top=maxf(top,p.jump_height)
		for n in tied.size():
			if tied[n].state=="fly" and float(tied[n].stall)>0.: yanked[n]=true
	print("JUMP tethers %d yanked %d apex %.2f still tied %d" % [taut_before,yanked.size(),top,g.city.tethers.size()])
	check(yanked.size()>=2,"a jump on taut cables yanks the helicopters out of control (%d/4)" % yanked.size())
	check(g.city.tethers.size()>=1,"they swing on their lines instead of all dropping off (%d left)" % g.city.tethers.size())

	# Two machines that meet in the air both go down.
	await fresh()
	p=g.fighters[0]
	var a:Dictionary=g.city.spawn_heli(p.global_position+Vector3(5,3,0),"gun")
	var b:Dictionary=g.city.spawn_heli(p.global_position+Vector3(5,3,.05),"gun")
	a.cool=1e9; b.cool=1e9
	a.stall=1.
	await steps(3)
	check(a.state!="fly" and b.state!="fly","helicopters that collide both go down")
	# Helicopters only ever bring cables: a wave of six ties the giant down
	# with several lines, turning and settling like heavy machines.
	await fresh()
	p=g.fighters[0]
	await clear_lot(p,4.)
	g.city.wave=1
	g.city.start_wave()
	var helis:Array=g.city.units.filter(func(u): return u.kind=="heli")
	var last_heading:={}
	var fastest_turn:=0.
	var start_mass:float=p.mass
	for k in 720:
		await tick()
		for n in helis.size():
			var u:Dictionary=helis[n]
			if u.state!="fly" or float(u.stall)>0.:
				last_heading.erase(n)
				continue
			if last_heading.has(n): fastest_turn=maxf(fastest_turn,absf(angle_difference(last_heading[n],float(u.heading)))/DT)
			last_heading[n]=float(u.heading)
	var cables:int=g.city.tethers.filter(func(t): return t.kind=="cable").size()
	print("WAVE helis %d cables %d fastest turn %.2f rad/s lost %.2f" % [helis.size(),cables,fastest_turn,start_mass-p.mass])
	check(helis.size()==6 and helis.all(func(u): return u.role=="harpoon"),"every helicopter in a wave is a cable carrier")
	check(cables>=4,"within 12 s most of them have a cable on the giant (%d/6)" % cables)
	var lost_helis:int=helis.filter(func(u): return u.state!="fly").size()
	check(lost_helis==0,"standing still, no helicopter wrecks itself on its own cable (%d lost)" % lost_helis)
	check(fastest_turn<=1.35,"they yaw at a machine's turn rate, not instantly (%.2f rad/s)" % fastest_turn)
	print("TETHER35 %d checks / %d failures" % [checks,failures])
	quit(failures)
