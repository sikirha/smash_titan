extends "res://tests/jurassic41.gd"
# 공룡이 맞서는 규칙: 깔린 공룡의 저항, 티라노의 나무 박기, 랩터의 양동, 공룡끼리의 사냥, 브라키오의 세 단계.

func _all() -> void:
	await process_frame
	s.set_physics_process(false)
	_bucks()
	_snaps()
	_limits()
	_trees()
	await _pairs()
	await _hunts()
	_stages()
	_neck()
	print("failures=",failures)
	quit(failures)

# On top of a fallen animal, `what` about to start.
func astride(kind:String,kilos:float,what:String):
	var foe=pair(kind,kilos,.3,1.)
	var me=s.hero
	foe.start_fall(Vector2(0,-1))
	drive(foe,.1,Callable())
	foe.enter("down")
	foe.down_left=20.
	me.start_mount(foe)
	drive(foe,3.,func(_i): return me.state=="mount" and me.spent)
	drive(foe,.1,Callable())
	foe.tussle._start()
	foe.tussle.what=what
	foe.tussle.dir=Vector2(1,0) if what=="buck" else Vector2.ZERO
	return foe

func click(b:String) -> void:
	s.hero.intent.press(b)
	s.hero.intent.release(b)

func _bucks() -> void:
	var foe=astride("rex",4700.,"buck")
	var me=s.hero
	drive(foe,1.2,func(_i):
		me.intent.move=Vector2(-1,0)
		return foe.tussle.what=="")
	ok(foe.tussle.won==1 and me.state=="mount" and me.harder>0,"leaning against a buck holds on and the next blows land harder")
	foe=astride("rex",4700.,"buck")
	me=s.hero
	var hp:float=me.hp
	var off:=drive(foe,8.,func(_i):
		me.intent.move=Vector2.ZERO
		return me.state!="mount")
	ok(off and me.state in ["thrown","hurt"] and foe.tussle.won==0,"doing nothing gets the rider thrown (%d lost)" % foe.tussle.lost)
	drive(foe,3.,Callable())
	ok(me.alive() and foe.on_feet() and foe.pinned_by==null and me.hp>hp-25.,"the animal is back on its feet, the giant lost %.0f" % (hp-me.hp))
	foe=astride("rex",4700.,"buck")
	me=s.hero
	drive(foe,1.2,func(i):
		me.intent.move=Vector2(-1,0)
		if i%4==0: click("punch")
		return foe.tussle.what=="")
	ok(foe.tussle.won==0,"swinging fists do not hold on")

func _snaps() -> void:
	var foe=astride("rex",4700.,"snap")
	var me=s.hero
	drive(foe,1.2,func(i):
		if i==20: click("punch")
		return foe.tussle.what=="")
	ok(foe.tussle.won==1 and me.harder>0,"a fist on the way stops a bite")
	foe=astride("rex",4700.,"snap")
	me=s.hero
	var hp:float=me.hp
	drive(foe,1.2,func(_i): return foe.tussle.what=="")
	ok(foe.tussle.lost==1 and me.hp<hp,"nobody hits it: bitten (%.1f)" % (hp-me.hp))

# However well it goes, one ride does not end the king.
func _limits() -> void:
	var foe=astride("rex",4700.,"snap")
	var me=s.hero
	var hp:float=foe.hp
	drive(foe,25.,func(i):
		me.intent.move=-foe.tussle.dir if foe.tussle.what=="buck" else Vector2.ZERO
		if foe.tussle.what!="buck" and i%6==0: click("punch")
		return me.state!="mount")
	var share:float=(hp-foe.hp)/foe.max_hp
	ok(me.state!="mount" and share>.10 and share<.36,"one time on top costs a tyrannosaur %.0f%% of its health" % (share*100.))

func _trees() -> void:
	var dazed:=0
	var harm:=0.
	var tried:=0
	for thing in s.world.things:
		if tried>=6: break
		if not thing.get("tree",false) or thing.down or thing.tough<2.2 or thing.at.length()>s.edge*.8: continue
		var foe=pair("rex",4700.,1.,1.)
		var from:Vector2=thing.at-Vector2(1,0)*(1.7*foe.h+thing.r)
		if s.world.near(from,2.4*foe.h).any(func(t): return t!=thing and not t.soft and not t.down): continue
		tried+=1
		foe.position=Vector3(from.x,s.game.ground(Vector3(from.x,0,from.y)),from.y)
		# The giant has just stepped out of the way.
		s.hero.position=Vector3(thing.at.x+foe.h,0,thing.at.y-3.*foe.h)
		foe.facing=Vector2(1,0)
		foe.look=Vector2(1,0)
		foe.enter("charge","charge")
		var hp:float=foe.hp
		if drive(foe,2.5,func(_i):
			foe.intent.aim=foe.position+Vector3(9,0,0)
			return foe.dazed): dazed+=1
		harm=maxf(harm,hp-foe.hp)
	ok(tried>=3 and dazed==tried and harm>0.,"a tyrannosaur that runs into a tree is dazed (%d of %d, %.0f lost)" % [dazed,tried,harm])

