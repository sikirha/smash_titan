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
	foe.position.z=me.position.z-9.*me.h
	key(KEY_W,true)
	frame(30)
	mouse(MOUSE_BUTTON_RIGHT,true,Vector2(400,300))
	frame(3)
	ok(me.state=="slide","right click while running is a leg tackle (%s)" % me.state)
	mouse(MOUSE_BUTTON_RIGHT,false,Vector2(400,300))
	key(KEY_W,false)
	begin()
	frame(10)
	var p:=aim_at_foe()
	mouse(MOUSE_BUTTON_RIGHT,true,p)
	frame(3)
	mouse(MOUSE_BUTTON_RIGHT,false,p)
	ok(me.state=="kick","right click kicks (%s)" % me.state)
	begin()
	frame(10)
	p=aim_at_foe()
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
	key(KEY_R,true)
	frame(24)
	key(KEY_R,false)
	ok(me.state=="hold" and foe.state=="held","R grabs (%s/%s)" % [me.state,foe.state])
	mouse(MOUSE_BUTTON_RIGHT,true,p)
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
	key(KEY_E,true)
	frame(4)
	key(KEY_E,false)
	ok(me.state=="coil","E crouches for a leap (%s)" % me.state)
	frame(4)
	ok(me.state=="dive","E dives (%s)" % me.state)
	begin("colossus")
	me.position=foe.position+Vector3(0,0,foe.h*.30)
	frame(12)
	p=root.get_final_transform()*dojo.camera.unproject_position(foe.position+Vector3(-.1*foe.h,.05*foe.h,0))
	point(p)
	frame(1)
	key(KEY_R,true)
	frame(3)
	key(KEY_R,false)
	ok(me.state=="leap","R near a giant leaps at it (%s)" % me.state)
	frame(60)
	ok(me.state=="climb" and me.climb_s<.3,"and hangs on where the cursor points (%s %.2f)" % [me.state,me.climb_s])
	var s:float=me.climb_s
	key(KEY_W,true)
	frame(60)
	key(KEY_W,false)
	ok(me.climb_s>s+.08,"W climbs (%.2f to %.2f)" % [s,me.climb_s])
	key(KEY_E,true)
	frame(3)
	key(KEY_E,false)
	ok(me.climb_on==null,"E jumps off (%s)" % me.state)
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
	ok(me.state in ["down","rise"] and foe.on_feet() and foe.hp==100.,"a dive passes over a crouch (%s/%s)" % [me.state,foe.state])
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
	ok(me.on_feet() and me.counter>.5,"opposite key and Q saves it and arms a counter (%s)" % me.state)
	begin()
	foe.start_fall(Vector2(0,-1))
	run(3.,Callable(),saw(foe,"down"))
	me.intent.press("kick")
	run(1.)
	ok(foe.pinned_by==me,"right click on the fallen stomps and pins")
	var hp:float=foe.hp
	run(1.)
	ok(foe.hp<hp and foe.lying(),"holding keeps them down (%.1f to %.1f)" % [hp,foe.hp])
	begin()
	me.prime=45.
	run(1.5)
	place(.4)
	foe.start_fall(Vector2(0,-1))
	run(3.,Callable(),saw(foe,"down"))
	me.intent.press("kick")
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
	run(1.)
	var h0:float=me.h
	dojo.world.spawn_food(me.position+Vector3(0,0,-.4*me.h))
	run(.3)
	me.intent.tap("eat")
	run(2.)
	ok(me.hp>50. and me.h>h0,"F eats food at arm's length (hp %.0f)" % me.hp)
	begin("colossus")
	foe.position=Vector3(9,0,-14)
	foe.start_fall(Vector2(0,-1),"flop")
	run(4.)
	ok(dojo.world.houses.any(func(o): return o.down),"a falling giant flattens houses")
	dojo.start({"mode":"both","level":.5,"upper":.5,"skills":["roar","harden"]})
	ok(not dojo.world.houses.any(func(o): return o.down) and dojo.rivals.size()==2,"a new round rebuilds the village, two rivals")
	dojo.start({"mode":"reverse","level":.5,"upper":.5,"skills":["roar","harden"]})
	ok(dojo.hero.h>dojo.rivals[0].h*4.8,"and the player can be the giant")

