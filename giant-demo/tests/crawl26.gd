extends SceneTree
const Duel=preload("res://scripts/duel.gd")
const DT=1./60.
var failures:=0
var checks:=0
var game

func _initialize(): run.call_deferred()

func check(ok:bool,label:String):
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func route(dino:bool,front:bool):
	game.start_game(7 if dino else 1)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	var actor=game.fighters[0]
	var host=game.fighters[-1] if dino else game.fighters[1]
	var index:int=game.fighters.find(host)
	var link
	for pair in game.pairs:
		if pair.i==0 and pair.j==index: link=pair.node
	var id:="left_hip" if dino else "hips"
	actor.configure(8.,Vector2.UP)
	host.configure(750.,Vector2.UP)
	host.position=Vector3(3,0,2)
	game.field.rock.position=Vector3(-9.,.48,6.)
	for i in 15: game.models[index].sync(DT,host)
	var start:Dictionary=host.joint_sample(id)
	var top:Dictionary=host.joint_sample("back")
	check(not top.is_empty(),"has actual dorsal handhold")
	if dino:
		var contacts:Array=Duel.contact_pose(host)
		check(not contacts.any(func(j): return j.id=="back" or str(j.id).ends_with("heel")), "dorsal and heel handholds do not add combat volumes")
	var toward:Vector2=host.facing if front else -host.facing
	var base:Vector3=start.center+Vector3(toward.x,0.,toward.y)*(float(start.radius)+.4*actor.size_factor)
	actor.position=Vector3(base.x,0,base.z)
	actor.jump_height=maxf(.01,base.y-1.55*actor.size_factor)
	actor.facing=-toward
	game.models[0].sync(DT,actor)
	link._attach_to_joint(actor,host,start,true)
	check(link.can_climb_back()==(not front),"only reached rear waist starts route")
	if front: return
	host.stun_left=3.5
	host.stun_span=3.5
	var before:Vector3=link.ride_skin_point(link.ride_contact_joint())
	var biggest:=0.
	var steps:=0
	var paused:=false
	for i in 430:
		if i==9:
			var prior:float=link.back_progress
			var patch:Vector3=link.ride_skin_point(link.ride_contact_joint())
			for tick in 24: link._advance_ride(DT,{}, {})
			paused=is_equal_approx(link.back_progress,prior) and link.connection=="ride" and patch.is_equal_approx(link.ride_skin_point(link.ride_contact_joint()))
		link._advance_ride(DT,{"climb_back":true},{})
		if link.connection!="ride": break
		var next:Vector3=link.ride_skin_point(link.ride_contact_joint())
		biggest=maxf(biggest,before.distance_to(next))
		before=next
		steps+=1
		if link.ride_joint=="back": break
	check(paused,"R release arrests climb without changing handhold")
	check(steps>15 and steps<430 and link.ride_joint=="back" and link.partner==host,"resuming climbs to back on "+("dino" if dino else "giant"))
	check(biggest<.065*actor.size_factor,"no step discontinuity at upper contact; max "+str(biggest))
	for i in 24: link._advance_ride(DT,{"climb_back":true,"climb_joint":"nape","climb_aim":Vector3.UP*10.},{})
	check(link.ride_joint=="back","held rear approach stops on back")
	if not dino:
		for i in 110: link._advance_ride(DT,{"climb_joint":"nape","climb_aim":Vector3.UP*10.},{})
		check(link.ride_joint=="nape","existing deliberate crawl toward nape accessible after release")
	print("ROUTE26 dino=",dino," ticks=",steps," top=",top.center," max=",biggest)

func run():
	game=load("res://arena.tscn").instantiate()
	root.add_child(game)
	if not game.has_method("start_game"):
		print("FAIL arena could not load")
		quit(1)
		return
	await route(false,false)
	await route(false,true)
	await route(true,false)
	await moving_and_landing()
	game.queue_free()
	for i in 4: await physics_frame
	print("CRAWL26 ",checks," checks ",failures," failures")
	quit(1 if failures or checks!=19 else 0)

func moving_and_landing():
	game.start_game(1)
	await physics_frame
	game.set_physics_process(false)
	game.set_process(false)
	var actor=game.fighters[0]
	var host=game.fighters[1]
	var link=game.duel
	actor.configure(24.,Vector2.UP)
	host.configure(350.,Vector2.UP)
	host.position=Vector3(3.,0.,6.)
	game.field.rock.position=Vector3(-9.,.48,6.)
	for i in 15: game.models[1].sync(DT,host)
	var hip:Dictionary=host.joint_sample("hips")
	actor.position=Vector3(hip.center.x,0.,hip.center.z+float(hip.radius)+.4*actor.size_factor)
	actor.jump_height=maxf(.01,float(hip.center.y)-1.55*actor.size_factor)
	game.models[0].sync(DT,actor)
	link._attach_to_joint(actor,host,hip,true)
	var origin:Vector3=host.position
	var stopped:=-1.
	var paused:=true
	var running:={"move":true,"aim":Vector2.UP,"speed_limit":1.6}
	for i in 240:
		var hold:=i<18 or i>=38
		actor.advance(DT,{})
		host.advance(DT,running)
		game.models[0].sync(DT,actor)
		game.models[1].sync(DT,host)
		link.resolve(DT,actor,host,{"climb_back":hold},running)
		if actor.link_owner!=link: break
		if i==18: stopped=link.back_progress
		if i>18 and i<38: paused=paused and is_equal_approx(stopped,link.back_progress)
		if link.ride_joint=="back": break
	check(paused and stopped>0. and link.ride_joint=="back" and origin.distance_to(host.position)>1.,"gait, body motion and paused regrip coexist")
	if link.connection!="ride": return
	host.enter_action("jump")
	host.jump_height=2.1
	link._spine_landing(DT,false)
	host.jump_height=1.55
	check(not link._spine_landing(DT,false) and actor.link_owner==link,"takeoff and descent retain contact")
	host.fall(host.facing)
	check(link._spine_landing(DT,false) and actor.link_owner==null,"hard landing can throw the rider after climbing")
