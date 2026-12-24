extends SceneTree
# 중세 시대 한 판: 몸 크기, 시작 장면, 훔쳐 먹기, 경계, 사람 집어 던지기·먹기·밟기, 집 부수기·뽑아 던지기, 기사, 투석기, 성, 갑옷, 부활, 저장, 시대 이동.
const DT := 1./60.
const SAVE := "user://test_medieval.save"

# Sits in for the player, so that the mouse does not aim.
class Idle extends RefCounted:
	func step(_dt:float) -> void: pass

var s
var failures := 0

func ok(pass_:bool,text:String) -> void:
	print("PASS " if pass_ else "FAIL ",text)
	if not pass_: failures+=1

func _initialize() -> void:
	s=load("res://medieval.tscn").instantiate()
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
	_theft()
	_people()
	_houses()
	_soldiers()
	_siege()
	_castle()
	_armour()
	_defeat()
	_saving()
	print("failures=",failures)
	quit(failures)

func _bodies() -> void:
	begin({"fresh":true,"skip":true})
	var real:={"guard":[1.7,2.],"captain":[1.8,2.2],"knight":[2.2,2.7],"giant":[41.,44.]}
	var seen:=[]
	for b in s.beasts:
		if b.kind in seen: continue
		seen.append(b.kind)
		if "far" in b.rig: b.rig.far=false
		b.rig.sync(b,DT)
		var head:float=b.rig.point("head").y
		ok(b.h>real[b.kind][0] and b.h<real[b.kind][1] and head>.45*b.h and head<1.12*b.h,"%s stands %.2f m tall, head at %.2f" % [b.kind,b.h,head])
	ok(seen.size()==real.size(),"every fighter is in the town")
	ok(absf(s.hero.h-1.8)<.03,"the giant wakes %.2f m tall" % s.hero.h)
	ok(s.people.alive_count()==s.people.FOLK and s.world.buildings>150,"%d people, %d buildings" % [s.people.alive_count(),s.world.buildings])

func _opening() -> void:
	begin({"fresh":true,"seed":5})
	ok(s.scene=="asleep" and s.hero.lying(),"it sleeps in the market")
	ok(run(16.,func(): return s.scene=="" and s.lesson==0)>0. and not s.locked,"control returns with the first lesson")
	begin({"fresh":true})
	s.skip_scene()
	ok(run(3.,func(): return s.hero.state=="move" and s.lesson==0)>0.,"the opening can be skipped")

func _theft() -> void:
	begin({"fresh":true,"skip":true})
	var goods:Array=s.game.props.filter(func(p): return p.has_meta("good") and not p.gone)
	ok(goods.size()>30,"%d fruits lie on the stalls and trees" % goods.size())
	var me=s.hero
	var before:float=me.prime
	for i in 14:
		if s.lesson!=0: break
		var best=null
		for p in s.game.props:
			if p.has_meta("good") and not p.gone and (best==null or p.position.distance_to(me.position)<best.position.distance_to(me.position)): best=p
		if best==null: break
		me.position=Vector3(best.position.x,0,best.position.z)+(me.position-best.position).slide(Vector3.UP).normalized()*.4
		run(.3)
		me.intent.tap("eat")
		run(.6)
	ok(s.lesson==1 and me.prime>before,"stolen fruit ends the first lesson, %.0f kg heavier" % (me.prime-before))
	ok(s.people.heat>0.,"and the theft is noticed")
	begin({"fresh":true,"chapter":1,"mass":1500.})
	s.people.misdeed(s.hero.at(),30.)
	run(.5)
	ok(s.people.stars>=2 and s.status_text().contains("★★"),"a big misdeed lights the alarm")

# Puts one person right before the giant and everybody else out of its reach.
func victim(mass_:float,chapter:=3):
	begin({"fresh":true,"chapter":chapter,"mass":mass_})
	var me=s.hero
	for b in s.beasts.duplicate():
		if s._index(b.get_meta("role"))!=chapter: s._remove(b)
		else: b.position=Vector3(200,0,200)
	me.position=Vector3(150,0,60.)
	me.facing=Vector2(0,1)
	me.look=me.facing
	for p in s.people.list:
		if p.at.distance_to(me.at())<8.+3.*me.h: p.at=Vector2(-150.+p.i%20,150.+p.i/20)
	for p in s.game.props:
		if p.position.distance_to(me.position)<4.*me.h: p.gone=true
	var one=s.people.list[0]
	one.at=me.at()+me.facing*.42*me.h
	one.mood="cower"
	one.t=0.
	me.intent.aim=Vector3(one.at.x,.8,one.at.y)
	run(.15)
	return one

