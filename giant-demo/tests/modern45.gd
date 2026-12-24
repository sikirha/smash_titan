extends SceneTree
# 현대 시대 한 판: 빙하, 뽑아 들기, 전차·헬기 줄·전투기·미사일, 마천루, 거대 로봇, 1 km와 핵, 부활, 저장, 시대 이동.
const DT := 1./60.
const SAVE := "user://test_modern.save"

# Sits in for the player, so that the mouse does not aim.
class Idle extends RefCounted:
	func step(_dt:float) -> void: pass

var s
var failures := 0

func ok(pass_:bool,text:String) -> void:
	print("PASS " if pass_ else "FAIL ",text)
	if not pass_: failures+=1

func _initialize() -> void:
	s=load("res://modern.tscn").instantiate()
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
	_city()
	_opening()
	_ice()
	_uproot()
	_tanks()
	_cables()
	_jets()
	_circles()
	_towers()
	_robot()
	_nuke()
	_defeat()
	_saving()
	print("failures=",failures)
	quit(failures)

# Nobody but what the test sends, on the empty quay.
func alone(at:=Vector3(0,0,830)) -> void:
	s.army.clear()
	for k in s.Army.NAMES: s.army.back[k]=999.
	s.hero.position=at
	s.hero.enter("move")
	s.hero.vel=Vector2.ZERO
	s.hero.facing=Vector2(0,-1)
	s.hero.look=s.hero.facing

func put(kind:String,off:Vector3):
	var u=s.army.send(kind)
	u.position=s.hero.position+off
	u.state="stand"
	u.wait=99.
	s.army._show(u)
	return u

func _city() -> void:
	begin({"fresh":true,"skip":true})
	ok(absf(s.hero.h-50.)<.5,"the giant wakes %.1f m tall: this time nothing was worn off" % s.hero.h)
	ok(s.world.things.size()>3000 and s.world.buildings>2500,"%d things stand in the city" % s.world.things.size())
	var boss=s.role("boss")
	ok(boss.h>560. and boss.h<620. and boss.asleep,"the robot sleeps in its yard, %.0f m tall" % boss.h)
	boss.rig.sync(boss,DT)
	ok(absf(boss.rig.point("head").y/boss.h-.95)<.15,"with its head at %.0f m" % boss.rig.point("head").y)
	ok(s.world.ground(Vector3(0,0,985))<-10. and s.world.ground(Vector3(0,0,800))==0.,"the sea is deeper than the quay")
	var z:float=s.world.trains[0].thing.at.y
	run(2.)
	ok(absf(s.world.trains[0].thing.at.y-z)>20.,"trains run")

func _opening() -> void:
	begin({"fresh":true})
	ok(s.scene=="asleep","the story opens on the city")
	ok(run(16.,func(): return s.scene=="" and s.lesson==0)>0. and not s.locked,"control returns inside the ice")
	begin({"fresh":true})
	s.skip_scene()
	ok(s.scene=="" and s.lesson==0,"the opening can be skipped")

func _ice() -> void:
	begin({"fresh":true,"skip":true})
	var me=s.hero
	var at:Vector2=me.at()
	run(1.,func():
		me.intent.move=Vector2(0,-1)
		return false)
	ok(me.at().distance_to(at)<.5 and s.frozen(),"the ice holds")
	run(6.,func():
		if int(s.stats.time*60.)%8==0: me.intent.tap("punch")
		return s.lesson>=1)
	ok(s.lesson==1 and not s.frozen(),"eight blows break it")
	run(6.,func():
		me.intent.move=Vector2(0,-1)
		return false)
	ok(at.y-me.at().y>150.,"and the giant walks ashore")

func _uproot() -> void:
	begin({"fresh":true,"chapter":1,"mass":1.0e7})
	alone()
	var me=s.hero
	var ship:={}
	for t in s.world.things: if t.kind=="ship" and t.at.x>400. and t.at.y<1000.: ship=t
	me.position=Vector3(ship.at.x,0,ship.at.y-ship.half.x-.35*me.h)
	me.intent.aim=Vector3(ship.at.x,10,ship.at.y)
	me.facing=Vector2(0,1)
	run(.1)
	ok(s.reach_part.contains("뽑아"),"the hint offers the ship: "+s.reach_part)
	me.intent.tap("grab")
	run(1.2,func(): return me.state=="hold")
	ok(me.carry!=null and ship.down,"R lifts a ship")

