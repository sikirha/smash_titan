extends Node3D

# Horizontal skeleton in local +Z. Each rigid section has one vertex-colored
# mesh. The collision probes follow the same bones that carry its visible skin.
signal footfall(strength: float)

class BodySurface:
	var surface := SurfaceTool.new()

	func _init() -> void:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)

	func triangle(a:Vector3,b:Vector3,c:Vector3,tint:Color,out:Vector3) -> void:
		var normal:Vector3=(c-a).cross(b-a).normalized()
		if normal.dot(out)<0.0:
			var swap:=b
			b=c
			c=swap
			normal=-normal
		for p in [a,b,c]:
			surface.set_normal(normal)
			surface.set_color(tint)
			surface.add_vertex(p)

	# Each ring specifies distance along the spine, vertical center, width
	# radius and height radius. Narrow rings keep the muzzle's flatter shape.
	func loft(rows:Array,skin:Color,belly:Color,sides:=10,stripes:=false,shift:=Vector3.ZERO) -> void:
		var last:=PackedVector3Array()
		for j in rows.size():
			var r:Vector4=rows[j]
			var center:=shift+Vector3(0,r.y,r.x)
			var current:=PackedVector3Array()
			for i in sides:
				var theta:=TAU*(float(i)+.5)/sides
				current.append(center+Vector3(sin(theta)*r.z,cos(theta)*r.w,0))
			if j>0:
				var prior:Vector4=rows[j-1]
				var mid:=shift+Vector3(0,(r.y+prior.y)*.5,(r.x+prior.x)*.5)
				for i in sides:
					var k:=(i+1)%sides
					var radial:=(current[i]+current[k]+last[i]+last[k])*.25-mid
					var side:=cos(TAU*(float(i)+1.0)/sides)
					var value:=skin.lerp(belly,smoothstep(.12,.92,-side)*.9)
					if stripes and j%3==1 and side>.24:
						value=value.darkened(.18 if side>.50 else .10)
					var tone:=1.0+.028*sin(11.0*i+j*6.0)
					value=Color(value.r*tone,value.g*tone,value.b*tone)
					triangle(last[i],current[i],last[k],value,radial)
					triangle(last[k],current[i],current[k],value,radial)
			if j==0 or j==rows.size()-1:
				for i in sides:
					triangle(center,current[i],current[(i+1)%sides],skin,Vector3.FORWARD if j==0 else Vector3.BACK)
			last=current

	func limb(a:Vector3,b:Vector3,r0:float,r1:float,col:Color,depth:=1.0,sides:=7) -> void:
		var axis:=a.direction_to(b)
		var cross_axis:=Vector3.RIGHT if absf(axis.x)<.88 else Vector3.BACK
		var v:=axis.cross(cross_axis).normalized()
		var u:=v.cross(axis).normalized()
		for i in sides:
			var ang:=TAU*i/sides
			var nxt:=TAU*(i+1)/sides
			var normal:=u*cos(ang)+v*sin(ang)*depth
			var adjacent:=u*cos(nxt)+v*sin(nxt)*depth
			var outside:=normal+adjacent
			triangle(a+normal*r0,b+normal*r1,a+adjacent*r0,col,outside)
			triangle(a+adjacent*r0,b+normal*r1,b+adjacent*r1,col,outside)
			triangle(a,a+normal*r0,a+adjacent*r0,col,-axis)
			if r1>.001: triangle(b,b+normal*r1,b+adjacent*r1,col,axis)

	func lentil(center:Vector3,radii:Vector3,col:Color) -> void:
		loft([Vector4(-radii.z,0,.004,.004),Vector4(-radii.z*.55,0,radii.x*.77,radii.y*.78),
			Vector4(0,0,radii.x,radii.y),Vector4(radii.z*.54,0,radii.x*.80,radii.y*.78),
			Vector4(radii.z,0,.004,.004)],col,col,8,false,center)

	func fin(a:Vector3,b:Vector3,c:Vector3,thickness:float,col:Color) -> void:
		var ridge:=(a+b+c)/3.0
		for side:float in [-1.0,1.0]:
			var peak:=ridge+Vector3.RIGHT*thickness*side
			var normal:=Vector3.RIGHT*side
			triangle(a,b,peak,col,normal)
			triangle(b,c,peak,col.lightened(.07),normal)
			triangle(c,a,peak,col.darkened(.07),normal)

var species := "raptor"
var threat_band := -1
var gait_valid := false
var last_foot_contact := Vector3.ZERO
var yaw := Node3D.new()
var scaled := Node3D.new()
var trunk := Node3D.new()
var throat := Node3D.new()
var skull := Node3D.new()
var mandible := Node3D.new()
var tail: Array[Node3D] = []
var tail_tension:=Vector2.ZERO
var balance_struggle:=0.
# The drawn lean trails the body's balance state slightly, so a blow that jolts
# the lean in one tick still reads as the body being thrown, not teleported.
var shown_lean:=Vector2.ZERO
# How hard a pinned body is thrashing under its rider (0..1).
var thrash:=0.
var swing_drag:=Vector2.ZERO
var buck_pose:=Vector3.ZERO
var buck_exposed_side:=1.
var buck_head_load:=0.
var buck_tail_load:=0.
var buck_step:=0.
var loaded_segment:=0
var thighs: Array[Node3D] = []
var shins: Array[Node3D] = []
var hocks: Array[Node3D] = []
var ankles: Array[Node3D] = []
var arms: Array[Node3D] = []
var wrists: Array[Node3D] = []
var body_meshes: Array[MeshInstance3D] = []
var mask_meshes: Array[MeshInstance3D] = []
var anchors: Array[Dictionary] = []
var joint_pose:=preload("res://scripts/joint_pose.gd").new()
var grip_anchors:Array[Dictionary]=[]
var grip_pose:=preload("res://scripts/joint_pose.gd").new()
var skin_material:=StandardMaterial3D.new()
var threat_material:=ShaderMaterial.new()
var grip_meshes:Dictionary={}
var hover_mesh:MeshInstance3D
var hover_skin:=StandardMaterial3D.new()
var dorsal:=Color.WHITE
var flank:=Color.WHITE
var ventral:=Color.WHITE
var marking:=Color.WHITE
var bone_color:=Color("#efdaa0")
var nail:=Color("#403b35")
var clock:=0.0
var rest_height:=1.40
var girth:=1.0
var snout_length:=.57
var skull_width:=.27
var neck_len:=.65
var head_base:=Vector3.ZERO
var hip_spacing:=.31
var last_state:=""
var fall_side:=1.0
var prone_pose:=0.
var roll_entry:=Quaternion.IDENTITY
var last_flash:=0.0
var foot_rest:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var planted:Array[bool]=[false,false]
var lifting_from_plant:Array[bool]=[false,false]
var stride_weight:=0.0