# Clicks like a person: pressed for .08 s at the given times. Returns the moves that hurt.
func clicks(button:String,times:Array,gap:=.55,time:=2.2) -> Array:
	begin("equal",gap)
	var landed:=[]
	var next:=[0]
	var hp:=[foe.hp]
	run(time,func(t):
		me.intent.aim=foe.position
		if next[0]<times.size() and t>times[next[0]]-.001:
			me.intent.press(button)
			next[0]+=1
		elif next[0]>0 and t>times[next[0]-1]+.079: me.intent.release(button)
		if foe.hp<hp[0]-.01:
			landed.append(me.move_name)
			hp[0]=foe.hp)
	return landed

func striking() -> void:
	for gap in [.10,.15,.25,.35]:
		var hits:=clicks("punch",[0.,gap,gap*2.])
		ok(hits.slice(0,3)==["jab","cross","hook"],"three clicks %.2f s apart are three punches (%s)" % [gap,hits])
	ok(foe.state in ["teeter","fall","down"],"the third one staggers (%s)" % foe.state)
	begin("equal",.45)
	var parts:={}
	var off:=[0.]
	var met:=func(_kind,_who,at,_force):
		var b:Dictionary=dojo.game.last_blow
		if b.is_empty() or b.by!=me or not b.move.has("touch"): return
		parts[me.move_name]=b.part
		var limb:Array=me.rig.limb(b.move.touch)
		off[0]=maxf(off[0],Geometry3D.get_closest_point_to_segment(at,limb[0],limb[1]).distance_to(at)/me.h)
	dojo.game.happened.connect(met)
	for button in ["punch","kick"]: clicks(button,[0.,.25,.5])
	dojo.game.happened.disconnect(met)
	ok(off[0]<.12 and parts.size()>=5,"every blow lands where the limb is (%.2f heights off at most, %s)" % [off[0],parts])
	ok(parts.jab=="head" and parts.trip.begins_with("leg") and parts.kick in ["belly","chest"],"fists reach the head, kicks the belly, spins the legs")
	begin("equal",1.4)
	me.start_punch()
	run(.6)
	ok(foe.hp==100.,"a fist that stays short does nothing (hp %.0f)" % foe.hp)
	clicks("kick",[0.])
	ok(foe.at().distance_to(me.at())>.6*me.h,"a front kick shoves away (%.2f heights)" % (foe.at().distance_to(me.at())/me.h))
	clicks("kick",[0.,.3],.5,1.6)
	ok(foe.state in ["fall","down"],"kick, then spin: legs gone (%s)" % foe.state)
	begin()
	me.intent.tap("grab")
	run(.5,Callable(),saw(me,"hold"))
	me.intent.tap("kick")
	run(.45)
	ok(foe.hp<95. and foe.state=="held","a knee while holding (hp %.0f, %s)" % [foe.hp,foe.state])
	dojo.start({"mode":"reverse","level":.5,"upper":.5,"skills":["inhale","laser"]})
	dojo.bots.clear()
	me=dojo.hero
	foe=dojo.rivals[0]
	foe.position=me.position+dojo.game.fighters[0].dir3(me.facing)*.35*me.h
	run(.05)
	me.intent.aim=foe.position
	var from:Vector2=foe.at()
	me.intent.tap("kick")
	run(3.)
	ok(foe.at().distance_to(from)>2.*foe.h and foe.hp<100.,"a tiny one is kicked across the field (%.1f of its heights)" % (foe.at().distance_to(from)/foe.h))

