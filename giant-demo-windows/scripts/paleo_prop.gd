extends StaticBody3D

const Geometry=preload("res://scripts/paleo_mesh.gd")
const Outline=preload("res://scripts/threat_outline.gd")
signal shattered(item:Node, point:Vector3, collector:Node)
signal chipped(point:Vector3, dir:Vector2, strength:float)

const DEFINITIONS := {
	"bones":["공룡 화석",Vector3(3.1,1.0,1.25),7.,10.,9.],
	"fern":["양치식물",Vector3(1.1,.48,1.1),1.5,2.,.6],
	"fruit":["소철 열매",Vector3(.93,1.00,.8),3.15,5.,8.],
	"cone":["아라우카리아 솔방울",Vector3(.73,.93,.70),6.0,9.,14.],
	"log":["쓰러진 소철 줄기",Vector3(1.95,.92,.85),13.5,26.,32.],
	"stone":["화산암",Vector3(1.70,1.61,1.46),27.,55.,64.],
	"amber":["호박 원석",Vector3(1.24,1.18,1.10),18.,34.,43.],
	"cycad":["목본 소철",Vector3(.72,1.62,.72),17.,30.,34.]
}
# Growth material left behind when the prop shatters. Amber is mineral with a richer special-ore chance.
const MATERIALS := {"bones":"mineral","stone":"mineral","amber":"amber","fern":"wood","fruit":"wood","cone":"wood","log":"wood","cycad":"wood"}
var material:="wood"
# Prologue: a body can only break things up to this many times its own mass (0 = no limit).
var heft_ratio:=0.
var spawn_point:Vector3
var display_name: String
var size_box: Vector3
var height: float
var resistance: float
var hp: float
var max_hp: float
var reward: float
var broken:=false
var body_mesh:=MeshInstance3D.new()
var collision:=CollisionShape3D.new()
var mask: MeshInstance3D
var foliage_picker: Area3D
var tag:=ShaderMaterial.new()
var damage_flash:=0.0
var repeat_lock:=0.0
var last_striker:=0
var band_shown:=-1

func setup(kind:String, at:Vector3, yaw:float, s:=1.0, visual:Mesh=null) -> void:
	var data:Array=DEFINITIONS[kind]
	material=MATERIALS.get(kind,"wood")
	display_name=data[0]
	size_box=data[1]*s
	height=size_box.y
	resistance=data[2]*s
	max_hp=maxf(1.,roundf(data[3]*s))
	hp=max_hp
	reward=data[4]*s*s*s
	spawn_point=at
	position=at
	rotation.y=yaw
	collision_layer=5
	collision_mask=0
	set_meta("structure_mass",reward)
	var box:=BoxShape3D.new()
	box.size=size_box*Vector3(.94,1.0,.94)
	collision.shape=box
	collision.position.y=height*.5
	add_child(collision)
	add_child(body_mesh)
	body_mesh.mesh=visual if visual!=null else make_mesh(kind)
	# Built-in meshes are drawn at unit size; stones and amber already use size_box.
	if visual==null and kind in ["fruit","cone","log"]: body_mesh.scale=Vector3.ONE*s
	if kind=="cycad":
		# The canopy is selectable by the cursor while feet collide with the trunk.
		collision_layer=1
		foliage_picker=Area3D.new()
		foliage_picker.collision_layer=4
		foliage_picker.collision_mask=0
		foliage_picker.monitoring=false
		foliage_picker.monitorable=false
		var surface:=CollisionShape3D.new()
		surface.shape=visual.create_trimesh_shape()
		foliage_picker.add_child(surface)
		add_child(foliage_picker)

# Lengthen the prop along its own x axis (a log becomes a trunk) after setup.
func stretch_length(factor:float) -> void:
	if factor==1.: return
	reshape_box(size_box*Vector3(factor,1,1))
	body_mesh.scale.x*=factor

# Fit the collision box to a mesh built at its own proportions.
func reshape_box(box:Vector3) -> void:
	size_box=box
	height=box.y
	(collision.shape as BoxShape3D).size=size_box*Vector3(.94,1.0,.94)
	collision.position.y=height*.5

