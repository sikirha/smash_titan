extends SceneTree
# 쥬라기 시대 한 판: 추락, 쥐, 조작 배우기, 성장, 복수, 보스, 쓰러졌다 일어나기, 저장, 실제 키 입력.
const DT := 1./60.
var s
var failures := 0

func ok(pass_:bool,text:String) -> void:
	print("PASS " if pass_ else "FAIL ",text)
	if not pass_: failures+=1

func _initialize() -> void:
	s=load("res://jurassic.tscn").instantiate()
	s.save_path=""
	s.growth.save_path=""
	root.add_child(s)
	_all.call_deferred()

# Steps until `stop` is true; returns the seconds it took or -1.
func run(time:float,stop:Callable) -> float:
	var t:=0.
	while t<time:
		s._physics_process(DT)
		t+=DT
		if stop.call(): return t
	return -1.

func begin(c:Dictionary,bot:=true) -> void:
	s.auto_play=bot
	s.pilot=null
	s.start(c)

func key(code:int,down:bool) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func tap(code:int) -> void:
	key(code,true)
	key(code,false)

func _all() -> void:
	await process_frame
	s.set_physics_process(false)
	_bodies()
	_speeds()
	_opening()
	_eating()
	_tails()
	_climbing()
	_small()
	_defeat()
	_boss()
	_saving()
	await _keys()
	print("failures=",failures)
	quit(failures)

func _bodies() -> void:
	begin({"fresh":true,"skip":true},false)
	for b in s.beasts:
		if "far" in b.rig: b.rig.far=false
		b.rig.sync(b,DT)
		var law:float=.1*pow(b.mass,.4)*(1.47 if b.kind=="brachiosaurus" else 1.)
		ok(absf(b.h/law-1.)<.01 and b.rig.point("head").y>.62*b.h and b.rig.point("head").y<1.05*b.h,"%s stands %.2f m tall and its head is drawn at %.2f" % [b.kind,b.h,b.rig.point("head").y])

func _speeds() -> void:
	var shown:=[]
	for kilos in [1.,56.,1789.,6256.]:
		begin({"fresh":true,"chapter":1,"mass":kilos},false)
		var me=s.hero
		shown.append([snappedf(me.h,.01),snappedf(me.start_pace()*me.tempo,.01),snappedf(me.top_pace()*me.tempo,.01),snappedf(me.surge_time(),.1)])
	var good:bool=true
	for i in 3: good=good and shown[i][1]>shown[i+1][1] and shown[i][2]>shown[i+1][2] and shown[i][3]<shown[i+1][3]
	ok(good and absf(shown[0][2]-5.5)<.1 and absf(shown[3][2]-3.2)<.1,"bigger is slower and heavier to start [height, start, top, seconds]: %s" % [shown])
	for c in [["raptor",75.],["rex",4600.],["compsognathus",9.5],["repenomamus",3.]]:
		begin({"fresh":true,"chapter":1,"mass":c[1]},false)
		for b in s.beasts:
			if b.kind!=c[0] or b.get_meta("role")=="": continue
			b.prey_speed=s.hero.top_speed()
			var share:float=b.chase_pace()*b.h*b.tempo/s.hero.top_speed()
			ok(share<1. and share>.35,"a hunting %s keeps %.0f%% of the giant's top speed" % [c[0],share*100.])
			break

func _opening() -> void:
	begin({"fresh":true,"seed":5})
	ok(s.scene=="fall" and is_equal_approx(s.hero.mass,1.),"the run opens with a fall at 1 kg")
	ok(run(25.,func(): return s.scene=="flung")>0. and s.hero.mass<.45,"the rat's charge knocks the giant down to %.2f kg" % s.hero.mass)
	ok(run(12.,func(): return s.scene=="" and s.lesson==0)>0.,"control returns with the first lesson")
	var order:=[]
	var t:=run(120.,func():
		if s.lesson>=0 and (order.is_empty() or order[-1]!=s.lesson): order.append(s.lesson)
		return s.chapter==1)
	ok(t>0. and order==range(s.LESSONS.size()),"all lessons can be finished in order (%.0f s)" % t)
	t=run(300.,func(): return s.chapter==2)
	ok(t>20. and s.defeats<=2,"eating and then beating the rat takes %.0f s, %d defeats" % [t,s.defeats])

