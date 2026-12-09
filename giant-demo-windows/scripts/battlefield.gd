extends Node3D

const Duel := preload("res://scripts/duel.gd")
const Rig := preload("res://scripts/body_rig.gd")
signal message(words: String)
signal strike(position: Vector3, direction: Vector2, strength: float)
signal rubble_collected(collector: Node, amount: float)
signal material_absorbed(collector: Node, material: String, amount: float, special_chance: float)

const ROCK_RADIUS := 0.48
const PICKUP_DISTANCE := 2.4
const ROCK_MASS := 18.0
var rock: MeshInstance3D
var carrier
var thrown_by
var rock_owner: Node
var weapon_body_hit:Callable
var weapon_surface_hit:Callable
var momentum := Vector3.ZERO
var lockout := 0.0
var rng := RandomNumberGenerator.new()
const CHIP_LIMIT:=132
var chips:Array[Dictionary]=[]
var chip_batches:Array[MultiMesh]=[]
var waves: Array = []
var absorption: Array[Dictionary] = []
var rubble: Array[Dictionary] = []
var rubble_meshes: Array[ArrayMesh] = []
var wood_mesh: ArrayMesh
var glow_mesh:=SphereMesh.new()
var chip_mesh := BoxMesh.new()
var flesh_materials:Array[StandardMaterial3D]=[]
var sand_grain := SphereMesh.new()
var dust_material := StandardMaterial3D.new()
var ripple_mesh:=TorusMesh.new()
var arena
# Prologue: rubble is drawn and scattered at the size of what broke, from berry crumbs to boulders.
var scale_pieces:=false
# City demo: rubble is drawn at the volume of its mass at this density (0 = off).
var rubble_density:=0.

func floor_half() -> Vector2:
	return (arena.half_extent if arena!=null else Vector2(17.,12.))-Vector2(.5,.5)
var player_collects_rubble:=false
var supply_cooldown:=0.
const SUPPLY_BATCH_KG:=105.
const SUPPLY_CAP:=21
var floor_ring: MeshInstance3D

func _ready() -> void:
	rng.seed = 312
	chip_mesh.size = Vector3.ONE
	dust_material.albedo_color = Color("#946641")
	dust_material.roughness = 0.98
	chip_mesh.material = dust_material
	sand_grain.radial_segments=5
	sand_grain.rings=1
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_color=Color("#c9a97b")
	sand_grain.material=sand_mat
	add_chip_batch(chip_mesh)
	add_chip_batch(sand_grain)
	ripple_mesh.inner_radius=.87
	ripple_mesh.outer_radius=1.
	ripple_mesh.rings=26
	ripple_mesh.ring_segments=4
	glow_mesh.radial_segments=6
	glow_mesh.rings=2
	var amber:=StandardMaterial3D.new()
	amber.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	amber.albedo_color=Color("#ffda86")
	glow_mesh.material=amber
	for style in 3: rubble_meshes.append(make_rubble_mesh(style))
	wood_mesh=make_wood_mesh()
	rock = MeshInstance3D.new()
	var stone := SphereMesh.new()
	stone.radial_segments = 7
	stone.rings = 3
	stone.height = 1.0
	stone.radius = 0.67
	var chisel := SurfaceTool.new()
	chisel.create_from(stone,0)
	chisel.deindex()
	chisel.set_smooth_group(-1)
	chisel.generate_normals()
	rock.mesh = chisel.commit()
	var basalt := StandardMaterial3D.new()
	basalt.albedo_color = Color("#536164")
	basalt.roughness = 1.0
	rock.material_override = basalt
	add_child(rock)
	floor_ring = MeshInstance3D.new()
	var guide := TorusMesh.new()
	guide.inner_radius = 0.64
	guide.outer_radius = 0.68
	guide.rings = 32
	guide.ring_segments = 4
	var guide_mat := StandardMaterial3D.new()
	guide_mat.albedo_color = Color("#f7d999")
	guide_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guide.material = guide_mat
	floor_ring.mesh = guide
	add_child(floor_ring)

