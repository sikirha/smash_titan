extends SceneTree

const DT:=1./60.
var g
var hero
var dino
var rig
var case_name:=""
var pos_before:=[Vector3.ZERO,Vector3.ZERO]
var was_planted:=[false,false]
var consecutive_steps:=0
var sliding_steps:=0
var worst_shift:=0.
var worst_swing_start:=0.
var worst_landing:=0.
var bites:=0
var bite_hits:=0
var bite_was:=false
var mass_before:=0.
var bite_gap:=INF
var misses:=[]
var first_grip:=""
var longest_grip:=0
var current_grip:=0
var physics_samples:Array[float]=[]
var killed:=false
var min_tail:=INF
var max_tail:=-INF
var min_muzzle:=INF
var failures:=0

func check(condition:bool,message:String) -> void:
	print("PASS " if condition else "FAIL ",message)
	if not condition: failures+=1

func _initialize(): run.call_deferred()
func key(code:Key, down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	root.push_input(e,true)

func point(p:Vector3):
	var e:=InputEventMouseMotion.new()
	e.position=g.camera.unproject_position(p)
	e.global_position=e.position
	root.push_input(e,true)

func click(button:MouseButton):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=g.aim_screen
		e.button_index=button
		e.pressed=down
		root.push_input(e,true)

func tap(code:Key):
	key(code,true)
	key(code,false)

func sample():
	if rig.gait_valid and dino.state in ["run","idle","brace","brake"] and dino.move_speed>.25 and dino.link_owner==null:
		for i in 2:
			var here:Vector3=rig.ankles[i].global_position
			var delta:float=here.distance_to(pos_before[i])/dino.size_factor
			if was_planted[i] and rig.planted[i]:
				consecutive_steps+=1
				worst_shift=maxf(worst_shift,delta)
				if delta>.07: sliding_steps+=1
			elif was_planted[i] and not rig.planted[i]:
				worst_swing_start=maxf(worst_swing_start,delta)
			elif not was_planted[i] and rig.planted[i] and pos_before[i]!=Vector3.ZERO:
				worst_landing=maxf(worst_landing,delta)
			was_planted[i]=rig.planted[i]
			pos_before[i]=here
	else:
		was_planted=[false,false]
		pos_before=[Vector3.ZERO,Vector3.ZERO]
	var busy:bool=dino.state=="punch"
	var tip:Dictionary=dino.joint_sample("tail_tip")
	min_tail=minf(min_tail,tip.center.y-float(tip.radius))
	max_tail=maxf(max_tail,tip.center.y-float(tip.radius))
	if busy: min_muzzle=minf(min_muzzle,dino.joint_sample("muzzle").center.y)
	if busy and not bite_was:
		bites+=1
		mass_before=hero.mass
		bite_gap=INF
	if busy:
		var jaw:Dictionary=dino.joint_sample("jaw")
		var head:Dictionary=hero.joint_sample("head")
		if not head.is_empty() and not jaw.is_empty(): bite_gap=minf(bite_gap,Vector3(head.center).distance_to(jaw.center)-float(jaw.radius)-float(head.radius))
	if not busy and bite_was:
		if hero.mass<mass_before-.00001: bite_hits+=1
		else: misses.append(snappedf(bite_gap,.01))
	bite_was=busy
	if hero.link_owner!=null and hero.link_owner.partner==dino:
		if first_grip.is_empty(): first_grip=hero.link_owner.ride_joint if hero.link_owner.connection=="ride" else hero.link_owner.grip_joint
		current_grip+=1
		longest_grip=maxi(longest_grip,current_grip)
	else: current_grip=0

func run():
	g=load("res://arena.tscn").instantiate()
	# These checks drive bodies with the old auto-run steering at full speed.
	g.click_controls_allowed=false
	g.tutorial_pace_allowed=false
	root.add_child(g)
	current_scene=g
	for scenario in ["forage_and_chase","bite","rex_tail","rex_bite","rex_tow"]:
		seed(65025)
		case_name=scenario
		if scenario=="rex_tail": g.start_rex_practice()
		else: g.start_game(7)
		await physics_frame
		g.set_process(false)
		g.set_physics_process(false)
		g.clear_input()
		hero=g.fighters[0]
		var idx:=1 if scenario=="forage_and_chase" else (5 if scenario=="bite" else 6)
		dino=g.fighters[idx]
		rig=g.models[idx]
		pos_before=[Vector3.ZERO,Vector3.ZERO]
		was_planted=[false,false]
		consecutive_steps=0
		sliding_steps=0
		worst_shift=0
		worst_swing_start=0
		worst_landing=0
		bites=0
		bite_hits=0
		bite_was=false
		misses=[]
		first_grip=""
		longest_grip=0
		current_grip=0
		min_tail=INF
		max_tail=-INF
		min_muzzle=INF
		physics_samples.clear()
		if scenario=="bite":
			dino.position=Vector3(2.3,0,4.5)
			dino.facing=Vector2.RIGHT
			hero.configure(35.,Vector2.LEFT)
			hero.position=dino.position+Vector3.RIGHT*2.35*dino.size_factor
			g.models[0].sync(DT,hero)
			rig.sync(DT,dino)
			point(dino.position)
			key(KEY_SPACE,true)
		if scenario=="rex_bite":
			dino.position=Vector3(6.8,0,-3.8)
			dino.facing=Vector2.RIGHT
			hero.configure(75.,Vector2.LEFT)
			hero.position=dino.position+Vector3.RIGHT*2.22*dino.size_factor
			g.models[0].sync(DT,hero)
			rig.gait_valid=false
			for i in 4: rig.sync(DT,dino)
			point(dino.position)
			key(KEY_SPACE,true)
		if scenario=="rex_tow":
			dino.position=Vector3(10.3,0,-2.7)
			dino.facing=Vector2.UP
			rig.gait_valid=false
			for i in 4: rig.sync(DT,dino)
		if scenario in ["rex_tail","rex_tow"]:
			var tail:Dictionary=dino.joint_sample("tail_tip")
			hero.position=Vector3(tail.center.x,0,tail.center.z)+Vector3(-.35,0,.12)
			hero.facing=Vector2(hero.position.x,hero.position.z).direction_to(Vector2(tail.center.x,tail.center.z))
			g.models[0].sync(DT,hero)
			point(tail.center)
			check(g.grab_selection(g.aim_screen).get("joint","")=="tail_tip","camera selects the rex tail tip")
			tap(KEY_R)
		var m0:float=hero.mass
		var pos0:Vector3=dino.position
		var travelled:=0.
		for i in 360:
			if not g.playing: break
			if scenario=="forage_and_chase":
				if i<55: point(g.arena.structures[0].position)
				elif i<165: point(dino.position+Vector3.UP*dino.size_factor*.9)
				elif i<230: point(g.arena.structures[1].position)
				else: point(dino.position+Vector3.UP*dino.size_factor*1.2)
				if i in [74,152,244]: click(MOUSE_BUTTON_LEFT)
				if i==250: tap(KEY_E)
			if scenario=="rex_tail":
				if i==35 and hero.link_owner==null:
					point(dino.joint_sample("left_ankle").center)
					tap(KEY_R)
				if i==75: key(KEY_Q,true)
				if i==100: point(hero.position+Vector3(0,1,-4))
				if i in [140,175,218]: click(MOUSE_BUTTON_LEFT)
			g._process(DT)
			var stamp:=Time.get_ticks_usec()
			g._physics_process(DT)
			if i>30: physics_samples.append((Time.get_ticks_usec()-stamp)*.001)
			sample()
			var pos1:Vector3=dino.position
			travelled+=pos1.distance_to(pos0)
			pos0=pos1
		physics_samples.sort()
		print("HEIGHT ",scenario," tail clearance ",min_tail,"/",max_tail," lowest muzzle ",min_muzzle)
		print("DINO25 ",scenario," mass ",m0,"->",hero.mass," travelled ",snappedf(travelled,.01)," contact_steps ",consecutive_steps," slip_frames ",sliding_steps," worst_support ",snappedf(worst_shift,.001)," release ",snappedf(worst_swing_start,.001)," landing ",snappedf(worst_landing,.001)," bites ",bites," landed ",bite_hits," misses ",misses," first_grip ",first_grip," longest ",longest_grip," cpu_ms_median ",physics_samples[physics_samples.size()/2])
		match scenario:
			"forage_and_chase":
				check(consecutive_steps>80 and sliding_steps==0 and worst_swing_start<.16,"raptor stance stays fixed, lift continues from its last footprint")
				check(hero.mass>m0,"normal pointer, click and E run grows through actual forage")
			"bite": check(bite_hits>=2 and hero.mass<m0,"medium predator lands actual bites")
			"rex_bite": check(bite_hits>0 and hero.mass<m0 and min_muzzle>.8,"alert Rex lowers its muzzle into real prey without biting through the floor")
			"rex_tail": check(first_grip=="tail_tip" and worst_swing_start<.15,"starter-size R physically catches the moving rex tail")
			"rex_tow": check(first_grip=="tail_tip" and longest_grip>90 and min_tail>=-.06,"unobstructed tail grip follows the patrol")
	g.queue_free()
	await process_frame
	print("DINO PLAY25 failures ",failures)
	quit(failures)
