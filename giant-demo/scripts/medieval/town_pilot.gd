extends "res://scripts/jurassic/pilot.gd"
# The pilot in town: steals, wrecks what feeds best, tears houses out and throws
# them, steps out of the red circles and brings the marked buildings down.

const Mark := preload("res://scripts/medieval/medieval.gd").Landmark

var mark = null                 # building to bring down
var seen_for := 0.
var danger := ""
var nerve := true
var toss_in := 0.
var load_left := 0.
var hunger := 4.
var snack := 0.

func _lesson(dt:float) -> void:
	var me=stage.hero
	var i=me.intent
	i.aim=me.position+Vector3(me.facing.x,0,me.facing.y)*me.h*3.
	match stage.lessons[stage.lesson].id:
		"eat":
			if me.state=="hold": return _forage(dt)
			var best=null
			var near:=INF
			for p in stage.game.props:
				if p.gone or not p.has_meta("good"): continue
				var d:float=p.position.distance_to(me.position)
				if d<near:
					near=d
					best=p
			if best!=null:
				var to:Vector2=Vector2(best.position.x,best.position.z)-me.at()
				i.aim=best.position
				if to.length()>best.r+.3*me.h: i.move=to.normalized()
				if to.length()<best.r+.45*me.h and tapped<=0.:
					i.tap("eat")
					tapped=.3
				_unstick(dt)
		"grab": _take_person(dt)
		"throw":
			if me.state=="hold":
				if me.t>.3 and not bot.hold.has("kick"): _hold("kick",.9)
			else: _take_person(dt)

func _take_person(dt:float,button:="grab") -> void:
	var me=stage.hero
	var best=null
	var near:=INF
	for p in stage.people.list:
		if not stage.people.up(p): continue
		var d:float=p.at.distance_to(me.at())
		if d<near:
			near=d
			best=p
	if best==null: return
	me.intent.aim=Vector3(best.at.x,.8,best.at.y)
	if near>.4*me.h: me.intent.move=(best.at-me.at()).normalized()
	if near<.65*me.h and tapped<=0. and me.state=="move":
		me.intent.tap(button)
		tapped=.5
	_unstick(dt)

func step(dt:float) -> void:
	var me=stage.hero
	if stage.scene=="" and stage.lesson<0 and me.alive() and me.state in ["move","brace"] and _react(dt): return
	super.step(dt)

func _react(dt:float) -> bool:
	var me=stage.hero
	var now:=""
	var who=null
	for m in stage.game.stomp_marks:
		if Vector2(m.at.x,m.at.z).distance_to(me.at())<m.r+.25*me.h and m.left<1.6: now="stone"
	for b in stage.rivals:
		if "planned" in b and b.planned=="charge" and b.state in ["windup","charge"] and b.facing.dot((me.at()-b.at()).normalized())>.8 and b.at().distance_to(me.at())<6.*b.h:
			now="lance"
			who=b
	if now!=danger:
		danger=now
		seen_for=0.
		nerve=rng.randf()<.7
	if now=="" or not nerve: return false
	seen_for+=dt
	if seen_for<.30: return false
	_timers(dt)
	if now=="stone":
		var m:Dictionary=stage.game.stomp_marks[0]
		var off:Vector2=me.at()-Vector2(m.at.x,m.at.z)
		me.intent.move=off.normalized() if off.length()>.05 else Vector2.RIGHT
		return true
	me.intent.aim=who.position
	me.intent.down["brace"]=true
	bot.hold["brace"]=.06
	return true

func _pick() -> void:
	mark=null
	super._pick()
	if foe is Mark:
		mark=foe
		foe=null

func _forage(dt:float) -> void:
	var me=stage.hero
	if me.state=="hold": return _loaded(dt)
	load_left=0.
	toss_in-=dt
	if toss_in<=0. and me.h>3. and tapped<=0.:
		# Now and then a house or a person goes flying.
		var t:Dictionary=stage.game.rooted_choice(me)
		if not t.is_empty():
			me.intent.aim=Vector3(t.thing.at.x,.5*me.h,t.thing.at.y)
			bot._tap("grab")
			tapped=.6
			toss_in=rng.randf_range(7.,13.) if stage.chapter<5 else 3.
			return
	# Someone who runs past makes a bite in between.
	hunger-=dt
	if hunger<=0. and me.h>2.:
		snack+=dt
		if snack>2.5:
			snack=0.
			hunger=rng.randf_range(5.,9.)
		else: return _take_person(dt,"eat")
	if mark!=null and mark.alive():
		_go_break(mark.thing,dt)
		return
	super._forage(dt)

func _loaded(dt:float) -> void:
	var me=stage.hero
	var i=me.intent
	load_left+=dt
	if me.carry!=null and "food" in me.carry and me.carry.food>0. and not "wide" in me.carry:
		if tapped<=0.:
			i.tap("eat")
			tapped=.3
		return
	var goal:Vector2=me.at()+me.facing*6.*me.h
	if mark!=null: goal=mark.at()
	elif not stage.rivals.is_empty(): goal=stage.rivals[0].at()
	i.aim=Vector3(goal.x,.4*me.h,goal.y)
	if goal.distance_to(me.at())>4.*me.h and load_left<3.: i.move=(goal-me.at()).normalized()
	elif not bot.hold.has("kick") and me.spin<=0.: _hold("kick",.8)

func _choose():
	var me=stage.hero
	var best=null
	var best_d:=INF
	patience_=8.
	for p in stage.game.props:
		if p.gone or p.lost or p.held_by!=null or p.worth<.012*me.mass or 2.*p.r>1.1*me.h or "who" in p or _given_up(p): continue
		var d:float=Vector2(p.position.x,p.position.z).distance_to(me.at())/me.h-40.*minf(.1,p.worth/me.mass)
		if d<best_d:
			best_d=d
			best=p
	for t in stage.world.near(me.at(),11.*me.h):
		if t.down or t.fall>=0. or t.tough>1.05*me.h or _given_up(t): continue
		var worth:float=t.feed*pow(clampf(t.tough/me.h/.7,0.,1.),1.3)
		if worth<.008: continue
		var d:float=t.at.distance_to(me.at())/me.h-70.*worth
		if d<best_d:
			best_d=d
			best=t
	return best
