extends SceneTree
# 클릭 조작과 쥬라기 튜토리얼 단계: 실제 마우스·키 이벤트로 걷기 → 멈추기 → 흡수 → 열매 깨기
# → 집기 → 삼키기 → 내려찍기까지 진행하고, 주먹 커서·튜토리얼 걸음 속도를 확인한다.

const DT := 1./60.
var g
var checks := 0
var failures := 0
var fastest := 0.

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func tick() -> void:
	g._physics_process(DT)
	g._process(DT)
	var p=g.fighters[0]
	if g.prologue.phase=="forage": fastest=maxf(fastest,Vector2(p.velocity.x,p.velocity.z).length()/maxf(.01,g.prologue.body_height(p)))
	await physics_frame

func steps(n:int) -> void:
	for i in n: await tick()

func mouse(screen:Vector2) -> void:
	var m:=InputEventMouseMotion.new()
	m.position=screen
	g._input(m)

func click(button:int, screen:Vector2) -> void:
	mouse(screen)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.position=screen
		e.pressed=down
		g._input(e)
		if down: await tick()

func key(code:int) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=code
		e.pressed=down
		g._unhandled_input(e)
		if down: await tick()

func screen_of(at:Vector3) -> Vector2:
	return g.camera.unproject_position(at)

# Read through held lines the way a player would.
func read_on() -> void:
	for i in 40:
		if not g.guide.waiting(): return
		for k in 40:
			if g.guide.shown>=String(g.guide.line.text).length(): break
			await tick()
		await click(MOUSE_BUTTON_LEFT,Vector2(10,10))

func until_lesson(id:String, seconds:float, action:Callable) -> bool:
	for i in int(seconds/DT):
		if g.prologue.lesson_id()!=id: return true
		if g.guide.waiting(): await read_on()
		elif i%30==0: await action.call()
		await tick()
	return g.prologue.lesson_id()!=id

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.start_prologue()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	var p=g.fighters[0]
	for i in 60*20:
		await tick()
		if g.prologue.phase=="forage": break
	check(g.click.enabled and g.prologue.lesson_id()=="move","the tutorial starts on click controls with the walking lesson")
	check(g.guide.goal_panel.visible and g.guide.keys_row.visible and g.hud.clean_view,"objective strip and context prompt are on screen, stat panels hidden")
	await read_on()
	check(not g.guide.waiting(),"a click moves past a held line")
	await steps(60)
	check(not g.drive and p.move_speed<.05,"with no clicked goal the giant stands still")

	# 1. Walk to the marker by clicking the floor there.
	var mark:Vector3=g.prologue.move_mark
	await click(MOUSE_BUTTON_LEFT,screen_of(mark))
	check(g.click.has_goal and g.click.goal.distance_to(Vector3(mark.x,0,mark.z))<.2*g.prologue.body_height(p)+.05,"clicking the floor sets a walking goal there")
	var walked:bool=await until_lesson("move",20.,func(): await click(MOUSE_BUTTON_LEFT,screen_of(mark)))
	check(walked,"walking onto the marker finishes the lesson")
	check(fastest<=g.prologue.PACE*1.15,"tutorial pace stays near %.1f body heights a second (%.2f)" % [g.prologue.PACE,fastest])
	await steps(90)
	check(not g.click.has_goal and p.move_speed<.2,"the giant stops by itself at a clicked spot")

	# 2. Stop mid-walk with Space.
	var far:Vector3=p.global_position+Vector3(4.,0,0)*g.prologue.body_height(p)
	var stopped:bool=await until_lesson("stop",12.,func():
		await click(MOUSE_BUTTON_LEFT,screen_of(far))
		await steps(20)
		await key(KEY_SPACE))
	check(stopped and not g.click.has_goal,"Space stops a walk and finishes the stop lesson")

	# 3. Absorb pieces by walking over them.
	var absorbed:bool=await until_lesson("absorb",40.,func():
		var at:Vector3=g.prologue.nearest_rubble(g,p)
		if at!=Vector3.INF: await click(MOUSE_BUTTON_LEFT,screen_of(at)))
	check(absorbed,"walking over glowing pieces absorbs them")

	# 4. The fist cursor over fruit, and punching it open from a distance.
	await read_on()
	var fruit:Vector3=g.prologue.nearest_food(g,p)
	mouse(screen_of(fruit+Vector3.UP*.02))
	await tick()
	check(g.click.hover_kind=="prop" and g.click.cursor_shown=="fist","the cursor turns into a fist over fruit")
	var cracked:bool=await until_lesson("hit",60.,func():
		var at:Vector3=g.prologue.nearest_food(g,p)
		if at!=Vector3.INF: await click(MOUSE_BUTTON_LEFT,screen_of(at+Vector3.UP*.02)))
	check(cracked,"left-clicking fruit walks up and punches it open")

	print("MASS after hit %.3f" % p.mass)
	# 5. Ground slam.
	var slammed:bool=await until_lesson("slam",10.,func(): await key(KEY_F))
	check(slammed and g.prologue.lesson_id()=="regrow","F slams the ground and the regrowth to 1 kg begins")
	# Grow back to the fall size (fast-forwarded here).
	p.gain_mass(g.prologue.REGROW_MASS-p.mass+.01)
	await steps(2)
	await read_on()
	check(g.prologue.lesson_id()=="grab","back at 1 kg the grab lesson starts")

	# 6. Right-click picks a fruit up (walking over if needed), right-click held and released throws it.
	var grabbed:bool=await until_lesson("grab",30.,func():
		var at:Vector3=g.prologue.nearest_food(g,p,true)
		if at!=Vector3.INF: await click(MOUSE_BUTTON_RIGHT,screen_of(at+Vector3.UP*.02)))
	check(grabbed and is_instance_valid(g.held_prop),"right-clicking fruit picks it up")
	var thrown:bool=await until_lesson("throw",15.,func():
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_RIGHT
		e.position=screen_of(p.global_position+Vector3(3.,0,0)*p.size_factor)
		e.pressed=true
		g._input(e)
		await steps(40)
		e=e.duplicate()
		e.pressed=false
		g._input(e))
	check(thrown and not is_instance_valid(g.held_prop) and g.prologue.lesson_id()=="grow","holding then releasing right click throws it")

	# Animals: fist cursor, left click walks up to hit, right click goes to grab.
	var rat_i:int=g.prologue.find(g,"story_rat")
	var rat=g.fighters[rat_i]
	mouse(screen_of(rat.global_position+Vector3.UP*.5*rat.size_factor))
	await tick()
	check(g.click.hover_kind=="mob" and g.click.cursor_shown=="fist","the cursor turns into a fist over an animal")
	await click(MOUSE_BUTTON_LEFT,screen_of(rat.global_position+Vector3.UP*.5*rat.size_factor))
	await steps(20)
	check(g.pursuit==rat and g.pursuit_action=="punch","left-clicking an animal sends the giant to hit it")
	g.clear_input()
	await steps(2)
	await click(MOUSE_BUTTON_RIGHT,screen_of(rat.global_position+Vector3.UP*.5*rat.size_factor))
	await steps(20)
	check(g.pursuit==rat and g.pursuit_action=="grab" or p.state=="grab","right-clicking an animal goes to grab it")
	print("TUTORIAL38 %d checks / %d failures" % [checks,failures])
	quit(failures)