func make_mesh(kind:String) -> Mesh:
	var geo:=Geometry.new()
	match kind:
		"fruit":
			geo.tube(Vector3.ZERO,Vector3(.02,.84,-.012),.050,.025,Color("675b36"),6)
			var berries:=[Vector3(-.18,.25,.13),Vector3(.19,.23,.105),Vector3(.07,.28,-.17),Vector3(-.065,.55,.02),Vector3(.045,.75,-.035)]
			for i in berries.size():
				var center:Vector3=berries[i]
				geo.bulb(center,Vector3(.17,.22,.16),Color(["c95728","dd6828","aa4329","d35a27","f18b2e"][i]),8,4,i)
				geo.bulb(center+Vector3.UP*.214,Vector3(.07,.025,.055),Color("704c25"),6,2)
			for i in 6:
				var dir:=Vector3(cos(i),.0,sin(i))
				geo.leaf(Vector3(0,.11,0),Vector3(0,.11,0)+dir*.49+Vector3.UP*.13,.11,.16,Color("49734c"))
				if i%2==0:
					geo.leaf(Vector3(.01,.72,0),Vector3.UP*.72+dir*.28+Vector3.UP*.15,.054,.065,Color("578957"))
		"cone":
			geo.bulb(Vector3(0,.40,0),Vector3(.32,.39,.31),Color("885433"),9,5)
			for tier in 5:
				var t:=float(tier)/5
				var radius:=.30*(1.0-.75*t)
				for j in 9:
					var theta:=TAU*j/9+.3*tier
					var ray:=Vector3(cos(theta),0,sin(theta))
					var side:=Vector3(-ray.z,0,ray.x)
					var p:=Vector3.UP*(.11+t*.80)+ray*radius
					var tip:=p+ray*.055+Vector3.UP*.20
					var keel:=p+ray*.065+Vector3.UP*.07
					geo.tri(p-side*.10,tip,keel,Color("c99450"),ray)
					geo.tri(keel,tip,p+side*.10,Color("a86d3e"),ray)
			geo.tube(Vector3(0,.76,0),Vector3(.018,.92,.01),.06,.025,Color("68482a"),5)
		"log":
			var a:=Vector3(-.75,.40,0)
			var b:=Vector3(.88,.39,.03)
			geo.tube(a,b,.42,.35,Color("746145"),10)
			geo.tube(b,b+Vector3.RIGHT*.012,.27,.27,Color("d0a46b"),10)
			geo.tube(b+Vector3.RIGHT*.018,b+Vector3.RIGHT*.023,.13,.13,Color("ac8253"),8)
			geo.tube(a,a-Vector3.RIGHT*.075,.33,.30,Color("b38b5a"),8)
			for j in 7:
				var t:=TAU*j/7
				var off:=Vector3(0,cos(t),sin(t))
				geo.tube(a+off*.385,b+off*.33,.035,.022,Color("524a35"),4)
			geo.tube(Vector3(-.27,.64,-.05),Vector3(-.51,.90,-.18),.115,.065,Color("685439"),6)
			geo.bulb(Vector3(.09,.74,-.03),Vector3(.45,.08,.20),Color("6c8142"),7,3)
		"stone","amber":
			var extent:=size_box*Vector3(.50,.56,.50)
			var tint:=Color("797f76") if kind=="stone" else Color("b37836")
			geo.bulb(Vector3(0,height*.45,0),extent,tint,8,4,.17)
			geo.bulb(Vector3(-extent.x*.35,height*.77,-extent.z*.22),extent*Vector3(.60,.37,.65),Color("a4a48b") if kind=="stone" else Color("e6a44e"),7,3,.5)
			if kind=="amber":
				var top:=Vector3(.06,height*.95,-.08)
				geo.tri(top,Vector3(.55,.45,.20),Vector3(.33,.62,.36),Color("ffc668"),Vector3(1,.3,1))
	return geo.finish()

func too_heavy_for(f) -> bool:
	return heft_ratio>0. and is_instance_valid(f) and reward>f.mass*heft_ratio

func band_against(f) -> int:
	return 2 if too_heavy_for(f) else band_for(f.combat_power())

func band_for(power:float) -> int:
	if power>=resistance*1.45: return 0
	return 2 if power<resistance*.63 else 1

