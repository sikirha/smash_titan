extends StaticBody3D

const Outline=preload("res://scripts/threat_outline.gd")

signal collapsed(structure, at: Vector3, beneficiary: Node)
signal struck(at: Vector3, dir: Vector2, force: float)

var mass: float
var hp:float
var max_hp:float
var display_name:="건물"
var band_shown:=-1
var mask:MeshInstance3D
var tag:=ShaderMaterial.new()
var size_box: Vector3
var height: float:
	get: return size_box.y
var spawn: Vector3
var pos: Vector3
var intact: MeshInstance3D
var hull: CollisionShape3D
var broken := false
var falling := false
var velocity := Vector2.ZERO
var lean := Vector2.ZERO
var angular_velocity := Vector2.ZERO
var fall_dir := Vector2.ZERO
var beneficiary: Node
var body: StaticBody3D:
	get: return self
var gate := 0.0
var last_kind := ""
var last_source: Node

func setup(center: Vector3, size_: Vector3, weight: float, mesh: MeshInstance3D) -> void:
	spawn=center
	size_box=size_
	mass=weight
	max_hp=roundf(weight*.7)
	intact=mesh
	add_child(mesh)
	hull=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size_box
	hull.shape=box
	hull.position=Vector3.UP*size_box.y*.5
	add_child(hull)
	set_meta("structure_mass",mass)
	collision_mask=0
	reset()

func reset() -> void:
	broken=false
	hp=max_hp
	band_shown=-1
	if mask!=null: mask.hide()
	falling=false
	pos=spawn
	velocity=Vector2.ZERO
	lean=Vector2.ZERO
	angular_velocity=Vector2.ZERO
	fall_dir=Vector2.ZERO
	gate=0
	last_kind=""
	last_source=null
	beneficiary=null
	transform=Transform3D(Basis.IDENTITY,spawn)
	collision_layer=5
	hull.disabled=false
	intact.show()

func band_for(power:float) -> int:
	# A slow palm can rock an equal building. Charging at a moving pillar
	# is easier than breaking masonry straight through its wider base.
	var strength:=10.*pow(mass/100.,.48)
	if power>strength*(5.25 if mass>=90 else 1.86): return 0
	return 2 if power<strength*.68 else 1

func set_hover(band:int,renderer:Node) -> void:
	if band_shown==band: return
	band_shown=band
	if renderer==null: return
	if band<0:
		if mask!=null: mask.hide()
		return
	if mask==null:
		mask=MeshInstance3D.new()
		mask.mesh=intact.mesh
		mask.layers=Outline.MASK_LAYER
		mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tag.shader=renderer.surface_shader
		mask.material_override=tag
		intact.add_child(mask)
	tag.set_shader_parameter("tag",Outline.MASK_COLORS[band])
	mask.show()

func strike(point: Vector3, direction: Vector2, speed: float, source_mass: float, owner_fighter: Node, kind: String) -> void:
	if broken or speed<.01 or direction.length_squared()<.001: return
	var power:=10.*pow(maxf(source_mass,.01)/100.,.48)*(1.+4.*clampf(speed/6.8,0.,1.))
	if kind not in ["rock","swing_body","shatter"] and is_instance_valid(owner_fighter) and owner_fighter.has_method("combat_power"):
		power=owner_fighter.combat_power()
	var band:=band_for(power)
	if band==2: return
	if band!=0 and (falling or (gate>0 and owner_fighter==last_source and kind==last_kind)): return
	gate=.16
	last_source=owner_fighter
	last_kind=kind
	beneficiary=owner_fighter
	var dir:=direction.normalized()
	var ratio:=source_mass/mass
	var damage:=max_hp*clampf(sqrt(ratio)*(.10+.025*minf(speed,9.0)),.06,.40)
	if kind in ["shatter","shatter_charge"]: damage*=3.
	hp=0.0 if band==0 else maxf(0.0,hp-damage)
	if hp<=0.0:
		fall_dir=dir
		_break()
		return
	# Change in horizontal velocity from the normal component of the collision.
	# A low contact drives the base; higher contact puts more into rotation.
	var kick:=2.0*source_mass/(mass+source_mass)*speed
	var hit_height:=clampf(point.y-pos.y,.12,size_box.y)
	var slide_factor:=lerpf(.60,.35,hit_height/size_box.y)
	if kind=="slide": slide_factor*=1.30
	velocity=(velocity+dir*kick*slide_factor).limit_length(7.0)
	var inertia:=(size_box.y*size_box.y+_support_width(dir)*_support_width(dir))/3.0
	var turn:=kick*hit_height/maxf(inertia,.3)*1.30
	if kind=="shove": turn*=1.38
	angular_velocity=(angular_velocity+dir*turn).limit_length(9.5)
	if kick>2.5: struck.emit(point,dir,clampf(kick*.12,.25,1.05))

