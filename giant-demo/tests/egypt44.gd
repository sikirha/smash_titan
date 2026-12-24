extends SceneTree
# 이집트 시대 한 판: 몸 크기, 사슬과 감독관의 눈길, 피라미드 돌 빼기, 전갈의 독침, 코브라 휘두르기, 신전, 석상, 스핑크스의 보석과 합체, 부활, 저장, 시대 이동.
const DT := 1./60.
const SAVE := "user://test_egypt.save"

# Sits in for the player, so that the mouse does not aim.
class Idle extends RefCounted:
	func step(_dt:float) -> void: pass

var s
var failures := 0

func ok(pass_:bool,text:String) -> void:
	print("PASS " if pass_ else "FAIL ",text)
	if not pass_: failures+=1

func _initialize() -> void:
	s=load("res://egypt.tscn").instantiate()
	s.save_path=""
	s.growth.save_path=""
	root.add_child(s)
	_all.call_deferred()

# Steps until `stop` is true; returns the seconds it took or -1.
func run(time:float,stop:=Callable()) -> float:
	var t:=0.
	while t<time:
		s._physics_process(DT)
		t+=DT
		if stop.is_valid() and stop.call(): return t
	return -1.

func begin(c:Dictionary) -> void:
	s.pilot=null
	s.start(c)
	s.pilot=Idle.new()

func _all() -> void:
	await process_frame
	s.set_physics_process(false)
	_bodies()
	_opening()
	_slave()
	_pyramid()
	_scorpion()
	_cobra()
	_temple()
	_gods()
	_sphinx()
	_defeat()
	_saving()
	print("failures=",failures)
	quit(failures)

# Everybody but `keep` goes far away, and the giant stands on empty sand.
func alone(keep,at:=Vector3(60,0,72)) -> void:
	for b in s.beasts: if b!=keep: b.position=Vector3(-20.*(s.beasts.find(b)+1),0,330)
	for p in s.people.list: p.at=Vector2(-150.+p.i%20,250.+p.i/20)
	s.hero.position=at
	s.hero.enter("move")
	s.hero.vel=Vector2.ZERO

func kind(name:String):
	var best=null
	for b in s.beasts: if b.kind==name and (best==null or b.mass>best.mass): best=b
	return best

func _bodies() -> void:
	begin({"fresh":true,"skip":true})
	var real:={"overseer":[1.8,2.2],"guard":[1.6,2.],"chariot":[2.1,2.8],"scorpion":[3.2,4.],"cobra":[5.5,6.5],"anubis":[9.,10.],"horus":[9.2,10.4],"sphinx":[15.5,18.5]}
	for name in real:
		var b=kind(name)
		if b==null:
			ok(false,name+" is missing")
			continue
		if "far" in b.rig: b.rig.far=false
		b.rig.sync(b,DT)
		var head:float=b.rig.point("head").y
		ok(b.h>real[name][0] and b.h<real[name][1] and head>.05*b.h and head<1.2*b.h,"%s stands %.2f m tall, head at %.2f" % [name,b.h,head])
	ok(absf(s.hero.h-1.8)<.03,"the giant wakes %.2f m tall" % s.hero.h)
	ok(s.people.alive_count()==s.people.FOLK and s.world.grid.size()>250,"%d people, a pyramid of %d stones" % [s.people.alive_count(),s.world.grid.size()])

func _opening() -> void:
	begin({"fresh":true,"seed":5})
	ok(s.scene=="asleep" and s.chained,"it wakes on a chain")
	ok(run(18.,func(): return s.scene=="" and s.lesson==0)>0. and not s.locked,"control returns with the first lesson")
	begin({"fresh":true})
	s.skip_scene()
	ok(run(3.,func(): return s.hero.state=="move" and s.lesson==0)>0.,"the opening can be skipped")

