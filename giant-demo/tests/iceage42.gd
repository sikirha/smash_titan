extends SceneTree
# 선사 시대 한 판: 몸 크기, 시작 장면, 힘겨루기, 매달리는 스밀로돈, 바위에 박는 코뿔소, 테러버드, 창·불·함정, 북, 부활, 보스, 저장, 시대 이동.
const DT := 1./60.
const SAVE := "user://test_iceage.save"

# Sits in for the player, so that the mouse does not aim.
class Idle extends RefCounted:
	func step(_dt:float) -> void: pass

var s
var failures := 0

func ok(pass_:bool,text:String) -> void:
	print("PASS " if pass_ else "FAIL ",text)
	if not pass_: failures+=1

func _initialize() -> void:
	s=load("res://iceage.tscn").instantiate()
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

func begin(c:Dictionary,bot:=false) -> void:
	s.auto_play=bot
	s.pilot=null
	s.start(c)
	if not bot: s.pilot=Idle.new()

func _all() -> void:
	await process_frame
	s.set_physics_process(false)
	_bodies()
	_opening()
	_contest()
	_cling()
	_crash()
	_birds()
	_people()
	_pits()
	_drums()
	_defeat()
	_boss()
	_saving()
	print("failures=",failures)
	quit(failures)

func _bodies() -> void:
	begin({"fresh":true,"skip":true})
	var real:={"wolf":[.8,1.05],"smilodon":[1.05,1.35],"bear":[1.2,1.7],"rhino":[1.5,2.2],"elasmotherium":[2.4,2.8],"mammoth":[4.3,4.7],"hunter":[1.55,1.85],"archer":[1.5,1.8],"shaman":[1.5,1.8]}
	var seen:=[]
	for b in s.beasts:
		if b.kind in seen: continue
		seen.append(b.kind)
		if "far" in b.rig: b.rig.far=false
		b.rig.sync(b,DT)
		var head:float=b.rig.point("head").y
		ok(b.h>real[b.kind][0] and b.h<real[b.kind][1] and head>.45*b.h and head<1.12*b.h,"%s stands %.2f m tall, head at %.2f" % [b.kind,b.h,head])
	ok(seen.size()==real.size(),"every kind lives on the steppe")
	ok(absf(s.hero.h-.70)<.02,"the giant wakes %.2f m tall" % s.hero.h)

func _opening() -> void:
	begin({"fresh":true,"seed":5})
	ok(s.scene=="sleep" and s.hero.lying() and s.world.storm>.9,"it sleeps in a blizzard")
	ok(run(12.,func(): return s.scene=="howl")>0. and s.hero.state=="move","it gets up")
	ok(run(8.,func(): return s.scene=="" and s.chapter==1)>0. and not s.locked,"control returns in chapter 1")
	begin({"fresh":true})
	s.skip_scene()
	ok(run(3.,func(): return s.hero.state=="move" and s.chapter==1 and s.scene=="")>0.,"the opening can be skipped")

# Out of the way; the goal of the chapter stays alive, or the chapter would be won.
func away(b) -> void:
	if s._index(b.get_meta("role"))!=s.chapter: return s._remove(b)
	b.position=Vector3(0,0,-150.)
	s.mind_of(b).calm=true
	s.mind_of(b).home=b.at()
	s.mind_of(b).target=b.at()

# The giant alone with one animal, `far` metres to its right and facing it.
func pair(kind:String,mass_:float,far:float,chapter:=1):
	begin({"fresh":true,"chapter":chapter,"mass":mass_})
	s.birds.wanted=0
	var foe=null
	for b in s.beasts.duplicate():
		if foe==null and b.kind==kind: foe=b
		else: away(b)
	for p in s.game.props: p.queue_free()
	s.game.props.clear()
	var me=s.hero
	var spot:=Vector2.ZERO
	for i in 600:
		spot=s.world.ring_point(5.,85.)
		if s.world.free_spot(spot,far+3.) and not s.world._in_camp(spot,14.): break
	me.position=Vector3(spot.x-far*.5,0,spot.y)
	foe.position=Vector3(spot.x+far*.5,0,spot.y)
	me.facing=Vector2(1,0)
	me.look=me.facing
	foe.facing=Vector2(-1,0)
	me.intent.aim=foe.position
	foe.intent.aim=me.position
	s.mind_of(foe).calm=true
	return foe

# Starts its charge and presses R when the head is `at` giant heights away.
func charge_and_grab(mass_:float,at:float):
	var foe=pair("elasmotherium",mass_,9.)
	var me=s.hero
	foe.begin("charge")
	run(6.,func():
		me.intent.aim=foe.position
		return foe.state=="charge" and foe.at().distance_to(me.at())-foe.body.long[1]*foe.h<at*me.h)
	me.intent.tap("grab")
	run(.12)
	return foe

