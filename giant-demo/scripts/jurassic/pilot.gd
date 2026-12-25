extends RefCounted
# Plays the Jurassic run through the same intents as a person: for tests, tuning
# and unattended screenshots.

const Bot := preload("res://scripts/brawl/brawl_bot.gd")

# Animals are long: measure to their flank, not to their middle.
class Hunter extends Bot:
	func reach_to() -> Array:
		var skin:Dictionary=me.arena.nearest_skin(me,foe)
		return [skin.planar-me.at(),skin.gap/me.h+.25]

	var pull:=1.
	var pull_in:=0.
	var tail_plan:=""

	func _emergency(dt:float) -> bool:
		if me.state=="tug":
			_on_tail(dt)
			return true
		if me.state=="climb" and kind=="equal":
			_on_back(dt)
			return true
		return super._emergency(dt)

	# Digs in and hauls from side to side, or swings what is light enough.
	func _on_tail(dt:float) -> void:
		var i=me.intent
		var big=me.tail_of
		if big==null: return
		if me.t<dt*2.: tail_plan="spin" if rng.randf()<.5 and big.mass<=me.SWING_LIMIT*me.mass else "haul"
		if tail_plan=="spin":
			if me.t>.4 and not hold.has("kick"): _hold("kick",rng.randf_range(.8,1.6))
			return
		i.down["brace"]=true
		hold["brace"]=.05
		pull_in-=dt
		if pull_in<=0.:
			pull=-pull
			pull_in=lerpf(.6,.28,skill)
		i.aim=me.position+me.dir3(me.facing.rotated(1.1*pull))*me.h*3.
		if big.state in ["windup","punch"] and rng.randf()<dt*6.*skill: _tap("punch")

	# The Brachiosaurus gives at one part at a time.
	func _climber(dt:float) -> void:
		var big=foe
		if not "part" in big:
			super._climber(dt)
			return
		var i=me.intent
		if me.state!="climb":
			if big.state in ["down","fall","rise"] or me.stamina<60. and big.state!="bow":
				super._climber(dt)
				return
			var spot:Vector3
			if big.part==big.FORE: spot=_nearer(big,["fore_l","fore_r"])
			elif big.part==big.HIND: spot=_nearer(big,["foot_l","foot_r"])
			else: spot=big.rig.point("head") if big.state=="bow" else big.position+big.dir3(big.facing)*.72*big.h
			var to:=Vector2(spot.x-me.position.x,spot.z-me.position.z)
			if to.length()>.35*me.h: i.move=to.normalized()
			if big.state=="punch" and big.move_name=="sweep" and big.t>.55 and big.t<1.3 and me.state=="move" and rng.randf()<dt*6.*skill: _tap("jump")
			for m in me.arena.stomp_marks:
				var off:Vector2=me.at()-Vector2(m.at.x,m.at.z)
				if off.length()<m.r*1.5: i.move=(off.normalized() if off.length()>.1 else to.normalized().orthogonal())
			if (big.part<big.NECK or big.state=="bow") and to.length()<1.5*me.h and me.state=="move" and rng.randf()<dt*8.:
				var at:Vector3=spot+(Vector3.UP*.08*big.h if big.part<big.NECK else Vector3.ZERO)
				i.aim=at
				i.ray_from=at+Vector3(0,3.,5.)*me.h
				i.ray=(at-i.ray_from).normalized()
				_tap("grab")
			return
		if big.state=="shake" or big.state=="fall" or me.stamina<14.:
			super._climber(dt)
			return
		if big.part>=big.NECK:
			if me.climb_s<.80: i.stick.y=1.
			elif rng.randf()<dt*9.: _tap("punch")
			return
		if not big.weak_here(me):
			_tap("jump")
			return
		climb_plan="ankle"
		super._climber(dt)
		climb_plan="ankle"

	func _nearer(big,names:Array) -> Vector3:
		var a:Vector3=big.rig.point(names[0])
		var b:Vector3=big.rig.point(names[1])
		return a if a.distance_to(me.position)<b.distance_to(me.position) else b

	func _on_back(dt:float) -> void:
		var i=me.intent
		var big=me.climb_on
		if big.state=="shake" and big.t>reaction()*big.tempo or me.climb_zone() in ["ankle","leg","tail"]:
			i.down["brace"]=true
			hold["brace"]=.06
			if big.state=="shake": return
		if me.stamina<12.: _tap("jump")
		elif rng.randf()<dt*6.: _tap("eat" if me.hp<60. and rng.randf()<.3 else "punch")

