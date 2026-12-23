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
	_opening()
	_eating()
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
	s._wear()
	ok(s.hero.mass<before and s.hero.mass>before*.8,"being hit chips off some weight (%.1f to %.1f kg)" % [before,s.hero.mass])
	s.hero.position=Vector3(0,0,60.)
	run(6.,func(): return false)
	ok(s._near_food(11.,.1,1.)>=4,"food turns up around the giant wherever it is")
	var rat=s.beasts.filter(func(b): return b.kind=="repenomamus")[0]
	rat.position=s.hero.position+Vector3(1.,0,0)
	rat.hurt_by(s.hero,999.,Vector2.RIGHT)
	var kills:int=s.kills
	ok(run(6.,func(): return s.kills>kills)>0. and s.game.props.any(func(p): return p.material=="protein" and not p.gone),"a beaten animal leaves meat")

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
	key(KEY_SPACE,true)
	await process_frame
	ok(run(.5,func(): return s.hero.state=="dive")>0.,"space dives")
	key(KEY_SPACE,false)
	run(2.5,func(): return false)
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
