extends "res://tests/touch46.gd"
# 부딪치는 발과 꼬리, 밟힘, 부서지는 재료, 자동 흡수와 삼키기, 자동 파운딩, 쥔 채 돌리기.

func _all() -> void:
	await process_frame
	s.set_physics_process(false)
	_feet()
	_tail()
	_underfoot()
	_food()
	_swallow()
	_pile_on()
	_grips()
	_hanging()
	print("failures=",failures)
	quit(failures)

func resize(share:float,kilos:float) -> void:
	s._set_weight(kilos*pow(share,2.5))
	for i in 90: s.hero.tick(DT)

# A tyrannosaur walks past a giant that stands still; `side` own heights off the middle.
func pass_by(share:float,side:float,brace:=false) -> Dictionary:
	var foe=beside("rex",4700.,1.)
	var me=s.hero
	resize(share,4700.)
	foe.facing=Vector2(1,0)
	foe.position=me.position-Vector3(1.9*foe.h,0,side*foe.h)
	var from:Vector3=me.position
	var hp:float=me.hp
	var out:={"touch":0,"states":{},"worst":0.}
	var least:float=hp
	for i in 220:
		foe.intent.clear()
		foe.hunting=true
		foe.intent.move=Vector2(1,0)
		if brace: me.intent.down["brace"]=true
		s.game.step(DT)
		out.states[me.state]=true
		if me.state in ["move","brace"]:
			for q in foe.rig.shapes():
				if not q[0].begins_with("leg"): continue
				var c:=Geometry3D.get_closest_points_between_segments(q[1],q[2],me.position+Vector3.UP*.1*me.h,me.position+Vector3.UP*.88*me.h)
				if c[0].distance_to(c[1])<q[3]+.05*me.h: out.touch+=1
		least=minf(least,me.hp)
	out.harm=hp-least
	out.moved=me.position.distance_to(from)/me.h
	return out

func _feet() -> void:
	var met:=0
	var hurt:=0
	var flew:=0
	var trod:=0
	var worst:=0.
	var log_:=[]
	for share in [.3,.5]:
		for k in 9:
			var r:=pass_by(share,(k-4)*.05)
			if r.touch>0 or r.harm>0.:
				met+=1
				if r.harm>0.: hurt+=1
				if r.states.has("thrown"): flew+=1
				if r.states.has("down") and r.harm>=25.: trod+=1
			worst=maxf(worst,r.harm)
			log_.append([share,snappedf((k-4)*.05,.01),r.touch,roundi(r.harm),snappedf(r.moved,.1)])
	print(log_)
	ok(met>=6 and hurt>=met-1,"walking legs hurt whoever they run into (%d of %d passes)" % [hurt,met])
	ok(flew>=2,"and send them flying (%d)" % flew)
	ok(trod>=1 and worst<75.,"a foot that comes down on somebody costs about a third (%d times, worst %.0f)" % [trod,worst])
	var open:=0.
	var firm:=0.
	var flights:=0
	for side in [.10,.15,.20]:
		open+=pass_by(.5,side).harm
		var r:=pass_by(.5,side,true)
		firm+=r.harm
		if r.states.has("thrown"): flights+=1
	ok(firm<open and flights==0,"with Q down nobody is kicked away and it costs less (%.0f against %.0f)" % [firm,open])

func _tail() -> void:
	for side in [-1.,1.]: _tail_from(side)

func _tail_from(side:float) -> void:
	var foe=beside("rex",4700.,1.)
	var me=s.hero
	resize(.75,4700.)
	foe.facing=Vector2(1,0)
	drive(foe,.05,Callable())
	var tip:Vector3=foe.rig.point("tail")
	me.position=Vector3(tip.x+.12*foe.h,0,tip.z+side*.30*foe.h)
	var from:Vector3=me.position
	var hp:float=me.hp
	for i in 150:
		foe.intent.clear()
		foe.hunting=true
		foe.intent.move=foe.facing.rotated(side*1.4)
		s.game.step(DT)
	ok(me.hp<hp and me.position.distance_to(from)>.3*me.h,"a tail that swings round knocks the giant away without an attack (%.0f, %.1f heights)" % [hp-me.hp,me.position.distance_to(from)/me.h])