var stage
var bot := Hunter.new()
var rng := RandomNumberGenerator.new()
var level := .5
var foe = null
var tapped := 0.
var stuck := 0.
var last := Vector2.ZERO
var detour := 0.
var turn := 1.
var patience_ := 6.
var trying = null               # what it has been after for the last seconds
var given_up := []
var brave := 1.                 # how close to the fair weight it dares to fight

func _init(stage_,seed_:int) -> void:
	stage=stage_
	rng.seed=seed_

func _hold(b:String,time:float) -> void:
	bot._hold(b,time)

func step(dt:float) -> void:
	var me=stage.hero
	var i=me.intent
	tapped=maxf(0.,tapped-dt)
	bot.me=me
	if stage.lesson>=0:
		_timers(dt)
		_lesson(dt)
		return
	if stage.scene!="" or not me.alive(): return
	_pick()
	if foe!=null and (me.state!="hold" or me.carry==foe):
		if bot.foe!=foe: bot.setup(me,foe,"climber" if foe.h>me.h*1.7 else "equal",level,rng.randi())
		bot.kind="climber" if foe.h>me.h*1.7 else "equal"
		bot.step(dt)
		_unstick(dt)
		return
	_timers(dt)
	if me.state in ["teeter","held","down","lock","mount","tug","climb"]:
		bot.foe=me
		bot._emergency(dt)
		return
	_forage(dt)

func _timers(dt:float) -> void:
	var i=stage.hero.intent
	i.move=Vector2.ZERO
	i.stick=Vector2.ZERO
	for b in bot.hold.keys():
		bot.hold[b]-=dt
		if bot.hold[b]<=0.:
			i.release(b)
			bot.hold.erase(b)

func _pick() -> void:
	var me=stage.hero
	foe=null
	if me.climb_on!=null:
		foe=me.climb_on
		return
	var c:Dictionary=stage.chapters[mini(stage.chapter,stage.chapters.size()-1)]
	var best:=INF
	if stage.busy_chapter() and me.mass>=c.ready*brave and (me.hp>45. or not stage.rivals.is_empty()):
		for b in stage.targets():
			var d:float=b.at().distance_to(me.at())
			if d<best:
				best=d
				foe=b
	# Whoever is already biting comes first.
	for r in stage.rivals:
		if not r.alive() or foe!=null and foe.at().distance_to(me.at())<3.*me.h: continue
		if r.at().distance_to(me.at())<2.*maxf(r.h,me.h) and r.mass<me.mass*2.5: foe=r

func _forage(dt:float) -> void:
	var me=stage.hero
	var i=me.intent
	if me.state=="hold":
		if tapped<=0.:
			i.tap("eat" if me.carry!=null and "food" in me.carry and me.carry.food>0. else "drop")
			tapped=.3
		return
	# Run from anything hunting that is too big to fight.
	for r in stage.rivals:
		if r.alive() and _dreads(r):
			i.move=(me.at()-r.at()).normalized()
			_unstick(dt)
			return
	patience_-=dt
	if patience_<=0. and trying!=null:
		given_up.append(trying)
		if given_up.size()>12: given_up.pop_front()
		trying=null
	if not _wanted(trying): trying=_choose()
	if trying==null:
		i.move=(-me.at()).normalized() if me.at().length()>4. else Vector2(0,-1)
		return
	if trying is Dictionary: _go_break(trying,dt)
	else: _go_eat(trying,dt)

func _dreads(r) -> bool:
	return r.mass>stage.hero.mass*2.5

func _wanted(thing) -> bool:
	if thing is Dictionary: return not thing.down and thing.fall<0.
	return thing!=null and is_instance_valid(thing) and not thing.gone and thing.held_by==null