func _people() -> void:
	var one=victim(2400.)
	var me=s.hero
	ok(s.reach_part.contains("사람"),"the hint names the person in reach: "+s.reach_part)
	me.intent.tap("grab")
	run(1.2,func(): return me.state=="hold")
	ok(me.state=="hold" and one.mood=="held","R picks a person up")
	run(.4)
	me.intent.tap("grab")
	run(4.,func(): return me.carry==null and one.mood!="held")
	ok(me.carry==null and one.mood!="held","and R again throws them")
	run(3.)
	ok(one.at.distance_to(me.at())>1.5*me.h,"they land %.1f m away" % one.at.distance_to(me.at()))
	one=victim(2400.)
	me=s.hero
	var before:int=s.people.eaten
	var weight:float=me.prime
	me.intent.tap("eat")
	run(2.5)
	ok(s.people.eaten==before+1 and me.prime>weight,"F eats a person, +%.0f kg" % (me.prime-weight))
	one=victim(60000.)
	me=s.hero
	one.at=me.at()+me.facing*1.6*me.h
	before=s.people.trodden+s.people.eaten
	run(2.5,func():
		me.intent.move=(one.at-me.at()).normalized()
		return not s.people.up(one))
	ok(not s.people.up(one),"nobody stays standing under an 8 m giant")

func house(limit:float) -> Dictionary:
	for t in s.world.things:
		if t.has("home") and t.fall<0. and t.tough<limit and t.at.length()<80.: return t
	return {}

func _houses() -> void:
	begin({"fresh":true,"chapter":3,"mass":40000.})
	var me=s.hero
	var t:=house(4.4)
	me.position=Vector3(t.at.x,0,t.at.y)+Vector3(0,0,t.r+.55*me.h)
	me.facing=(t.at-me.at()).normalized()
	me.look=me.facing
	me.intent.aim=Vector3(t.at.x,2.,t.at.y)
	run(.1)
	ok(s.reach_part.contains("뽑아"),"the hint offers the house: "+s.reach_part)
	me.intent.tap("grab")
	run(1.2,func(): return me.state=="hold")
	ok(me.carry!=null and "wide" in me.carry and t.down,"R tears a house out at %.1f m" % me.h)
	var other:=house(4.4)
	me.position=Vector3(other.at.x,0,other.at.y+other.r+2.6*me.h)
	me.facing=Vector2(0,-1)
	me.look=me.facing
	me.intent.aim=Vector3(other.at.x,2.,other.at.y)
	run(.3)
	me.intent.tap("grab")
	var before:int=s.world.collapsed
	run(4.,func(): return s.world.collapsed>before)
	ok(s.world.collapsed>before,"thrown at another house, it brings that one down")
	ok(s.world.ruin()>0.,"the ruin counter moves: %.3f" % s.world.ruin())
	begin({"fresh":true,"chapter":2,"mass":2400.})
	ok(s.world.ruin()==0.,"a new run rebuilds the town")
	t=house(9.)
	ok(not s.world.hurt(t,.2,Vector2.UP,s.hero) and t.fall<0.,"a light blow does not fell a house")

func _soldiers() -> void:
	begin({"fresh":true,"chapter":2,"mass":6400.})
	var me=s.hero
	var foe=null
	for b in s.beasts.duplicate():
		if foe==null and b.kind=="knight": foe=b
		elif s._index(b.get_meta("role"))==2: b.position=Vector3(200,0,200)
	me.position=Vector3(150,0,60)
	foe.position=Vector3(150+4.*foe.h,0,60)
	me.facing=Vector2.RIGHT
	me.look=me.facing
	foe.facing=Vector2.LEFT
	foe.intent.aim=me.position
	s.mind_of(foe).calm=true
	foe.begin("charge")
	var hp:float=me.hp
	run(4.,func():
		return me.hp<hp-4.)
	ok(me.hp<hp-4.,"the lance goes home: %.1f" % (hp-me.hp))
	run(3.)
	me.position=Vector3(150,0,60)
	me.enter("move")
	me.vel=Vector2.ZERO
	foe.enter("move")
	foe.vel=Vector2.ZERO
	foe.position=Vector3(150+4.*foe.h,0,60)
	foe.facing=Vector2.LEFT
	me.facing=Vector2.RIGHT
	me.look=me.facing
	hp=me.hp
	var full_:float=hp
	foe.begin("charge")
	run(3.,func():
		me.intent.aim=foe.position
		me.intent.down["brace"]=true
		return false)
	ok(full_-me.hp<4.,"a guard held with Q takes the lance: %.1f" % (full_-me.hp))

