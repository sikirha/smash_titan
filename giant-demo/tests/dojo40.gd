extends SceneTree
# 대전 연습장: 실제 키/마우스 입력, 공격 상성, 균형, 누르기, 매달리기, 스킬.
const DT := 1./60.
var dojo
var me
var foe
var failures := 0

func ok(pass_:bool,text:String) -> void:
	print("PASS " if pass_ else "FAIL ",text)
	if not pass_: failures+=1

func begin(mode:="equal",gap:=.45,upper:=.5) -> void:
	dojo.start({"mode":mode,"level":.5,"upper":upper,"skills":["inhale","laser"]})
	dojo.bots.clear()
	for p in dojo.game.props: p.queue_free()
	dojo.game.props.clear()
	me=dojo.hero
	foe=dojo.rivals[0]
	for f in [me,foe]: f.intent.clear()
	if mode=="equal": place(gap)
	run(.05)

func place(gap:float) -> void:
	me.position=Vector3(0,0,0)
	foe.position=Vector3(0,0,-gap*foe.h)
	me.facing=Vector2(0,-1)
	foe.facing=Vector2(0,1)
	me.intent.aim=foe.position
	foe.intent.aim=me.position

# Steps the fight; `each` may drive intents. Returns the time until `stop` is true, or -1.
func run(time:float,each:=Callable(),stop:=Callable()) -> float:
	var t:=0.
	while t<time:
		if each.is_valid(): each.call(t)
		for f in dojo.game.fighters: f.look=f.look
		dojo.game.step(DT)
		dojo.world.step(DT)
		t+=DT
		if stop.is_valid() and stop.call(): return t
	return -1.

func saw(who,state:String) -> Callable: return func(): return who.state==state

# --- real events through the scene ---------------------------------------------------------------------
func frame(n:int) -> void:
	for i in n: dojo._physics_process(DT)