func reset() -> void:
	if is_instance_valid(carrier):
		carrier.set_meta("carrying_rock",false)
		carrier.carried_prop_mass=0.
	carrier = null
	thrown_by = null
	rock_owner=null
	momentum = Vector3.ZERO
	lockout = 0
	rock.show()
	rock.position = Vector3(-2.9,ROCK_RADIUS,2.1)
	rock.rotation = Vector3(0.08,0.7,-0.14)
	floor_ring.hide()
	chips.clear()
	for batch in chip_batches: batch.visible_instance_count=0
	for group in [waves,absorption,rubble]:
		for part in group: part.node.queue_free()
		group.clear()

func hand(f) -> Vector3:
	return f.position + Vector3(f.facing.x*0.67,2.64,f.facing.y*0.67)*f.size_factor

func can_reach_rock(f) -> bool:
	if not rock.visible or carrier!=null or momentum.length()>=2.0: return false
	var offset:Vector2=Vector2(rock.position.x,rock.position.z)-f.planar_position()
	return offset.length()<PICKUP_DISTANCE and (offset.length()<.50 or f.facing.dot(offset.normalized())>.60) and absf(rock.position.y-ROCK_RADIUS)<.55

func rock_action(f) -> void:
	if f.state not in ["idle","run","brace","brake"]: return
	if carrier == f:
		var dir: Vector2 = f.facing
		carrier = null
		thrown_by = f
		rock_owner=f
		f.set_meta("carrying_rock",false)
		f.carried_prop_mass=0.
		momentum = Vector3(dir.x,0,dir.y)*(8.7+f.move_speed*0.58) + Vector3.UP*1.75
		f.recoil -= dir*0.7
		f.move_speed *= 0.79
		lockout = 0.38
		message.emit("바위 투척")
	elif can_reach_rock(f):
		if f.mass*f.upper_ratio < ROCK_MASS*1.6:
			message.emit("상체 질량이 부족해 바위를 들 수 없어.")
			return
		carrier = f
		rock_owner=f
		thrown_by = null
		f.set_meta("carrying_rock",true)
		f.carried_prop_mass=ROCK_MASS
		momentum = Vector3.ZERO
		f.move_speed *= 0.64
		rock.position = hand(f)
		message.emit("바위를 들었어. 던질 방향을 보고 다시 R을 눌러.")

func add_chip_batch(mesh:Mesh,material:Material=null) -> void:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh
	batch.instance_count=CHIP_LIMIT
	batch.visible_instance_count=0
	var display:=MultiMeshInstance3D.new()
	display.multimesh=batch
	display.material_override=material
	display.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)
	chip_batches.append(batch)

func add_chip(batch:int,at:Vector3,rotation_:Vector3,size:Vector3,velocity:Vector3,life:float) -> void:
	var pose:=Transform3D(Basis.from_euler(rotation_).scaled_local(size),at)
	chips.append({"batch":batch,"pose":pose,"v":velocity,"life":life})

func burst(pos: Vector3, dir: Vector2, strength: float, grounded := false) -> void:
	var force := clampf(strength,0.20,1.6)
	for i in clampi(roundi(force*9)+3,3,16):
		if chips.size()>=88: break
		var size := rng.randf_range(0.045,0.115)*force
		var at:=pos+Vector3(rng.randf_range(-0.16,0.16),0,rng.randf_range(-0.16,0.16))
		var angles:=Vector3(rng.randf(),rng.randf()*PI,0)
		var spread := Vector2.RIGHT.rotated(rng.randf()*TAU)*rng.randf_range(0.4,2.3)
		var kick := (dir*1.7+spread)*force
		add_chip(0,at,angles,Vector3(size*1.5,size*.8,size),Vector3(kick.x,rng.randf_range(.8,3.2),kick.y),rng.randf_range(.20,.54))
	if not grounded and force<0.82: return
	var ripple := MeshInstance3D.new()
	ripple.mesh = ripple_mesh
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#fae1a3a0")
	ripple.material_override = mat
	ripple.position = Vector3(pos.x,0.027,pos.z)
	ripple.scale = Vector3(.15,.05,.15)
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ripple)
	waves.append({"node":ripple,"mat":mat,"t":0.0,"size":force})

