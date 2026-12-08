extends SceneTree

const DT:=1./60.
var arena
var hero
var host
var model
var failures:=0
var checks:=0

func _initialize(): run.call_deferred()

func key(code:Key, down:bool):
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	root.push_input(event,true)

func cursor(point:Vector3):
	var event:=InputEventMouseMotion.new()
	event.position=arena.camera.unproject_position(point)
	event.global_position=event.position
	event.relative=event.position-arena.aim_screen
	root.push_input(event,true)

func step(count:=1):
	for frame in count:
		arena._process(DT)
		arena._physics_process(DT)

func check(ok:bool,label:String):
	checks+=1
	failures+=int(not ok)
	print("PASS " if ok else "FAIL ",label)

func arrange(dino:bool,player_mass:float,host_mass:float):
	seed(101026)
	if dino: arena.start_rex_practice()
	else: arena.start_game(1)
	await physics_frame
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.clear_input()
	hero=arena.fighters[0]
	var slot:int=arena.fighters.size()-1 if dino else 1
	host=arena.fighters[slot]
	model=arena.models[slot]
	var forward:=Vector2(-14.,-22.).normalized()
	hero.configure(player_mass,forward)
	host.configure(host_mass,forward)
	host.position=Vector3(9.,0.,-5.) if dino else Vector3(0.,0.,1.)
	host.drive=Vector2.ZERO
	host.move_speed=0.
	if dino:
		# Keep the park's other dinosaurs out of this isolated climb attempt.
		for i in range(1,slot):
			arena.fighters[i].enter_action("out")
			arena.fighters[i].hide()
		host.stun_left=30.
		host.stun_span=30.
	hero.position=host.position-Vector3(forward.x,0.,forward.y)*5.
	arena.field.rock.position=Vector3(-9.,.48,6.)
	for i in 15:
		model.sync(DT,host)
		arena.models[0].sync(DT,hero)
	align_camera()

func align_camera():
	arena.camera.size=12.5
	arena.focus_point=host.position.lerp(hero.position,.2)+Vector3.UP*host.size_factor
	arena.camera_pose()

func hold_name() -> String:
	return hero.link_owner.ride_joint if is_instance_valid(hero.link_owner) and hero.link_owner.connection=="ride" and hero.link_owner.partner==host else ""

func heel(side:String):
	await arrange(false,12.,325.)
	var id:=side+"_heel"
	var contact:Dictionary=host.joint_sample(id)
	var foot:Dictionary=host.joint_sample(side+"_foot")
	var heading:Vector2=host.facing
	var forward:=Vector3(heading.x,0.,heading.y)
	hero.position=Vector3(contact.center.x,0.,contact.center.z)-forward*2.5
	arena.models[0].sync(DT,hero)
	align_camera()
	# One ordinary pointer event aimed at the rear half of the boot, not
	# a search over pixels or a direct call to the game's grip selector.
	var point:Vector3=foot.center.lerp(contact.center,.75)
	cursor(point)
	key(KEY_R,true)
	step()
	key(KEY_R,false)
	cursor(hero.position+Vector3(5,0,4))
	var frames:=0
	var original:Vector3=host.position
	for i in 200:
		if i<45: host.position+=forward*.35*DT
		step()
		frames+=1
		if hero.link_owner!=null: break
	print("HEEL ",side," held=",hold_name()," frames=",frames," hostMoved=",host.position.distance_to(original))
	check(hold_name()==id and host.position.distance_to(original)>.035,"moving boot "+side+" selects and grabs the corresponding heel")