func _slave() -> void:
	begin({"fresh":true,"skip":true})
	var me=s.hero
	run(8.,func():
		me.intent.move=Vector2(1,0)
		return false)
	ok(me.at().distance_to(s.POST)<s.LEASH+.1,"the chain holds at %.1f m" % me.at().distance_to(s.POST))
	begin({"fresh":true,"skip":true})
	me=s.hero
	ok(run(12.,func(): return s.gazing>=1.)>0. and s.cone.visible,"the overseer stops and looks")
	run(1.)
	ok(s.caught==0,"standing still is safe")
	ok(run(12.,func():
		me.intent.move=Vector2.from_angle(s.stats.time*2.)
		return s.caught>0)>0.,"moving in his sight is not")
	begin({"fresh":true,"skip":true})
	me=s.hero
	var before:float=me.prime
	for i in 60:
		if s.lesson!=0: break
		var best=null
		for p in s.game.props:
			if p.has_meta("good") and not p.gone and Vector2(p.position.x,p.position.z).length()<s.LEASH and (best==null or p.position.distance_to(me.position)<best.position.distance_to(me.position)): best=p
		if best!=null: me.position=Vector3(best.position.x,0,best.position.z+.4)
		run(.2)
		me.intent.tap("eat")
		run(.6)
	ok(s.lesson==1 and me.prime>before,"stolen bread makes it %.0f kg heavier" % (me.prime-before))
	run(6.,func():
		if int(s.stats.time*60.)%8==0: me.intent.tap("punch")
		return s.lesson>=2)
	ok(s.lesson==2 and not s.chained and not s.chain_mm.visible,"the chain snaps")

func _pyramid() -> void:
	begin({"fresh":true,"chapter":3,"mass":11000.})
	alone(null)
	var me=s.hero
	var t:Dictionary=s.world.grid[Vector3i(0,8,15)]
	me.position=Vector3(t.at.x,0,t.at.y+t.half.y+.5*me.h)
	me.facing=Vector2(0,-1)
	me.look=me.facing
	me.intent.aim=Vector3(t.at.x,1.5,t.at.y)
	run(.1)
	ok(s.reach_part.contains("돌"),"the hint offers the stone: "+s.reach_part)
	me.intent.tap("grab")
	run(1.2,func(): return me.state=="hold")
	ok(me.carry!=null and t.down,"R pulls a stone out at %.1f m" % me.h)
	run(4.)
	var fallen:int=s.world.grid.values().filter(func(b): return b.down).size()
	ok(fallen>=5 and fallen<120,"and %d stones come down in all" % fallen)
	begin({"fresh":true,"chapter":2,"mass":3000.})
	ok(s.world.ruin()==0. and not t.down,"a new run rebuilds the pyramid")

func _scorpion() -> void:
	begin({"fresh":true,"chapter":3,"mass":14000.})
	var foe=kind("scorpion")
	alone(foe)
	run(.2)
	var me=s.hero
	s.mind_of(foe).calm=true
	foe.grace=0.
	foe.position=me.position+Vector3(0,0,-.9*foe.h)
	foe.facing=Vector2(0,1)
	foe.intent.aim=me.position
	foe.begin("sting")
	ok(foe.state=="windup" and not s.game.stomp_marks.is_empty(),"a red circle marks the sting")
	me.position+=Vector3(0,0,3.*foe.h)
	ok(run(3.,func(): return foe.stuck)>0. and foe.state=="hurt","a miss leaves it stuck in the sand")
	run(5.)
	ok(not foe.stuck,"for a while")

func _cobra() -> void:
	begin({"fresh":true,"chapter":4,"mass":24000.})
	var foe=kind("cobra")
	var hut:={}
	for t in s.world.things:
		if t.has("home") and not t.has("goal") and t.fall<0. and t.tough<2.7: hut=t
	alone(foe,Vector3(hut.at.x+11.,0,hut.at.y))
	var me=s.hero
	me.facing=Vector2(1,0)
	foe.position=me.position+Vector3(.5*me.h,0,0)
	me.take(foe)
	me.hold_kind="tail"
	ok(foe.swung() and foe.reach_out()>10.,"held by the tail the cobra is a %.0f m whip" % foe.reach_out())
	var before:int=s.world.collapsed
	me.intent.tap("kick")
	run(6.,func():
		me.intent.down["kick"]=true
		return s.world.collapsed>before+1)
	ok(s.world.collapsed>before,"and brings %d houses down" % (s.world.collapsed-before))

func _temple() -> void:
	begin({"fresh":true,"chapter":5,"mass":45000.})
	run(.1)
	ok(s.targets().size()==6 and s.ready_told,"two pylons and four obelisks")
	ok(s.people.evacuating,"the people flee into the temple")
	for m in s.targets(): s.world.hurt(m.thing,99.,Vector2.UP,s.hero)
	ok(run(9.,func(): return s.chapter==6)>0.,"the temple falls")