func fx_step(dt: float) -> void:
	for i in range(absorption.size()-1,-1,-1):
		var mote:=absorption[i]
		mote.t=minf(1.0,mote.t+dt/.30)
		if mote.t>=1.0 or not is_instance_valid(mote.target):
			mote.node.queue_free()
			absorption.remove_at(i)
			continue
		var chest:Vector3=mote.target.position+Vector3.UP*mote.target.size_factor*1.65
		mote.node.position=mote.start.lerp(chest,smoothstep(0.0,1.0,mote.t))+Vector3.UP*sin(PI*mote.t)*.24
		mote.node.scale=Vector3.ONE*lerpf(.16,.035,mote.t)
	advance_chips(dt)
	for i in range(waves.size()-1,-1,-1):
		var w: Dictionary = waves[i]
		w.t += dt*3.0
		var r := (0.22+float(w.t)*1.35)*float(w.size)
		w.node.scale = Vector3(r,0.055,r)
		w.mat.albedo_color.a = maxf(0,0.56*(1.0-float(w.t)))
		if w.t>=1:
			w.node.queue_free()
			waves.remove_at(i)

func advance_chips(dt:float) -> void:
	if chips.is_empty(): return
	var counts:=PackedInt32Array()
	counts.resize(chip_batches.size())
	var turn:=Basis(Vector3.BACK,3.*dt)
	var shrink:=exp(-10.*dt)
	for i in range(chips.size()-1,-1,-1):
		var item: Dictionary = chips[i]
		item.life -= dt
		item.v.y -= 10.0*dt
		var pose:Transform3D=item.pose
		pose.origin+=Vector3(item.v)*dt
		if item.life<=0 or pose.origin.y<0:
			chips.remove_at(i)
			continue
		pose.basis=turn*pose.basis
		if item.life<.14: pose.basis=pose.basis.scaled(Vector3.ONE*shrink)
		item.pose=pose
		var batch:int=item.batch
		chip_batches[batch].set_instance_transform(counts[batch],pose)
		counts[batch]+=1
	for i in chip_batches.size(): chip_batches[i].visible_instance_count=counts[i]

func show_absorption(point: Vector3, target: Node3D) -> void:
	for i in 4:
		var mote:=MeshInstance3D.new()
		mote.mesh=glow_mesh
		mote.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mote)
		var angle:=i*TAU/4.0
		mote.position=point+Vector3(cos(angle)*.15,.12+.07*(i%3),sin(angle)*.15)
		mote.scale=Vector3.ONE*.16
		absorption.append({"node":mote,"target":target,"start":mote.position,"t":0.0})

# A split log section: bark sides and a pale cut face, so wood reads apart from stone.
func make_wood_mesh() -> ArrayMesh:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	builder.set_material(mat)
	var sides:=7
	var bark:=Color("#6b4426")
	var core:=Color("#d9a86a")
	for i in sides:
		var a:=TAU*i/sides
		var b:=TAU*(i+1)/sides
		var r1:=.21+.03*(i%2)
		var r2:=.21+.03*((i+1)%2)
		var p0:=Vector3(-.42,.22+sin(a)*r1,cos(a)*r1)
		var p1:=Vector3(-.42,.22+sin(b)*r2,cos(b)*r2)
		var q0:=Vector3(.42,.22+sin(a)*r1,cos(a)*r1)
		var q1:=Vector3(.42,.22+sin(b)*r2,cos(b)*r2)
		for v in [p0,q0,q1,p0,q1,p1]:
			builder.set_color(bark.lightened(.05*(i%3)))
			builder.add_vertex(v)
		for v in [Vector3(-.42,.22,0),p1,p0]:
			builder.set_color(core)
			builder.add_vertex(v)
		for v in [Vector3(.42,.22,0),q0,q1]:
			builder.set_color(core.darkened(.06))
			builder.add_vertex(v)
	builder.generate_normals()
	return builder.commit()

# A pulsing additive shell drawn around collectable pieces so they read on any ground.
static var _pickup_glow:ShaderMaterial