func bodies() -> void:
	var moved:={}
	for part in ["head","belly","leg_l"]:
		begin("equal",3.)
		var head0:Vector3=foe.rig.point("head")-foe.position
		foe.take_blow(part,Vector2(0,-1),1.,foe.position)
		run(.08)
		moved[part]=(foe.rig.point("head")-foe.position-head0)/foe.h
	ok(moved.head.z<-.05 and moved.belly.z>.02 and moved.leg_l.y<-.02,"head snaps back, belly folds forward, legs buckle (%s)" % moved)
	for pace_ in [.35,1.]:
		begin("equal",20.)
		foe.position=Vector3(0,0,40)
		var slip:=[0.,0.]
		var last:=[{},{}]
		run(2.5,func(t):
			me.intent.move=Vector2(0,-pace_)
			if t<.8: return
			for i in 2:
				var m:Dictionary=me.rig.foot[i]
				var p:Vector3=me.rig.point(["foot_l","foot_r"][i])
				if m.on and last[i].has("p"): slip[0]+=Vector2(p.x-last[i].p.x,p.z-last[i].p.z).length()
				last[i]={"p":p} if m.on else {}
			slip[1]+=me.vel.length()*DT)
		ok(slip[0]<.12*slip[1],"planted feet hold at pace %.2f (%.0f%% of the way slipped)" % [pace_,100.*slip[0]/slip[1]])
	begin("equal",1.2)
	var deep:=[9.]
	me.intent.tap("jump")
	run(1.2,func(_t): if foe.on_feet(): deep[0]=minf(deep[0],(foe.at()-me.at()).dot(me.facing)/me.h))
	ok(foe.hp<100. and deep[0]>.2,"a dive stops at the body it hits (%.2f heights in front)" % deep[0])
	begin("equal",3.)
	var lowest:=9.
	for dir in [Vector2(0,1),Vector2(0,-1),Vector2(1,0)]:
		me.lie_down(dir,.05)
		run(.4)
		for i in 40:
			run(DT)
			if me.state!="rise" or me.t<.08: continue
			# Whatever the hips do, a foot or knee carries them.
			var support:=INF
			for joint in ["foot_l","foot_r","knee_l","knee_r"]: support=minf(support,me.rig.point(joint).y-me.position.y)
			lowest=minf(lowest,.12*me.h-support)
		run(.6)
	ok(lowest>0. and me.state=="move","getting up never floats")

# --- weight, and the moves of the first duel ---------------------------------------------------------------
const Moves := preload("res://scripts/brawl/brawl_moves.gd")

func fell(who) -> Callable: return func(): return who.lying()

func knock_down(gap:=.7) -> void:
	begin("equal",gap)
	foe.start_fall(Vector2(0,-1))
	run(3.,Callable(),saw(foe,"down"))

func weight() -> void:
	begin()
	var m0:float=foe.mass
	var h0:float=foe.h
	clicks("punch",[0.,.25,.5],.5,1.)
	ok(foe.mass<m0*.95 and foe.h<h0*.985,"blows take weight off and the body shrinks (%.1f to %.1f)" % [m0,foe.mass])
	var bits:Array=dojo.game.props.filter(func(p): return p.flesh>0.)
	ok(bits.size()>0,"flesh comes off (%d pieces)" % bits.size())
	begin("equal",4.)
	me.hp=40.
	run(.1)
	var before:float=me.mass
	dojo.world.spawn_flesh(me.position+Vector3(.2*me.h,.3*me.h,0),4.,Vector2.ZERO,foe)
	run(2.5)
	ok(me.mass>before*1.03,"walking up to flesh takes it in and grows (%.1f to %.1f)" % [before,me.mass])
	begin("equal",9.)
	me.hp=1.
	run(.1)
	ok(absf(me.mass/me.prime-.357)<.02,"next to nothing left is 35 per cent of the start (%.2f)" % (me.mass/me.prime))
	me.hurt_by(foe,5.,Vector2(0,1))
	run(.1)
	ok(not me.alive() or me.hp<=0.,"and there it goes down")
	var runs:=[]
	var jumps:=[]
	for hp in [100.,20.]:
		begin("equal",30.)
		foe.position=Vector3(0,0,60)
		me.hp=hp
		run(.1)
		run(1.2,func(_t): me.intent.move=Vector2(0,-1))
		runs.append(me.vel.length())
		me.intent.move=Vector2.ZERO
		run(1.)
		me.intent.tap("jump")
		var top:=[0.]
		run(1.,func(_t): top[0]=maxf(top[0],me.lift))
		jumps.append(top[0])
	ok(runs[1]>runs[0]*1.03 and jumps[1]>jumps[0]*1.02,"smaller runs faster and jumps higher (%s m/s, %s m)" % [runs,jumps])