func setup_species(kind:String) -> void:
	if not body_meshes.is_empty(): return
	species=kind
	match species:
		"rex":
			dorsal=Color("#735037"); flank=Color("#a8784a"); ventral=Color("#debb82"); marking=Color("#392f24")
			rest_height=1.56; girth=1.23; skull_width=.39; snout_length=.89; neck_len=.68; hip_spacing=.41
		"repenomamus":
			# A badger-sized Cretaceous mammal: low, round, furred, four-legged.
			dorsal=Color("#5e4c3b"); flank=Color("#8a735b"); ventral=Color("#cdb699"); marking=Color("#2f261e")
			rest_height=.74; girth=1.08; skull_width=.21; snout_length=.36; neck_len=.30; hip_spacing=.22
		"compsognathus":
			# Slight, long-tailed and olive with dark back stripes.
			dorsal=Color("#4f5a2c"); flank=Color("#8c9a52"); ventral=Color("#e2d9a4"); marking=Color("#2b2a1c")
			rest_height=1.18; girth=.66; skull_width=.19; snout_length=.52; neck_len=.60; hip_spacing=.23
		"dilophosaurus":
			dorsal=Color("#2c665f"); flank=Color("#6da199"); ventral=Color("#cfcc96"); marking=Color("#e98546")
			rest_height=1.43; girth=.91; skull_width=.245; snout_length=.77; neck_len=.68
		_:
			dorsal=Color("#944a35"); flank=Color("#c07948"); ventral=Color("#ecd09b"); marking=Color("#4c4437")
			rest_height=1.26; girth=.80; skull_width=.221; snout_length=.56; neck_len=.54; hip_spacing=.26
	if get_parent(): get_parent().set_meta("dino_bite",true)
	skin_material.vertex_color_use_as_albedo=true
	skin_material.vertex_color_is_srgb=true
	skin_material.roughness=.90
	_joint(self,yaw,Vector3.ZERO)
	_joint(yaw,scaled,Vector3.ZERO)
	_joint(scaled,trunk,Vector3.UP*rest_height)
	_build_trunk()
	_build_head()
	_build_tail()
	for i in 2: _build_limbs(i)
	for i in anchors.size():
		if anchors[i].id=="head":
			anchors.push_front(anchors.pop_at(i))
			break
	joint_pose.setup(anchors,false)
	grip_pose.setup(grip_anchors,true)

func _joint(host:Node3D,node:Node3D,at:Vector3) -> Node3D:
	host.add_child(node)
	node.position=at
	return node

func _attach(host:Node3D,skin:BodySurface) -> void:
	var piece:=MeshInstance3D.new()
	piece.mesh=skin.surface.commit()
	piece.material_override=skin_material
	host.add_child(piece)
	body_meshes.append(piece)

func _anchor(id:String,part:String,node:Node3D,offset:Vector3,radius:float,grip_only:=false) -> void:
	var points:=grip_anchors if grip_only else anchors
	points.append({"id":id,"part":part,"joint":node,"offset":offset,"radius":radius})
	for child in node.get_children():
		if child is MeshInstance3D:
			grip_meshes[id]=child
			break

func show_grip_joint(id:String,can_reach:bool) -> void:
	var mesh:MeshInstance3D=grip_meshes.get(id)
	if mesh!=hover_mesh:
		if hover_mesh!=null: hover_mesh.material_override=skin_material
		hover_mesh=mesh
		if mesh!=null: mesh.material_override=hover_skin
	if mesh!=null:
		# Tint the articulated mesh itself so occluding terrain and the other
		# leg still write depth. The separate threat outline stays visible.
		hover_skin.albedo_color=Color("#50e9d1") if can_reach else Color("#ffb159")
		hover_skin.emission_enabled=true
		hover_skin.emission=hover_skin.albedo_color
		hover_skin.emission_energy_multiplier=.34
		hover_skin.roughness=.84

func mammal() -> bool:
	return species=="repenomamus"

func _build_trunk() -> void:
	var g:=girth
	var s:=BodySurface.new()
	if mammal():
		# Short barrel body. Pale tufts break up the fur instead of scutes.
		s.loft([Vector4(-.66,.10,.16*g,.15*g),Vector4(-.52,.14,.38*g,.36*g),
			Vector4(-.26,.18,.50*g,.47*g),Vector4(.05,.17,.52*g,.48*g),
			Vector4(.32,.15,.45*g,.43*g),Vector4(.50,.18,.32*g,.33*g),Vector4(.60,.22,.22*g,.25*g)],dorsal,ventral,12,false)
		for i in 14:
			var z:=-.55+i*.08
			var x:=(.18 if i%2 else -.18)*g
			s.limb(Vector3(x,.17+.40*g,z),Vector3(x*1.2,.21+.42*g,z-.06),.035,.004,flank.lightened(.12),1.2,4)
		_attach(trunk,s)
		_anchor("hips","torso",trunk,Vector3(0,.12,-.36),.43*g)
		_anchor("chest","torso",trunk,Vector3(0,.16,.30),.44*g)
		_anchor("abdomen","torso",trunk,Vector3(0,.06,-.02),.42*g)
		_anchor("back","torso",trunk,Vector3(0,.15+.28*g,-.10),.205*g,true)
		for i in 2:
			var side:=-1.0 if i==0 else 1.0
			_anchor(("left_" if i==0 else "right_")+"ribs","torso",trunk,Vector3(side*.30*g,.13,.12),.24*g)
		return
	s.loft([Vector4(-1.02,.12,.16*g,.14*g),Vector4(-.78,.15,.34*g,.32*g),
		Vector4(-.48,.18,.46*g,.44*g),Vector4(-.16,.17,.51*g,.49*g),
		Vector4(.14,.12,.50*g,.50*g),Vector4(.47,.13,.46*g,.47*g),
		Vector4(.70,.20,.37*g,.40*g),Vector4(.83,.27,.24*g,.30*g)],dorsal,ventral,12,true)
	for i in 8:
		var z:=-.81+i*.19
		var h:=.13+g*.48*(1.0-.33*absf(z))
		var radius:=.040 if species=="rex" else .027
		s.limb(Vector3(0,h-.028,z),Vector3(0,h+.045,z-.033),radius,.003,flank,1.36)
	_attach(trunk,s)
	_anchor("hips","torso",trunk,Vector3(0,.12,-.38),.43*g)
	_anchor("chest","torso",trunk,Vector3(0,.16,.42),.46*g)
	_anchor("abdomen","torso",trunk,Vector3(0,.06,.02),.42*g)
	_anchor("back","torso",trunk,Vector3(0,.15+.28*g,-.06),.205*g,true)
	for i in 2:
		var side:=-1.0 if i==0 else 1.0
		_anchor(("left_" if i==0 else "right_")+"ribs","torso",trunk,Vector3(side*.30*g,.13,.25),.24*g)

