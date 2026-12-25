extends RefCounted
# Computer opponents. They fill in the same BrawlIntent as a player and see an
# opponent's move only after a reaction delay, so feints and blocks work on them.
#   "equal"   a giant about the player's size
#   "colossus" many times larger: slow steps, telegraphed stomps, shaking climbers off
#   "climber" the small side of that fight (also used to test it)

const Moves := preload("res://scripts/brawl/brawl_moves.gd")

var kind := "equal"
var skill := .5                 # 0 easy .. 1 hard
var me
var foe
var rng := RandomNumberGenerator.new()
var think := 0.
var plan := ""
var plan_left := 0.
var seen := ""
var seen_age := 0.
var guard := 0.
var circle := 1.
var hold := {}
var climb_plan := "ankle"
var pull_dir := Vector2.ZERO
var last_counter := ""
var wiggle := 0.
var rest := 0.
var rising := 0.               # crouched under a leap, about to straighten up

func setup(who,against,what:String,level:float,seed_:=7) -> void:
	me=who
	foe=against
	kind=what
	skill=level
	rng.seed=seed_

func step(dt:float) -> void:
	var i=me.intent
	i.move=Vector2.ZERO
	i.stick=Vector2.ZERO
	for b in hold.keys():
		hold[b]-=dt
		if hold[b]<=0.:
			i.release(b)
			hold.erase(b)
	if foe==null or not foe.alive() or not me.alive():
		for b in i.BUTTONS: i.release(b)
		return
	i.aim=foe.position+Vector3.UP*foe.h*.5
	if foe.state!=seen:
		seen=foe.state
		seen_age=0.
	seen_age+=dt
	guard=maxf(0.,guard-dt)
	rest=maxf(0.,rest-dt)
	if _emergency(dt): return
	match kind:
		"equal": _equal(dt)
		"colossus": _colossus(dt)
		"climber": _climber(dt)

# The button that throws what is held, and the one that starts a tackle.
func _spin_key() -> String: return "kick" if me.full() else "grab"

func _tap(b:String) -> void:
	me.intent.press(b)
	hold[b]=.05

func _hold(b:String,time:float) -> void:
	me.intent.press(b)
	hold[b]=time

func reaction() -> float:
	return lerpf(.42,.16,skill)

# Keeping the feet, breaking holds, getting up.
func _emergency(dt:float) -> bool:
	var i=me.intent
	match me.state:
		"teeter":
			if me.t>reaction()*1.1:
				i.move=-me.tilt.normalized().rotated(rng.randf_range(-.5,.5)*(1.-skill))
				if skill>.35 and me.t>reaction()*1.6: i.down["brace"]=true
			hold["brace"]=.05
			return true
		"held","down":
			wiggle-=dt
			if wiggle<=0.:
				wiggle=lerpf(.42,.17,skill)
				me.wiggle_dir=Vector2.ZERO
				i.move=Vector2.RIGHT.rotated(rng.randf()*TAU)
			return true
		"lock":
			i.move=me.facing
			if rng.randf()<dt*lerpf(3.,7.,skill): _tap("punch")
			elif me.full() and me.t>.6 and rng.randf()<dt*.9: _tap("kick")
			return true
		"mount":
			if me.pinning!=null and me.pinning.limp>0. and not me.ending: _tap("jump")
			elif _ridden(dt): pass
			elif me.spent and rng.randf()<dt*lerpf(4.,9.,skill): _tap("punch")
			return true
		"leap": return true
		"hold":
			_carrying(dt)
			return true
	return false

# Answers what the animal under it does, as late and as unsure as it is skilled.
var misread := false
var read_of := ""

func _ridden(_dt:float) -> bool:
	if me.pinning==null or not "tussle" in me.pinning or me.pinning.tussle==null: return false
	var fight=me.pinning.tussle
	if fight.what!=read_of:
		read_of=fight.what
		misread=rng.randf()>.55+.45*skill
	if fight.what=="" or misread or fight.t<reaction(): return false
	if fight.what=="buck": me.intent.move=-fight.dir
	elif fight.open_to_fist(): _tap("punch")
	return true