static func pickup_glow() -> ShaderMaterial:
	if _pickup_glow==null:
		var shader:=Shader.new()
		shader.code="""shader_type spatial;
render_mode unshaded, cull_front, blend_mix, depth_draw_never;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.18, 1.0);
void vertex() { VERTEX *= 1.13; }
void fragment() {
	float pulse = 0.5 + 0.5 * sin(TIME * 6.5);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.97, 0.8), pulse * 0.6);
	ALPHA = 0.55 + 0.4 * pulse;
}"""
		_pickup_glow=ShaderMaterial.new()
		_pickup_glow.shader=shader
	return _pickup_glow

# Scale that makes a mesh hold the real volume of `kg` at `density`, given the
# fraction of its bounding box it fills. One world unit is .166 m.
static func real_volume_scale(mesh:Mesh, kg:float, density:float, fill:=.5) -> float:
	var box:=mesh.get_aabb().size
	var unit_volume:=maxf(.000001,box.x*box.y*box.z*fill)
	var target:=kg/density/pow(.166,3.)
	return pow(target/unit_volume,1./3.)

func make_rubble_mesh(style:int) -> ArrayMesh:
	# Broken sandstone corner, oblique stone wedge, and a shard of glazed roof tile.
	var top := PackedVector3Array([
		Vector3(-.49,.41,-.28),Vector3(.31,.55,-.31),Vector3(.54,.30,-.02),
		Vector3(.26,.16,.33),Vector3(-.13,.49,.37),Vector3(-.50,.36,.16)])
	var color:=Color("#945f42")
	if style==1:
		top=PackedVector3Array([Vector3(-.62,.11,-.20),Vector3(.11,.64,-.23),Vector3(.42,.39,-.11),
			Vector3(.36,.25,.29),Vector3(-.47,.07,.24)])
		color=Color("#80786a")
	elif style==2:
		top=PackedVector3Array([Vector3(-.65,.12,-.17),Vector3(-.21,.17,-.30),Vector3(.08,.12,-.14),
			Vector3(.45,.08,-.20),Vector3(.57,.13,.09),Vector3(.16,.21,.22),Vector3(-.41,.27,.19)])
		color=Color("#657d70")
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	builder.set_material(mat)
	var bottom:=PackedVector3Array()
	for i in top.size():
		var width:=1.12 if i%3==0 else .96
		bottom.append(Vector3(top[i].x*width+.035,0,top[i].z*width-.025))
	var ridge:=Vector3(-.05,.57,.01)
	if style==1: ridge=Vector3(.08,.71,-.02)
	elif style==2: ridge=Vector3(-.04,.24,.02)
	for i in top.size():
		var k:=(i+1)%top.size()
		var face_color:=color.darkened(.05*(i%4))
		if style==2 and i<3: face_color=Color("#975f46")
		for v in [bottom[i],bottom[k],top[k],bottom[i],top[k],top[i]]:
			builder.set_color(face_color)
			builder.add_vertex(v)
		for v in [top[i],top[k],ridge]:
			builder.set_color(color.lightened(.04+.043*(i%4)))
			builder.add_vertex(v)
	# One exposed seam spans part of a single split face.
	var a:=ridge.lerp(top[0],.15)+Vector3.UP*.012
	var b:=top[0].lerp(top[1],.44)+Vector3.UP*.01
	var c:=top[0].lerp(top[1],.62)+Vector3.UP*.01
	var foot:=bottom[0].lerp(bottom[1],.61).lerp(c,.4)
	for v in [a,b,c,b,foot,c]:
		builder.set_color(Color("#ffd56b"))
		builder.add_vertex(v)
	builder.generate_normals()
	return builder.commit()

func rubble_landing(point: Vector3, angle: float, radius: float) -> Vector3:
	for attempt in 16:
		var a:=angle+attempt*2.4
		var dist:=radius+floorf(attempt/4.0)*.6
		var spot:=Vector3(clampf(point.x+cos(a)*dist,-floor_half().x,floor_half().x),.025,clampf(point.z+sin(a)*dist,-floor_half().y,floor_half().y))
		var clear:=true
		for structure in arena.structures:
			if structure.broken: continue
			var local:Vector3=structure.to_local(spot)
			if absf(local.x)<structure.size_box.x*.5+.24 and absf(local.z)<structure.size_box.z*.5+.24:
				clear=false
				break
		if clear: return spot
	return Vector3(clampf(point.x,-floor_half().x,floor_half().x),.025,clampf(point.z,-floor_half().y,floor_half().y))