func mouse(button:int,down:bool,at:Vector2) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=button
	e.pressed=down
	e.position=at
	e.global_position=at
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func point(at:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func key(code:int,down:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func aim_at_foe() -> Vector2:
	var p:Vector2=dojo.camera.unproject_position(foe.position+Vector3.UP*foe.h*.4)
	p=root.get_final_transform()*p    # events arrive in window pixels
	point(p)
	return p

func inputs() -> void:
	begin("equal",3.)
	frame(20)
	var fwd:Vector2=dojo.camera.to_world(Vector2(0,1))
	var from:Vector2=me.at()
	key(KEY_W,true)
	frame(50)
	key(KEY_W,false)
	ok((me.at()-from).dot(fwd)>.6*me.h,"W runs away from the camera (%.1f m)" % (me.at()-from).dot(fwd))
	key(KEY_W,true)
	frame(30)
	key(KEY_SHIFT,true)
	frame(3)
	ok(me.state=="slide","Shift while running is a leg tackle (%s)" % me.state)
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	begin()
	frame(10)
	var p:=aim_at_foe()
	mouse(MOUSE_BUTTON_LEFT,true,p)
	frame(4)
	mouse(MOUSE_BUTTON_LEFT,false,p)
	ok(me.state=="punch","left click punches (%s)" % me.state)
	frame(20)
	ok(foe.hp<100.,"the punch lands (hp %.1f)" % foe.hp)
	begin()
	frame(10)
	p=aim_at_foe()
	mouse(MOUSE_BUTTON_LEFT,true,p)
	frame(16)
	ok(me.state=="push","holding left click pushes (%s)" % me.state)
	mouse(MOUSE_BUTTON_LEFT,false,p)
	begin()
	frame(10)
	p=aim_at_foe()
	mouse(MOUSE_BUTTON_RIGHT,true,p)
	frame(24)
	ok(me.state=="hold" and foe.state=="held","right click grabs (%s/%s)" % [me.state,foe.state])
	frame(70)
	ok(me.spin>.4,"holding right click spins (%.2f)" % me.spin)
	var start:Vector2=foe.at()
	mouse(MOUSE_BUTTON_RIGHT,false,p)
	var far:=0.
	for i in 150:
		frame(1)
		far=maxf(far,foe.at().distance_to(me.at()))
	ok(foe.holder==null and far>1.3*me.h,"letting go throws (%.1f m)" % far)
	begin("equal",3.)
	frame(5)
	key(KEY_SPACE,true)
	frame(4)
	key(KEY_SPACE,false)
	ok(me.state=="dive","Space dives (%s)" % me.state)
	begin("colossus")
	me.position=foe.position+Vector3(0,0,foe.h*.18)
	frame(12)
	p=aim_at_foe()
	mouse(MOUSE_BUTTON_RIGHT,true,p)
	frame(3)
	mouse(MOUSE_BUTTON_RIGHT,false,p)
	frame(60)
	ok(me.state=="climb","right click beside a giant hangs on, no holding needed (%s)" % me.state)
	var s:float=me.climb_s
	key(KEY_W,true)
	frame(60)
	key(KEY_W,false)
	ok(me.climb_s>s+.08,"W climbs (%.2f to %.2f)" % [s,me.climb_s])
	key(KEY_SPACE,true)
	frame(3)
	key(KEY_SPACE,false)
	ok(me.climb_on==null,"Space jumps off (%s)" % me.state)
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	ok(not dojo.playing and dojo.hud.menu.visible,"Esc opens the menu")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	ok(dojo.playing and not dojo.hud.menu.visible,"Esc again resumes")

# --- rules ------------------------------------------------------------------------------------------------
func counters() -> void:
	begin("equal",.9)
	foe.intent.press("brace")
	run(.2)
	me.enter("slide","slide")
	me.vel=me.facing*2.75*me.h
	run(.6)
	ok(me.state in ["down","rise"] and foe.on_feet(),"brace beats a leg tackle (%s/%s)" % [me.state,foe.state])
	begin("equal",1.2)
	foe.intent.press("brace")
	run(.2)
	me.intent.tap("jump")
	run(.9)
	ok(me.state in ["down","rise"] and foe.on_feet(),"brace beats a dive (%s/%s)" % [me.state,foe.state])
	begin()
	foe.intent.press("brace")
	run(.2)
	me.intent.press("punch")
	var broke:=run(1.2,Callable(),func(): return foe.state in ["hurt","teeter","fall"])
	ok(broke>0.,"a push breaks a brace (%s)" % foe.state)
	begin()
	foe.intent.press("brace")
	run(.2)
	me.intent.tap("grab")
	run(.5,Callable(),saw(me,"hold"))
	ok(me.state=="hold","a grab catches a bracing body (%s)" % me.state)
	begin()
	me.intent.tap("grab")
	foe.start_punch()
	foe.t=.09
	run(.5,Callable(),saw(me,"hold"))
	ok(me.state!="hold","a fist on its way beats a grab (%s)" % me.state)
	begin("equal",6.)
	me.intent.tap("jump")
	run(1.1,Callable(),saw(me,"down"))
	ok(me.state=="down","a missed dive ends on the ground (%s)" % me.state)
	begin()
	me.intent.tap("grab")
	foe.intent.tap("grab")
	run(.5,Callable(),saw(me,"lock"))
	ok(me.state=="lock" and foe.state=="lock","two grabs meet in a contest of strength (%s)" % me.state)
	me.intent.move=Vector2(0,-1)
	run(4.,func(t): if int(t*60.)%8==0: me.intent.tap("punch"),func(): return foe.state in ["teeter","fall"])
	ok(foe.state in ["teeter","fall"],"pushing and hammering wins it (%s)" % foe.state)
	begin()
	me.intent.tap("grab")
	run(.5,Callable(),saw(me,"hold"))
	var free:=run(4.,func(t): foe.intent.move=Vector2(1,0) if int(t*7.)%2==0 else Vector2(-1,0),func(): return foe.holder==null)
	ok(free>.3 and free<2.5,"shaking the stick breaks a hold (%.1f s)" % free)

func balance() -> void:
	var kicks:=[]
	for u in [.36,.64]:
		begin("equal",.45)
		foe.upper_share=u
		dojo.game.strike(me,foe,preload("res://scripts/brawl/brawl_moves.gd").TABLE.slide,Vector2(0,-1),.3)
		kicks.append(foe.tilt_vel.length())
	ok(kicks[1]>kicks[0]*1.6,"a heavy top on light legs goes over easier (%.2f / %.2f)" % kicks)
	var fists:=[]
	for u in [.36,.64]:
		begin("equal",.45,u)
		dojo.game.strike(me,foe,preload("res://scripts/brawl/brawl_moves.gd").TABLE.cross,Vector2(0,-1),1.)
		fists.append(foe.tilt_vel.length())
	ok(fists[1]>fists[0]*1.2,"a heavy top hits harder (%.2f / %.2f)" % fists)
	begin("equal",5.)
	me.tilt=Vector2(.52,0)
	me.tilt_vel=Vector2(.6,0)
	run(3.,Callable(),saw(me,"fall"))
	ok(me.state=="fall" and me.fall_dir.x>.8,"nobody fights it: falls the way it leaned")
	begin("equal",5.)
	me.tilt=Vector2(.52,0)
	me.tilt_vel=Vector2(.6,0)
	run(.05)
	ok(me.state=="teeter","past the edge there is a moment to fight it (%s)" % me.state)
	me.intent.move=Vector2(-1,0)
	me.intent.press("brace")
	run(2.5,Callable(),func(): return me.state!="teeter")
	ok(me.on_feet() and me.counter>.5,"opposite key and Shift saves it and arms a counter (%s)" % me.state)
	begin()
	foe.start_fall(Vector2(0,-1))
	run(3.,Callable(),saw(foe,"down"))
	me.intent.press("punch")
	run(1.)
	ok(foe.pinned_by==me,"left click on the fallen stomps and pins")
	var hp:float=foe.hp
	run(1.)
	ok(foe.hp<hp and foe.lying(),"holding keeps them down (%.1f to %.1f)" % [hp,foe.hp])
	begin()
	me.mass=45.
	run(1.5)
	place(.4)
	foe.start_fall(Vector2(0,-1))
	run(3.,Callable(),saw(foe,"down"))
	me.intent.press("punch")
	var off:=run(1.4,Callable(),func(): return foe.state=="rise")
	ok(off>0. and me.state!="stomp","a much lighter body cannot keep a heavy one down (%s)" % me.state)

func climbing() -> void:
	begin("colossus")
	ok(foe.h>me.h*4.8 and foe.tempo<me.tempo*.6,"five times taller moves about half as fast (%.2f)" % foe.tempo)
	for zone in [["ankle",.08],["head",.95]]:
		begin("colossus")
		me.attach(foe,1.,zone[1],PI*.0)
		var each:=func(t):
			if zone[0]=="ankle":
				if int(t*60.)%4==0: me.intent.tap("punch")
			else:
				me.intent.stick=Vector2(1,0)
				me.intent.move=Vector2(1,0)
		var took:=run(14.,each,func(): return foe.state in ["teeter","fall"])
		var fell:=run(6.,each,saw(foe,"fall"))
		ok(took>1. and fell>0.,"%s work brings the giant down (%.1f s)" % [zone[0],took+fell])
		if zone[0]=="head": ok(foe.fall_dir.x>.6,"it falls the way the head was pulled (%.2f, %.2f)" % [foe.fall_dir.x,foe.fall_dir.y])
	for cling in [false,true]:
		begin("colossus")
		me.attach(foe,1.,.6,0.)
		if cling: me.intent.press("brace")
		run(.2)
		foe.intent.press("brace")
		var before:float=me.stamina
		run(1.6)
		ok((me.climb_on==foe)==cling and (not cling or me.stamina<before-15.),"shaking %s (%s, grip %.0f)" % ["only drains a tight grip" if cling else "throws off a loose grip",me.state,me.stamina])
	for moving in [false,true]:
		begin("colossus")
		me.attach(foe,1.,.60,PI*.5)
		run(.1)
		foe.intent.tap("grab")
		run(3.,func(t): me.intent.stick=Vector2(0,-1) if moving and t>.55 else Vector2.ZERO,func(): return foe.state=="hold" or foe.state=="move" and foe.t>.1 and foe.move_name=="" and me.t>1.6)
		ok((me.state=="held")!=moving,"the plucking hand %s (%s)" % ["misses a moving climber" if moving else "takes one who stays put",me.state])
	begin("colossus")
	me.attach(foe,1.,.65,0.)
	var h0:float=me.h
	run(.1)
	ok(not dojo.game.can_pluck(foe,me),"no hand reaches the middle of the back")
	run(3.,func(_t): me.intent.tap("eat"))
	ok(me.h>h0*1.05 and foe.hp<foe.max_hp,"biting the back makes the climber grow (%.2f to %.2f m)" % [h0,me.h])
	begin("colossus")
	me.attach(foe,1.,.65,0.)
	run(.1)
	foe.intent.tap("jump")
	run(4.,Callable(),saw(foe,"down"))
	ok(foe.fall_kind=="flop" and me.hp<90.,"flopping backwards crushes whoever stays on (hp %.0f)" % me.hp)
	begin("colossus")
	me.position=foe.position+Vector3(0,0,foe.h*.42)
	me.facing=Vector2(0,-1)
	me.intent.aim=foe.position
	run(.05)
	me.intent.tap("jump")
	run(.12)
	me.intent.press("grab")
	run(.8,Callable(),saw(me,"climb"))
	ok(me.state=="climb" and me.climb_s>=.45,"dive and grab catches the body higher up (%s %.2f)" % [me.state,me.climb_s])

func extras() -> void:
	begin("equal",2.2)
	me.intent.tap("skill_a")
	run(1.4)
	ok(foe.at().distance_to(me.at())<1.7*me.h,"inhale drags the enemy in (%.1f m)" % foe.at().distance_to(me.at()))
	begin("equal",2.2)
	me.intent.tap("skill_b")
	run(1.2)
	ok(foe.hp<97.,"laser burns (hp %.0f)" % foe.hp)
	begin("equal",.6)
	me.skills=["harden","roar"]
	me.intent.tap("skill_a")
	run(.5)
	me.unbalance(Vector2(5,0))
	run(.8)
	ok(me.state=="move","harden shrugs off a blow that would topple")
	me.intent.tap("skill_b")
	run(.45)
	ok(foe.state in ["hurt","teeter","fall"],"roar interrupts (%s)" % foe.state)
	begin("equal",1.4)
	me.intent.tap("slam")
	run(.7)
	ok(foe.hp<100. and me.cooldown.slam>0.,"ground slam reaches around (hp %.0f)" % foe.hp)
	begin("equal",5.)
	me.hp=50.
	var h0:float=me.h
	dojo.world.spawn_food(me.position+Vector3(0,0,-.4*me.h))
	run(.3)
	me.intent.tap("eat")
	run(2.)
	ok(me.hp>50. and me.h>h0,"E eats food at arm's length (hp %.0f)" % me.hp)
	begin("colossus")
	foe.position=Vector3(9,0,-14)
	foe.start_fall(Vector2(0,-1),"flop")
	run(4.)
	ok(dojo.world.houses.any(func(o): return o.down),"a falling giant flattens houses")
	dojo.start({"mode":"both","level":.5,"upper":.5,"skills":["roar","harden"]})
	ok(not dojo.world.houses.any(func(o): return o.down) and dojo.rivals.size()==2,"a new round rebuilds the village, two rivals")
	dojo.start({"mode":"reverse","level":.5,"upper":.5,"skills":["roar","harden"]})
	ok(dojo.hero.h>dojo.rivals[0].h*4.8,"and the player can be the giant")

func _initialize() -> void:
	dojo=load("res://dojo.tscn").instantiate()
	root.add_child(dojo)
	await process_frame
	dojo.set_physics_process(false)
	inputs()
	counters()
	balance()
	climbing()
	extras()
	print("DONE failures=",failures)
	quit(failures)