func rear_jump(dino:bool,gap:float,player_mass:float,host_mass:float,pace:float,offset:float,pause_at_waist:=true,press_grab:=true) -> Dictionary:
	await arrange(dino,player_mass,host_mass)
	var back:Dictionary=host.joint_sample("back")
	if back.is_empty(): return {"missing":"back"}
	var hips:Dictionary=host.joint_sample("hips")
	var f:Vector2=host.facing
	var forward:=Vector3(f.x,0.,f.y)
	var side:=Vector3(-f.y,0.,f.x)
	hero.position=Vector3(hips.center.x,0.,hips.center.z)-forward*gap+side*offset*host.size_factor
	hero.facing=hero.planar_position().direction_to(Vector2(hips.center.x,hips.center.z))
	hero.move_speed=pace
	hero.drive=hero.facing*pace
	hero.enter_action("run")
	arena.models[0].gait_valid=false
	arena.models[0].sync(DT,hero)
	align_camera()
	cursor(back.center+Vector3.UP*back.radius*.94 if dino else back.center-forward*back.radius*.55)
	var picked:Dictionary=arena.grab_selection(arena.aim_screen)
	var out:={"selected":picked.get("joint",""),"air":false,"first":"","at":0,"route":[],"paused":false,"maxstep":0.,"moved":0.,"resumed":false,"end":"","frames":0,"minHipGap":999.,"bodyTravel":0.,"maxBodyStep":0.}
	if press_grab: key(KEY_R,true)
	step(3)
	out.pre=hold_name() if hero.link_owner else hero.state
	key(KEY_E,true)
	step()
	key(KEY_E,false)
	var first_frame:=-1
	var release_frame:=-1
	var resume_frame:=-1
	var start_at:=Vector3.ZERO
	var pause_at:=Vector3.ZERO
	var previous:=Vector3.ZERO
	var paused_drift:=0.
	var release_progress:=-1.
	var pause_progress_drift:=0.
	var initial_body:=Vector3.ZERO
	var previous_body:=Vector3.ZERO
	for i in 360:
		out.air=out.air or hero.state=="jump"
		if hero.state=="jump":
			for name in ["left_hand","right_hand"]:
				var palm:Dictionary=hero.joint_sample(name)
				var pelvis:Dictionary=host.joint_sample("hips")
				var gap_to_hip:float=Vector3(palm.center).distance_to(pelvis.center)-float(palm.radius)-float(pelvis.radius)
				if gap_to_hip<out.minHipGap:
					out.minHipGap=gap_to_hip
					out.handHeight=palm.center.y
					out.pelvisHeight=pelvis.center.y
		var id:=hold_name()
		if first_frame<0 and not id.is_empty():
			out.first=id
			out.at=i
			first_frame=i
		if first_frame>=0:
			if id.is_empty(): break
			if out.route.is_empty() or out.route.back()!=id: out.route.append(id)
			var anchor:Dictionary=hero.link_owner.ride_contact_joint()
			var loc:Vector3=anchor.center-host.position
			var body:Vector3=hero.position+Vector3.UP*hero.mount_lift-host.position
			if i==first_frame:
				previous=loc
				start_at=loc
				initial_body=body
				previous_body=body
			out.maxBodyStep=maxf(out.maxBodyStep,body.distance_to(previous_body))
			out.bodyTravel=maxf(out.bodyTravel,body.distance_to(initial_body))
			previous_body=body
			out.maxstep=maxf(out.maxstep,loc.distance_to(previous))
			previous=loc
			if pause_at_waist and i-first_frame==12 and id!="back":
				key(KEY_R,false)
				release_frame=i
				pause_at=loc
				if "back_progress" in hero.link_owner: release_progress=hero.link_owner.back_progress
			if release_frame>=0 and i-release_frame>=4 and resume_frame<0:
				paused_drift=maxf(paused_drift,pause_at.distance_to(loc))
				if release_progress>=0.: pause_progress_drift=maxf(pause_progress_drift,absf(hero.link_owner.back_progress-release_progress))
			if release_frame>=0 and i-release_frame==28:
				out.paused=id!="back" and (pause_progress_drift<.0001 and release_progress>.0 if release_progress>=0. else paused_drift<.15*hero.size_factor)
				var current_back:Dictionary=host.joint_sample("back")
				cursor(current_back.center+Vector3.UP*current_back.radius*.94 if dino else current_back.center-forward*current_back.radius*.55)
				key(KEY_R,true)
				resume_frame=i
			if id=="back":
				out.resumed=resume_frame>=0 and i>resume_frame+2
				out.moved=loc.distance_to(start_at)
				out.frames=i-first_frame
				break
		elif i>85: break
		step()
	out.end=hold_name()
	out.pre_pause_drift=paused_drift
	key(KEY_R,false)
	return out

func climb_suite(dino:bool):
	var caption:="T. rex" if dino else "arena giant"
	var c:=[1.5,70.,300.,6.4,1.2] if dino else [3.0,24.,310.,5.5,.25]
	var result:Dictionary=await rear_jump(dino,c[0],c[1],c[2],c[3],c[4])
	print("CLIMB ",caption," ",c," ",result)
	var actual_lower:String=result.get("first","")
	var waist:bool=actual_lower in ["hips","left_hip","right_hip","abdomen","left_thigh","right_thigh","left_ribs","right_ribs","ribs"]
	check(result.get("selected","")=="back" and result.get("air",false),caption+" real R→E in separate frames starts aimed jump")
	check(waist,caption+" first attachment is a physical rear lower handhold")
	check(result.get("paused",false),caption+" R release holds same surface through 28 ticks")
	check(result.get("resumed",false) and result.get("end","")=="back" and result.get("frames",0)>40 and result.get("moved",0.)>.15,caption+" holding R again continues climbing to back")
	check(result.get("maxstep",INF)<.15*hero.size_factor and result.get("end","")=="back",caption+" continuous hand contact includes moment R is pressed again")
	check(result.get("bodyTravel",0.)>.2 and result.get("maxBodyStep",INF)<.35*hero.size_factor,caption+" rider changes physical height/position through continuous steps")
	if result.get("resumed",false):
		var held:Dictionary=await rear_jump(dino,c[0],c[1],c[2],c[3],c[4],false)
		print("ONE R ",caption," ",held)
		check(held.first==actual_lower and held.end=="back" and held.frames<result.frames-20,caption+" one R held continuously from ground through jump reaches back")
		var plain:Dictionary=await rear_jump(dino,c[0],c[1],c[2],c[3],c[4],false,false)
		check(plain.air and plain.first.is_empty(),caption+" the same jump without R stays a normal jump")

func run():
	arena=load("res://arena.tscn").instantiate()
	root.add_child(arena)
	current_scene=arena
	await physics_frame
	if not arena.has_method("start_game"):
		quit(20)
		return
	await heel("left")
	await heel("right")
	await climb_suite(false)
	await climb_suite(true)
	arena.queue_free()
	for i in 12: await physics_frame
	print("GRIP INPUT 26 ",checks," checks, ",failures," failures")
	quit(failures)
