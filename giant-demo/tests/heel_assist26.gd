extends "res://tests/pointer_grip24.gd"

func ankle_pose(facing:Vector2) -> void:
	host.facing=facing
	rig.gait_valid=false
	for i in 10: rig.sync(DT, host)
	var rear:=Vector3(-facing.x,0,-facing.y)
	player.position=host.position+rear*4.
	player.facing=facing
	game.camera_pose()
	game.heel_hover_host=null

func picked(at:Vector3,grip:=true) -> String:
	return str(game.cursor_contact(game.camera.unproject_position(at),grip).get("joint",""))

func run():
	game=load("res://arena.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await setup(false,12.,325.)
	ankle_pose(Vector2(-14,-22).normalized())
	for side in ["left","right"]:
		var heel:Dictionary=host.joint_sample(side+"_heel")
		var toe:Dictionary=host.joint_sample(side+"_foot")
		var tendon:Dictionary=host.joint_sample(side+"_achilles")
		var tip:Vector3=toe.center.lerp(heel.center,.75)
		game.heel_hover_host=null
		expect(picked(tip)==side+"_heel","rear half of "+side+" boot selects heel")
		expect(picked(tip,false)!=side+"_heel","same attack pixel keeps raw anatomy on "+side)
		game.elapsed+=.25
		expect(picked(toe.center)!=side+"_heel","toes keep raw grip")
		expect(picked(tendon.center)==side+"_achilles","precise tendon stays available")
	var heel:Dictionary=host.joint_sample("left_heel")
	var fixed:Vector2=game.camera.unproject_position(heel.center)
	var h0:Vector3=host.position
	game.heel_hover_host=null
	expect(picked(heel.center)=="left_heel","stable original left heel")
	# Shift the foot across the fixed camera ray by just over its whole radius.
	var step:Vector3=game.camera.global_basis.x*float(heel.radius)*2.1
	rig.global_position+=step
	var raw_before:=str(game.cursor_contact(fixed).get("joint",""))
	var assisted:Dictionary=game.cursor_contact(fixed,true)
	game.elapsed+=.22
	var after:Dictionary=game.cursor_contact(fixed,true)
	print("SHIFT raw=",raw_before," immediate=",assisted.get("joint")," expired=",after.get("joint")," from=",h0," step=",step)
	expect(assisted.get("joint")=="left_heel" and after.get("joint")!="left_heel","held pixel remembers moving heel for at most 0.2s")
	rig.global_position-=step
	game.elapsed+=.22
	var back:Dictionary=host.joint_sample("back")
	expect(picked(back.center)=="back","rear chest selects actual back")
	player.position=host.position+Vector3(host.facing.x,0,host.facing.y)*4.
	expect(picked(back.center)==picked(back.center,false),"frontal approach receives unchanged torso target")
	var blocker:=Area3D.new()
	blocker.collision_layer=4
	var col:=CollisionShape3D.new()
	col.shape=SphereShape3D.new()
	col.shape.radius=.6
	blocker.add_child(col)
	game.add_child(blocker)
	blocker.position=heel.center-game.camera.project_ray_normal(fixed)*1.5
	await physics_frame
	ankle_pose(Vector2(-14,-22).normalized())
	expect(game.cursor_contact(fixed,true).is_empty(),"solid cursor occluder blocks assisted heel")
	await setup(true)
	var f:=Vector2(-14.,-22.).normalized()
	host.facing=f
	host.position=Vector3(9.,0.,-5.)
	player.position=host.position-Vector3(f.x,0.,f.y)*3.5
	for i in 15: rig.sync(DT,host)
	game.focus_point=host.position+Vector3.UP*1.1*host.size_factor
	game.camera.size=13.
	game.camera_pose()
	for side in ["left","right"]:
		var pad:Dictionary=host.joint_sample(side+"_heel")
		var toes:Dictionary=host.joint_sample(side+"_foot")
		var rear:Vector3=toes.center.lerp(pad.center,.75)
		game.elapsed+=.25
		print("REX PAD ",side," raw=",picked(rear,false)," assisted=",picked(rear)," candidate=",game._rear_grip_candidate(game.camera.unproject_position(rear),host,{}).get("id")," anchor=",pad.center)
		expect(picked(rear)==side+"_heel","T. rex rear "+side+" toes choose its own heel pad")
	game.queue_free()
	for i in 3: await physics_frame
	print("HEEL ASSIST 26 ",checks," checks / ",failures," failures")
	quit(failures)
