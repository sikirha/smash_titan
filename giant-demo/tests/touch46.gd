extends "res://tests/jurassic41.gd"
# 쥬라기 손맛: 방향 보정, 부딪치는 무게, 머리 잡기와 기절과 마무리, 새 덮치기.

func _all() -> void:
	await process_frame
	s.set_physics_process(false)
	_aim()
	_weight()
	_head()
	_mounted()
	_leaps()
	_air()
	_rocks()
	print("failures=",failures)
	quit(failures)

# Side on, `gap` own heights between the skins, the cursor `off` radians away from the animal.
func beside(kind:String,mass_:float,gap:float,off:=0.,heading:=Vector2(0,1)):
	var foe=pair(kind,mass_,2.,1.)
	var me=s.hero
	foe.facing=heading
	foe.position=me.position+Vector3(me.radius()+foe.radius()+gap*me.h+(absf(heading.x)*.5*foe.body.long[1]*foe.h if heading.x<0. else absf(heading.x)*.5*foe.body.long[0]*foe.h),0,0)
	var aim:=Vector2(1,0).rotated(off)
	me.facing=aim
	me.look=aim
	me.intent.aim=me.position+Vector3(aim.x,0,aim.y)*me.h*3.
	me.vel=Vector2.ZERO
	foe.vel=Vector2.ZERO
	foe.enter("move")
	drive(foe,.05,Callable())
	return foe

func click(b:String) -> void:
	s.hero.intent.press(b)
	s.hero.intent.release(b)

func _aim() -> void:
	var hits:=[]
	for move in ["punch","kick"]:
		for off in [0.,2.4,PI]:
			var foe=beside("raptor",75.,.3,off)
			var hp:float=foe.hp
			click(move)
			hits.append(drive(foe,.9,func(_i): return foe.hp<hp))
	ok(not hits.has(false),"next to an animal every blow finds it, wherever the cursor is (%s)" % [hits])
	var foe=beside("raptor",75.,1.4,PI)
	var hp:float=foe.hp
	click("punch")
	ok(not drive(foe,.9,func(_i): return foe.hp<hp) and s.hero.facing.x<-.9,"further off the fist goes where the cursor points")
	# Two of them: the cursor picks, and a series stays with the one it began on.
	foe=beside("raptor",75.,.25)
	var other=s.make_beast("raptor")
	s.add_child(other)
	other.law=foe.law
	other.set_kind("raptor")
	other.setup(75.,s.hero.ref_height)
	other.team=1
	other.position=s.hero.position-Vector3(s.hero.radius()+foe.radius()+.25*s.hero.h,0,0)
	other.facing=Vector2(0,1)
	other.rig=s.make_rig("raptor") if s.has_method("make_rig") else null
	s.game.add_fighter(other)
	s.hero.intent.aim=s.hero.position+Vector3(-1,0,.2)*s.hero.h
	ok(s.game.pick_target(s.hero,s.hero.aim_dir(),1.5)==other,"of two next to it the cursor picks")
	s.hero.intent.aim=s.hero.position+Vector3(1,0,.2)*s.hero.h
	ok(s.game.pick_target(s.hero,s.hero.aim_dir(),1.5)==foe,"and picks the other one when it moves over")
	s.game.fighters.erase(other)
	other.queue_free()