func _build_head() -> void:
	var g:=girth
	_joint(trunk,throat,Vector3(0,.20,.46 if mammal() else .59))
	var s:=BodySurface.new()
	s.loft([Vector4(-.12,.02,.37*g,.37*g),Vector4(.12,.10,.31*g,.34*g),
		Vector4(.33,.26,.23*g,.30*g),Vector4(neck_len,.43,.22*g,.26*g)],dorsal,ventral)
	_attach(throat,s)
	head_base=Vector3(0,.42,neck_len)
	_joint(throat,skull,head_base)
	var deep:=.32 if species=="rex" else .20
	var w:=skull_width
	var l:=snout_length
	var head:=BodySurface.new()
	head.loft([Vector4(-.23,.06,w*.72,deep*.73),Vector4(-.08,.075,w,deep),
		Vector4(.12,.11,w*1.03,deep*.94),Vector4(l*.49,.09,w*.83,deep*.71),
		Vector4(l*.79,.082,w*.76,deep*.63),Vector4(l,.062,w*.63,deep*.46),
		Vector4(l+.035,.063,w*.46,deep*.32)],flank,flank.darkened(.09),10)
	var mouth:=Color("#543735")
	var eye:=Color("#f7cf64")
	for side:float in [-1.,1.]:
		var eye_x:=side*w*.96
		head.lentil(Vector3(eye_x,deep*.56,.047),Vector3(.020,deep*.34,.105),marking.darkened(.26))
		head.lentil(Vector3(eye_x+side*.014,deep*.60,.055),Vector3(.023,deep*.16,.050),eye)
		head.lentil(Vector3(eye_x+side*.031,deep*.61,.064),Vector3(.013,deep*.145,.017),Color("#26251e"))
		head.lentil(Vector3(side*w*.70,.11,l*.79),Vector3(.024,.041,.058),Color("#493c30"))
		if mammal():
			# Round ears, whiskers and a pink nose instead of brow ridges.
			head.lentil(Vector3(side*w*.72,deep*1.05,-.10),Vector3(.03,.10,.085),dorsal)
			head.lentil(Vector3(side*w*.74,deep*1.04,-.085),Vector3(.018,.075,.06),Color("#c99a8c"))
			for k in 3:
				head.limb(Vector3(side*w*.55,.07,l*.86),Vector3(side*(w*.55+.28),.06+.04*(k-1),l*.86+.05*(k-1)),.006,.002,Color("#e7dccb"),1.,3)
			continue
		head.limb(Vector3(side*w*.92,deep*.85,-.04),Vector3(side*w*.83,deep*.75,.23),deep*.20,deep*.12,dorsal)
		if species=="dilophosaurus":
			var cx:=side*w*.59
			head.fin(Vector3(cx,.23,-.09),Vector3(cx,.59,.12),Vector3(cx,.27,l*.74),.061,marking)
			head.fin(Vector3(cx+side*.034,.25,.01),Vector3(cx+side*.034,.45,.15),Vector3(cx+side*.034,.26,l*.56),.038,Color("#bf5143"))
		if species=="raptor":
			for j in 3:
				head.fin(Vector3(side*w*(.48+.18*j),.17,-.05),Vector3(side*w*(.6+.19*j),.26-j*.046,-.41+j*.016),Vector3(side*w*.80,.09,-.08),.024,flank if j%2==0 else marking)
		for j in (7 if species=="rex" else 4):
			var along:=float(j)/(7.0 if species=="rex" else 4.0)
			var z:=l*(.17+along*.81)
			var height:=lerpf(deep*.18,-.015,1.0-along)-.042
			var x:=side*w*lerpf(.80,.61,along)
			head.limb(Vector3(x,height,z),Vector3(x*.98,height-(.112 if species=="rex" else .070)*(1.-.27*along),z+.015),.031 if species=="rex" else .020,.002,bone_color,1.20,5)
	if mammal():
		head.lentil(Vector3(0,.075,l+.03),Vector3(.045,.035,.03),Color("#d98a86"))
		# Gnawing incisors.
		for side:float in [-1.,1.]:
			head.limb(Vector3(side*.016,.0,l-.01),Vector3(side*.016,-.075,l+.005),.014,.01,Color("#f0d79a"),1.,4)
	_attach(skull,head)
	_joint(skull,mandible,Vector3(0,-deep*.36,-.045))
	var jaw:=BodySurface.new()
	jaw.loft([Vector4(-.04,-.045,w*.80,deep*.28),Vector4(.18,-.095,w*.89,deep*.39),
		Vector4(l*.61,-.067,w*.72,deep*.29),Vector4(l*.95,-.035,w*.57,deep*.21),
		Vector4(l+.028,-.025,w*.44,deep*.15)],flank.lerp(ventral,.45),ventral,10)
	jaw.loft([Vector4(.03,-.003,w*.67,.013),Vector4(.23,.014,w*.84,.029),Vector4(l*.74,.019,w*.67,.023),Vector4(l*.96,-.004,w*.45,.012)],mouth,mouth)
	_attach(mandible,jaw)
	_anchor("neck","head",throat,Vector3(0,.24,neck_len*.44),.235*g)
	_anchor("head","head",skull,Vector3(0,.07,.06),w*1.02)
	_anchor("muzzle","head",skull,Vector3(0,.06,l*.72),w*.79)
	_anchor("jaw","head",mandible,Vector3(0,-.066,l*.62),w*.72)