func _contest() -> void:
	var foe=charge_and_grab(2700.,.6)
	var me=s.hero
	ok(me.state=="lock" and foe.state=="lock","R in time takes the charging head in both hands")
	ok(s.hint().contains("연타"),"the hint says what to do")
	var gap:float=me.at().distance_to(foe.at())
	ok(gap>foe.body.long[1]*foe.h*.7,"the giant stands before the skull, not in it (%.2f m)" % gap)
	var n:=0
	while me.state=="lock" and n<900:
		me.intent.move=me.facing
		if n%14==0: me.intent.tap("punch")
		run(DT)
		n+=1
	ok(foe.state in ["fall","down"] and me.alive(),"four clicks a second throw it down in %.1f s" % (n*DT))
	foe=charge_and_grab(2700.,.6)
	me=s.hero
	s.mind_of(foe).rng.seed=3
	n=0
	while me.state=="lock" and n<1200:
		run(DT)
		n+=1
	ok(foe.on_feet() and (me.state in ["thrown","down","fall","rise"]),"doing nothing loses the contest")
	foe=charge_and_grab(700.,.6)
	ok(s.hero.state!="lock" and foe.state!="lock","a giant of %.1f m is too small to hold it" % s.hero.h)
	foe=charge_and_grab(2700.,2.6)
	ok(s.hero.state!="lock","R much too early closes on nothing")

func _cling() -> void:
	var foe=pair("smilodon",420.,2.2)
	var me=s.hero
	s.mind_of(foe).calm=false
	foe.begin("pounce")
	ok(run(3.,func(): return foe.climb_on==me)>0.,"the smilodon lands on the giant and holds on")
	var before:float=me.mass
	run(2.)
	ok(me.mass<before-5.,"it takes flesh off (%.0f to %.0f kg)" % [before,me.mass])
	var t:=run(6.,func():
		if me.state=="move": me.intent.press("brace")
		return foe.climb_on==null)
	ok(t>=0.,"Q shakes it off after %.1f s" % t)
	foe=pair("smilodon",420.,2.2)
	me=s.hero
	me.intent.down["brace"]=true
	run(.2)
	foe.begin("pounce")
	ok(run(2.,func(): return foe.climb_on==me)<0.,"a raised guard keeps it off")
	me.intent.down["brace"]=false

func _crash() -> void:
	var foe=pair("rhino",1200.,9.)
	var me=s.hero
	var stone=null
	for t in s.world.things:
		if t.kind in ["rock","iceblock"] and t.tough>2.2 and s.world.free_spot(t.at+Vector2(t.r+4.5,0),2.): stone=t
	foe.position=Vector3(stone.at.x+stone.r+foe.body.long[1]*foe.h+3.,0,stone.at.y)
	me.position=Vector3(stone.at.x-stone.r-1.,0,stone.at.y)
	foe.intent.aim=me.position
	var hp:float=foe.hp
	foe.begin("charge")
	var hit:=run(5.,func(): return foe.dazed)
	ok(hit>0. and foe.hp<hp,"a rhino that runs into a boulder is stunned")
	ok(not foe.guards(me) and s.hint().contains("멍"),"and is open from the front")
	foe=pair("rhino",1200.,8.)
	me=s.hero
	foe.begin("charge")
	run(5.,func(): return foe.state=="charge")
	me.position.z+=3.2
	hp=me.hp
	run(2.2)
	ok(is_equal_approx(me.hp,hp) or me.hp>=hp,"a step to the side and it runs past")

func _birds() -> void:
	begin({"fresh":true,"chapter":3,"mass":1300.})
	for b in s.beasts.duplicate(): away(b)
	var me=s.hero
	var t:=run(40.,func(): return s.game.stomp_marks.size()>0)
	ok(t>0. and s.birds.birds.size()==1,"a terror bird marks its target after %.0f s" % t)
	if t<0.: return
	var bird=s.birds.birds[0]
	ok(bird.node.position.y>me.h*1.4,"it flies %.1f m up" % bird.node.position.y)
	var hp:float=me.hp
	ok(run(4.,func(): return me.hp<hp)>0.,"whoever stays in the circle is hit")
	ok(run(3.,func(): return s.game.props.any(func(p): return p.has_meta("stone") and not p.gone))>0. or s.world.stones.is_empty(),"the stone stays on the ground")
	run(40.,func(): return s.birds.birds.size()>0 and s.birds.birds[0].state=="circle" and me.state=="move")
	bird=s.birds.birds[0]
	var stone=s.world.spawn_morsel("pebble",Vector3(me.position.x,.3,me.position.z),.3,5.,"mineral")
	var to:Vector3=bird.node.position-me.position
	me.facing=Vector2(to.x,to.z).normalized()
	me.intent.aim=bird.node.position
	stone.position=me.position+Vector3.UP*me.h
	stone.thrower=me
	stone.resting=false
	stone.vel=me.dir3(me.facing)*4.
	s._lead_throw()
	ok(run(2.,func(): return s.birds.felled>0)>0.,"a stone thrown toward it brings it down")