func _weight() -> void:
	var foe=beside("raptor",75.,.2)
	var me=s.hero
	var froze:=[0.,0.]
	click("kick")
	drive(foe,.8,func(_i):
		froze[0]=maxf(froze[0],me.freeze)
		froze[1]=maxf(froze[1],foe.freeze)
		return false)
	ok(froze[1]>froze[0]*1.3 and froze[0]>.02,"whoever is hit stands still longer (%.3f against %.3f s)" % [froze[1],froze[0]])
	foe=beside("raptor",75.,.2)
	me=s.hero
	foe.prime=22.
	drive(foe,1.2,Callable())
	foe.position=me.position+Vector3(me.radius()+foe.radius()+.15*me.h,0,0)
	var from:Vector2=foe.at()
	click("kick")
	var flew:=drive(foe,1.,func(_i): return foe.state=="thrown")
	drive(foe,1.2,Callable())
	ok(flew and foe.at().distance_to(from)>.8*me.h,"a kick sends a much lighter animal flying (%.1f heights)" % (foe.at().distance_to(from)/me.h))
	# Thrown at the same speed into the open and into a trunk.
	var harm:=[]
	for solid in [false,true]:
		foe=beside("raptor",75.,.2)
		me=s.hero
		if solid:
			var tree:Dictionary=s.world.things.filter(func(t): return t.has("tree") and t.r>.10 and not t.down)[0]
			foe.position=Vector3(tree.at.x-tree.r-foe.radius()-.4*foe.h,0,tree.at.y)
			me.position=foe.position-Vector3(1.4*me.h,0,0)
		var hp:float=foe.hp
		foe.become_thrown(me,Vector2(3.2,0)*me.h*me.tempo,.8*me.h*me.tempo,.2)
		drive(foe,1.2,Callable())
		harm.append(hp-foe.hp)
	ok(harm[1]>harm[0]+3.,"flying into a tree hurts more than landing (%.1f against %.1f)" % [harm[1],harm[0]])

func _head() -> void:
	var foe=beside("raptor",75.,.20,0.,Vector2(-1,0))
	var me=s.hero
	point_at(foe.head_point())
	click("grab")
	ok(not drive(foe,.8,func(_i): return me.state=="hold"),"the jaws still keep hands off from the front")
	foe=beside("raptor",75.,.20,0.,Vector2(-1,0))
	me=s.hero
	foe.enter("hurt")
	foe.stun=1.2
	point_at(foe.head_point())
	click("grab")
	var got:=drive(foe,.8,func(_i): return me.state=="hold")
	ok(got and me.hold_kind=="head" and foe.holder==me,"off balance it is taken by the head (%s, %s)" % [me.state,me.hold_kind])
	drive(foe,.1,Callable())
	ok(me.rig.point("hand_r").distance_to(foe.head_point())<.35*me.h,"the hands are on the head (%.2f heights)" % (me.rig.point("hand_r").distance_to(foe.head_point())/me.h))
	var start:float=me.grip
	drive(foe,.4,Callable())
	ok(me.grip<start,"left alone the bar runs toward getting loose (%.2f to %.2f)" % [start,me.grip])
	var hp:float=foe.hp
	var out:=drive(foe,6.,func(i):
		if i%6==0: click("punch")
		return foe.limp>0.)
	ok(out and foe.alive() and hp-foe.hp<.7*foe.max_hp,"beating the head knocks it out (%.0f of %.0f health spent)" % [hp-foe.hp,foe.max_hp])
	drive(foe,.6,Callable())
	hp=foe.hp
	ok(me.state=="hold" and me.grip>=.99,"out cold it does not struggle")
	click("jump")
	var up:=[0.]
	ok(drive(foe,2.,func(_i):
		up[0]=maxf(up[0],me.lift)
		return foe.hp<hp) and hp-foe.hp>.18*foe.max_hp and up[0]>.25*me.h,"E slams its head into the ground (%.0f damage from %.2f heights up)" % [hp-foe.hp,up[0]/me.h])
	drive(foe,1.2,Callable())
	ok(me.state=="move" and me.carry==null and foe.state in ["down","rise","ko","move"],"and both are free again (%s, %s)" % [me.state,foe.state])
	# The spinning throw of a limp body.
	var harm:=[]
	for limp in [false,true]:
		foe=beside("raptor",75.,.2)
		me=s.hero
		var tree:Dictionary=s.world.things.filter(func(t): return t.has("tree") and t.r>.10 and not t.down)[0]
		foe.position=Vector3(tree.at.x-tree.r-foe.radius()-.4*foe.h,0,tree.at.y)
		me.position=foe.position-Vector3(1.4*me.h,0,0)
		if limp: foe.start_daze()
		hp=foe.hp
		foe.become_thrown(me,Vector2(3.2,0)*me.h*me.tempo,.8*me.h*me.tempo,.2)
		drive(foe,1.2,Callable())
		harm.append(hp-foe.hp)
	ok(harm[1]>harm[0]*1.7,"a limp body thrown into a tree breaks (%.1f against %.1f)" % [harm[1],harm[0]])
	# Heavy arms, slow feet.
	var pace:=[]
	for mass_ in [40.,130.]:
		foe=beside("raptor",75.,.2)
		me=s.hero
		foe.prime=mass_
		drive(foe,1.,Callable())
		me.take(foe)
		foe.limp=9.
		drive(foe,1.,func(_i):
			me.intent.move=Vector2(0,1)
			return false)
		pace.append(me.pace())
	ok(pace[1]<pace[0]*.8,"the heavier the body in the arms, the slower the walk (%s)" % [pace])