func _build_tail() -> void:
	var parent:=trunk
	var start:=Vector3(0,.14,-.79)
	var slender:=species!="rex"
	var spans:=[.62,.54,.51,.50] if slender else [.77,.70,.65,.55]
	var radii:=[.33*girth,.25*girth,.17*girth,.087*girth,.014]
	var tail_skin:=dorsal
	var tail_belly:=ventral
	if mammal():
		# A long, scaly, almost naked tail.
		start=Vector3(0,.13,-.62)
		spans=[.42,.42,.40,.38]
		radii=[.10*girth,.075*girth,.055*girth,.034*girth,.008]
		tail_skin=Color("#b98f80")
		tail_belly=Color("#d1ab9b")
	for j in spans.size():
		var part:=_joint(parent,Node3D.new(),start)
		var length:float=spans[j]
		var r:float=radii[j]
		var end:float=radii[j+1]
		var s:=BodySurface.new()
		s.loft([Vector4(-length,0,end,end*.77),Vector4(-length*.67,.009,lerpf(r,end,.66),lerpf(r,end,.66)*.82),Vector4(-length*.34,0,lerpf(r,end,.31),lerpf(r,end,.31)*.89),Vector4(.015,0,r,r*.90)],tail_skin,tail_belly,9,true)
		if species=="raptor" and j>=2:
			for side:float in [-1.,1.]:
				for i in 3:
					var z:=-length*i/3.
					s.fin(Vector3(0,.01,z),Vector3(side*(.15+.02*i),.04,z-.32),Vector3(side*.034,0,z-.19),.025,marking if i%2==0 else flank)
		tail.append(part)
		_attach(part,s)
		_anchor("tail_"+str(j),"torso",part,Vector3(0,0,-length*.39),maxf(.055,r*.85))
		if j==spans.size()-1: _anchor("tail_tip","torso",part,Vector3(0,0,-length*.87),.055)
		parent=part
		start=Vector3(0,0,-length+.018)

func _build_limbs(i:int) -> void:
	var side:=-1.0 if i==0 else 1.0
	var prefix:="left_" if i==0 else "right_"
	var g:=girth
	var hip:=_joint(trunk,Node3D.new(),Vector3(side*hip_spacing,.05,-.36))
	var knee:=_joint(trunk,Node3D.new(),Vector3.ZERO)
	var hock:=_joint(trunk,Node3D.new(),Vector3.ZERO)
	var foot:=_joint(trunk,Node3D.new(),Vector3.ZERO)
	thighs.append(hip); shins.append(knee); hocks.append(hock); ankles.append(foot)
	for j in 3:
		var tissue:=BodySurface.new()
		var top:float=[.24,.155,.088][j]*g
		var end:float=[.155,.094,.061][j]*g
		tissue.limb(Vector3.UP*.03,Vector3.DOWN*.38,top,top*(1.17 if j==0 else .99),dorsal if j==0 else flank,1.15)
		tissue.limb(Vector3.DOWN*.38,Vector3.DOWN,top*(1.17 if j==0 else .99),end,flank,1.15)
		_attach([hip,knee,hock][j],tissue)
	var toes:=BodySurface.new()
	var foot_len:=.68 if species=="rex" else (.30 if mammal() else .43)
	toes.lentil(Vector3(0,.035,.054),Vector3(.122*g,.065*g,.174*g),flank)
	for digit in 3:
		var lateral:float=(digit-1)*.16*g
		var root:=Vector3((digit-1)*.06*g,.056,.082)
		var knuckle:=Vector3(lateral,.045,foot_len*(.67 if digit!=1 else .78))
		var end:=Vector3(lateral*1.29,.018,foot_len*(.88 if digit!=1 else 1.08))
		toes.limb(root,knuckle,.063*g,.047*g,ventral.darkened(.13))
		toes.limb(knuckle,end,.048*g,.002,nail)
	if species=="raptor":
		toes.limb(Vector3(-side*.068,.075,.10),Vector3(-side*.15,.23,.19),.061,.038,nail)
		toes.limb(Vector3(-side*.15,.23,.19),Vector3(-side*.16,.17,.27),.039,.001,nail)
	_attach(foot,toes)
	var shoulder:=_joint(trunk,Node3D.new(),Vector3(side*.28*g,-.02,.34) if mammal() else Vector3(side*.35*g,-.006,.59))
	# Mammal forelegs reach the ground and walk; theropod arms stay folded.
	var elbow:=_joint(shoulder,Node3D.new(),Vector3(side*.02,-.38,-.05) if mammal() else Vector3(side*.038,-.24,-.036))
	arms.append(shoulder); wrists.append(elbow)
	var upper:=BodySurface.new()
	upper.limb(Vector3.ZERO,elbow.position,.096*g,.068*g,flank)
	_attach(shoulder,upper)
	var fore:=BodySurface.new()
	var palm:=Vector3(side*.015,-.12,.26 if species!="rex" else .18)
	if mammal(): palm=Vector3(0,-.33,.09)
	fore.limb(Vector3.ZERO,palm,.072*g,.045*g,ventral.darkened(.16))
	fore.lentil(palm+Vector3(0,-.015,.04),Vector3(.075*g,.035*g,.076),flank)
	for digit in (2 if species=="rex" else 3):
		var knuckle:=palm+Vector3((digit-.5)*.058,-.025,.055)
		var end:=knuckle+Vector3(side*.028,-.075,.094)
		fore.limb(knuckle,end,.025,.002,nail)
	if species=="raptor":
		for j in 4:
			var root:=Vector3(0,-j*.027,j*.053)
			fore.fin(root,root+Vector3(side*.20,-.045,-.24+j*.019),root+Vector3(0,-.047,.078),.018,marking if j%2==0 else flank)
	_attach(elbow,fore)
	_anchor(prefix+"hip","legs",hip,Vector3.ZERO,.206*g)
	_anchor(prefix+"thigh","legs",hip,Vector3.DOWN*.44,.220*g)
	_anchor(prefix+"knee","legs",knee,Vector3.ZERO,.143*g)
	_anchor(prefix+"shin","legs",knee,Vector3.DOWN*.53,.130*g)
	_anchor(prefix+"ankle","legs",hock,Vector3.DOWN*.59,.082*g)
	_anchor(prefix+"foot","legs",foot,Vector3(0,.044,foot_len*.48),.134*g)
	_anchor(prefix+"heel","legs",foot,Vector3(0,.04,.054-.080*g),.076*g,true)
	_anchor(prefix+"shoulder","arms",shoulder,Vector3.ZERO,.14*g)
	_anchor(prefix+"arm","arms",shoulder,elbow.position*.55,.093*g)
	_anchor(prefix+"hand","arms",elbow,palm,.080*g)