func _eating() -> void:
	begin({"fresh":true,"chapter":3,"mass":30.},false)
	for b in s.beasts: s.mind_of(b).calm=true
	var before:float=s.hero.mass
	s.absorb(500.,"wood",0.,false)
	ok(s.hero.mass<before*1.25,"one bite never adds more than a quarter")
	before=s.hero.mass
	s.hero.hurt_by(null,30.,Vector2.RIGHT)
	run(.1,func(): return false)
	ok(s.hero.mass<before*.9 and s.hero.mass>before*.6,"being hit costs weight (%.1f to %.1f kg)" % [before,s.hero.mass])
	var hurt:float=s.hero.mass
	var full_:float=s.hero.prime
	s.absorb(1.,"protein",0.,false)
	ok(s.hero.mass>hurt and is_equal_approx(s.hero.prime,full_),"eating first puts lost flesh back")
	s.hero.position=Vector3(0,0,60.)
	run(6.,func(): return false)
	ok(s._near_food(11.,.1,1.)>=4,"food turns up around the giant wherever it is")
	var rat=s.beasts.filter(func(b): return b.kind=="repenomamus")[0]
	rat.position=s.hero.position+Vector3(1.,0,0)
	rat.hurt_by(s.hero,999.,Vector2.RIGHT)
	var kills:int=s.kills
	ok(run(6.,func(): return s.kills>kills)>0. and s.game.props.any(func(p): return p.material=="protein" and not p.gone),"a beaten animal leaves meat")

# The giant alone with one animal, `far` in heights of the animal; heading 1 turns its tail to the giant.
func pair(kind:String,mass_:float,far:float,heading:float,aside:=0.):
	begin({"fresh":true,"chapter":1,"mass":mass_},false)
	var foe=null
	for b in s.beasts.duplicate():
		if foe==null and b.kind==kind: foe=b
		else: s._remove(b)
	for p in s.game.props: p.queue_free()
	s.game.props.clear()
	var me=s.hero
	var spot:=Vector2.ZERO
	for i in 400:
		spot=s.world.ring_point(3.*me.h,60.+3.*me.h)
		if s.world.free_spot(spot,3.*me.h): break
	me.position=Vector3(spot.x,0,spot.y)
	foe.position=me.position+Vector3(far*foe.h,0,-aside*foe.h)
	me.facing=Vector2(1,0)
	me.look=me.facing
	foe.facing=Vector2(heading,0)
	me.intent.clear()
	me.intent.aim=foe.position
	drive(foe,.1,Callable())
	return foe

# Steps the fight alone, without minds or stage; `each` gets the tick number and may end it by returning true.
func drive(foe,time:float,each:Callable) -> bool:
	for i in int(time/DT):
		foe.intent.clear()
		if each.is_valid() and each.call(i): return true
		s.game.step(DT)
	return false

func point_at(p:Vector3) -> void:
	var i=s.hero.intent
	i.ray_from=p+Vector3(0,.5,3.)*s.hero.h
	i.ray=(p-i.ray_from).normalized()
	i.aim=p

func grab_at(foe,part:String) -> void:
	point_at(foe.rig.point(part))
	s.hero.intent.press("grab")
	s.hero.intent.release("grab")