func _tanks() -> void:
	begin({"fresh":true,"chapter":1,"mass":6.0e6})
	run(3.)
	ok(s.targets().size()==8 and s.army.goals().is_empty(),"tanks wait until the giant has grown")
	begin({"fresh":true,"chapter":1,"mass":1.4e7})
	ok(run(4.,func(): return s.army.goals().size()>=2)>0.,"then they roll in")
	var me=s.hero
	alone()
	var u=put("tank",Vector3(0,0,-.45*me.h))
	me.intent.aim=u.position
	run(.1)
	ok(s.reach_part.contains("전차"),"a tank can be taken: "+s.reach_part)
	me.intent.tap("grab")
	run(1.2,func(): return me.state=="hold")
	ok(me.state=="hold" and s.army.units.is_empty(),"R picks it up")
	var p=me.carry
	me.intent.tap("grab")
	ok(run(5.,func(): return p.gone)>0.,"and it blows up where it lands")
	alone()
	u=put("tank",Vector3(8,0,-.9*me.h))
	run(4.,func():
		me.intent.move=(u.at()-me.at()).normalized()
		return not u.alive())
	ok(not u.alive(),"a tank underfoot is scrap")

func _cables() -> void:
	begin({"fresh":true,"chapter":2,"mass":3.0e7})
	alone()
	var me=s.hero
	var a=put("heli",Vector3(-1.5*me.h,.85*me.h,-.4*me.h))
	var b=put("heli",Vector3(1.5*me.h,.85*me.h,-.4*me.h))
	run(.05)
	s.army._tie(a)
	s.army._tie(b)
	run(.1)
	ok(s.army.ropes.size()==2 and s.army.drag()<.8,"two cables slow the giant to %.0f %%" % (s.army.drag()*100.))
	run(1.5,func():
		me.intent.down["brace"]=true
		return not a.alive())
	me.intent.clear()
	ok(not a.alive() and not b.alive(),"Q brings both helicopters down")
	run(.2)
	ok(s.army.ropes.is_empty(),"and the cables are gone")

func _jets() -> void:
	begin({"fresh":true,"chapter":3,"mass":1.0e8})
	alone()
	var me=s.hero
	var hp:float=me.hp
	for brace in [false,true]:
		var u=put("jet",Vector3(0,.7*me.h,-4.*me.h))
		u.state="come"
		u.low=true
		u.yaw=0.
		run(3.,func():
			me.intent.down["brace"]=brace
			return u.done)
		if brace: ok(not u.alive() and me.hp>hp-9.,"a low jet breaks on a braced giant")
		else: ok(u.alive() and me.hp<hp,"and hits one that does nothing")
		alone()

func _circles() -> void:
	begin({"fresh":true,"chapter":3,"mass":1.0e8})
	alone()
	var me=s.hero
	run(.1)
	var hp:float=me.hp
	s.army.drop(me.at(),.3*me.h,1.5,8.,me.position+Vector3(0,900,-900))
	ok(s.game.stomp_marks.size()==1,"a red circle marks where a missile lands")
	run(2.,func():
		me.intent.move=Vector2(1,0)
		return false)
	ok(me.hp>=hp-.1,"whoever leaves it is safe")
	me.intent.clear()
	run(1.)
	hp=me.hp
	s.army.drop(me.at(),.3*me.h,1.2,8.,me.position+Vector3(0,900,-900))
	run(1.6)
	ok(me.hp<hp-3.,"whoever stays loses %.1f" % (hp-me.hp))