func joint_contacts(f) -> Array[Dictionary]:
	return joint_pose.read(f.size_factor).duplicate(true)

func contact_pose(f) -> Array[Dictionary]:
	return joint_pose.read(f.size_factor)

func contact_bounds(f) -> AABB:
	return joint_pose.world_bounds(f.size_factor)

func contact_joint(id:String,f) -> Dictionary:
	if grip_pose.indices.has(id): return grip_pose.point(id,f.size_factor)
	return joint_pose.point(id,f.size_factor)

func grip_point(world_side:Vector3,toward_attacker:Vector3) -> Vector3:
	var front:=toward_attacker.normalized().dot(yaw.global_basis.z)
	if front>.38: return temple_point(world_side,toward_attacker)
	return trunk.to_global(Vector3(0,.29,.22))+scaled.scale.x*girth*(world_side.normalized()*.33+toward_attacker.normalized()*.2)

func temple_point(world_side:Vector3,toward_attacker:Vector3) -> Vector3:
	return skull.to_global(Vector3(0,.09,.06))+scaled.scale.x*skull_width*(world_side.normalized()*.75+toward_attacker.normalized()*.4)

func set_threat_band(band:int) -> void:
	band=clampi(band,-1,2)
	if band==threat_band: return
	threat_band=band
	if DisplayServer.get_name()=="headless": return
	if band>=0:
		var scene:=get_parent().get_parent()
		var renderer=scene.get_node_or_null("ThreatOutlines")
		if renderer==null:
			renderer=preload("res://scripts/threat_outline.gd").new()
			renderer.name="ThreatOutlines"
			scene.add_child(renderer)
		if mask_meshes.is_empty():
			threat_material.shader=renderer.surface_shader
			for p in body_meshes:
				var mask:=MeshInstance3D.new()
				mask.mesh=p.mesh
				mask.material_override=threat_material
				mask.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mask.layers=renderer.MASK_LAYER
				p.add_child(mask)
				mask_meshes.append(mask)
		threat_material.set_shader_parameter("tag",renderer.MASK_COLORS[band])
	for mask in mask_meshes:
		preload("res://scripts/threat_outline.gd").show_surface_tag(mask,band>=0)

func _link(node:Node3D,a:Vector3,b:Vector3) -> void:
	var segment:=a-b
	var y:=segment.normalized()
	var x:=(Vector3.RIGHT-y*y.x).normalized()
	node.transform=Transform3D(Basis(x,segment,x.cross(y)),a)

func apply_carry_pose(f) -> void:
	yaw.rotation.y=atan2(f.facing.x,f.facing.y)
	scaled.rotation.x=f.carry_pitch
	var center:=Vector3.UP*(rest_height*float(f.size_factor))
	scaled.position=Vector3.UP*(f.jump_height+f.launch_lift+f.mount_lift)+center-center.rotated(Vector3.RIGHT,f.carry_pitch)