func _people() -> void:
	var foe=pair("hunter",1300.,7.)
	var me=s.hero
	var hp:float=me.hp
	foe.begin("spear")
	ok(run(4.,func(): return me.hp<hp)>0.,"a thrown spear hurts (%.1f)" % (hp-me.hp))
	foe=pair("hunter",1300.,7.)
	me=s.hero
	hp=me.hp
	me.intent.down["brace"]=true
	foe.begin("spear")
	run(4.,func(): return s.world.shots.size()>0)
	run(2.)
	ok(me.hp>=hp-.01,"a raised guard stops it")
	me.intent.down["brace"]=false
	foe=pair("archer",1300.,7.)
	me=s.hero
	foe.begin("fire")
	ok(run(4.,func(): return s.world.burn_left>0.)>0.,"a fire arrow sets the giant alight")
	run(.4,func(): return me.state=="move")
	hp=me.hp
	run(1.2)
	ok(me.hp<hp and s.hint().contains("불"),"it burns until it is put out")
	me.intent.tap("jump")
	ok(run(1.5,func(): return s.world.burn_left<=0.)>0.,"a dive into the snow puts it out")
	foe=pair("hunter",1300.,.9)
	me=s.hero
	me.intent.aim=foe.position
	me.intent.tap("grab")
	ok(run(1.,func(): return me.carry==foe)>0.,"R picks a hunter up")

func _pits() -> void:
	pair("hunter",1300.,7.)
	var me=s.hero
	var pit=s.world.pits[0]
	me.position=Vector3(pit.at.x,0,pit.at.y)
	ok(run(.5,func(): return me.state in ["fall","down"])>0. and pit.used,"a pit swallows a 1.8 m giant")
	pair("hunter",16000.,7.)
	me=s.hero
	pit=s.world.pits[0]
	me.position=Vector3(pit.at.x,0,pit.at.y)
	run(.3)
	ok(pit.used and me.leg_wear>.2,"a much bigger one only wrenches a foot")

func _drums() -> void:
	begin({"fresh":true,"chapter":5,"mass":4500.})
	var shaman=s.beasts.filter(func(b): return b.kind=="shaman")[0]
	s.hero.position=shaman.position+Vector3(5.,0,3.)
	var near:Array=s.minds.filter(func(m): return not m.me.person() and not m.calm and m.me.at().distance_to(shaman.at())<34.)
	shaman.enter("move")
	shaman.begin("drum")
	s.drums(shaman)
	ok(shaman.state=="drum" and near.any(func(m): return m.driven>0.) and not near.is_empty(),"the drum drives animals at the giant")
	shaman.hurt_by(s.hero,999.,Vector2.RIGHT)
	run(2.)
	ok(shaman.state=="ko" or not s.beasts.has(shaman),"and stops with the drummer")

func _defeat() -> void:
	begin({"fresh":true,"chapter":4,"mass":2700.})
	var me=s.hero
	me.hurt_by(null,999.,Vector2.RIGHT)
	# Its own crumbs reach it while it lies there.
	s.absorb(400.,"protein",0.,false,true)
	s.absorb(400.,"protein",0.,false)
	ok(not me.alive(),"crumbs do not half wake a beaten giant")
	ok(run(8.,func(): return me.alive() and me.state=="move")>0. and s.defeats==1,"it gets up again after a defeat")
	ok(s.chapter==4 and me.prime>2500.,"in the same chapter, with nearly all its weight")

func _boss() -> void:
	begin({"fresh":true,"chapter":5,"mass":4600.})
	run(.5)
	var boss=s.beasts.filter(func(b): return b.kind=="mammoth")[0]
	ok(s.ready_told and s.targets()==[boss] and not s.mind_of(boss).calm,"the mammoth is the last goal")
	boss.hurt_by(s.hero,9999.,Vector2.RIGHT)
	ok(run(20.,func(): return s.result=="won")>0.,"beating it ends the era")
	ok(run(8.,func(): return s.hud.card_open)>0.,"the end card opens")
	s.roam_on()
	ok(s.free_roam and s.playing,"and the steppe stays open")

func _saving() -> void:
	s.save_path=SAVE
	begin({"fresh":true,"chapter":3,"mass":900.})
	s._save()
	begin({})
	ok(s.chapter==3 and absf(s.hero.prime-900.)<1.,"a run resumes where it was")
	DirAccess.remove_absolute(SAVE)
	s.save_path=""
	var first=load("res://jurassic.tscn").instantiate()
	ok(ResourceLoader.exists(first.words.next_scene) and first.words.next_scene=="res://iceage.tscn","the Jurassic leads here")
	ok(first.ERAS.any(func(e): return e.values().has("res://iceage.tscn")),"and the menu lists this era")
	first.free()
