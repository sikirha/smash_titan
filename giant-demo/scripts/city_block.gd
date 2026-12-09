extends StaticBody3D
# 도시 건물 중 거인 가까이에 있는 것만 실제 충돌체로 깨어난다.
# 그림은 도시 전체를 그리는 MultiMesh 칸을 그대로 쓰고, 들어 올리거나 던질 때만
# 자기 상자를 따로 그린다. 판정 API는 공룡 시대 소품(paleo_prop)과 같다.

const Outline=preload("res://scripts/threat_outline.gd")
signal shattered(item:Node, point:Vector3, collector:Node)
signal chipped(point:Vector3, dir:Vector2, strength:float)
signal worn(item:Node, point:Vector3, dir:Vector2, fraction:float)

const NAMES:=["주택","상가 건물","고층 빌딩"]
var world:Node
var index:=-1
var kind:=0
var material:="mineral"
var heft_ratio:=0.
var spawn_point:Vector3
var display_name:=""
var size_box:=Vector3.ONE
var height:=1.
var resistance:=1.
var hp:=1.
var max_hp:=1.
var reward:=1.
var broken:=false
var repeat_lock:=0.
var last_striker:=0
var band_shown:=-1
var damage_flash:=0.
var collision:=CollisionShape3D.new()
var box:=BoxShape3D.new()
var mask:MeshInstance3D
var tag:=ShaderMaterial.new()
var own_mesh:MeshInstance3D
var lifted:=false

func _ready() -> void:
	collision.shape=box
	add_child(collision)
	collision_mask=0

# collider_height: low houses still collide side-on with the giant's capsule.
# Without it the rounded bottom of the capsule rides onto a roof, the contact
# normal points up and the walk stalls. Joint selection and strikes use height.
func assign(owner_world:Node,i:int,at:Vector3,footprint:Vector2,h:float,k:int,mass_value:float,res:float,hp_fraction:float,collider_height:=0.) -> void:
	world=owner_world
	index=i
	kind=k
	display_name=NAMES[k]
	size_box=Vector3(footprint.x,h,footprint.y)
	height=h
	reward=mass_value
	resistance=res
	max_hp=maxf(1.,roundf(3.+mass_value*2.))
	hp=max_hp*hp_fraction
	spawn_point=at
	position=at
	rotation=Vector3.ZERO
	broken=false
	lifted=false
	repeat_lock=0.
	damage_flash=0.
	band_shown=-1
	var tall:=maxf(h,collider_height)
	box.size=Vector3(footprint.x*.94,tall,footprint.y*.94)
	collision.position.y=tall*.5
	collision_layer=5
	set_meta("structure_mass",reward)
	if mask!=null: mask.hide()
	if own_mesh!=null: own_mesh.hide()
	show()

func release() -> void:
	index=-1
	collision_layer=0
	if mask!=null: mask.hide()
	if own_mesh!=null: own_mesh.hide()
	hide()

func too_heavy_for(_f) -> bool:
	return false

func band_against(f) -> int:
	return band_for(f.combat_power())

func band_for(power:float) -> int:
	if power>=resistance*1.45: return 0
	return 2 if power<resistance*.63 else 1

func touch(power:float,point:Vector3,dir:Vector2,owner_fighter:Node,kind_:String) -> bool:
	if broken or not is_instance_valid(owner_fighter): return false
	var striker:=owner_fighter.get_instance_id()
	# Brushing a wall while walking is not a blow: a tower on its foundation
	# takes a body at a fraction of its running power, a fist or heel in full.
	if kind_=="body": power*=.45
	var band:=band_for(power)
	if band!=0 and repeat_lock>0 and last_striker==striker: return true
	last_striker=striker
	repeat_lock=.30
	if band==2:
		# Too strong to crack yet: the blow only scuffs the facade.
		chipped.emit(point,dir,.16)
		return true
	var weight:=1.30 if kind_ in ["kick","stomp","pound","jump","slide","shove"] else 1.0
	var damage:=max_hp*clampf(.23+.23*(power/resistance-.63),.23,.44)*weight
	if kind_ in ["shatter","shatter_charge"]: damage*=3.
	hp=0. if band==0 else maxf(0.,hp-damage)
	chipped.emit(point,dir,.64 if band==0 or hp<=0. else .27)
	if hp<=0.:
		shatter(point,owner_fighter,dir)
	else:
		damage_flash=.17
		worn.emit(self,point,dir,hp/max_hp)
	return true

func impact_wear(amount:float,point:Vector3,dir:Vector2,source:Node) -> bool:
	if broken or amount<=0.: return false
	hp=maxf(0.,hp-amount)
	if hp>0.:
		worn.emit(self,point,dir,hp/max_hp)
		return false
	chipped.emit(point,dir,.64)
	shatter(point,source,dir)
	return true

func shatter(point:Vector3,source:Node,dir:=Vector2.ZERO) -> void:
	if broken: return
	broken=true
	collision_layer=0
	if mask!=null: mask.hide()
	if own_mesh!=null: own_mesh.hide()
	shattered.emit(self,point,source)
	if world!=null and index>=0: world.block_shattered(self,point,source,dir)

func tick(dt:float) -> void:
	repeat_lock=maxf(0.,repeat_lock-dt)
	if broken: return
	var moved:=not global_position.is_equal_approx(spawn_point) or not is_zero_approx(rotation.y)
	if moved and not lifted:
		lifted=true
		if world!=null and index>=0: world.block_lifted(self)
		_show_own_mesh()
	if damage_flash>0. and world!=null and index>=0 and not lifted:
		damage_flash=maxf(0.,damage_flash-dt)
		world.shake_instance(index,.06*damage_flash/.17*sin(damage_flash*85.))

func _show_own_mesh() -> void:
	if own_mesh==null:
		own_mesh=MeshInstance3D.new()
		own_mesh.mesh=BoxMesh.new()
		add_child(own_mesh)
	var paint:=StandardMaterial3D.new()
	paint.albedo_color=world.building_color(index) if world!=null and index>=0 else Color("8d939a")
	paint.roughness=.9
	own_mesh.material_override=paint
	own_mesh.scale=size_box
	own_mesh.position.y=height*.5
	own_mesh.show()

func set_hover(band:int,renderer:Node) -> void:
	if band==band_shown: return
	band_shown=band
	if renderer==null: return
	if band<0:
		if mask!=null: mask.hide()
		return
	if mask==null:
		mask=MeshInstance3D.new()
		mask.mesh=BoxMesh.new()
		mask.layers=Outline.MASK_LAYER
		mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tag.shader=renderer.surface_shader
		mask.material_override=tag
		add_child(mask)
	mask.scale=size_box
	mask.position.y=height*.5
	tag.set_shader_parameter("tag",Outline.MASK_COLORS[band])
	mask.show()

func reset() -> void:
	pass