func sync(dt:float,f) -> void:
	if anchors.is_empty(): return
	clock+=dt
	var state:String=f.state
	var sz:float=f.size_factor
	var speed:float=clampf(f.move_speed/f.TOP_SPEED,0.0,1.0)
	var gait:=state in ["idle","run","stagger","brake","brace","recover"]
	stride_weight=lerpf(stride_weight,smoothstep(.0,.6,f.move_speed) if gait else 0.0,1.-exp(-12.*dt))
	var phase:float=f.foot_phase
	var t:float=f.action_time
	var crouch:float=f.brace_amount
	var stunned:=clampf(f.stun_left*5.0,0.0,1.0)
	var pinned:bool=f.grounded_target() and is_instance_valid(f.link_owner) and f.link_owner.connection=="mount" and f.link_owner.partner==f
	if state=="out":
		prone_pose=1.
	elif state=="down" or pinned:
		if prone_pose<.01: fall_side=-1. if f.fall_dir.dot(Vector2(f.facing.y,-f.facing.x))>0. else 1.
		# Strikes can reset the fall timer while the ribs are already on the floor.
		prone_pose=move_toward(prone_pose,1.,dt/.37)
	elif state=="rise":
		prone_pose=move_toward(prone_pose,1.-f.recovery_fraction(),dt/maxf(.35,f.rise_time*.55))
	else: prone_pose=0.
	var down:=smoothstep(0.,1.,prone_pose)
	shown_lean=shown_lean.lerp(f.lean,1.-exp(-dt*(16. if state!="down" else 9.)))
	var jolt:=clampf(f.contact_strength,0.0,1.0)*exp(-maxf(f.contact_age,0.0)*12.0)
	var bite:=smoothstep(.08,.23,t)*(1.0-smoothstep(.32,.59,t)) if state=="punch" else 0.0
	var low_bite:=0.
	if state=="punch" and f.has_meta("bite_height"):
		var drop:=clampf((rest_height+.68-float(f.get_meta("bite_height")))*.69,0.,1.20)
		low_bite=drop*smoothstep(.02,.22,t)*(1.-smoothstep(.32,.57,t))
	var jaw_open:=.083+.022*sin(clock*2.1)
	if state=="punch":
		jaw_open+=.51*smoothstep(0.,.12,t)*(1.0-smoothstep(.14,.26,t))+.15*bite
	if state=="jump": jaw_open+=.26
	jaw_open+=stunned*.16
	yaw.rotation.y=atan2(f.facing.x,f.facing.y)
	scaled.scale=Vector3.ONE*sz
	apply_carry_pose(f)
	var breath:=sin(clock*2.0+float(int(f.get_meta("hunt_index",0))%7))*.018
	var facing:Vector2=f.facing
	var right:=Vector2(facing.y,-facing.x)
	var spinning:bool=state=="held" and is_instance_valid(f.link_owner) and f.link_owner.spin_active
	var drag:=Vector2.ZERO
	var gripped_joint:=""
	if spinning:
		var tangent:Vector2=f.link_owner.captive_velocity
		drag=-tangent.normalized()*smoothstep(.4,6.5,tangent.length())
		gripped_joint=f.link_owner.grip_joint
	swing_drag=swing_drag.lerp(drag,1.-exp(-dt*(10. if spinning else 6.)))
	var local_drag:=Vector2(swing_drag.dot(right),swing_drag.dot(facing))
	var roll:float=-shown_lean.dot(right)*.33
	var turn:float=clampf(-f.turning_rate*f.move_speed*.15,-.47,.47)
	var rolling:bool=state=="launched" and f.buck_roll_duration>0. and not f.buck_roll_dir.is_zero_approx()
	if rolling and last_state!="launched": roll_entry=trunk.quaternion
	var seated:bool=is_instance_valid(f.link_owner) and f.link_owner.connection in ["ride","mount"] and f.link_owner.rider==f
	var seat_lean:=Vector2.ZERO
	if seated:
		var shift:Vector2=f.link_owner.rider_lean
		seat_lean=Vector2(shift.dot(right),shift.dot(facing)).limit_length(1.16)
	# Keep feet on their own support plane while the pelvis loads them. The
	# visible trunk and jaws use the same angle that loads the rider constraint.
	var heave:=0.
	var coil:=0.
	var pitch_roll:=0.
	var stepping:=0.
	var host_link=f.link_owner
	var can_buck:bool=not pinned and f.stun_left<=0. and not f.grounded_target() and state not in ["held","launched","caught","out","rise"]
	var active_buck:bool=can_buck and is_instance_valid(host_link) and host_link.partner==f and host_link.connection=="ride" and host_link.dino_buck_phase>=0.
	if active_buck:
		var progress:float=host_link.dino_buck_phase
		var force:float=host_link.dino_buck_force
		buck_exposed_side=host_link.dino_buck_side
		buck_head_load=1. if host_link.ride_part=="head" else .40
		buck_tail_load=1. if host_link.ride_part=="tail" else .52
		coil=smoothstep(0.,.33,progress)*(1.-smoothstep(.40,.61,progress))*force
		heave=smoothstep(.38,.60,progress)*(1.-smoothstep(.66,1.,progress))*force
		pitch_roll=host_link.buck_angle
		stepping=smoothstep(.12,.42,progress)*(1.-smoothstep(.53,.72,progress))*force
	# On ejection carry through the last swing rather than snapping to idle.
	var recover:=1.-exp(-dt*11.)
	if not can_buck:
		buck_pose=Vector3.ZERO
		buck_step=0.
	elif active_buck:
		buck_pose=Vector3(coil,heave,pitch_roll)
		buck_step=stepping
	else:
		buck_pose=buck_pose.lerp(Vector3.ZERO,recover)
		buck_step=lerpf(buck_step,0.,recover)
	trunk.rotation=Vector3(.08*speed+.14*crouch+stunned*.10+down*.05,.055*sin(phase)*stride_weight,
		(roll-turn*.28)*(1.-down)+fall_side*down*1.27+.064*sin(phase)*stride_weight)
	trunk.position=Vector3(0,lerpf(rest_height-.26*crouch-.10*stunned+breath+.047*cos(phase*2.0)*stride_weight,girth*.45,down),bite*.27)
	# Fighting for balance: the body pitches and rolls with its lean, the hips
	# slide under it, and the neck and tail swing out against the fall.
	var upright:float=(1.-down)*(0. if seated else 1.)
	var lean_ahead:float=shown_lean.dot(facing)*upright
	var lean_side:float=shown_lean.dot(right)*upright
	var struggle:float=smoothstep(.10,.45,shown_lean.length())*upright
	if state=="stagger": struggle=maxf(struggle,.75*upright)
	balance_struggle=lerpf(balance_struggle,struggle,1.-exp(-dt*9.))
	var quiver:=sin(clock*12.5)*balance_struggle
	trunk.rotation.x+=lean_ahead*.85
	trunk.rotation.z-=lean_side*.55+quiver*.05
	trunk.position.x+=lean_side*.10
	trunk.position.z+=lean_ahead*.08
	trunk.position.y-=balance_struggle*.05
	# Pinned on its side: each heave rolls the body against the rider while the
	# legs kick and the tail lashes.
	var pinned_under:bool=down>.1 and is_instance_valid(host_link) and host_link.partner==f and host_link.connection=="mount"
	var heave_dir:Vector2=host_link.buck_pose if pinned_under else Vector2.ZERO
	thrash=lerpf(thrash,clampf(heave_dir.length()*1.4,0.,1.) if pinned_under else 0.,1.-exp(-dt*10.))
	trunk.rotation.z+=heave_dir.dot(right)*.42*down
	trunk.rotation.x+=heave_dir.dot(facing)*.18*down
	trunk.position.y+=thrash*.10*absf(sin(clock*9.))
	trunk.position.y-=low_bite*.25
	trunk.position.z+=low_bite*.21
	trunk.rotation.x+=low_bite*.26
	if seated:
		trunk.position+=Vector3(seat_lean.x*.20,-seat_lean.length()*.13,seat_lean.y*.17)
		trunk.rotation+=Vector3(seat_lean.y*.50,0,-seat_lean.x*.72)
	elif rolling or (f.landing_style=="buck_roll" and state in ["down","rise"]):
		var eject:Vector2=f.buck_roll_dir if rolling else f.fall_dir
		var roll_axis:=Vector3(eject.dot(facing),0,-eject.dot(right)).normalized()
		if not roll_axis.is_zero_approx():
			var on_side:=Quaternion(roll_axis,1.27)
			if rolling:
				trunk.quaternion=roll_entry.slerp(on_side,smoothstep(0.,f.buck_roll_duration,t))
			else:
				trunk.quaternion=Quaternion.IDENTITY.slerp(on_side,1.-f.recovery_fraction() if state=="rise" else 1.)
	throat.rotation=Vector3(.14*crouch+.13*speed+stunned*.22+down*.16+bite*.18,
		-.048*sin(phase)*stride_weight+.033*sin(clock*1.35)*(1.-speed)+turn*.31*(1.-down),0)
	throat.rotation.x+=low_bite*.39
	throat.rotation+=Vector3(-lean_ahead*.55+quiver*.09,-lean_side*.45+cos(clock*9.)*.12*balance_struggle,0)
	skull.rotation=Vector3(-bite*.16+jolt*.21+.039*cos(phase*2.0)*stride_weight,-jolt*f.contact_twist*.25,-fall_side*down*.31)
	if gripped_joint not in ["head","muzzle","jaw","neck"]:
		throat.rotation.y+=.20*local_drag.x
		skull.rotation.z-=.15*local_drag.x
	throat.position.z=.59+bite*.19
	var load:=buck_pose.x
	var thrust:=buck_pose.y
	var twist:=buck_pose.z
	trunk.position+=Vector3(buck_exposed_side*load*.17,-load*.28+thrust*.10,-load*.08)
	trunk.rotation+=Vector3(load*.19-thrust*.18,twist*.19,twist*.76)
	throat.rotation+=Vector3(load*.25-thrust*.22,twist*(.40+.24*buck_head_load),-twist*.18)
	skull.rotation+=Vector3(-thrust*.17,twist*(.06+.34*buck_head_load),twist*.29)
	jaw_open+=load*.10+thrust*.38
	mandible.rotation.x=jaw_open
	var pull:=Vector2.ZERO
	if is_instance_valid(f.link_owner) and f.link_owner.partner==f and f.link_owner.connection=="ride" and f.link_owner.ride_part=="tail":
		pull=f.link_owner.tail_pull
		loaded_segment=tail.size()-1 if f.link_owner.ride_joint=="tail_tip" else clampi(str(f.link_owner.ride_joint).trim_prefix("tail_").to_int(),0,tail.size()-1)
	tail_tension=tail_tension.lerp(pull.limit_length(1.),1.-exp(-dt*(11. if pull.length_squared()>.01 else 7.)))
	var lateral_pull:=tail_tension.dot(right)
	var tension:=tail_tension.length()*(1.-down)
	for i in tail.size():
		tail[i].rotation=Vector3(.035+.028*sin(clock*1.3-i*.65)+down*.008,
			.067*sin(clock*1.55-i*.65)+.115*sin(phase-i*.48)*stride_weight-clampf(f.turning_rate,-2.,2.)*.037,
			0)
		tail[i].rotation.y-=twist*(.25+.20*buck_tail_load)/(1.+.45*i)
		tail[i].rotation.x+=(load*.13-thrust*.12)/(1.+.35*i)
		tail[i].rotation.x-=lean_ahead*.22/(1.+.3*i)
		tail[i].rotation.y+=lean_side*.32/(1.+.3*i)+sin(clock*8.-i*.9)*.10*balance_struggle+sin(clock*11.-i*.8)*.22*thrash
		if species=="rex":
			# The base stays above the hips; the flexible outer segments
			# trail within arm's reach of a small fighter at ground level.
			var droop:float=[.35,.36,.30,.15][i]
			tail[i].rotation.x-=droop*(1.-down)*(1.-.18*speed)
		if state=="held" and is_instance_valid(f.link_owner) and f.link_owner.grip_part=="tail":
			var swing:float=clampf(f.link_owner.swing_speed*.11,-.37,.37)
			tail[i].rotation.y+=swing/(i+1.)
			tail[i].rotation.x+=absf(swing)*.18
		elif swing_drag.length_squared()>.0001:
			# A free tail trails tangentially while the hips swing out.
			tail[i].rotation.y-=local_drag.x*(.11+.025*i)
			tail[i].rotation.x-=local_drag.y*.06
		if tension>.002 and i<=loaded_segment:
			# The long lever bends along the bones between the pelvis and
			# the gripped joint. The unheld tip can still follow through.
			var flex:=lerpf(.060,.13,float(i+1)/float(loaded_segment+1))
			tail[i].rotation.y=tail[i].rotation.y*(1.-.51*tension)-lateral_pull*flex*(1.-down)
			tail[i].rotation.x-=.025*tension
	for i in 2:
		var side:=-1.0 if i==0 else 1.0
		if mammal():
			# Diagonal gait: each foreleg moves with the opposite hind leg.
			arms[i].rotation=Vector3(-side*.55*sin(phase)*stride_weight-down*.9,0.,side*down*.45)
		else:
			arms[i].rotation=Vector3(-.12+side*.19*sin(phase)*stride_weight-down*.31,side*.09,side*(.15+down*.32))
		arms[i].rotation.z+=side*maxf(0.,side*seat_lean.x)*.65
		arms[i].rotation.x-=local_drag.y*.32
		arms[i].rotation.z+=local_drag.x*.21
		wrists[i].rotation.x=-.12+bite*.31+stunned*.20
		var anchored_leg:bool=spinning and f.link_owner.grip_part=="legs" and gripped_joint.begins_with("left_" if i==0 else "right_")
		var step_height:=buck_step if side==buck_exposed_side else 0.
		_pose_leg(i,phase,speed,1. if rolling else down,f,Vector2.ZERO if anchored_leg else local_drag,step_height)
	if rolling or (state in ["down","rise"] and f.landing_style=="buck_roll"):
		var lowest:=INF
		for anchor in anchors:
			var world_point:Vector3=anchor.joint.to_global(anchor.offset)
			lowest=minf(lowest,world_point.y-float(anchor.radius)*sz)
		scaled.position.y+=maxf(0.,global_position.y-lowest)
	gait_valid=true
	last_state=state
	var flash:=0.0 if f.grace<=0 else (.5+.5*cos(f.grace*14.0))
	if absf(flash-last_flash)>.025 or (flash==0 and last_flash>0):
		last_flash=flash
		skin_material.emission_enabled=flash>0
		skin_material.emission=Color("#88cabe")
		skin_material.emission_energy_multiplier=flash*.75