# The run: slow off the mark, faster and faster, and what it is worth on contact.
func momentum() -> void:
	begin("equal",90.)
	me.position.z=35.
	var pace_:=[]
	run(3.4,func(t):
		me.intent.move=Vector2(0,-1)
		pace_.append(me.pace()))
	ok(pace_[30]<.68*pace_[-1] and pace_[90]>pace_[30]*1.15 and pace_[150]>pace_[90]*1.1,"the run keeps gaining speed (%.1f, %.1f, %.1f, %.1f heights a second)" % [pace_[30],pace_[90],pace_[150],pace_[-1]])
	ok(me.charged and me.rush>.98,"at speed the shoulder drops (energy %.2f)" % me.rush)
	run(.35,func(_t): me.intent.move=Vector2(1,0))
	ok(not me.charged or me.rush<.8,"a sharp turn costs energy (%.2f)" % me.rush)
	var harm:=[]
	for far in [3.6,9.]:
		begin("equal",far)
		run(5.,func(_t): me.intent.move=Vector2(0,-1),func(): return foe.hp<100.)
		harm.append(100.-foe.hp)
	ok(harm[0]>3. and harm[1]>harm[0]*1.4,"a longer run hits harder (%s)" % [harm])
	# Leg tackles against someone taller, with little and with full energy.
	for c in [[1.3,.2,"on"],[1.,.7,"down"],[1.6,.5,"on"],[1.6,1.,"down"],[1.95,1.,"down"],[2.6,1.,"on"]]:
		begin("equal",.5+.4*c[0])
		foe.prime=me.prime*pow(c[0],3.)
		foe.weigh()
		foe.h=foe.height_for(foe.mass)
		foe._retime()
		run(.4)
		me.rush=c[1]
		me.vel=me.facing*me.run_pace()*me.h*me.tempo
		me.start_slide()
		var down:=run(1.2,Callable(),func(): return foe.state in ["fall","down"])>0.
		ok(down==(c[2]=="down") and foe.hp<100.,"tackling a body %.2f times as tall with energy %.1f leaves it %s (%s)" % [c[0],c[1],c[2],foe.state])

func fixed_view() -> void:
	begin("both",3.)
	var cam=dojo.camera
	var turned:=[0.]
	var off:=[0.]
	var gaze:Basis=cam.basis
	run(4.,func(t):
		me.intent.move=Vector2.from_angle(t*2.)
		cam.follow(DT)
		turned[0]=maxf(turned[0],gaze.get_rotation_quaternion().angle_to(cam.basis.get_rotation_quaternion()))
		off[0]=maxf(off[0],absf(cam.eye.distance_to(cam.look)/(cam.FAR*cam.room*cam.framed)-1.)))
	ok(turned[0]<.002 and off[0]<.02,"the view never turns or closes in during a fight (%.4f rad, %.3f)" % [turned[0],off[0]])
	begin("colossus")
	me.attach(foe,1.,.3,PI)
	gaze=cam.basis
	run(1.,func(_t): cam.follow(DT))
	ok(me.state=="climb" and gaze.get_rotation_quaternion().angle_to(cam.basis.get_rotation_quaternion())<.002,"nor while climbing")

