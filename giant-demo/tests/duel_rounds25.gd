extends SceneTree
const DT:=1./60.
var game
var report:Dictionary={}
var current_tick:=0
var failures:=0

func verify(ok:bool,what:String):
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",what)

func _initialize(): run.call_deferred()

func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)

func point(at:Vector3):
	var e:=InputEventMouseMotion.new()
	e.position=game.camera.unproject_position(at)
	e.global_position=e.position
	root.push_input(e,true)

func mouse(button:MouseButton,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.position=game.aim_screen
	e.global_position=e.position
	e.pressed=down
	root.push_input(e,true)

func on_impact(at,_dir,_strength,part,i,j):
	if part=="ground": report.falls.append([current_tick,i,j,at.snapped(Vector3.ONE*.01)])

func on_technique(kind,actor,target):
	report.tech.append([current_tick,kind,game.fighters.find(actor),game.fighters.find(target)])

func begin():
	await physics_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.clear_input()
	game.rng.seed=752
	report={"falls":[],"tech":[],"cost":[],"frozen":0}
	for pair in game.pairs:
		pair.node.impact.connect(on_impact.bind(pair.i,pair.j))
		pair.node.technique.connect(on_technique)
	game.field.rock.position=Vector3(11.,.48,-8.)

func frame():
	game._process(DT)
	var old:float=game.elapsed
	var t:=Time.get_ticks_usec()
	game._physics_process(DT)
	if game.elapsed>old: report.cost.append(Time.get_ticks_usec()-t)
	else: report.frozen+=1
	current_tick+=1

func summary(tag:String):
	report.cost.sort()
	print("PLAY ",tag," simMS median/p95 ",report.cost[report.cost.size()/2]*.001,"/",report.cost[int(report.cost.size()*.95)]*.001," freeze ",report.frozen," falls ",report.falls," tech ",report.tech)

func fall_test():
	game.start_game(0)
	await begin()
	var a=game.fighters[0]
	a.position=Vector3(-10,0,-4)
	game.fighters[1].position=Vector3(10,0,-2)
	game.fighters[2].position=Vector3(10,0,3)
	for i in [1,2]: game.fighters[i].stun_left=10.
	point(a.position+Vector3.RIGHT*5)
	key(KEY_E,true)
	key(KEY_E,false)
	current_tick=0
	var rings:=0
	for i in 160:
		var was:String=a.state
		var count:int=game.field.waves.size()
		frame()
		if was=="jump" and a.state=="down": rings=game.field.waves.size()-count
	verify(rings==1,"missed dive creates one landing ripple (observed %d)" % rings)
	summary("jump miss")

func sweep():
	game.start_game(0)
	await begin()
	var a=game.fighters[0]
	var old=game.fighters[1]
	var bystander=game.fighters[2]
	a.configure(100.,Vector2.RIGHT)
	old.configure(100.,Vector2.RIGHT)
	bystander.configure(78.,Vector2.RIGHT)
	a.position=Vector3(-5.5,0,0)
	old.position=Vector3(-4.3,0,0)
	bystander.position=Vector3(1,0,-1.1)
	old.stun_left=8.
	bystander.stun_left=8.
	for n in 6:
		for i in 3: game.models[i].sync(DT,game.fighters[i])
	point(old.joint_sample("chest").center)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	frame()
	print("Last punch selected old target: ",a.aimed_enemy==old)
	for i in 65: frame()
	# Place the same three actors on a clear, repeatable run-up after the jab.
	old.position=Vector3(9,0,6)
	a.position=Vector3(-5.5,0,0)
	a.recoil=Vector2.ZERO
	a.facing=Vector2.RIGHT
	a.move_speed=6.75
	a.drive=Vector2.RIGHT*6.75
	a.enter_action("run")
	for i in 3: game.models[i].sync(DT,game.fighters[i])
	point(Vector3(9.,0.,0.))
	mouse(MOUSE_BUTTON_LEFT,true)
	current_tick=0
	var armed:=0
	for i in 95:
		point(Vector3(9.,0.,0.))
		frame()
		armed+=int(a.state=="clothesline")
	mouse(MOUSE_BUTTON_LEFT,false)
	print("Clothesline victim contacts ",a.clothesline_targets.has(bystander.get_instance_id())," mass=",bystander.mass," armed=",armed)
	verify(a.clothesline_targets.has(bystander.get_instance_id()) and bystander.mass<78.,"arm sweeps third opponent after aiming at a different fighter")
	summary("jab then clothesline past third giant")

func intervene():
	game.start_intervention()
	await begin()
	var a=game.fighters[0]
	var mounted=game.fighters[1]
	current_tick=0
	for i in 370:
		if i>35 and i%49==0:
			point(mounted.joint_sample("chest").center)
			mouse(MOUSE_BUTTON_LEFT,true)
			mouse(MOUSE_BUTTON_LEFT,false)
		if i>80 and i%107==0:
			point(mounted.joint_sample("left_shin").center)
			mouse(MOUSE_BUTTON_RIGHT,true)
			mouse(MOUSE_BUTTON_RIGHT,false)
		frame()
	summary("three fighters intervention")
	var interrupted:=false
	for t in report.tech:
		if t[1]=="pin_interrupt" and t[2]==0: interrupted=true
	verify(interrupted,"player hitting a mounted opponent interrupts pin")

func run():
	game=load("res://arena.tscn").instantiate()
	root.add_child(game)
	await fall_test()
	await sweep()
	await intervene()
	game.queue_free()
	for i in 3: await physics_frame
	quit(failures)
