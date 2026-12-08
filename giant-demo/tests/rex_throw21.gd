extends SceneTree

const DT := 1.0 / 60.0
var game
var actor
var target
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	failures += int(not condition)
	print("PASS " if condition else "FAIL ", label)

func tick(count := 1) -> void:
	for frame in count:
		game._process(DT)
		game._physics_process(DT)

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
	event.position = game.camera.unproject_position(location)
	event.global_position = event.position
	event.relative = event.position - game.aim_screen
	root.push_input(event, true)

func right(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	event.position = game.aim_screen
	event.global_position = event.position
	root.push_input(event, true)

func acquire(actor_mass: float, joint_id: String) -> bool:
	game.start_game(7)
	await physics_frame
	actor = game.fighters.front()
	target = game.fighters.back()
	actor.mass = actor_mass
	actor.refresh_size()
	target.lose_mass(5000.)
	target.facing = Vector2.RIGHT
	target.position = Vector3(8.8, 0., -2.)
	for i in range(1,game.fighters.size()-1):
		game.fighters[i].position = Vector3(-13., 0., -7. + i)
		game.models[i].sync(DT,game.fighters[i])
	game.field.rock.position = Vector3(-12., game.field.ROCK_RADIUS, -8.)
	game.models.back().sync(DT, target)
	var anchor: Vector3 = target.joint_sample(joint_id).center
	actor.position = Vector3(anchor.x-.68*actor.size_factor, 0., anchor.z)
	actor.facing = Vector2.RIGHT
	game.models.front().sync(DT, actor)
	game.focus_point = target.position.lerp(actor.position,.5) + Vector3.UP
	game.camera.size = 12.
	game.camera_pose()
	point(anchor)
	key(KEY_SPACE, true)
	tap(KEY_R)
	for frame in 72:
		tick()
		if actor.link_owner != null: break
	var link = actor.link_owner
	print("REX INPUT ", actor.mass, "/", target.mass, " scales=", [actor.size_factor,target.size_factor], " at ", [actor.planar_position(),target.planar_position()], " grip=", [link.connection, link.grip_joint, link.ride_joint] if link else actor.state)
	check(is_equal_approx(target.mass,231.) and target.start_mass==1050. and is_equal_approx(actor.mass,actor_mass), "real 1050 kg Rex at its 231 kg survival floor")
	check(link != null and link.partner==target, "R near " + joint_id + " acquires the Rex")
	return link != null and link.partner==target

func spin_case(joint_id: String) -> void:
	if not await acquire(650.,joint_id): return
	var link = actor.link_owner
	check(link.can_spin_monster(), "650 kg player can spin a wounded 231 kg Rex")
	var planted: Vector2 = actor.planar_position()
	var radial: Vector2 = target.planar_position() - actor.planar_position()
	var prev: Vector2 = target.planar_position()
	var delta := Vector2.ZERO
	var orbit := 0.
	var peak_speed := 0.
	var frames := 0
	var suitable := false
	var locked_aim: Vector2 = game.aim_screen
	right(true)
	for i in 395:
		tick()
		if actor.link_owner != link: break
		var now: Vector2 = target.planar_position()
		var next: Vector2 = now - actor.planar_position()
		orbit += radial.angle_to(next)
		delta = (now-prev)/DT
		peak_speed=maxf(peak_speed,delta.length())
		radial=next
		prev=now
		frames=i+1
		# Throw through the unmarked west patrol boundary toward the valley center.
		if i>=181 and delta.normalized().dot(Vector2.LEFT)>.985 and now.x<12. and now.y>-6.:
			suitable=true
			break
	print("REX WIND ", joint_id, " frames=", frames, " actual root angle=", orbit, " max ground speed=",peak_speed," thrower=",actor.planar_position()," rex=",target.planar_position()," v=",delta)
	check(actor.link_owner==link and link.spin_active and locked_aim==game.aim_screen and absf(orbit)>TAU and peak_speed>6., "stationary RMB winds the real Rex body around the holder")
	check(actor.planar_position().distance_to(planted)<.65*actor.size_factor, "patrol barrier does not drag the planted thrower")
	if actor.link_owner!=link or not link.spin_active: return
	check(suitable, "wind-up has a clear outward throw toward west")
	var held_at: Vector2=target.planar_position()
	var lift: float=target.launch_lift
	right(false)
	for i in 6:
		tick()
		if actor.link_owner==null: break
	var velocity: Vector2 = target.recoil
	print("REX RELEASE ", joint_id, " held=",held_at," lift=",lift," root=",target.planar_position()," velocity=",velocity," state=",target.state," launch peak=",target.launch_peak)
	check(target.state=="launched" and target.throw_source==actor and velocity.normalized().dot(delta.normalized())>.68, "letting go carries Rex along actual orbit direction")
	check(target.planar_position().distance_to(held_at)<.2, "opening hands does not shove Rex sideways before its first flight frame")
	var travel := 0.
	var apex := 0.
	var outside := false
	var air_ticks := 0
	for i in 150:
		tick()
		travel=target.planar_position().distance_to(held_at)
		apex=maxf(apex,target.launch_lift)
		outside=outside or target.position.x < game.hunt.TERRITORY.position.x-.3
		air_ticks=i+1
		if target.state!="launched": break
	print("REX LAND ",joint_id," launch speed=",velocity.length()," flight=",air_ticks*DT," planar range=",travel," apex=",apex," lift gain=",apex-lift," pos=",target.planar_position()," crossed west=",outside," state=",target.state)
	check(outside and travel>6. and apex>.50 and apex-lift>.15 and air_ticks>20, "real Rex arcs above release height and crosses patrol boundary more than six meters")
	check(target.state!="launched" and not target.eliminated() and target.mass==231. and target.visible and game.playing,"Rex lands alive at test floor")
	var previous: Vector2=target.planar_position()
	var largest_step:=0.
	var recovered:=false
	for i in 400:
		tick()
		var location:Vector2=target.planar_position()
		largest_step=maxf(largest_step,location.distance_to(previous))
		previous=location
		if target.state in ["run","idle","brace","brake"]:
			recovered=true
			if i>210: break
	print("REX RECOVERY largest single frame=",largest_step," standing=",recovered," pos=",target.planar_position())
	check(recovered and largest_step<1.1, "Rex stands without teleporting to the patrol boundary")

func small_flick() -> void:
	if not await acquire(1250., "tail_2"): return
	var link=actor.link_owner
	check(target.size_factor<actor.size_factor*.5 and link.one_hand() and not link.can_spin_monster(),"sub-half-height Rex held in one hand")
	var peak:=0.
	var motion:=Vector2.ZERO
	for i in 70:
		var desire:=Vector2.RIGHT.rotated(-1.22 if i<28 else 1.4)
		point(actor.position+Vector3(desire.x,0.,desire.y)*6.*actor.size_factor)
		var prev:Vector2=target.planar_position()
		tick()
		if actor.link_owner!=link: break
		motion=(target.planar_position()-prev)/DT
		peak=maxf(peak,motion.length())
		if i>33 and motion.length()>5.: break
	check(actor.link_owner==link and peak>5.,"wounded Rex follows a heavier giant's mouse flick")
	if actor.link_owner!=link: return
	right(true)
	for i in 6:
		tick()
		if actor.link_owner==null: break
	right(false)
	print("REX FLICK travel velocity=",motion," release=",target.recoil," state=",target.state," peak=",peak)
	check(target.state=="launched" and target.recoil.length()>3. and target.recoil.normalized().dot(motion.normalized())>.55,"small Rex flick has a directed launch on RMB press")

func run():
	game = load("res://arena.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	game.set_process(false)
	game.set_physics_process(false)
	if not game.has_method("start_game"):
		check(false,"project loaded")
		quit(1)
		return
	await spin_case("tail_2")
	await small_flick()
	print("REX THROW21 ", checks, " checks / ", failures, " failures")
	for sound in game.sounds+game.step_sounds: sound.stop()
	game.queue_free()
	var until:=Time.get_ticks_msec()+320
	while Time.get_ticks_msec()<until: await process_frame
	quit(failures)