func _pairs() -> void:
	begin({"fresh":true,"seed":5,"chapter":3,"mass":90.},false)
	var two=s.beasts.filter(func(b): return b.kind=="raptor" and b.get_meta("role")=="raptor")
	var me=s.hero
	for i in 2:
		two[i].position=me.position+Vector3((-1 if i==0 else 1)*1.6*me.h,0,-2.5*me.h)
		s.mind_of(two[i]).anger=60.
	var split:=0
	var front:=0
	var behind:=0
	var was:=[two[0].state,two[1].state]
	for n in 60*25:
		me.hp=me.max_hp
		s._physics_process(DT)
		if n%300==0: await process_frame
		var minds=two.map(func(b): return s.mind_of(b))
		if minds[0].bait!=minds[1].bait: split+=1
		for i in 2:
			if two[i].move_name=="pounce" and two[i].state=="windup" and was[i]!="windup":
				if absf(me.facing.angle_to(two[i].at()-me.at()))>1.4: behind+=1
				else: front+=1
			was[i]=two[i].state
	ok(split>60*10 and behind>0 and behind>=front,"one raptor teases, the other leaps from behind (%d from behind, %d from the front)" % [behind,front])

func _hunts() -> void:
	begin({"fresh":true,"seed":5,"chapter":4,"mass":140.},false)
	var me=s.hero
	var seen:=[]
	var t:=0.
	while t<40. and seen.is_empty():
		s._physics_process(DT)
		t+=DT
		if int(t*60)%300==0: await process_frame
		seen=s.beasts.filter(func(b): return b.has_meta("passing"))
	ok(s.hunts==1 and seen.size()==2,"when it is quiet a chase comes past (%.0f s)" % t)
	var nearest:=INF
	for n in 60*12:
		s._physics_process(DT)
		if n%300==0: await process_frame
		for b in s.beasts:
			if b.has_meta("passing") and b.hp<b.max_hp: nearest=minf(nearest,b.at().distance_to(me.at())/me.h)
	ok(nearest<6.,"and the prey is caught where the giant sees it (%.1f heights away)" % nearest)
	# Side by side a hunter goes for its prey by itself.
	var bitten:=0
	var died:=0
	var low:=1.
	for k in 3:
		var prey=await _side_by_side(6+k)
		if prey.hp<prey.max_hp: bitten+=1
		if not prey.alive(): died+=1
		low=minf(low,prey.hp/prey.max_hp)
	ok(bitten>=2 and died==0 and low>=.34,"a tyrannosaur hunts what is smaller but leaves the giant's own prey alive (%d of 3 bitten, down to %.0f%%)" % [bitten,100.*low])

func _side_by_side(seed_:int):
	begin({"fresh":true,"seed":seed_,"chapter":5,"mass":900.},false)
	var me=s.hero
	var rex=s.beasts.filter(func(b): return b.kind=="rex")[0]
	var prey=s.beasts.filter(func(b): return b.kind=="dilophosaurus")[0]
	prey.kept=.35
	s.mind_of(rex).calm=false
	s.mind_of(prey).calm=false
	me.position=rex.position+Vector3(0,0,8.*rex.h)
	prey.position=rex.position+rex.dir3(rex.facing)*1.6*rex.h
	for n in 60*25:
		me.hp=me.max_hp
		s._physics_process(DT)
		if n%300==0: await process_frame
	return prey

func boss():
	begin({"fresh":true,"seed":5,"chapter":6,"mass":6800.},false)
	return s.colossus()

func _stages() -> void:
	var big=boss()
	var me=s.hero
	var full_:float=big.max_hp
	for i in 40: big.hurt_by(me,30.,Vector2.RIGHT)
	ok(big.part==0 and big.hp>=.63*full_,"fists alone stop at %.0f%%" % (100.*big.hp/full_))
	big.unbalance(Vector2(9,0))
	drive(big,1.5,Callable())
	ok(big.state!="fall" and not big.lying(),"a shove does not bring it down")
	var shares:=[]
	for i in 3:
		big.give_way(me)
		drive(big,3.,func(_i): return big.state=="down")
		shares.append(snappedf(big.hp/full_,.01))
		big.down_left=0.
		drive(big,5.,func(_i): return big.on_feet())
	ok(big.part==3 and shares[0]>shares[1] and shares[1]>shares[2] and shares[2]>0.,"legs, legs, neck: each fall takes a step %s" % [shares])

func _neck() -> void:
	var hits:=[]
	for jump_ in [false,true]:
		var big=boss()
		var me=s.hero
		big.part=2
		var at:Vector2=big.at()+big.facing*.62*big.h
		me.position=Vector3(at.x,0,at.y)
		var hp:float=me.hp
		big.begin("sweep")
		var bowed:=drive(big,4.,func(_i):
			if jump_ and big.state=="punch":
				me.lift=.6*me.h
				me.position.y=s.game.ground(me.position)+me.lift
			return big.state=="bow")
		hits.append(hp-me.hp)
		if jump_:
			drive(big,.6,Callable())
			ok(bowed and big.rig.point("head").y<.75*me.h,"after a sweep the head lies within reach (%.2f of the giant's height)" % (big.rig.point("head").y/me.h))
	ok(hits[0]>0. and hits[1]<=0.,"the neck sweeps the ground and can be jumped (%.0f, %.0f)" % hits)