func _support_width(dir: Vector2) -> float:
	return absf(dir.x)*size_box.x+absf(dir.y)*size_box.z

func advance(dt: float, neighbors: Array) -> void:
	if broken or collision_layer==0: return
	gate=maxf(0,gate-dt)
	if not falling and velocity.is_zero_approx() and angular_velocity.is_zero_approx() and lean.is_zero_approx(): return
	var dest:=pos+Vector3(velocity.x,0,velocity.y)*dt
	var new_lean:=lean
	if falling:
		angular_velocity=fall_dir*(angular_velocity.dot(fall_dir)+7.6*dt)
		new_lean+=angular_velocity*dt
	else:
		angular_velocity+=(-8.5*lean-3.9*angular_velocity)*dt
		new_lean+=angular_velocity*dt
		if new_lean.length_squared()>.0001:
			var dir:=new_lean.normalized()
			# Once the center of mass passes the leading edge, gravity tips the building.
			if new_lean.length()>atan(_support_width(dir)/size_box.y):
				falling=true
				fall_dir=dir
				angular_velocity=dir*maxf(.80,angular_velocity.dot(dir))
		if new_lean.length()<.001 and angular_velocity.length()<.009:
			new_lean=Vector2.ZERO
			angular_velocity=Vector2.ZERO
	var pose:=_grounded_transform(dest,new_lean)
	# Check the swept position in small physics steps. A falling roof hitting
	# another intact building or the arena wall breaks at the point of contact.
	if not _clear(pose,neighbors):
		velocity=Vector2.ZERO
		if falling:
			_break()
			return
		dest=pos
		pose=_grounded_transform(dest,new_lean)
		if not _clear(pose,neighbors):
			angular_velocity=-angular_velocity*.24
			new_lean=lean
			pose=_grounded_transform(dest,new_lean)
	pos=dest
	lean=new_lean
	transform=pose
	velocity=velocity.move_toward(Vector2.ZERO,dt*(3.6 if falling else 2.9))
	if falling and lean.length()>=PI*.49: _break()

func _grounded_transform(base: Vector3, tilt: Vector2) -> Transform3D:
	if tilt.length_squared()<.0000001: return Transform3D(Basis.IDENTITY,base)
	var dir:=tilt.normalized()
	var axis:=Vector3(dir.y,0,-dir.x)
	var support:=_support_width(dir)*.5
	var pivot:=Vector3(dir.x,0,dir.y)*support
	var basis_:=Basis(axis,minf(tilt.length(),PI*.5))
	return Transform3D(basis_,base+pivot-basis_*pivot)

func _bounds(pose: Transform3D) -> AABB:
	return pose*AABB(Vector3(-size_box.x*.5,0,-size_box.z*.5),size_box)

func _clear(pose: Transform3D, neighbors: Array) -> bool:
	var bounds:=_bounds(pose)
	if bounds.position.x < -17.0 or bounds.end.x>17.0 or bounds.position.z< -12.0 or bounds.end.z>12.0: return false
	for other in neighbors:
		if other==self or other.broken: continue
		if bounds.intersects(other._bounds(other.transform)): return false
	return true

func impact_wear(amount:float,point:Vector3,dir:Vector2,source:Node) -> bool:
	if broken or amount<=0.: return false
	hp=maxf(0.,hp-amount)
	if hp>0.: return false
	beneficiary=source
	fall_dir=dir
	_break(point)
	return true

func _break(point:=Vector3.INF) -> void:
	if broken: return
	broken=true
	hp=0.0
	falling=false
	collision_layer=0
	hull.disabled=true
	intact.hide()
	var center:=transform*(Vector3.UP*size_box.y*.5)
	collapsed.emit(self,Vector3(center.x,.06,center.z) if point==Vector3.INF else point,beneficiary)