func _gods() -> void:
	begin({"fresh":true,"chapter":6,"mass":66000.})
	ok(run(3.,func(): return s.scene=="gods")>0.,"the statues wake")
	ok(run(6.,func(): return s.scene=="")>0. and not s.mind_of(kind("anubis")).calm and s.mind_of(kind("horus")).calm,"Anubis comes first")
	var foe=kind("horus")
	alone(foe,Vector3(20,0,60))
	var me=s.hero
	foe.position=me.position+Vector3(0,0,-18)
	foe.enter("move")
	foe.special()
	ok(foe.state=="soar" and run(2.,func(): return foe.lift>1.5*foe.h)>0.,"Horus flies")
	var hp:float=me.hp
	run(3.,func():
		me.position.x+=me.top_speed()*DT
		return foe.state=="hurt")
	ok(foe.state=="hurt" and me.hp>hp-2.,"its dive misses a running giant")
	kind("anubis").hurt_by(me,9999.,Vector2.UP)
	run(1.)
	ok(not s.mind_of(foe).calm,"and it joins once Anubis is down")

func _sphinx() -> void:
	begin({"fresh":true,"chapter":7,"mass":70000.})
	var boss=s.role("boss")
	run(1.)
	ok(boss.asleep and s.mind_of(boss).calm,"the sphinx sleeps until the giant has grown")
	begin({"fresh":true,"chapter":7,"mass":125000.})
	boss=s.role("boss")
	ok(run(2.,func(): return s.scene=="awake")>0. and run(9.,func(): return s.scene=="" and not boss.asleep)>0.,"then it gets up")
	alone(boss,boss.position+Vector3(0,0,70))
	run(.6)
	boss.grace=0.
	boss.blow={"part":"legs","dir":Vector2.UP,"force":1.,"point":boss.chest_point()}
	var hp:float=boss.hp
	boss.hurt_by(s.hero,5.,Vector2.UP)
	var first:float=hp-boss.hp
	for i in 12: if boss.gem>0.: boss.battered(6.,Vector2.UP)
	ok(boss.gem<=0. and boss.state=="hurt","stones break the gem")
	hp=boss.hp
	boss.blow={"part":"legs","dir":Vector2.UP,"force":1.,"point":boss.chest_point()}
	boss.hurt_by(s.hero,5.,Vector2.UP)
	ok(hp-boss.hp>2.*first,"without it a blow takes %.1f instead of %.1f" % [hp-boss.hp,first])
	boss.hp=.4*boss.max_hp
	boss.enter("move")
	var tall:float=boss.h
	ok(run(4.,func(): return s.scene=="merge")>0.,"the Pharaoh steps in")
	ok(run(12.,func(): return s.scene=="")>0. and boss.merged and boss.gem>0. and boss.h>1.08*tall,"and the sphinx grows to %.1f m" % boss.h)
	boss.hurt_by(s.hero,9999.,Vector2.RIGHT)
	ok(run(20.,func(): return s.result=="won")>0.,"beating it ends the era")
	ok(run(8.,func(): return s.hud.card_open)>0.,"the end card opens")
	s.roam_on()
	run(1.)
	ok(s.free_roam and s.playing,"and the ruins stay open")

func _defeat() -> void:
	begin({"fresh":true,"chapter":4,"mass":22000.})
	var me=s.hero
	me.hurt_by(null,999.,Vector2.RIGHT)
	ok(not me.alive() and run(9.,func(): return me.alive() and me.state=="move")>0. and s.defeats==1 and s.chapter==4,"it gets up again in the same chapter")

func _saving() -> void:
	s.save_path=SAVE
	begin({"fresh":true,"chapter":3,"mass":9000.})
	s._save()
	begin({})
	ok(s.chapter==3 and absf(s.hero.prime-9000.)<1.,"a run resumes where it was")
	DirAccess.remove_absolute(SAVE)
	s.save_path=""
	ok(s.words.next_scene=="res://medieval.tscn","the Middle Ages come next")
	var before=load("res://iceage.tscn").instantiate()
	ok(before.words.next_scene=="res://egypt.tscn" and before.ERAS.any(func(e): return e.values().has("res://egypt.tscn")),"the Ice Age leads here, and the menu lists this era")
	before.free()