func _choose():
	var me=stage.hero
	var best=null
	var best_d:=INF
	patience_=7.
	for p in stage.game.props:
		if p.gone or p.lost or p.held_by!=null or p.worth<.012*me.mass or 2.*p.r>1.1*me.h or _given_up(p): continue
		var d:float=Vector2(p.position.x,p.position.z).distance_to(me.at())/me.h-40.*minf(.1,p.worth/me.mass)
		if d<best_d:
			best_d=d
			best=p
	for t in stage.world.near(me.at(),9.*me.h):
		if t.down or t.fall>=0. or t.worth<.02*me.mass or t.tough>1.5*me.h or _given_up(t): continue
		var d:float=t.at.distance_to(me.at())/me.h-40.*minf(.1,t.worth/me.mass)
		if d<best_d:
			best_d=d
			best=t
	return best

func _given_up(thing) -> bool:
	return given_up.any(func(g): return is_same(g,thing))

func _go_eat(p,dt:float) -> void:
	var me=stage.hero
	var to:Vector2=Vector2(p.position.x,p.position.z)-me.at()
	me.intent.aim=p.position
	me.intent.move=to.normalized()
	if (2.*p.r>=me.h or p.stays(me)) and to.length()<p.r+.4*me.h and tapped<=0.:
		me.intent.tap("eat" if not p.rock and 2.*p.r<me.h else "punch")
		tapped=.35
	_unstick(dt)

func _go_break(t:Dictionary,dt:float) -> void:
	var me=stage.hero
	var to:Vector2=-stage.world.offset(t,me.at())
	me.intent.move=to.normalized()
	me.intent.aim=Vector3(me.position.x+to.x,me.h*.4,me.position.z+to.y)
	if to.length()<t.r+.55*me.h and tapped<=0.:
		me.intent.tap("punch")
		tapped=.25
	_unstick(dt)

# Trees and rocks: slide along when no ground is gained.
func _unstick(dt:float) -> void:
	var me=stage.hero
	if me.state!="move": return
	detour-=dt
	if me.intent.move.length()>.3:
		stuck=stuck+dt if me.at().distance_to(last)<.25*me.h*dt*me.tempo*2. else maxf(0.,stuck-dt)
		if stuck>.25:
			stuck=0.
			detour=rng.randf_range(.4,.9)
			turn=1. if rng.randf()<.5 else -1.
	last=me.at()
	if detour>0.: me.intent.move=me.intent.move.rotated(1.35*turn)

func _lesson(dt:float) -> void:
	var me=stage.hero
	var i=me.intent
	i.aim=me.position+Vector3(me.facing.x,0,me.facing.y)*me.h*3.
	match stage.lessons[stage.lesson].id:
		"move": i.move=Vector2(0,-1)
		"eat":
			if me.state=="hold": _forage(dt)
			else: _go(.0,.98,"",dt)
		"hit": _go(1.,1.6,"punch",dt)
		"grab": _go(.38,1.,"grab",dt,true)
		"throw":
			if me.state=="hold":
				if me.t>.3 and not bot.hold.has("kick"): _hold("kick",.9)
			else: _go(.38,1.,"grab",dt,true)
		"kick":
			if tapped<=0. and me.state=="move":
				i.tap("kick")
				tapped=1.
		"dive":
			if tapped<=0. and me.state=="move":
				i.tap("jump")
				tapped=1.
		"brace":
			if not bot.hold.has("brace") and me.state=="move": _hold("brace",.8)
		"slam":
			if tapped<=0. and me.state=="move":
				i.tap("slam")
				tapped=1.

func _go(low:float,high:float,button:String,_dt:float,rocks:=false) -> void:
	var me=stage.hero
	if not me.state in ["move","brace"]: return
	var best=null
	var d_best:=INF
	for p in stage.game.props:
		if p.gone or p.lost or p.bit or p.held_by!=null or p.rock!=rocks or 2.*p.r<low*me.h or 2.*p.r>high*me.h: continue
		var d:float=Vector2(p.position.x,p.position.z).distance_to(me.at())
		if d<d_best:
			d_best=d
			best=p
	if best==null: return
	var to:Vector2=Vector2(best.position.x,best.position.z)-me.at()
	me.intent.aim=best.position
	if button=="" or to.length()>best.r+.3*me.h: me.intent.move=to.normalized()
	if button!="" and to.length()<best.r+.4*me.h and tapped<=0.:
		if button=="grab": bot._tap("grab")
		else: me.intent.tap(button)
		tapped=.45