func _carrying(_dt:float) -> void:
	var i=me.intent
	var key:=_spin_key()
	if me.light_load() and not ("food" in me.carry) and me.carry.has_method("take_blow"):
		if me.t>.5 and me.spin<=0. and not hold.has(key): _hold(key,rng.randf_range(.5,1.1))
		if me.carry==foe: i.aim=me.position+Vector3(cos(me.t),0,sin(me.t))*me.h*3.
		return
	if "food" in me.carry:
		if me.carry.food>0.: _tap("eat")
		elif me.t>.25 and me.spin<=0. and not hold.has(key): _hold(key,.45)
		return
	if me.full() and me.carry.limp>0. and me.spin<=0. and me.move_name=="" and not hold.has(key):
		if rng.randf()<.6: _tap("jump")
		else: _hold(key,1.3)
		return
	if me.full() and me.hold_kind=="head" and me.move_name in ["","face"] and me.grip>.35 and me.t<4.:
		if rng.randf()<_dt*9.: _tap("punch")
		return
	if me.spin<=0. and me.t>.35 and not hold.has(key):
		if rng.randf()<.35 and me.grip>.45: _tap("kick" if me.full() and rng.randf()<.5 else "punch")
		elif me.move_name=="": _hold(key,lerpf(.8,1.7,rng.randf()))
	# Throw toward the nearest house rather than into the open.
	i.aim=me.position+Vector3(me.facing.y,0,-me.facing.x)*me.h*3.

# From here to the opponent, and how far that is in own heights.
func reach_to() -> Array:
	var to:Vector2=foe.at()-me.at()
	return [to,to.length()/me.h]

