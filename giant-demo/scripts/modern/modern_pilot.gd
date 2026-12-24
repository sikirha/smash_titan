extends "res://scripts/medieval/town_pilot.gd"
# The pilot in the modern city: breaks the ice, hunts tanks, helicopters and jets,
# shakes off cables and leaves the red circles.

var prey = null
var click := 0.
var brace_for := 0.

func _lesson(dt:float) -> void:
	var me=stage.hero
	match stage.lessons[stage.lesson].id:
		"ice":
			click-=dt
			if click<=0.:
				click=.16
				me.intent.tap("punch")
		"eat": _forage(dt)
		"grab": _tear(dt)
		"throw":
			if me.state=="hold":
				if me.t>.3 and not bot.hold.has("kick"): _hold("kick",.9)
			else: _tear(dt)

func _tear(dt:float) -> void:
	var me=stage.hero
	var t:Dictionary=stage.game.rooted_choice(me)
	if t.is_empty(): return _forage(dt)
	me.intent.aim=Vector3(t.thing.at.x,.5*me.h,t.thing.at.y)
	if tapped<=0.:
		bot._tap("grab")
		tapped=.6

func _react(dt:float) -> bool:
	var me=stage.hero
	if not stage.army.ropes.is_empty():
		brace_for+=dt
		if brace_for>1.2:
			_timers(dt)
			me.intent.down["brace"]=true
			bot.hold["brace"]=.08
			return true
	else: brace_for=0.
	for b in stage.rivals:
		if b.kind=="robot" and b.state=="ray":
			_timers(dt)
			var from:Vector2=me.at()-Vector2(b.beam_at.x,b.beam_at.z)
			var round_:Vector2=(me.at()-b.at()).normalized().orthogonal()
			if round_.dot(from)<0.: round_=-round_
			me.intent.move=round_
			return true
	return super._react(dt)

func _pick() -> void:
	super._pick()
	prey=null
	var id:String=stage.chapters[mini(stage.chapter,stage.chapters.size()-1)].id
	if stage.QUOTAS.has(id):
		mark=null
		if foe!=null and not foe is Brawler: foe=null
		var me=stage.hero
		var best:=INF
		if stage.ready_told and me.hp>30.:
			for u in stage.army.goals():
				if u.state=="away": continue
				var d:float=u.at().distance_to(me.at())
				if d<best:
					best=d
					prey=u
	elif foe!=null and not foe is Brawler: foe=null

const Brawler := preload("res://scripts/brawl/brawler.gd")

func _forage(dt:float) -> void:
	var me=stage.hero
	if prey==null or me.state=="hold": return super._forage(dt)
	var to:Vector2=prey.at()-me.at()
	me.intent.aim=prey.position
	me.intent.move=to.normalized()
	if to.length()<.62*me.h and tapped<=0.:
		if prey.r<.4*me.h and rng.randf()<.3: bot._tap("grab")
		else: me.intent.tap("kick" if prey.position.y<.3*me.h else "punch")
		tapped=.3
	_unstick(dt)