func _mounted() -> void:
	var foe=beside("raptor",75.,.4)
	var me=s.hero
	foe.start_fall(Vector2(1,0))
	drive(foe,1.,func(_i): return foe.state=="down")
	me.start_mount(foe)
	var out:=drive(foe,6.,func(i):
		if i%6==0: click("punch")
		return foe.limp>0. or not foe.alive())
	ok(out and foe.limp>0. and me.state=="mount","pounding someone under the knees knocks it out")
	var hp:float=foe.hp
	drive(foe,.3,Callable())
	click("jump")
	ok(drive(foe,1.5,func(_i): return foe.hp<hp-.15*foe.max_hp),"E brings both fists down (%.0f)" % (hp-foe.hp))
	ok(drive(foe,1.5,func(_i): return me.state=="move"),"and gets off")

func leap(hold_:float,foe,each:=Callable()) -> void:
	var me=s.hero
	me.intent.press("jump")
	drive(foe,hold_/me.tempo,Callable())
	me.intent.release("jump")
	if each.is_valid(): drive(foe,2.5,each)

func _leaps() -> void:
	var foe=beside("raptor",75.,.8)
	var me=s.hero
	var seen:={}
	leap(.02,foe,func(_i):
		seen[me.state]=true
		return me.state=="mount" and me.spent)
	ok(seen.has("coil") and seen.has("dive") and seen.has("ride") and me.state=="mount" and foe.pinned_by==me,"a leap crouches, clasps, goes down together and ends on top %s" % [seen.keys()])
	var tops:=[]
	for hold_ in [.02,.5]:
		foe=beside("raptor",75.,6.)
		me=s.hero
		var top:=[0.]
		leap(hold_,foe,func(_i):
			top[0]=maxf(top[0],me.lift/me.h)
			return me.state in ["down","roll"])
		tops.append(top[0])
	ok(tops[1]>tops[0]*2.,"holding E jumps higher (%.2f against %.2f heights)" % [tops[1],tops[0]])
	ok(me.state=="down","a miss slides on the belly (%s)" % me.state)
	foe=beside("raptor",75.,6.)
	me=s.hero
	leap(.02,foe,func(_i):
		me.intent.move=Vector2(1,0)
		return me.state=="roll")
	ok(me.state=="roll" and drive(foe,1.,func(_i): return me.state=="move"),"with a direction held it rolls onto its feet")
	# From behind, onto the neck.
	foe=beside("raptor",75.,.7,0.,Vector2(1,0))
	me=s.hero
	leap(.02,foe,func(_i): return me.state=="climb")
	ok(me.state=="climb" and me.climb_on==foe,"from behind it clings (%s, %s)" % [me.state,me.climb_zone() if me.climb_on!=null else ""])
	# Far too heavy.
	foe=beside("rex",4700.,.9)
	me=s.hero
	foe.prime=26000.
	drive(foe,1.5,Callable())
	foe.position=me.position+Vector3(foe.radius()+me.radius()+.9*me.h,0,0)
	leap(.02,foe,func(_i): return me.state in ["hurt","down","climb","ride"])
	ok(foe.on_feet() and me.state in ["hurt","down"],"off a far heavier one it bounces (%s, %s)" % [me.state,foe.state])
	# The run goes into the blow.
	var force:=[]
	for rush in [0.,1.]:
		foe=beside("raptor",75.,6.)
		me=s.hero
		me.rush=rush
		me.vel=Vector2(me.top_speed()*rush,0)
		me.intent.move=Vector2(1,0)
		me.intent.press("jump")
		drive(foe,.8,func(_i): return me.state=="dive")
		force.append(me.dive_power)
		me.intent.clear()
	ok(force[1]>force[0]*1.35,"the run goes into the leap (%s)" % [force])

