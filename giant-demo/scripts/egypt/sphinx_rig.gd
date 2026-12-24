extends "res://scripts/iceage/mammal_rig.gd"
# The great sphinx: a lion of sandstone with the head of a king, a gem between the
# brows. Lies with the paws ahead until it wakes; later it wears the double crown.

const STONE := Color("#c69c62")
const WORN := Color("#a97f4c")
const GILT := Color("#e2ae3a")
const LAPIS := Color("#245c93")
const FACE := Color("#d8b27a")

var couch := 1.                 # 1 = lies as it has for a thousand years
var gem_node := MeshInstance3D.new()
var gem_mat := StandardMaterial3D.new()
var crown := Node3D.new()
var ray := MeshInstance3D.new()
var glare_ := 0.

func setup(name:String) -> void:
	kind="smilodon"               # paws, not hooves
	spec={"mid":.44,"coat":STONE,"pale":WORN,"dark":Color("#5c4128"),
		"trunk":[Vector4(-.66,-.01,.08,.09),Vector4(-.58,.0,.165,.17),Vector4(-.38,.0,.180,.185),Vector4(-.12,.005,.165,.180),Vector4(.12,.03,.185,.205),Vector4(.28,.07,.190,.225),Vector4(.40,.10,.120,.160)],
		"neck":[Vector3(0,.20,.32),[.09,.08],[.155,.130,.115],1.15],"head":[.17,.125,.0],
		"tail":[Vector3(0,.04,-.64),6,.12,.036,.030,.75],"hip":Vector3(.125,.42,-.46),"shoulder":Vector3(.135,.44,.26),
		"leg":[.135,.090,.074,.088],"hock":.12,"fur":.0}
	unit=1.
	phase=0.
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=.95
	add_child(trunk)
	kind=name
	_build_trunk()
	_build_neck()
	_build_king()
	_build_tail()
	kind="smilodon"
	_build_legs()
	kind=name
	_build_ray()

func _build_trunk() -> void:
	super._build_trunk()
	var s:=Model.BodySurface.new()
	# Courses of stone show where the wind has worn it.
	for i in 6:
		var z:=-.50+.15*i
		s.loft([Vector4(z-.007,.012,.182+.006*(i%2),.196),Vector4(z+.007,.012,.182+.006*(i%2),.196)],WORN.darkened(.12),WORN.darkened(.2),14)
	# A gilded collar and wings carved along the flanks.
	for e:float in [-1.,1.]:
		for k in 6: s.limb(Vector3(e*.188,.12-.035*k,.22-.02*k),Vector3(e*.185,.10-.045*k,-.18-.03*k),.022,.006,[LAPIS,GILT,Color("#b0382a")][k%3],.35,6)
	_mesh(trunk,s)

func _build_king() -> void:
	skull.add_child(jawbone)
	var s:=Model.BodySurface.new()
	s.lentil(Vector3(0,.075,.045),Vector3(.092,.125,.100),FACE)
	s.lentil(Vector3(0,.005,.075),Vector3(.066,.055,.066),FACE)
	s.limb(Vector3(0,.105,.140),Vector3(0,.055,.158),.014,.022,FACE.lightened(.05),1.,7)
	s.lentil(Vector3(0,.012,.136),Vector3(.034,.010,.012),Color("#8a4a34"))
	for e:float in [-1.,1.]:
		s.lentil(Vector3(e*.040,.092,.132),Vector3(.022,.011,.012),Color("#f3ead2"))
		s.lentil(Vector3(e*.040,.092,.142),Vector3(.010,.010,.006),Color("#1a120c"))
		s.limb(Vector3(e*.016,.114,.140),Vector3(e*.068,.112,.118),.007,.004,Color("#1c2c44"),1.,5)
		s.limb(Vector3(e*.060,.090,.124),Vector3(e*.090,.084,.085),.006,.003,Color("#1c2c44"),1.,5)
		s.lentil(Vector3(e*.095,.075,.040),Vector3(.014,.030,.020),FACE.darkened(.08))
		# The headcloth: broad striped wings down to the shoulders.
		for k in 9:
			var y:=.170-.040*k
			var x:=.080+.016*k-(.0 if k<7 else .012*(k-6))
			s.limb(Vector3(e*.045,y+.012,.010),Vector3(e*(x+.045),y-.016,-.010),.030,.026,LAPIS if k%2 else GILT,1.1,7)
	s.lentil(Vector3(0,.130,-.005),Vector3(.112,.105,.115),GILT)
	for k in 5: s.limb(Vector3(0,.215-.026*k,-.010),Vector3(0,.206-.026*k,-.010),.060+.014*k,.064+.014*k,LAPIS,1.05,16)
	s.limb(Vector3(0,.150,.012),Vector3(0,.128,.014),.109,.111,GILT.lightened(.12),1.0,18)
	s.limb(Vector3(0,-.05,.110),Vector3(0,-.180,.135),.020,.014,LAPIS,1.,8)
	_mesh(skull,s)
	horn=[Vector3(0,.10,.10),Vector3(0,.10,.20)]
	# The gem between the brows.
	var g:=SphereMesh.new()
	g.radius=.026
	g.height=.064
	g.radial_segments=6
	g.rings=2
	gem_mat.albedo_color=Color("#38d8ff")
	gem_mat.emission_enabled=true
	gem_mat.emission=Color("#38d8ff")
	gem_mat.emission_energy_multiplier=1.6
	gem_mat.roughness=.1
	gem_node.mesh=g
	gem_node.material_override=gem_mat
	gem_node.position=Vector3(0,.142,.128)
	skull.add_child(gem_node)
	skull.add_child(crown)
	var c:=Model.BodySurface.new()
	c.limb(Vector3(0,.20,-.01),Vector3(0,.30,-.02),.100,.112,Color("#b0382a"),1.,16)
	c.limb(Vector3(0,.28,-.09),Vector3(0,.46,-.125),.040,.028,Color("#b0382a"),1.,8)
	c.limb(Vector3(0,.26,-.01),Vector3(0,.46,-.03),.086,.040,Color("#efe7d2"),1.,14)
	c.lentil(Vector3(0,.475,-.032),Vector3(.044,.048,.044),Color("#efe7d2"))
	c.limb(Vector3(0,.20,.095),Vector3(0,.30,.125),.016,.012,GILT,1.,7)
	c.lentil(Vector3(0,.31,.130),Vector3(.024,.030,.014),GILT)
	_mesh(crown,c)
	crown.hide()

