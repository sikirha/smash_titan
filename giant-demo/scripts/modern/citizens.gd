extends "res://scripts/medieval/people.gd"
# People of the modern city, down among the cars: dots to a giant of 50 m, gone from
# sight at 160 m. Whoever is left behind turns up again on a street near the giant.
# Nobody takes refuge anywhere; the stars are the answer of the army, not of a castle.

const COATS := [Color("#3a4252"),Color("#8a3b3b"),Color("#c9c2b4"),Color("#2f5d73"),Color("#d9a441"),Color("#5a6b4e"),Color("#7a4d78"),Color("#e2e2e2")]
const TOO_BIG := 160.

func build() -> void:
	span=3400.
	super.build()

func _home_for(p) -> Vector2:
	return _street(rng.randf_range(40.,260.) if p.job=="folk" else rng.randf_range(90.,220.))

func _street(far:float) -> Vector2:
	var hero=stage.hero
	for i in 8:
		var at:Vector2=hero.at()+Vector2.from_angle(rng.randf()*TAU)*far
		var lane:=((at/110.-Vector2(.5,.5)).round()+Vector2(.5,.5))*110.
		if rng.randf()<.5: at.x=lane.x+(12.5 if rng.randf()<.5 else -12.5)
		else: at.y=lane.y+(12.5 if rng.randf()<.5 else -12.5)
		if stage.world.dry(at)>4. and at.length()<3300.: return at
	return hero.at()+Vector2(0,-far)

func _cloth_for(p) -> Color:
	return COATS[rng.randi()%COATS.size()] if p.job=="folk" else Color("#4b5236")

func step(dt:float) -> void:
	_alarm(dt)
	visible=stage.hero.h<TOO_BIG
	if not visible: return
	super.step(dt)
	var here:Vector2=stage.hero.at()
	var far:=maxf(330.,3.6*stage.hero.h)
	for p in list:
		if p.i%30!=turn*5: continue
		if p.mood in ["out","gone","down"] and p.t>9. or p.at.distance_to(here)>far*1.5:
			p.at=_street(far*rng.randf_range(.75,1.1))
			p.home=p.at
			p.goal=p.at
			p.y=0.
			p.mood="calm"
			p.t=0.
			p.fell_far=false

func _step_alarm(_dt:float) -> void:
	pass

# By chapter, and one more for whoever has just been busy.
func _alarm(dt:float) -> void:
	quiet+=dt
	scream_left-=dt
	if quiet>10.: heat=maxf(0.,heat-dt*2.)
	var now:int=stage.least_alarm()
	if now>0 and heat>90.: now=mini(5,now+1)
	if now>stars: stage.alarm(now)
	stars=now

func evacuate() -> void:
	pass

func misdeed(_at:Vector2,weight:float) -> void:
	heat=minf(heat+weight*.5,160.)
	quiet=0.

# A person is no handful for these hands.
func _reachable(_hero) -> void:
	pass

func _gear(p,placed:Transform3D,fr:Vector3) -> void:
	var up_:Vector3=placed.basis.y.normalized()
	var head:Vector3=placed.origin+placed.basis.y*float(look.info[look.by_name[Look.VARIANTS[look.variant_of[p.i]]]].height)*.93
	look.add_gear("helm",Transform3D(Basis(placed.basis.x.normalized(),up_,placed.basis.z.normalized()).scaled(Vector3(.30,.22,.32)),head-up_*.03),Color("#3f4630"))
	var hand:Transform3D=placed*look.hand(p.i,int(fr.x),0)
	var way:Vector3=placed.basis.z.normalized()
	var side:=placed.basis.x.normalized()
	look.add_gear("shaft",Transform3D(Basis(side,way,side.cross(way)).scaled_local(Vector3(.07,.9,.07)),hand.origin+way*.2),Color("#24262a"))