func duel_moves() -> void:
	begin("equal",3.)
	me.intent.tap("grab")
	run(.1)
	ok(me.state=="move","R with nothing near does nothing (%s)" % me.state)
	for part in [.10,.38,.60]:
		begin("colossus")
		me.position=foe.position+Vector3(0,0,foe.h*.30)
		run(.05)
		var goal:Vector3=foe.rig._spine_at(1.,part)
		me.intent.ray_from=goal+Vector3(0,foe.h*.3,foe.h*1.5)
		me.intent.ray=(goal-me.intent.ray_from).normalized()
		me.intent.tap("grab")
		run(1.4,Callable(),saw(me,"climb"))
		ok(me.state=="climb" and me.climb_s>=minf(part,.22)-.08,"R leaps to the part under the cursor (asked %.2f, got %s %.2f)" % [part,me.state,me.climb_s])
	# The outstretched arm.
	begin("equal",3.4)
	var states:=[]
	run(2.6,func(t):
		me.intent.move=Vector2(0,-1)
		if t>.55 and t<.57: me.intent.press("punch")
		if not me.state in states: states.append(me.state),func(): return foe.lying())
	ok("arm" in states and foe.lying(),"running with the left button held hooks the neck (%s, %s)" % [states,foe.state])
	# Shoulder first.
	begin("equal",7.)
	run(4.,func(_t): me.intent.move=Vector2(0,-1),func(): return foe.hp<100.)
	ok(foe.hp<100. and foe.state in ["hurt","teeter","fall"],"running into someone at full speed hurts (%s hp %.0f)" % [foe.state,foe.hp])
	# Ground and pound.
	knock_down()
	me.intent.aim=foe.position
	me.intent.tap("grab")
	run(1.,Callable(),func(): return foe.pinned_by==me)
	ok(me.state=="mount" and foe.pinned_by==me,"R on the fallen jumps on top (%s)" % me.state)
	var hp:float=foe.hp
	run(1.2,func(t): if int(t*60.)%10==0: me.intent.tap("punch"))
	ok(foe.hp<hp-6.,"and the fists come down (%.0f to %.0f)" % [hp,foe.hp])
	me.intent.tap("jump")
	run(.3)
	ok(me.state=="move" and foe.pinned_by==null,"E gets off (%s)" % me.state)
	knock_down()
	hp=foe.hp
	me.intent.tap("punch")
	run(.6)
	ok(foe.hp<hp,"left click hammers the fallen (%.0f to %.0f)" % [hp,foe.hp])
	# Holds.
	begin()
	foe.enter("hurt")
	foe.stun=1.
	me.intent.tap("grab")
	run(.5,Callable(),saw(me,"hold"))
	hp=foe.hp
	run(.9,func(t): if int(t*60.)%8==0: me.intent.tap("punch"))
	ok(me.hold_kind=="head" and foe.hp<hp-6.,"a stunned head is held and beaten (%s, %.0f to %.0f)" % [me.hold_kind,hp,foe.hp])
	begin()
	foe.facing=me.facing
	foe.look=foe.facing
	foe.intent.aim=foe.position+Vector3(0,0,-9)
	me.intent.tap("grab")
	run(.5,Callable(),saw(me,"hold"))
	ok(me.hold_kind=="back","from behind it is a grip on the back (%s)" % me.hold_kind)
	var took:=run(2.5,func(t):
		var side:=1. if int(t*3.)%2==0 else -1.
		me.intent.aim=me.position+Vector3(side*5.,0,-3.),func(): return foe.lying())
	ok(took>.2,"hauling left and right takes it down (%.1f s)" % took)
	begin()
	dojo.world.spawn_food(me.position+Vector3(0,0,-.35*me.h))
	foe.position=Vector3(0,0,-.75*foe.h)
	var stone=dojo.game.props[0]
	me.take(stone)
	run(.1)
	me.intent.tap("punch")
	run(.6)
	ok(foe.hp<100. and me.carry==stone,"left click swings what is in the hands (hp %.0f)" % foe.hp)
	dojo.start({"mode":"reverse","level":.5,"upper":.5,"skills":["inhale","laser"]})
	dojo.bots.clear()
	me=dojo.hero
	foe=dojo.rivals[0]
	run(.05)
	me.take(foe)
	run(.1)
	run(2.,func(t): me.intent.aim=me.position+Vector3(cos(t*6.),0,sin(t*6.))*20.)
	ok(me.state=="hold" and me.swing_rate!=0. and foe.state=="held","a small captive follows the cursor (%.1f)" % me.swing_rate)
	# The lock, the crouch.
	begin()
	me.intent.tap("grab")
	foe.intent.tap("grab")
	run(.5,Callable(),saw(me,"lock"))
	run(.4)
	me.intent.tap("kick")
	run(.5)
	ok(me.state!="lock" and foe.at().distance_to(me.at())>.6*me.h,"a kick breaks the lock (%s, %.2f)" % [me.state,foe.at().distance_to(me.at())/me.h])
	begin("equal",1.3)
	me.intent.press("brace")
	run(.2)
	foe.intent.tap("jump")
	run(1.,func(_t): if foe.state=="dive" and foe.at().distance_to(me.at())<.55*me.h: me.intent.release("brace"),saw(foe,"thrown"))
	ok(foe.state=="thrown","letting go of Q under a leap throws it up (%s/%s)" % [me.state,foe.state])
	# A burst of damage buys a moment.
	begin()
	for i in 5: foe.hurt_by(me,10.,Vector2(0,-1))
	hp=foe.hp
	ok(foe.grace>0.,"a burst of damage makes untouchable for a moment (%.1f s)" % foe.grace)
	foe.hurt_by(me,10.,Vector2(0,-1))
	ok(foe.hp==hp,"and nothing gets through")
	begin("colossus")
	ok(dojo.game.threat_band(me,foe)==2 and dojo.game.threat_band(foe,me)==0,"the rim is red for a giant, green for a midget")

func _initialize() -> void:
	dojo=load("res://dojo.tscn").instantiate()
	root.add_child(dojo)
	await process_frame
	dojo.set_physics_process(false)
	inputs()
	counters()
	striking()
	bodies()
	balance()
	climbing()
	extras()
	weight()
	momentum()
	fixed_view()
	duel_moves()
	print("DONE failures=",failures)
	quit(failures)
