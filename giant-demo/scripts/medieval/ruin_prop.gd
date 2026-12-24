extends "res://scripts/jurassic/morsel.gd"
# A house, tree, cart or trebuchet torn out of the ground: a club while it is held,
# a wreck wherever it lands.

var thing := {}
var wide := 3.                  # how far it hits when it bursts
var tree := false
var raised := 0.               # 1 with the thing held overhead
var tall := 1.                  # without what it stood on

func take_from(what:Dictionary,hero,world) -> void:
	thing=what
	stage=world.stage
	tall=float(what.get("long",what.h-float(what.get("base",0.))))
	tree=what.has("tree")
	wide=maxf(what.r,what.half.length() if what.has("half") else .8)
	r=clampf(what.half[what.half.min_axis_index()] if what.has("half") else maxf(what.r,.09*tall),.10*hero.h,.42*hero.h)
	mass=hero.mass*clampf(.10+.16*what.tough/hero.h,.06,.24)
	heft=hero.mass
	unit=hero.h/8.
	hull=99.
	material=what.material
	tint=what.tint
	worth=what.feed*pow(clampf(what.tough/hero.h/.7,0.,1.),1.3)*hero.prime
	food=0.
	position=Vector3(what.at.x,float(what.get("base",0.))+minf(tall*.5,r),what.at.y)
	var mi:=MeshInstance3D.new()
	mi.mesh=what.store.mesh
	# Its own copy of the paint: a house in the hands is never seen through.
	if what.store.mat!=null: mi.material_override=_solid(what.store.mat)
	else:
		for i in mi.mesh.get_surface_count():
			var paint:Material=mi.mesh.surface_get_material(i)
			if paint!=null: mi.set_surface_override_material(i,_solid(paint))
	var middle:float=tall*(.42 if not tree else .30)
	# Trees are held by the trunk, sticking out over the shoulder.
	mi.transform=Transform3D(what.get("hold",what.xf.basis),Vector3.DOWN*middle)
	add_child(mi)

func _solid(paint:Material) -> Material:
	var m:Material=paint.duplicate()
	if m is ShaderMaterial: m.set_shader_parameter("body",.001)
	return m

func loose() -> bool:
	return false

func stays(_hero) -> bool:
	return true

func hit_by(_by,_move:Dictionary) -> bool:
	return held_by==null

func follow() -> void:
	super.follow()
	if held_by==null: return
	var by=held_by
	# Up over the head, and down with the blow.
	raised=move_toward(raised,1. if by.spin<=0. and by.move_name!="club" and not tree else 0.,.09)
	if by.spin<=0.:
		position+=Vector3.UP*r*.55+Vector3(by.facing.x,0,by.facing.y)*r*.45
		var top:Vector3=by.position+Vector3.UP*(1.06*by.h+tall*.42)+Vector3(by.facing.x,0,by.facing.y)*.10*by.h
		position=position.lerp(top,smoothstep(0.,1.,raised))
	rotation=Vector3(0,atan2(by.facing.x,by.facing.y),0)
	if tree: rotation.x=.9 if by.move_name=="" and by.spin<=0. else 1.5

func become_free() -> void:
	super.become_free()
	wake()

func tick(dt:float) -> void:
	if held_by!=null or gone: 
		age+=dt
		return
	var before:=vel
	var from=thrower
	super.tick(dt)
	# Whatever it met, the ground included, is the end of it.
	if resting or from!=null and thrower==null or position.y<=r*1.02+arena.ground(position) and before.y<0.: burst(Vector2(before.x,before.z))

func burst(way:Vector2) -> void:
	if gone: return
	gone=true
	hide()
	var hero=stage.hero
	var at:=Vector3(position.x,maxf(.2*hero.h,position.y),position.z)
	stage.world.dust(Vector3(at.x,.1*hero.h,at.z),.42*wide+.12*hero.h,Color("#cdbb95"))
	stage.world.chips(at,.055*hero.h,tint,18,way.normalized())
	arena.note("crumble",self,1.1,at)
	if stage.people!=null: stage.people.struck(Vector3(at.x,.5,at.z),wide+.10*hero.h,1.5,way.normalized(),hero)
	for b in stage.rivals:
		if b.has_method("battered") and b.at().distance_to(Vector2(at.x,at.z))<b.radius()+wide+.25*hero.h: b.battered(clampf(22.*mass/hero.mass+6.,8.,14.),way.normalized())
	stage.world.smash(Vector3(at.x,.3*hero.h,at.z),maxf(wide*.6,.31*hero.h),.9*pow(hero.h/hero.ref_height,2.),way.normalized(),hero)
	stage.world.spill(at,wide*.5,worth,material,0.,tint)
	stage.game.happened.emit("throw_burst",hero,at,1.)
