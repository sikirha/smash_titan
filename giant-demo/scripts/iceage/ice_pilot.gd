extends "res://scripts/jurassic/pilot.gd"
# The pilot with what the Ice Age asks for: catch a charging head, step away from
# charges and falling stones, block a pounce, roll out a fire. It reacts about as
# late as a person does and misses some.

var seen_for := 0.              # how long the present danger has been in view
var nerve := true               # whether it manages this one
var danger := ""

func step(dt:float) -> void:
	var me=stage.hero
	if stage.scene=="" and me.alive() and me.state in ["move","brace"] and _react(dt):
		return
	super.step(dt)

# Blood loss alone is no reason to run for ever: eating on the way heals.
func _dreads(r) -> bool:
	return r.mass>stage.hero.prime*2.5 or stage.hero.hp<40. and r.at().distance_to(stage.hero.at())<2.2*r.h

func _react(dt:float) -> bool:
	var me=stage.hero
	var i=me.intent
	var now:=""
	var who=null
	for b in stage.rivals:
		if b.state=="charge" or b.state=="windup" and b.planned in ["charge","pounce"]:
			if b.facing.dot((me.at()-b.at()).normalized())>.75:
				now="charge" if b.planned=="charge" else "pounce"
				who=b
	if now=="" and stage.world.burn_left>0.: now="fire"
	if not me.climbers.is_empty(): now="cat"
	if now=="":
		for m in stage.game.stomp_marks:
			if Vector2(m.at.x,m.at.z).distance_to(me.at())<m.r+.3*me.h: now="stone"
	if now!=danger:
		danger=now
		seen_for=0.
		nerve=rng.randf()<.72
	if now=="" or not nerve: return false
	seen_for+=dt
	if seen_for<.32: return false
	_timers(dt)
	match now:
		"cat":
			if not bot.hold.has("brace"): bot._hold("brace",.25)
			return true
		"fire":
			bot._tap("jump")
			return true
		"stone":
			var m:Dictionary=stage.game.stomp_marks[0]
			var off:Vector2=me.at()-Vector2(m.at.x,m.at.z)
			i.move=off.normalized() if off.length()>.05 else Vector2.RIGHT
			return true
		"pounce":
			i.aim=who.position
			i.down["brace"]=true
			bot.hold["brace"]=.06
			return true
		"charge":
			i.aim=who.position
			var to:Vector2=who.at()-me.at()
			if who.wrestles(me) and who.even_with(me):
				# Stand and wait for the head.
				if who.state=="charge" and to.length()-who.body.long[1]*who.h<.75*me.h+.05*who.vel.length() and tapped<=0.:
					bot._tap("grab")
					tapped=.4
				return true
			i.move=to.normalized().orthogonal()*(1. if to.cross(who.facing)>0. else -1.)
			return true
	return false