func _air() -> void:
	var foe=beside("raptor",75.,1.3)
	var me=s.hero
	var hp:float=foe.hp
	leap(.5,foe,func(_i):
		if me.state=="dive" and me.move_name=="dive" and me.lift>.35*me.h: click("punch")
		return foe.hp<hp)
	ok(foe.hp<hp-4. and me.move_name=="smash","left click in the air brings two fists down (%.0f)" % (hp-foe.hp))
	foe=beside("raptor",75.,1.3)
	me=s.hero
	hp=foe.hp
	leap(.02,foe,func(_i):
		if me.state=="dive" and me.move_name=="dive" and me.lift>.03*me.h: click("kick")
		return foe.hp<hp)
	var how:String=me.move_name
	var landed:=drive(foe,1.5,func(_i): return me.state=="down")
	ok(hp-foe.hp>4. and how=="dropkick" and landed,"right click is a two-footed kick that ends on the back (%.0f)" % (hp-foe.hp))
	foe=beside("raptor",75.,1.1)
	me=s.hero
	leap(.4,foe,func(_i):
		if me.state=="dive" and me.lift>.2*me.h: click("grab")
		return me.state in ["climb","hold"])
	ok(me.state in ["climb","hold"],"R in the air takes hold (%s)" % me.state)
	# From a big back down onto somebody: height counts.
	foe=beside("raptor",75.,1.)
	me=s.hero
	me.position.y=1.6*me.h
	me._aloft(0.)
	me.enter("dive","dive")
	me._plain_leap()
	ok(me.dive_power>1.5,"height goes into the leap (%.2f)" % me.dive_power)

func _rocks() -> void:
	var foe=beside("raptor",75.,9.)
	var me=s.hero
	var found:=false
	for t in s.world.things:
		if t.down or t.soft or t.has("tree") or t.has("long") or not s.world._flat_top(t,me) or t.h>.62*me.h or t.h<.25*me.h: continue
		me.position=Vector3(t.at.x-t.r-.7*me.h,0,t.at.y)
		if s.world.near(me.at(),.4*me.h).any(func(o): return not o.soft and s.world.offset(o,me.at()).length()<o.r+.2*me.h): continue
		foe.position=me.position+Vector3(0,0,30.*me.h)
		me.intent.aim=Vector3(t.at.x,0,t.at.y)
		drive(foe,.1,Callable())
		leap(.5,foe,func(_i): return me.state!="coil" and me.state!="dive")
		drive(foe,.3,Callable())
		if me.position.y>.8*t.h and me.state=="move" and me.grounded():
			found=true
			me.intent.press("jump")
			drive(foe,.8,func(_i): return me.state=="dive")
			ok(me.dive_high>.2 and me.dive_power>1.15,"on a rock it stands, and leaps harder from there (%.2f up, %.2f)" % [me.dive_high,me.dive_power])
			me.intent.clear()
			ok(drive(foe,2.5,func(_i): return me.position.y<.02*me.h and me.grounded()),"and comes back down to the ground")
			break
	ok(found,"a rock can be jumped onto")
