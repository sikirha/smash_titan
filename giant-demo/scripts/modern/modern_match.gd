extends "res://scripts/medieval/medieval_match.gd"
# The fight rules of the city: tanks, helicopters and jets can be taken with R, and
# long things (chimneys, cranes, a whole train) hit along all of their length.

const Army := preload("res://scripts/modern/army.gd")

func grab_choice(who) -> Dictionary:
	var found:Dictionary=super.grab_choice(who)
	if who!=world.stage.hero: return found
	var unit:Dictionary=world.stage.army.reach_choice(who)
	if unit.is_empty() or not found.is_empty() and found.who is Brawler: return found
	# A machine is picked before the house behind it unless the cursor is far from it.
	if not found.is_empty() and unit.score>1.: return found
	rooted={}
	return {"kind":"take","who":unit.unit,"dir":unit.dir,"unit":true}

func catch_something(who) -> bool:
	if who!=world.stage.hero: return super.catch_something(who)
	var goal:=grab_choice(who)
	if not goal.has("unit"): return super.catch_something(who)
	var u=goal.who
	if u.cable!="": who.say("끌어왔다!","good")
	else: who.say("잡았다!","good")
	var p=world.stage.army.seize(u,who)
	world.add_child(p)
	add_prop(p)
	who.hold_kind="front"
	who.take(p)
	note("grip",who)
	world.stage.camera.kick(.3)
	return true

# How far beyond the hands a held thing reaches.
func _long(who) -> float:
	var p=who.carry
	if p==null or not "tall" in p or not "tree" in p or not p.tree or "kind" in p: return 0.
	return clampf(p.tall*.66,0.,2.2*who.h)

func _along(who,power:float,strike_:float) -> void:
	var long:=_long(who)
	if long<.5*who.h: return
	var out:Vector2=who.facing
	var side:=Vector2(-out.y,out.x)*signf(who.swing_rate if absf(who.swing_rate)>.1 else 1.)
	for f in others(who):
		if f.team==who.team or f.state in ["held","thrown","ko","climb"] or f.lying(): continue
		var id:int=f.get_instance_id()
		if clock-float(who.struck.get(id,-9.) if who.struck.get(id) is float else -9.)<.7: continue
		var p:=Geometry2D.get_closest_point_to_segment(f.at(),who.at(),who.at()+out*(.35*who.h+long))
		if p.distance_to(f.at())>f.radius()+.08*who.h: continue
		who.struck[id]=clock
		strike(who,f,Moves.TABLE.body,(side*.8+out*.4).normalized(),strike_)
	for k in 4:
		var p:Vector2=who.at()+out*(.35*who.h+long*(k+1)/4.)
		world.smash(Vector3(p.x,.45*who.h,p.y),maxf(.10*who.h,long*.13),power*pow(who.h/who.ref_height,2.),side,who)

func spin_sweep(who) -> void:
	super.spin_sweep(who)
	if who==world.stage.hero: _along(who,.8,1.)

func club(who,d:Dictionary) -> void:
	super.club(who,d)
	if who!=world.stage.hero or who.struck.has("long"): return
	who.struck["long"]=true
	_along(who,1.3,.9)
