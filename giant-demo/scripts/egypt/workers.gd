extends "res://scripts/medieval/people.gd"
# The people of Egypt: gangs that haul stone, the city, the temple and the Pharaoh's
# foot soldiers. The crowd rules are those of the Medieval town.

const LINEN := [Color("#e9e0c8"),Color("#d9cba8"),Color("#f2ecdc"),Color("#c9b68c"),Color("#d8c7a0"),Color("#b98f5e")]
const TEAM := 14                # who pulls one sledge

func _home_for(p) -> Vector2:
	var world=stage.world
	if p.job!="folk":
		var post:Vector2=[Vector2(95,-96),Vector2(118,-6),Vector2(24,-22),Vector2(-24,-20),Vector2(95,-140)][p.i%5]
		return post+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(3.,13.)
	if p.i<TEAM*2: return world.sleds[p.i/TEAM].from
	var k:=rng.randf()
	if k<.36: return world.ring_point(9.,40.)
	if k<.88: return world.CITY+Vector2(rng.randf_range(-66.,66.),rng.randf_range(-58.,70.))
	return world.VILLAGES[p.i%4]+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(5.,18.)

func _cloth_for(p) -> Color:
	return LINEN[rng.randi()%LINEN.size()] if p.job=="folk" else (Color("#f0e6cc") if p.job=="spear" else Color("#cf9a4a"))

# Two lines at the ropes, bent into the pull, until something frightens them.
func _at_work(p,dt:float) -> bool:
	if p.i>=TEAM*2 or p.mood!="calm": return false
	var s:Dictionary=stage.world.sleds[p.i/TEAM]
	if s.free or s.thing.fall>=0. or stars>0 or stage.lesson<0 and stage.scene=="":
		s.free=true
		return false
	var dir:Vector2=(s.to-s.from).normalized()
	var k:int=p.i%TEAM
	p.at=s.thing.at+dir*(3.2+1.05*(k/2))+dir.orthogonal()*(.62 if k%2 else -.62)
	p.yaw=atan2(dir.x,dir.y)
	p.speed=1.
	p.phase+=dt*.62
	p.goal=p.at
	p.home=p.at
	return true

func _gear(p,placed:Transform3D,fr:Vector3) -> void:
	var up_:Vector3=placed.basis.y.normalized()
	var head:Vector3=placed.origin+placed.basis.y*float(look.info[look.by_name[Look.VARIANTS[look.variant_of[p.i]]]].height)*.93
	look.add_gear("helm",Transform3D(Basis(placed.basis.x.normalized(),up_,placed.basis.z.normalized()).scaled(Vector3(.30,.24,.32)),head-up_*.05),Color("#2f68a0") if p.i%4<2 else Color("#efe7d2"))
	var hand:Transform3D=placed*look.hand(p.i,int(fr.x),1 if p.job=="bow" else 0)
	if p.job=="spear":
		var way:Vector3=(up_*.9+placed.basis.z.normalized()*.35).normalized()
		var side:Vector3=way.cross(placed.basis.z.normalized()).normalized()
		var b:=Basis(side,way,side.cross(way))
		look.add_gear("shaft",Transform3D(b.scaled_local(Vector3(.035,2.2,.035)),hand.origin+way*.35),Color("#8a6236"))
		look.add_gear("tip",Transform3D(b.scaled_local(Vector3(.09,.26,.09)),hand.origin+way*1.56),Color("#d29a44"))
	else: look.add_gear("bow",Transform3D(Basis(placed.basis.x.normalized(),up_,placed.basis.z.normalized()).scaled(Vector3(1.,1.35,1.)),hand.origin),Color("#8a6236"))