func _towers() -> void:
	begin({"fresh":true,"chapter":4,"mass":5.0e8})
	alone()
	run(.1)
	ok(s.targets().size()==5 and s.ready_told,"five towers to bring down")
	for m in s.targets(): s.world.hurt(m.thing,99.,Vector2.UP,s.hero)
	ok(run(9.,func(): return s.chapter==5)>0.,"they fall")

func _robot() -> void:
	begin({"fresh":true,"chapter":5,"mass":6.0e8})
	run(1.)
	var foe=s.role("boss")
	ok(foe.asleep and s.mind_of(foe).calm,"the robot waits for a rival of its size")
	begin({"fresh":true,"chapter":5,"mass":2.0e9})
	foe=s.role("boss")
	ok(run(2.,func(): return s.scene=="awake")>0. and run(9.,func(): return s.scene=="" and not foe.asleep)>0.,"then it wakes")
	alone(Vector3(-200,0,-1500))
	s.mind_of(foe).calm=true
	var me=s.hero
	foe.position=me.position+Vector3(0,0,-2.2*foe.h)
	foe.enter("move")
	foe.use("volley")
	ok(run(2.,func(): return s.army.falls.size()>=5)>0.,"it fires a volley into red circles")
	run(4.)
	foe.enter("move")
	foe.use("ray")
	ok(run(3.,func(): return foe.rig.ray.visible)>0.,"its chest shoots a beam")
	run(4.)
	ok(foe.state=="move","which ends")
	foe.grace=0.
	foe.asleep=false
	var before:int=foe.covered()
	for i in 12:
		foe.blow={"part":"chest","dir":Vector2.UP,"force":1.,"point":foe.chest_point()}
		if foe.plate.chest>0.: foe.hurt_by(me,3.,Vector2.UP)
	ok(foe.covered()==before-1,"blows on one place knock the plate off")
	foe.grace=0.
	foe.hurt_by(me,9999.,Vector2.UP)
	ok(run(9.,func(): return s.chapter==6)>0.,"it can be beaten")

func _nuke() -> void:
	begin({"fresh":true,"chapter":6,"mass":7.0e9})
	run(1.)
	ok(s.scene=="" and s.result=="","nothing happens short of a kilometre")
	begin({"fresh":true,"chapter":6,"mass":1.0e10})
	ok(run(2.,func(): return s.scene=="nuke")>0.,"at %.0f m the last weapon is called" % s.hero.h)
	ok(run(30.,func(): return s.result=="won")>0.,"the light ends the era")
	ok(s.world.things.all(func(t): return t.down),"nothing is left standing")
	ok(run(4.,func(): return s.hud.card_open)>0. and not s.hero.rig.visible,"the end card opens")
	ok(s.words.next_scene=="res://jurassic.tscn","and the story is back in the Jurassic")
	s.roam_on()
	run(1.)
	ok(s.free_roam and s.playing and s.hero.rig.visible and s.world.ruin()<.2,"or a new city, a kilometre tall")
	begin({"fresh":true,"chapter":6,"mass":1.0e10})
	run(2.,func(): return s.scene=="nuke")
	s.skip_scene()
	ok(s.result=="won","the ending can be skipped")

func _defeat() -> void:
	begin({"fresh":true,"chapter":3,"mass":1.0e8})
	var me=s.hero
	run(3.)
	me.grace=0.
	me.hurt_by(null,999.,Vector2.RIGHT)
	ok(not me.alive() and run(9.,func(): return me.alive() and me.state=="move")>0. and s.defeats==1 and s.chapter==3,"it gets up again in the same chapter")

func _saving() -> void:
	s.save_path=SAVE
	begin({"fresh":true,"chapter":3,"mass":9.0e7})
	s._save()
	begin({})
	ok(s.chapter==3 and absf(s.hero.prime/9.0e7-1.)<.01,"a run resumes where it was")
	DirAccess.remove_absolute(SAVE)
	s.save_path=""
	var before=load("res://medieval.tscn").instantiate()
	ok(before.words.next_scene=="res://modern.tscn" and before.ERAS.any(func(e): return e.values().has("res://modern.tscn")),"the Middle Ages lead here, and the menu lists this era")
	before.free()