func _pose_leg(i:int,phase:float,speed:float,down:float,f,drag:Vector2,buck_lift:float) -> void:
	var side:=-1.0 if i==0 else 1.0
	var stride:=fposmod(phase/TAU+float(i)*.5,1.0)
	# Each foot supports 59% of a full distance-driven stride. Plant far
	# enough forward that the hips pass the foot without stretching the leg.
	var travel:=stride_weight*.295*lerpf(.83,3.52,pow(speed,.64))
	# The outside leg takes the longer step around the turning arc.
	travel*=1.+side*clampf(f.turning_rate*.15,-.36,.36)
	var swing:=clampf((stride-.59)/.41,0.0,1.0)
	var sole_z:=lerpf(1.,-1.,minf(stride/.59,1.0)) if stride<.59 else lerpf(-1.,1.,smoothstep(.0,1.0,swing))
	var foot_level:=.053+.32*sin(swing*PI)*stride_weight
	var extended:=0.0
	if f.state in ["kick","stomp"] and i==1:
		extended=smoothstep(.08,.31,f.action_time)*(1.0-smoothstep(.43,.70,f.action_time))
		foot_level+=extended*(.77 if f.state=="kick" else 1.0)
	if f.state=="jump": foot_level+=.38
	var local:=Vector3(side*(hip_spacing+.055),foot_level,-.23+sole_z*travel+extended*.94)
	local+=Vector3(side*.22,.34,-.12)*buck_lift
	local+=Vector3(drag.x*.26,drag.length()*(.13+.05*side),drag.y*.34)
	# A struck leg is knocked out along the blow, and a body tipping over
	# throws the opposite foot out to catch itself.
	var right:=Vector2(f.facing.y,-f.facing.x)
	var struck:bool=str(f.contact_joint).begins_with("left_" if i==0 else "right_") and str(f.contact_joint).get_slice("_",1) in ["foot","heel","ankle","achilles","shin","knee","thigh","hip"]
	# Both fade out with the fall pose instead of vanishing on the frame the body goes down.
	var standing:=1.-down
	if struck and f.contact_age<.6 and standing>.01:
		var knock:=clampf(f.contact_strength*1.6,.25,1.)*(1.-smoothstep(.12,.6,f.contact_age))*standing
		var push:=Vector2(f.contact_direction.x,f.contact_direction.z)
		local+=Vector3(push.dot(right),.0,push.dot(f.facing))*.55*knock+Vector3(0,.16*knock*sin(clampf(f.contact_age/.5,0.,1.)*PI),0)
	if balance_struggle>.05 and standing>.01:
		var tip:=Vector2(shown_lean.dot(right),shown_lean.dot(f.facing))
		var catching:=(1. if side*tip.x>=0. else .35)*standing
		local+=Vector3(tip.x,0.,tip.y)*.55*balance_struggle*catching+Vector3(0,.10*balance_struggle*catching*maxf(0.,sin(clock*9.+side)),0)
	if thrash>.02:
		# Kicking at the air while pinned.
		var kick:=sin(clock*13.+side*1.9)
		local+=Vector3(side*.10*kick,.22*maxf(0.,kick),.18*kick)*thrash*down
	var desired:=scaled.to_global(local)
	var walking:bool=buck_lift<.015 and down<.05 and f.state in ["run","idle","brake","brace"] and stride_weight>.12
	var contact:bool=walking and swing<=0.
	if contact:
		if not planted[i] or not gait_valid:
			foot_rest[i]=desired
			if gait_valid:
				last_foot_contact=desired
				footfall.emit(clampf((.30+.46*speed)*f.size_factor,.15,1.3))
		# A shove or test respawn can carry the body beyond a full stride.
		# Regular steps keep the toe fixed in world space until it lifts.
		if foot_rest[i].distance_squared_to(desired)>pow(2.15*f.size_factor,2.): foot_rest[i]=desired
		desired=foot_rest[i]
		lifting_from_plant[i]=false
	elif walking and swing>0.:
		if planted[i]: lifting_from_plant[i]=true
		if lifting_from_plant[i] and gait_valid:
			var blend:=smoothstep(0.,1.,swing)
			desired.x=lerpf(foot_rest[i].x,desired.x,blend)
			desired.z=lerpf(foot_rest[i].z,desired.z,blend)
	else: lifting_from_plant[i]=false
	planted[i]=contact
	_place_leg(i,desired,down)
	ankles[i].rotate_x(-.23*sin(swing*PI)*stride_weight-.45*extended)