func _equal(dt:float) -> void:
	var i=me.intent
	var to:Vector2=reach_to()[0]
	var d:float=reach_to()[1]
	var dir:=to.normalized()
	var fast:float=reaction()
	plan_left-=dt
	# Answers to what the opponent is doing.
	if seen_age>fast and seen_age<fast+.05 and me.state in ["move","brace"]:
		match seen:
			"dive","slide":
				if d<2.6 and rng.randf()<.30+.55*skill:
					guard=.55 if not me.full() or rng.randf()<.6 else -1.
					if guard<0.: rising=.30
					plan=""
			"brace":
				plan="throw" if rng.randf()<.6 else "shove"
				plan_left=1.
			"grab","push":
				if d<.8: _tap("punch")
			"teeter":
				plan="shove" if rng.randf()<.5 else "slide"
				plan_left=.9
	if rising>0.:
		# Down low, then up under the leap.
		rising-=dt
		i.down["brace"]=true
		hold["brace"]=.02
		if foe.state!="dive" or foe.at().distance_to(me.at())<.62*me.h: rising=0.
		return
	if guard>0.:
		i.down["brace"]=true
		hold["brace"]=.05
		return
	if me.full() and me.hp<me.max_hp*.75 and foe.state!="down" and d>1.1:
		# Something to grow back on, lying nearer than the fight.
		var bit=null
		var near:float=2.4*me.h
		for p in me.arena.props:
			if p.flesh<=0. or p.gone: continue
			var away:float=Vector2(p.position.x,p.position.z).distance_to(me.at())
			if away<near:
				near=away
				bit=p
		if bit!=null:
			i.move=(Vector2(bit.position.x,bit.position.z)-me.at()).normalized()
			return
	if me.full() and foe.state=="down" and rest<=0. and d<1.4:
		if rng.randf()<.55:
			_tap("grab")
			rest=1.6
			return
	if foe.state=="down":
		if d>.45: i.move=dir
		if me.arena.downed_near(me)==foe:
			if rest<=0.:
				if me.full(): _hold("kick" if rng.randf()<.6 else "punch",rng.randf_range(.1,1.2))
				else: _hold("punch",rng.randf_range(.5,1.4))
				rest=1.8
		return
	if foe.state in ["rise","ko"]:
		i.move=-dir*.4 if d<.9 else Vector2.ZERO
		return
	if plan_left<=0. or plan=="": _pick_equal(d)
	match plan:
		"circle":
			i.move=(dir.orthogonal()*circle+dir*clampf(d-1.25,-1.,1.)).limit_length(.62)
		"kick":
			i.move=dir if d>.72 else Vector2.ZERO
			if d<.80 and rest<=0. and me.state=="move":
				_tap("kick")
				rest=.7
			elif me.state=="kick" and me.move_name=="kick" and me.t>.28:
				# Follow up at the legs, or leave it at that.
				if rng.randf()<.35+.4*skill: _tap("kick")
				plan_left=0.
		"close","punch","shove","throw":
			i.move=dir if d>.50 else Vector2.ZERO
			if d<.66 and rest<=0. and me.state=="move":
				match plan:
					"punch":
						_tap("punch")
						if rng.randf()<.35: plan_left=0.
					"shove":
						_hold("punch",rng.randf_range(.7,1.2))
						plan_left=0.
						rest=.5
					"throw":
						_tap("grab")
						plan_left=0.
						rest=.5
			elif me.state=="punch" and me.t>.18 and rng.randf()<dt*(5.+8.*skill): _tap("punch")
		"slide":
			i.move=dir
			if d<.5+.45*me.pace() and d>.7 and me.running() and me.rush>.12 and rest<=0.:
				_tap("kick" if me.full() else "brace")
				plan_left=0.
				rest=1.2
			elif d<.6: plan="punch"
		"arm":
			i.move=dir
			if d<2.6 and me.running() and me.state=="move": _hold("punch",1.1)
			if d<.35: plan_left=0.
		"dive":
			i.move=dir
			if d<1.7 and d>.9 and rest<=0.:
				_tap("jump")
				plan_left=0.
				rest=1.4
		"slam":
			_tap("slam")
			plan_left=0.
		"skill":
			_tap("skill_a" if me.cooldown.skill_a<=0. else "skill_b")
			plan_left=0.
		"back":
			i.move=-dir*.8

func _pick_equal(d:float) -> void:
	circle=1. if rng.randf()<.5 else -1.
	plan_left=rng.randf_range(.7,1.5)
	var r:=rng.randf()
	if rng.randf()<lerpf(.5,.16,skill): plan="circle"
	elif d<1.6 and me.cooldown.slam<=0. and r<.12: plan="slam"
	elif d>1.2 and d<3.5 and (me.cooldown.skill_a<=0. or me.cooldown.skill_b<=0.) and r<.25: plan="skill"
	elif d>1.6: plan=["close","slide","dive","punch"][rng.randi()%4]
	else: plan=["punch","punch","shove","throw","throw","back"][rng.randi()%6]
	if me.full() and plan in ["punch","shove"] and rng.randf()<.38: plan="kick"
	if me.full() and d>1.8 and rng.randf()<.28: plan="arm"
	if plan=="slide" or plan=="arm" or plan=="dive": plan_left=2.2
	if plan=="close": plan="punch"