func clean() -> void:
	for p in s.game.props:
		p.gone=true
		p.hide()

func _underfoot() -> void:
	var foe=beside("rex",4700.,3.)
	var me=s.hero
	clean()
	var fruit:=[]
	for k in 8: fruit.append(s.world.spawn_morsel("fruit" if k%2 else "stone",foe.position+Vector3((.5+k*.3)*foe.h,.1,(-1. if k%4<2 else 1.)*.12*foe.h),.11*foe.h,5.))
	var big=s.world.spawn_morsel("fruit",foe.position+Vector3(1.6*foe.h,.1,.13*foe.h),.32*foe.h,5.)
	me.position.z+=6.*foe.h
	foe.facing=Vector2(1,0)
	for i in 220:
		foe.intent.clear()
		foe.hunting=true
		foe.intent.move=Vector2(1,0)
		s.game.step(DT)
	var broken:int=fruit.filter(func(p): return not is_instance_valid(p) or p.gone).size()
	ok(broken>=6 and s.game.props.any(func(p): return p.bit),"fruit and stones burst under walking feet (%d of 8)" % broken)
	ok(is_instance_valid(big) and not big.gone,"one more than half its height does not")

func _food() -> void:
	var taken:=[]
	for size in [.3,.6,.9,1.2]:
		beside("raptor",75.,8.)
		var me=s.hero
		clean()
		s.game.step(DT)
		var p=s.world.spawn_morsel("fruit",me.position+Vector3(0,.1,(.2+.5*size)*me.h),.5*size*me.h,1.)
		for i in 60:
			s.game.step(DT)
			s._draw_in(DT)
		taken.append(not is_instance_valid(p) or p.gone)
	ok(taken==[true,true,true,false],"food smaller than the giant comes by itself, bigger food does not: %s" % [taken])
	beside("raptor",75.,8.)
	clean()
	s.game.step(DT)
	var stone=s.world.spawn_morsel("stone",s.hero.position+Vector3(0,.1,.35*s.hero.h),.22*s.hero.h,1.)
	for i in 60:
		s.game.step(DT)
		s._draw_in(DT)
	s.hero.intent.aim=stone.position
	click("grab")
	drive(null_foe(),.8,func(_i): return s.hero.carry==stone)
	ok(s.hero.carry==stone,"a stone stays where it is and can be picked up")

func null_foe():
	return s.game.fighters.filter(func(f): return f!=s.hero)[0]

func _swallow() -> void:
	var done:=[]
	for ratio in [.2,.6]:
		var foe=beside("raptor",75.,.05)
		var me=s.hero
		s._set_weight(75./ratio)
		for i in 90: me.tick(DT)
		me.hold_kind="back"
		me.take(foe)
		drive(foe,.2,Callable())
		click("eat")
		drive(foe,.2,Callable())
		done.append([ratio,foe.alive(),me.carry==foe])
	ok(done==[[.2,false,false],[.6,true,true]],"F swallows a small captive whole and leaves a big one alone: %s" % [done])
	var foe=beside("raptor",75.,.1)
	foe.start_fall(Vector2(0,1))
	drive(foe,.8,Callable())
	var hp:float=foe.hp
	click("eat")
	drive(foe,.3,Callable())
	ok(foe.hp==hp and s.hero.state!="eat","F does nothing to somebody who only lies there")