func spawn_rubble(point: Vector3, amount: float, supply_count:=0, material:="mineral", special_chance:=-1.0) -> void:
	if amount<=0: return
	var count:=supply_count if supply_count>0 else clampi(ceili(amount/14.0),3,7)
	var turn:=rng.randf_range(0,TAU)
	var left:=amount
	for i in count:
		var angle:=turn+TAU*i/count+rng.randf_range(-.16,.16)
		var piece_scale:=clampf(pow(amount/count/6.,1./3.),.1,4.)
		var radius:=rng.randf_range(.85,1.38)*clampf(pow(amount/36.0,.25),.85,1.4)
		if scale_pieces: radius=rng.randf_range(.6,1.1)*clampf(piece_scale*1.5,.25,6.)
		var landing:=rubble_landing(point,angle,radius)
		var stone:=MeshInstance3D.new()
		stone.mesh=wood_mesh if material=="wood" else rubble_meshes[i%rubble_meshes.size()]
		var size:=rng.randf_range(.76,.96) if count>3 else rng.randf_range(.59,.79)
		stone.scale=Vector3(size*1.12,size*.90,size)*(.6 if material=="wood" else 1.)
		if scale_pieces:
			# Story: each piece is drawn at the real size of the mass it carries.
			var share_kg:=amount/count
			var shape:=pow(absf(stone.scale.x*stone.scale.y*stone.scale.z),1./3.)
			stone.scale*=real_volume_scale(stone.mesh,share_kg,600. if material=="wood" else 2600.)/maxf(.01,shape)
		elif rubble_density>0.:
			var box:=stone.mesh.get_aabb().size
			var shape:=pow(absf(stone.scale.x*stone.scale.y*stone.scale.z),1./3.)
			stone.scale*=pow(amount/count/rubble_density/maxf(.000001,box.x*box.y*box.z*.5),1./3.)/maxf(.01,shape)
		stone.material_overlay=pickup_glow()
		stone.rotation.y=rng.randf_range(-PI,PI)
		stone.position=point+Vector3.UP*rng.randf_range(.20,.47)
		add_child(stone)
		var share:=floorf(left/(count-i)) if left>=count-i else left/(count-i)
		if i==count-1: share=left
		left-=share
		rubble.append({"node":stone,"amount":share,"start":stone.position,"landing":landing,"supply":supply_count>0,
			"material":material,"special_chance":special_chance,
			"age":0.0,"flight":rng.randf_range(.43,.62),"spin":rng.randf_range(-2.9,2.9),"height":rng.randf_range(.45,.92)})

func refill_supply(dt:float,west:Vector2,initial:=false) -> void:
	supply_cooldown-=dt
	if not initial and supply_cooldown>0.: return
	supply_cooldown=1.25
	var stock:=0
	for piece in rubble:
		if piece.supply: stock+=1
	while stock<SUPPLY_CAP:
		var count:=mini(7,SUPPLY_CAP-stock)
		var center:=Vector3(west.x,0.,west.y)+Vector3(0,0,(floorf(stock/7.)-1.)*.80)
		spawn_rubble(center,count*SUPPLY_BATCH_KG/7.,count)
		stock+=count

func collect_rubble(dt: float, fighters: Array) -> void:
	var gained:Dictionary={}
	for i in range(rubble.size()-1,-1,-1):
		var piece:=rubble[i]
		piece.age+=dt
		if piece.age<piece.flight+dt:
			var u:=clampf(piece.age/piece.flight,0,1)
			piece.node.position=piece.start.lerp(piece.landing,u)+Vector3.UP*(4.0*u*(1.0-u)*piece.height)
			piece.node.rotate_y(piece.spin*dt)
		if piece.age<piece.flight+.18: continue
		var collector:Node3D
		var closest:=INF
		for f in fighters:
			if f.eliminated() or f.grounded_target() or f.jump_height+f.launch_lift+f.mount_lift>.6: continue
			var distance:float=Vector2(f.position.x-piece.landing.x,f.position.z-piece.landing.z).length_squared()
			if distance<closest and distance<pow(f.radius()+(maxf(.30,.60*f.size_factor) if scale_pieces else .56),2):
				closest=distance
				collector=f
		if collector==null: continue
		gained[collector]=float(gained.get(collector,0.0))+piece.amount
		material_absorbed.emit(collector,str(piece.get("material","mineral")),piece.amount,float(piece.get("special_chance",-1.0)))
		show_absorption(piece.node.position,collector)
		piece.node.queue_free()
		rubble.remove_at(i)
	for collector in gained:
		var amount:float=gained[collector]
		collector.gain_mass(amount)
		rubble_collected.emit(collector,amount)
		var who:String="내 거인" if collector==fighters[0] else collector.get_meta("opponent_name","상대 거인")
		message.emit("%s  ·  조각 흡수  +%.1f kg" % [who,amount])