func _tails() -> void:
	var me
	var foe=pair("raptor",75.,.85,1.)
	me=s.hero
	grab_at(foe,"tail_grip")
	ok(drive(foe,1.,func(_i): return me.state=="tug"),"R on the tail of something as big takes hold of it")
	var apart:=[0.]
	var fell:=drive(foe,5.,func(i):
		me.intent.down["brace"]=true
		foe.hunting=true
		foe.intent.move=Vector2(1,0)
		if me.state=="tug": apart[0]=maxf(apart[0],me.rig.point("hand_r").distance_to(foe.rig.point("tail_grip"))/me.h)
		me.intent.aim=me.position+me.dir3(me.facing.rotated(1.1 if (i/22)%2==0 else -1.1))*me.h*3.
		return foe.state=="fall")
	ok(fell and foe.hp<foe.max_hp,"digging in and hauling from side to side topples it")
	foe=pair("raptor",75.,.85,1.)
	me=s.hero
	grab_at(foe,"tail_grip")
	drive(foe,1.,func(_i): return me.state=="tug")
	me.intent.press("kick")
	var swung:=drive(foe,1.5,func(_i): return me.spin>.8)
	ok(swung and foe.holder==me and me.hold_kind=="tail" and me.rig.point("hand_r").distance_to(foe.rig.point("tail_grip"))<.35*me.h,"holding the right button swings it by the tail, hands on the tail")
	me.intent.release("kick")
	var from:Vector2=foe.at()
	drive(foe,1.5,Callable())
	ok(foe.holder==null and foe.at().distance_to(from)>1.*me.h and foe.hp<foe.max_hp,"letting go throws it (%.1f heights)" % (foe.at().distance_to(from)/me.h))
	foe=pair("rex",1200.,.8,1.)
	me=s.hero
	grab_at(foe,"tail_grip")
	drive(foe,1.,func(_i): return me.state in ["tug","climb"])
	me.intent.press("kick")
	drive(foe,1.,Callable())
	ok(foe.holder==null,"one far too heavy cannot be swung")

func _climbing() -> void:
	var foe=pair("rex",4700.,.9,-1.)
	var me=s.hero
	grab_at(foe,"neck")
	ok(not drive(foe,1.2,func(_i): return me.state=="climb"),"nobody gets on from right in front of the jaws")
	var zones:=[]
	for part in ["foot_r","chest","neck"]:
		foe=pair("rex",4700.,.05,1.,.45)
		me=s.hero
		grab_at(foe,part)
		drive(foe,1.5,func(_i): return me.state=="climb")
		zones.append(me.climb_zone() if me.state=="climb" else me.state)
	ok(zones[0] in ["ankle","leg"] and zones[1] in ["waist","back"] and zones[2] in ["back","neck","head"] and zones[1]!=zones[2],"the cursor picks where to cling: %s" % [zones])
	# On open ground: a tree in the way would scrape the giant off.
	for k in 40:
		foe=pair("rex",4700.,.05,1.,.45)
		var way:Vector2=foe.at()+foe.facing*3.5*foe.h
		if not s.world.near(way,4.5*foe.h).any(func(t): return not t.soft and absf(t.at.y-way.y)<t.r+1.1*foe.h): break
	me=s.hero
	grab_at(foe,"foot_r")
	drive(foe,1.5,func(_i): return me.state=="climb")
	ok(drive(foe,8.,func(_i):
		me.intent.down["brace"]=true
		foe.hunting=true
		foe.intent.move=Vector2(1,0)
		return foe.state=="fall"),"hanging on to a walking leg with Q trips it")

func _small() -> void:
	var foe=pair("raptor",75.,1.05,-1.)
	var me=s.hero
	var heavy:float=foe.mass
	me.intent.press("kick")
	me.intent.release("kick")
	drive(foe,.6,Callable())
	ok(foe.hp<foe.max_hp and foe.mass<heavy,"a kick lands and costs the animal weight (%.0f to %.0f kg)" % [heavy,foe.mass])
	foe=pair("compsognathus",150.,1.6,1.)
	me=s.hero
	ok(drive(foe,2.,func(_i):
		me.intent.move=Vector2(1,0)
		return not foe.alive()) and foe.flat,"something ten times lighter is trodden flat")
	me.intent.clear()
	begin({"fresh":true,"chapter":2,"mass":12.},false)
	var compy=s.beasts.filter(func(b): return b.kind=="compsognathus")[0]
	me=s.hero
	me.position=compy.position+Vector3(1.2*me.h,0,0)
	run(.5,func(): return false)
	compy.hurt_by(me,compy.max_hp*.6,Vector2.LEFT)
	var near:float=compy.at().distance_to(me.at())
	run(2.5,func(): return false)
	ok(compy.at().distance_to(me.at())>near+1.5*me.h,"a badly hurt compy runs away (%.1f heights)" % (compy.at().distance_to(me.at())/me.h))

