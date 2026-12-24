extends "res://scripts/medieval/medieval_match.gd"
# A cobra held by the tail reaches much further than its middle: everything along it
# is hit, and the giant can hold on to it for longer.

func spin_sweep(who) -> void:
	super.spin_sweep(who)
	var load_=who.carry
	if load_==null or not load_.has_method("swung") or not load_.swung() or world==null: return
	var out:Vector2=who.facing
	var long:float=load_.reach_out()
	var base:float=.35*who.h
	for f in others(who):
		if f==load_ or f.team==who.team or f.state in ["held","thrown","ko","climb"] or f.lying(): continue
		var id:int=f.get_instance_id()
		if clock-float(who.struck.get(id,-9.))<.7: continue
		var p:=Geometry2D.get_closest_point_to_segment(f.at(),who.at()+out*base,who.at()+out*(base+long))
		if p.distance_to(f.at())>f.radius()+.10*load_.h: continue
		who.struck[id]=clock
		strike(who,f,Moves.TABLE.body,(Vector2(out.y,-out.x)*.8+out*.4).normalized(),1.)
	for k in 4:
		var p:Vector2=who.at()+out*(base+long*(k+1)/4.)
		var at:=Vector3(p.x,.45*who.h,p.y)
		if world.smash(at,.12*load_.h,1.0*pow(who.h/who.ref_height,2.),Vector2(out.y,-out.x),who) and k==3: note("hit",who,.5,at)
		if world.people!=null: world.people.struck(Vector3(p.x,.6,p.y),.10*load_.h,1.6,Vector2(out.y,-out.x),who)

# Stones above the reach of the arms stay where they are.
func rooted_choice(who) -> Dictionary:
	var found:=super.rooted_choice(who)
	if not found.is_empty() and float(found.thing.get("base",0.))>1.1*who.h: return {}
	return found