func sole_dust(pos: Vector3, back: Vector2, force: float, size_factor: float) -> void:
	# Sand spreads along the sole at contact. The foot stays legible above it.
	var side := Vector2(-back.y,back.x)
	for i in clampi(roundi(force*3.0),2,5):
		if chips.size()>=80: return
		var scatter := side*rng.randf_range(-.24,.24)+back*rng.randf_range(.04,.25)
		var r := rng.randf_range(.10,.20)*size_factor
		var at:=Vector3(pos.x,.038,pos.z)+Vector3(scatter.x,0,scatter.y)*size_factor
		add_chip(1,at,Vector3.ZERO,Vector3(r*1.5,r*.52,r),Vector3(scatter.x*4.5,rng.randf_range(.6,1.1)*force,scatter.y*4.5),.24)

func first_rock_hit(start: Vector3, finish: Vector3, fighters: Array) -> Dictionary:
	return projectile_hit(start,finish,fighters,ROCK_RADIUS,[thrown_by] if lockout>0. else [])

func projectile_hit(start:Vector3,finish:Vector3,fighters:Array,radius:float,ignored:Array,box_half:=Vector3.ZERO,orientation:=Basis.IDENTITY) -> Dictionary:
	var path:=finish-start
	var length:=path.length()
	if length<.00001: return {}
	var direction:=path/length
	var is_box:=box_half!=Vector3.ZERO
	var bounds:=box_half.length() if is_box else radius
	var local_direction:=direction*orientation
	var earliest:=INF
	var hit:Dictionary={}
	for f in fighters:
		if f.eliminated() or f in ignored: continue
		var broad_reach:float=length+5.5*f.size_factor+bounds+f.jump_height+f.launch_lift+f.mount_lift
		if start.distance_squared_to(f.position)>broad_reach*broad_reach and f.link_owner==null: continue
		for sphere in Duel.contact_pose(f):
			var offset:Vector3=sphere.center-start
			var reach:float=sphere.radius+bounds
			var along:=offset.dot(direction)
			var perpendicular_sq:=offset.length_squared()-along*along
			if along < -reach or perpendicular_sq>reach*reach: continue
			var half_span:=sqrt(maxf(reach*reach-perpendicular_sq,0.0))
			if along+half_span<0: continue
			var entry:=maxf(0.0,along-half_span)
			if entry>length or entry>=earliest: continue
			if is_box:
				entry=Rig.box_joint_entry(offset*orientation,local_direction,box_half,sphere.radius,minf(length,earliest))
				if entry>=earliest: continue
			var center:=start+direction*entry
			var from_surface:Vector3=sphere.center-center
			if is_box:
				var local:=from_surface*orientation
				from_surface=orientation*(local-local.clamp(-box_half,box_half))
			var normal:=from_surface.normalized()
			if normal.is_zero_approx(): normal=direction
			if normal.dot(direction)<=.00001: continue
			earliest=entry
			hit={"fighter":f,"part":sphere.part,"joint":sphere.id,"center":center,"normal":normal,"point":sphere.center-normal*float(sphere.radius)}
	return hit