func _defeat() -> void:
	begin({"fresh":true,"chapter":3,"mass":60.},false)
	s.hero.hurt_by(null,999.,Vector2.RIGHT)
	ok(run(12.,func(): return s.hero.alive())>0. and s.hero.mass>=s.CHAPTERS[3].floor and s.chapter==3,"after a defeat the giant gets up in the same chapter at %.0f kg" % s.hero.mass)

func _boss() -> void:
	begin({"fresh":true,"chapter":5,"mass":5200.,"seed":4})
	var t:=run(330.,func(): return s.chapter==6)
	ok(t>15.,"the tyrannosaur can be beaten (%.0f s, %d defeats)" % [t,s.defeats])
	begin({"fresh":true,"chapter":6,"mass":6800.,"seed":5})
	var climbed:=[false]
	var fell:=[false]
	t=run(420.,func():
		if s.hero.state=="climb": climbed[0]=true
		for b in s.beasts:
			if b.kind=="brachiosaurus" and b.lying(): fell[0]=true
		return s.result=="won")
	ok(t>40. and climbed[0] and fell[0],"the brachiosaurus is climbed, toppled and beaten (%.0f s, %d defeats)" % [t,s.defeats])
	run(6.,func(): return s.hud.card_open)
	ok(s.hud.card_open,"the end card opens")
	s.roam_on()
	ok(s.playing and not s.hud.card_open,"the forest stays open afterwards")

func _saving() -> void:
	s.save_path="user://jurassic_test.save"
	begin({"fresh":true,"chapter":2,"mass":14.},false)
	for b in s.targets(): b.hurt_by(s.hero,999.,Vector2.RIGHT)
	run(8.,func(): return s.chapter==3)
	begin({},false)
	ok(s.chapter==3 and s.hero.mass>13. and s.beasts.all(func(b): return b.kind!="compsognathus" or b.get_meta("role")==""),"the next session continues at chapter 3 with %.0f kg" % s.hero.mass)
	DirAccess.remove_absolute(s.save_path)
	s.save_path=""

func _keys() -> void:
	begin({"fresh":true},false)
	run(1.,func(): return false)
	tap(KEY_ENTER)
	await process_frame
	ok(s.scene=="" and s.lesson==0 and s.hero.mass<.45,"Enter skips the opening")
	run(1.5,func(): return s.hero.state=="move")
	var from:Vector2=s.hero.at()
	key(KEY_W,true)
	run(1.2,func(): return false)
	key(KEY_W,false)
	ok(s.hero.at().y<from.y-.05,"W walks into the picture (%.2f m)" % (from.y-s.hero.at().y))
	key(KEY_E,true)
	await process_frame
	ok(run(.5,func(): return s.hero.state=="dive")>0.,"E dives")
	key(KEY_E,false)
	run(2.5,func(): return s.hero.state=="move")
	for b in [MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_LEFT]:
		run(1.,func(): return s.hero.state=="move")
		var e:=InputEventMouseButton.new()
		e.button_index=b
		e.pressed=true
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
		var want:="kick" if b==MOUSE_BUTTON_RIGHT else "punch"
		ok(run(.4,func(): return s.hero.state==want)>0.,"the %s button is a %s" % ["right" if want=="kick" else "left",want])
		e=e.duplicate()
		e.pressed=false
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await process_frame
	run(1.5,func(): return s.hero.state=="move")
	tap(KEY_TAB)
	await process_frame
	ok(s.hud.growth_open() and not s.playing,"Tab opens the growth nodes and stops the fight")
	s.growth.totals.wood=30.
	s.hud.node_bought.emit("reach_1")
	ok(s.hero.arm>1.05,"an opened node works at once")
	tap(KEY_TAB)
	await process_frame
	ok(s.playing and not s.hud.growth_open(),"Tab closes them")
	tap(KEY_ESCAPE)
	await process_frame
	ok(not s.playing and s.hud.menu.visible,"Esc pauses")
	tap(KEY_ESCAPE)
	await process_frame
	ok(s.playing,"Esc again carries on")