func _siege() -> void:
	begin({"fresh":true,"chapter":3,"mass":60000.})
	ok(s.targets().size()==3,"three trebuchets stand before the castle")
	var me=s.hero
	run(14.,func(): return not s.world.boulders.is_empty())
	ok(not s.world.boulders.is_empty() and not s.game.stomp_marks.is_empty(),"they throw, and a red circle warns")
	for m in s.targets(): s.world.hurt(m.thing,99.,Vector2.UP,me)
	ok(run(8.,func(): return s.chapter==4)>0.,"breaking them ends the chapter")
	run(1.)
	ok(s.people.evacuating,"and the town flees to the castle")

func _castle() -> void:
	begin({"fresh":true,"chapter":4,"mass":340000.})
	run(.1)
	ok(s.targets().size()==5 and s.ready_told,"four towers and the gate")
	for m in s.targets(): s.world.hurt(m.thing,99.,Vector2.UP,s.hero)
	run(.5)
	ok(s.castle_broken(),"the gate is down")
	ok(run(8.,func(): return s.chapter==5)>0.,"the castle falls")

func _armour() -> void:
	begin({"fresh":true,"chapter":5,"mass":900000.})
	var boss=s.role("boss")
	run(1.)
	ok(s.mind_of(boss).calm and boss.asleep,"the guardian sleeps until the giant has grown")
	var hp:float=boss.hp
	boss.hurt_by(s.hero,20.,Vector2.UP)
	ok(boss.hp==hp,"and cannot be hurt asleep")
	begin({"fresh":true,"chapter":5,"mass":1800000.})
	boss=s.role("boss")
	ok(run(2.,func(): return s.scene=="awake")>0.,"then it wakes")
	ok(run(8.,func(): return s.scene=="")>0. and not s.mind_of(boss).calm,"and comes")
	run(.6)
	boss.grace=0.
	boss.blow={"part":"head","dir":Vector2.UP,"force":1.,"point":boss.chest_point()}
	hp=boss.hp
	boss.hurt_by(s.hero,5.,Vector2.UP)
	var first:float=hp-boss.hp
	boss.hurt_by(s.hero,5.,Vector2.UP)
	ok(boss.plate.head<=0. and not boss.rig.plates.head[0].visible,"the helmet comes off")
	hp=boss.hp
	boss.hurt_by(s.hero,5.,Vector2.UP)
	ok(hp-boss.hp>2.*first,"bare skin takes %.1f instead of %.1f" % [hp-boss.hp,first])
	boss.hurt_by(s.hero,9999.,Vector2.RIGHT)
	ok(run(20.,func(): return s.result=="won")>0.,"beating it ends the era")
	ok(run(8.,func(): return s.hud.card_open)>0.,"the end card opens")
	s.roam_on()
	run(1.)
	ok(s.free_roam and s.playing,"and the ruins stay open")

func _defeat() -> void:
	begin({"fresh":true,"chapter":3,"mass":30000.})
	var me=s.hero
	me.hurt_by(null,999.,Vector2.RIGHT)
	ok(not me.alive() and run(9.,func(): return me.alive() and me.state=="move")>0. and s.defeats==1,"it gets up again after a defeat")
	ok(s.people.list.filter(func(p): return p.job!="folk" and p.wait>8.).size()>30,"and the garrison holds its fire for a while")
	ok(s.chapter==3 and me.prime>27000.,"in the same chapter, with nearly all its weight")

func _saving() -> void:
	s.save_path=SAVE
	begin({"fresh":true,"chapter":3,"mass":20000.})
	s._save()
	begin({})
	ok(s.chapter==3 and absf(s.hero.prime-20000.)<1.,"a run resumes where it was")
	DirAccess.remove_absolute(SAVE)
	s.save_path=""
	var before=load("res://iceage.tscn").instantiate()
	ok(before.words.next_scene=="res://egypt.tscn","the Ice Age leads to Egypt, which leads here")
	ok(before.ERAS.any(func(e): return e.values().has("res://medieval.tscn")),"and the menu lists this era")
	before.free()