func touch(power:float,point:Vector3,dir:Vector2,owner_fighter:Node,kind:String) -> bool:
	if broken: return false
	if not is_instance_valid(owner_fighter): return false
	var striker:=owner_fighter.get_instance_id()
	var band:=2 if too_heavy_for(owner_fighter) else band_for(power)
	if band!=0 and repeat_lock>0 and last_striker==striker: return true
	last_striker=striker
	repeat_lock=.32
	# Prologue props (heft_ratio>0) are forgiving: any blow from a body heavy
	# enough to move them wears them down, so every hit visibly counts.
	var forgiving:=heft_ratio>0.
	if band==2 and (not forgiving or too_heavy_for(owner_fighter)):
		return true
	var weight:=1.30 if kind in ["kick","stomp","pound","jump","slide","shove"] else 1.0
	var damage:=max_hp*clampf(.23+.23*(power/resistance-.63),.23,.44)*weight
	if forgiving: damage=max_hp*(.18 if band==2 else (.34 if band==1 else .5))*weight
	if kind in ["shatter","shatter_charge"]: damage*=3.
	# Prologue props always wear down over a few hits instead of popping at once.
	hp=0.0 if band==0 and not forgiving else maxf(0.0,hp-damage)
	if forgiving: show_wear()
	chipped.emit(point,dir,.64 if band==0 else (.27 if band==1 else .16))
	if hp<=0.0:
		shatter(global_position+Vector3.UP*height*.35,owner_fighter)
	else:
		damage_flash=.17
	return true

# Remaining durability over the prop for a moment after each hit.
var wear_bar:Label3D
var wear_left:=0.

func show_wear() -> void:
	if wear_bar==null:
		wear_bar=Label3D.new()
		wear_bar.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		wear_bar.no_depth_test=true
		wear_bar.fixed_size=false
		wear_bar.outline_size=6
		wear_bar.font_size=48
		add_child(wear_bar)
	var cells:=8
	var full:=clampi(ceili(hp/max_hp*cells),0,cells)
	wear_bar.text="█".repeat(full)+"░".repeat(cells-full)
	wear_bar.modulate=Color("#f6d66b").lerp(Color("#ef6b4a"),1.-hp/max_hp)
	wear_bar.pixel_size=.0016*maxf(size_box.x,height)
	wear_bar.position=Vector3.UP*(height+.15*maxf(size_box.x,height))
	wear_bar.visible=hp>0.
	wear_left=1.6

func impact_wear(amount:float,point:Vector3,dir:Vector2,source:Node) -> bool:
	if broken or amount<=0.: return false
	hp=maxf(0.,hp-amount)
	if hp>0.: return false
	chipped.emit(point,dir,.64)
	shatter(point,source)
	return true

func shatter(point:Vector3,source:Node) -> void:
	broken=true
	collision_layer=0
	if foliage_picker!=null: foliage_picker.collision_layer=0
	hide()
	shattered.emit(self,point,source)

func tick(dt:float) -> void:
	repeat_lock=maxf(0.,repeat_lock-dt)
	if wear_bar!=null and wear_left>0.:
		wear_left-=dt
		if wear_left<=0. or broken: wear_bar.visible=false
	if damage_flash<=0: return
	damage_flash=maxf(0.,damage_flash-dt)
	var shake:=.09*damage_flash/.17*sin(damage_flash*85.0)
	body_mesh.rotation.z=shake

func set_hover(band:int,renderer:Node) -> void:
	if band==band_shown: return
	band_shown=band
	if renderer==null: return
	if band<0:
		if mask!=null: mask.hide()
		return
	if mask==null:
		mask=MeshInstance3D.new()
		mask.mesh=body_mesh.mesh
		mask.layers=Outline.MASK_LAYER
		mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tag.shader=renderer.surface_shader
		mask.material_override=tag
		body_mesh.add_child(mask)
	tag.set_shader_parameter("tag",Outline.MASK_COLORS[band])
	mask.show()

func reset() -> void:
	position=spawn_point
	broken=false
	hp=max_hp
	repeat_lock=0.
	damage_flash=0.
	band_shown=-1
	wear_left=0.
	if wear_bar!=null: wear_bar.visible=false
	body_mesh.rotation=Vector3.ZERO
	if mask!=null: mask.hide()
	collision_layer=1 if foliage_picker!=null else 5
	if foliage_picker!=null: foliage_picker.collision_layer=4
	show()