func tick(dt: float, fighters: Array, duel,held_externally:=false) -> void:
	if not rubble.is_empty(): collect_rubble(dt,[fighters[0]] if player_collects_rubble else fighters)
	if held_externally or not rock.visible:
		floor_ring.hide()
		return
	lockout = maxf(0,lockout-dt)
	floor_ring.visible = can_reach_rock(fighters[0])
	floor_ring.position = Vector3(rock.position.x,0.04,rock.position.z)
	if carrier!=null:
		rock.position = hand(carrier)+Vector3.UP*float(carrier.jump_height)
		if carrier.state not in ["idle","run","brace","brake"]:
			carrier.set_meta("carrying_rock",false)
			carrier.carried_prop_mass=0.
			momentum = Vector3(carrier.facing.x,0.15,carrier.facing.y)*1.1
			thrown_by = carrier
			carrier = null
			lockout = 0.40
		return
	var old := rock.position
	var airborne := old.y>ROCK_RADIUS+.005 or momentum.y>0.06
	if airborne: momentum.y -= 10.8*dt
	var next_pos := old+momentum*dt
	var speed := Vector2(momentum.x,momentum.z).length()
	if speed>1.0:
		var ray := PhysicsRayQueryParameters3D.create(old,next_pos+(next_pos-old).normalized()*0.32,1)
		var contact := get_world_3d().direct_space_state.intersect_ray(ray)
		if not contact.is_empty() and absf(contact.normal.y)<0.72:
			var dir:=Vector2(momentum.x,momentum.z).normalized()
			var impact_speed:=maxf(0.0,-momentum.dot(contact.normal))
			var structure:bool=contact.collider.has_method("impact_wear")
			if weapon_surface_hit.is_valid() and is_instance_valid(rock_owner):
				if weapon_surface_hit.call(rock_owner,rock,contact.collider,contact.position,dir,impact_speed,"rock"): return
			else: structure=arena.contact_structure(contact.collider,contact.position,dir,impact_speed,ROCK_MASS,rock_owner,"rock")
			var broken:bool=structure and contact.collider.broken
			if not structure: strike.emit(contact.position,dir,clampf(speed*.09,.29,1.2))
			if broken:
				momentum *= .58
			else:
				momentum = momentum.bounce(contact.normal)*.43
				next_pos = old+momentum*dt
	if next_pos.y<=ROCK_RADIUS:
		next_pos.y = ROCK_RADIUS
		if momentum.y < -2.8:
			if weapon_surface_hit.is_valid() and is_instance_valid(rock_owner):
				if weapon_surface_hit.call(rock_owner,rock,null,next_pos-Vector3.UP*ROCK_RADIUS,Vector2(momentum.x,momentum.z).normalized(),-momentum.y,"rock"): return
			burst(next_pos-Vector3.UP*.30,Vector2.ZERO,.48,true)
			momentum.y *= -.23
		else: momentum.y = 0
		var rolling := Vector2(momentum.x,momentum.z).move_toward(Vector2.ZERO,dt*5.3)
		momentum.x = rolling.x
		momentum.z = rolling.y
	next_pos.x = clampf(next_pos.x,-floor_half().x-.1,floor_half().x+.1)
	next_pos.z = clampf(next_pos.z,-floor_half().y-.1,floor_half().y+.1)
	rock.position = next_pos
	if speed>.12: rock.rotate(Vector3(momentum.z,0,-momentum.x).normalized() if momentum.length_squared()>.001 and Vector2(momentum.x,momentum.z).length_squared()>.001 else Vector3.RIGHT,speed*dt*0.73)
	if momentum.length_squared()>4.0:
		var hit:=first_rock_hit(old,next_pos,fighters)
		if not hit.is_empty():
			rock.position=hit.center
			var normal:Vector3=hit.normal
			var closing:=maxf(0.0,momentum.dot(normal))
			if closing>.7:
				var dir:=Vector2(normal.x,normal.z)
				if weapon_body_hit.is_valid() and is_instance_valid(rock_owner):
					if weapon_body_hit.call(rock_owner,rock,hit,closing,9.4): return
				else: duel.environment_hit(hit.fighter,dir,clampf(closing/9.4,.08,1.3),hit.part,rock_owner,hit)
			# Keep tangential travel on a grazing hit; only bounce along the normal.
			momentum=(momentum-normal*closing)*.82-normal*closing*.28
			thrown_by=hit.fighter
			lockout=.42
			return
	for f in fighters:
		if f.eliminated() or (f==thrown_by and lockout>0): continue
		var axis := Vector2(f.position.x-next_pos.x,f.position.z-next_pos.z)
		if axis.length()>f.radius()+0.48: continue
		axis=axis.normalized() if axis.length_squared()>.001 else -f.facing
		var foot_y: float = f.jump_height+f.launch_lift+f.mount_lift
		if next_pos.y+.4<foot_y: continue
		if not airborne and _catch_retreating_foot(f,next_pos,axis,duel): return
		if not airborne and f.state not in ["down","rise","out"] and -f.facing.dot(axis)>0.25 and f.move_speed>.7:
			var transfer: float = f.mass/(f.mass+ROCK_MASS)
			momentum = Vector3(f.facing.x,0,f.facing.y)*clampf(f.move_speed*.82*transfer,.25,4.6)
			f.move_speed *= 0.85
			rock.position -= Vector3(axis.x,0,axis.y)*.16
			rock_owner=f
			thrown_by = f
			lockout = .18