func _build_ray() -> void:
	var c:=CylinderMesh.new()
	c.top_radius=.018
	c.bottom_radius=.018
	c.height=1.
	c.radial_segments=8
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=Color(.62,.95,1.,.9)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled=true
	m.emission=Color("#7deaff")
	ray.mesh=c
	ray.material_override=m
	ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ray.top_level=true
	add_child(ray)
	ray.hide()

func point(name:String) -> Vector3:
	match name:
		"gem": return gem_node.global_position
		"jaw": return skull.to_global(Vector3(0,.02,.15))
		"head": return skull.to_global(Vector3(0,.12,.06))
	return super.point(name)

func shapes() -> Array:
	var out:=super.shapes()
	out.append(["head",skull.global_position,skull.to_global(Vector3(0,.18,.02)),.13*who_h])
	return out

func _pose(f,own:float,pace:float) -> void:
	couch=move_toward(couch,1. if f.asleep else 0.,own*.75)
	super._pose(f,own,pace)
	var k:=smoothstep(0.,1.,couch)
	if k>0.:
		trunk.position.y=lerpf(trunk.position.y,.185,k)
		trunk.rotation=trunk.rotation.lerp(Vector3(-.05,0,0),k)
		for i in 4: _step_leg(i,f,pace,0.,0.,0.,0.)
	skull.rotation.x+=.10*k
	crown.visible=f.merged
	gem_node.visible=f.gem>0.
	var hot:=0.
	if f.state=="windup" and f.planned=="beam": hot=smoothstep(0.,.8,f.t)
	if f.state=="beam": hot=1.
	glare_=lerpf(glare_,hot,1.-exp(-10.*maxf(own,.0001)))
	gem_node.scale=Vector3.ONE*(1.+1.1*glare_+.06*sin(clock*5.))
	gem_mat.emission_energy_multiplier=(.15 if f.asleep else 1.6)+4.*glare_
	ray.visible=f.state=="beam"
	if not ray.visible: return
	var a:Vector3=gem_node.global_position
	var z:Vector3=f.beam_at-a
	var y:=z.normalized()
	var x:=y.cross(Vector3.UP).normalized()
	var w:float=f.h*(1.+.25*sin(clock*60.))
	ray.global_transform=Transform3D(Basis(x*w,z,x.cross(y)*w),a+z*.5)

func _step_leg(i:int,f,pace:float,rear:float,scrape:float,lift_paw:float,reach_paw:float) -> void:
	if couch<.02:
		super._step_leg(i,f,pace,rear,scrape,lift_paw,reach_paw)
		return
	# Forelegs stretched out ahead, hind legs folded beside the body.
	var k:=smoothstep(0.,1.,couch)
	var l:Dictionary=legs[i]
	var x:float=LEGS[i][1]
	var fore:=i>1
	var root:Vector3=l.root
	var stand:=Vector3(root.x,0,root.z)
	var lie:=Vector3(root.x*1.05,.015,.86) if fore else Vector3(x*.21,.015,-.18)
	var goal:=stand.lerp(lie,k)
	var a:=Vector3(root.x,root.y-spec.mid,root.z)
	var ankle:=trunk.to_local(to_global(goal+Vector3(0,.05,-.02)))
	var reach:=ankle-a
	var length:=clampf(reach.length(),absf(l.upper-l.lower)+.01,(l.upper+l.lower)*.999)
	var axis:=reach.normalized()
	var way:=clampf((l.upper*l.upper-l.lower*l.lower+length*length)/(2.*length),-l.upper,l.upper)
	var fold:=(Vector3.DOWN+Vector3.FORWARD) if fore else (Vector3.UP+Vector3.BACK*.6+Vector3(x*.5,0,0))
	var bend:=(fold-axis*axis.dot(fold)).normalized()
	var knee:=a+axis*way+bend*sqrt(maxf(0.,l.upper*l.upper-way*way))
	v_link(l.thigh,a,knee)
	v_link(l.shin,knee,ankle)
	l.foot.position=trunk.to_local(to_global(goal))
	l.foot.quaternion=trunk.quaternion.inverse()
	foot_down[i]=false

func grip(_right:bool) -> Vector3:
	return point("jaw")