func _pile_on() -> void:
	for how in ["slide","tail","trip","away","other"]:
		var foe=beside("raptor",75.,.25)
		var me=s.hero
		match how:
			"slide":
				foe.position.x+=2.*me.h
				me.rush=1.
				me.vel=Vector2(1,0)*me.top_speed()
				me.start_slide()
			"tail","away": me._topple(foe,Vector2(0,1),"")
			"trip":
				foe.hit_by=me
				foe.hit_at=s.game.clock
				foe.start_fall(Vector2(0,1))
			"other": foe.start_fall(Vector2(0,1))
		var got:=drive(foe,2.2,func(_i):
			me.intent.move=Vector2(-1,0) if how=="away" else Vector2.ZERO
			return me.state=="mount" and me.spent)
		if how in ["away","other"]: ok(not got,"no sitting down on somebody "+("when walking off" if how=="away" else "who fell without the giant"))
		else:
			ok(got,"brought down by %s, the giant is on top without a key" % how)
			var hp:float=foe.hp
			click("punch")
			drive(foe,.4,Callable())
			ok(foe.hp<hp,"and the fists come down")

func reach_of(foe) -> float:
	var worst:=0.
	for hand in ["hand_l","hand_r"]:
		var p:Vector3=s.hero.rig.point(hand)
		var gap:=INF
		for q in foe.rig.shapes(): gap=minf(gap,Geometry3D.get_closest_point_to_segment(p,q[1],q[2]).distance_to(p)-q[3])
		worst=maxf(worst,gap)
	return worst/s.hero.h

func _grips() -> void:
	for c in [["raptor",75.,1.],["dilophosaurus",540.,1.],["rex",4700.,1.],["raptor",75.,1.7]]:
		var gaps:={}
		var poses:={}
		for kind in ["tail","head","back"]:
			var foe=beside(c[0],c[1],.1)
			var me=s.hero
			resize(c[2],c[1])
			me.take(foe)
			me.hold_kind=kind
			foe.start_daze(99.)
			drive(foe,.3,Callable())
			me.intent.press("kick")
			me._start_spin()
			var worst:=[0.]
			var low:=[9.]
			drive(foe,1.3,func(i):
				if i>2 and me.spin>0.: low[0]=minf(low[0],minf(foe.rig.point("foot_l").y,foe.rig.point("foot_r").y)/foe.h)
				if i>15 and me.spin>0.: worst[0]=maxf(worst[0],reach_of(foe))
				return false)
			if low[0]<-.04: ok(false,"%s held by the %s drags its feet through the ground (%.2f)" % [c[0],kind,low[0]])
			gaps[kind]=snappedf(worst[0],.01)
			var nose:Vector3=foe.rig.point("head")-foe.rig.point("hips")
			poses[kind]=snappedf(Vector2(nose.x,nose.z).normalized().dot(me.facing),.1)
		ok(gaps.values().max()<=.12,"%s x%.1f: both wrists stay a palm away from it through the whole turn %s" % [c[0],c[2],gaps])
		ok(poses.tail>.7 and poses.head<-.7 and absf(poses.back)<.5,"and it flies nose out, tail out or across, by the part that is held %s" % [poses])

# A small one hangs by the tail over the ground; a big one is in the hands from the first moment.
func _hanging() -> void:
	var foe=beside("raptor",75.,.1)
	var me=s.hero
	resize(.6,75.)
	me.take(foe)
	me.hold_kind="tail"
	var low:=[9.]
	var far:=[0.]
	drive(foe,1.,func(i):
		if i>3:
			low[0]=minf(low[0],foe.rig.point("head").y-s.world.ground(foe.position))
			far[0]=maxf(far[0],foe.rig.point("tail_grip").distance_to(me.rig.point("hand_r"))/me.h)
		return false)
	ok(low[0]>0. and far[0]<.15,"a small one hangs by the tail with its head off the ground (%.2f m) and the tail in the hand (%.2f)" % [low[0],far[0]])
	foe=beside("raptor",75.,.1)
	me=s.hero
	me.take(foe)
	me.hold_kind="tail"
	me.intent.press("kick")
	me._start_spin()
	var gaps:=[]
	drive(foe,.2,func(_i):
		if me.spin>0.: gaps.append(snappedf(foe.rig.point("tail_grip").distance_to(me.position+Vector3.UP*.5*me.h)/me.h,.01))
		return false)
	ok(gaps.slice(1).max()<.75,"a big one is by the tail in the hands from the first moment of the turn %s" % [gaps.slice(0,6)])