func _colossus(dt:float) -> void:
	var i=me.intent
	if not me.climbers.is_empty():
		var c=me.climbers[0]
		if c==foe or true:
			# Lean against whoever hauls on the head, late and not fully.
			if me.tilt.length()>.2: i.move=-me.tilt.normalized()*lerpf(.3,.8,skill)
			if me.leg_wear>.55 and skill>.3: rest-=dt*.8
			if rest<=0. and me.state=="move":
				var choices:=["brace"]
				if me.arena.can_pluck(me,c): choices.append_array(["grab","grab"])
				if c.climb_zone()=="back" and me.hp>me.max_hp*.25: choices.append("jump")
				var pick:String=choices[rng.randi()%choices.size()]
				if pick==last_counter: pick=choices[rng.randi()%choices.size()]
				last_counter=pick
				_tap(pick)
				rest=rng.randf_range(4.2,6.5)*lerpf(1.35,.75,skill)
		return
	var to:Vector2=foe.at()-me.at()
	var d:float=to.length()/me.h
	var dir:=to.normalized()
	i.move=dir*((.42/minf(1.,me.swift())) if d>.42 else 0.)
	if d<.62 and rest<=0. and me.state=="move" and absf(me.facing.angle_to(dir))<1.3:
		var r:=rng.randf()
		if r<.62: _tap("punch")
		elif r<.80 and me.cooldown.slam<=0.: _tap("slam")
		elif foe.on_feet(): _tap("grab")
		rest=rng.randf_range(1.9,3.2)*lerpf(1.35,.8,skill)
	elif d>1.1 and rest<=0. and me.cooldown.skill_a<=0. and rng.randf()<dt*.4:
		_tap("skill_a")
		rest=2.5

func _climber(dt:float) -> void:
	var i=me.intent
	var big=foe
	if me.state!="climb":
		climb_plan="ankle"
		if big.state in ["down","rise","fall"]:
			var head:Vector2=big.at()+big.fall_dir*big.h*.8
			var goal:Vector2=head-me.at()
			if big.state=="fall": goal=big.fall_dir.orthogonal()
			if goal.length()>.6*me.h or big.state!="down": i.move=goal.normalized() if big.state!="rise" else -goal.normalized()
			elif me.state=="move" and rng.randf()<dt*6.: _tap("punch")
			return
		var to:Vector2=me.arena.nearest_skin(me,big).planar-me.at()
		var gap:float=me.arena.nearest_skin(me,big).gap/me.h
		if me.stamina<65.:
			i.move=(-to.normalized()+to.normalized().orthogonal()*.5).normalized() if gap<4. else Vector2.ZERO
			return
		i.move=to.normalized()
		# Step out of the marked circle.
		for m in me.arena.stomp_marks:
			var off:Vector2=me.at()-Vector2(m.at.x,m.at.z)
			if off.length()<m.r*1.5: i.move=(off.normalized() if off.length()>.1 else to.normalized().orthogonal())
		if gap<(1.7 if me.full() else .95) and me.state=="move" and rng.randf()<dt*8.: _tap("grab")
		return
	# On the body.
	if big.state=="shake" and big.t*1./big.tempo>reaction():
		i.down["brace"]=true
		hold["brace"]=.06
		return
	if me.stamina<14. or (big.state=="fall" and big.t>.12):
		i.move=big.fall_dir.orthogonal() if big.state=="fall" else Vector2.ZERO
		_tap("jump")
		return
	if big.state=="pluck" and big.pluck_target==me and big.t>.12:
		i.stick=Vector2(circle,.6)
		return
	think-=dt
	if climb_plan=="ankle":
		if me.climb_s>.14: i.stick.y=-1.
		elif rng.randf()<dt*9.: _tap("punch")
		if me.stamina<(45. if big.leg_wear<.6 else 18.): climb_plan="up"
	elif climb_plan=="up":
		if me.climb_s<.95:
			i.stick.y=1.
			if absf(me.climb_phi)>.3: i.stick.x=-signf(me.climb_phi)
			if me.climb_zone()=="back" and me.hp<60. and rng.randf()<dt: _tap("eat")
		else:
			climb_plan="head"
			pull_dir=big.facing.rotated(PI if rng.randf()<.6 else rng.randf_range(-1.6,1.6))
	else:
		# Haul in time with the sway.
		var with:Vector2=big.tilt if big.tilt.length()>.08 else pull_dir
		i.stick=Vector2(1.,0.)
		i.move=with.normalized()
		if rng.randf()<dt*1.2: _tap("punch")