func _catch_retreating_foot(f, center:Vector3, from_rock:Vector2, duel) -> bool:
	if f.grace>0.0 or f.grounded_target() or f.link_owner!=null or f.state in ["jump","slide","launched"]: return false
	# A trailing stone obstructs a backward step. A fighter moving past it,
	# or whose feet are clear of it, continues without a trip.
	var travel:Vector2=f.drive+f.recoil
	var closing:float=-travel.dot(from_rock)
	if closing<1.55 or travel.dot(f.facing)>-.85: return false
	var support:Dictionary={}
	var gap:=INF
	for joint in Duel.contact_pose(f):
		if joint.part!="legs" or joint.center.y>center.y+ROCK_RADIUS: continue
		var distance:float=center.distance_to(joint.center)-float(joint.radius)
		if distance<=ROCK_RADIUS+.03 and distance<gap:
			gap=distance
			support=joint
	if support.is_empty(): return false
	var direction:Vector2=travel.normalized()
	var transfer:float=ROCK_MASS/(ROCK_MASS+f.mass)
	var load:=closing*(.68+transfer*1.4)
	var point:Vector3=center+center.direction_to(support.center)*ROCK_RADIUS
	f.imbalance(direction,clampf(load*.28,.28,1.5),"legs")
	f.record_joint_contact(support.id,point,Vector3(from_rock.x,0,from_rock.y),load*.24)
	f.weakpoint_hit(-direction,"legs",closing*1.4,ROCK_MASS,"trip")
	f.recoil-=direction*minf(f.recoil.dot(direction),closing*transfer)
	momentum+=Vector3(direction.x,0,direction.y)*closing*(1.0-transfer)*.61
	rock_owner=f.motion_origin()
	thrown_by=f
	lockout=.45
	duel.impact.emit(point,direction,clampf(load*.24,.28,1.25),"legs")
	duel.event.emit("뒤로 밀리던 발이 돌에 걸렸어.")
	return true

func flesh_burst(point:Vector3,dir:Vector2,lost:float,size_factor:float) -> void:
	if flesh_materials.is_empty():
		for color in [Color("#b94c45"),Color("#df8571"),Color("#90403d")]:
			var skin:=StandardMaterial3D.new()
			skin.albedo_color=color
			skin.roughness=.9
			flesh_materials.append(skin)
			add_chip_batch(chip_mesh,skin)
	var scale_factor:=clampf(sqrt(size_factor),.75,1.9)
	for i in clampi(12+ceili(sqrt(lost)*2.2),13,28):
		if chips.size()>=CHIP_LIMIT: break
		var size:=Vector3(1.2,.8,1.)*rng.randf_range(.055,.125)*scale_factor
		var angles:=Vector3(rng.randf()*TAU,rng.randf()*TAU,0.)
		var away:=(-dir).rotated(rng.randf_range(-1.25,1.25))*rng.randf_range(1.0,4.4)
		add_chip(2+i%flesh_materials.size(),point,angles,size,Vector3(away.x,rng.randf_range(1.5,4.2),away.y)*scale_factor,rng.randf_range(.35,.70))