# Contacts are solved after the pose: a body shoved in the same tick keeps the
# feet it stands on where they are instead of dragging them along for a frame.
func settle_feet() -> void:
	if not gait_valid or not is_inside_tree(): return
	for i in 2:
		if not planted[i] or ankles[i].global_position.distance_squared_to(foot_rest[i])<.000001: continue
		if ankles[i].global_position.distance_squared_to(foot_rest[i])<pow(.6*scaled.scale.x,2.): _place_leg(i,foot_rest[i],0.)

func _place_leg(i:int,desired:Vector3,down:float) -> void:
	var side:=-1.0 if i==0 else 1.0
	var foot:=trunk.to_local(desired)
	var hip:=Vector3(side*hip_spacing,.05,-.36)
	foot=foot.lerp(Vector3(side*(hip_spacing+.28),-.52,.05+side*.27),down)
	var hock:=foot+Vector3(0,.31,-.21)
	var reach:=hock-hip
	var length:=maxf(.01,reach.length())
	var axis:=reach/length
	var forward:=(Vector3.BACK-axis*axis.z).normalized()
	var upper:=.62*rest_height
	var lower:=.60*rest_height
	var along:=clampf((upper*upper-lower*lower+length*length)/(2.*length),.0,upper)
	var knee:=hip+axis*along+forward*sqrt(maxf(.005,upper*upper-along*along))
	_link(thighs[i],hip,knee)
	_link(shins[i],knee,hock)
	_link(hocks[i],hock,foot)
	ankles[i].position=foot
	ankles[i].quaternion=trunk.quaternion.inverse().slerp(Quaternion.IDENTITY,down)
