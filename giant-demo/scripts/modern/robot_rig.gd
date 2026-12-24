extends "res://scripts/medieval/armour_rig.gd"
# The machine the army has been building in the northern yard: a dark frame of the
# common body with boxy plates bolted on, a lit visor and a core in the chest that
# shoots. Plates come off the way armour does and show the frame.

const City := preload("res://scripts/modern/city_shapes.gd")
const HULL := Color("#aeb8c0")
const NAVY := Color("#2d4564")
const JOINT := Color("#33383e")
const WARN := Color("#e0a52c")
const CORE := Color(1.,.42,.18,.5)      # alpha below one: it shines (see GLOWS)
const VISOR := Color(1.,.30,.16,.5)
const GLOWS := "EMISSION = vec3(1.0, 0.45, 0.3) * flash * 0.4 + step(COLOR.a, 0.9) * c * (1.2 + 3.0 * charge);"

var charge := 0.
var ray:MeshInstance3D

func setup(name,_glow:=Color("#ff7a3a"),_hair:="",_hair_color:=Color("#1c1e22")) -> void:
	skin_tint=Color("#454c55")
	super.setup(name,Color("#ff6a30"),"none",_hair_color)
	# A machine: no lines of light on the frame.
	for m in mats: m.set_shader_parameter("markings",0.)
	ray=MeshInstance3D.new()
	var c:=CylinderMesh.new()
	c.top_radius=.030
	c.bottom_radius=.045
	c.height=1.
	c.radial_segments=10
	ray.mesh=c
	var hot:=StandardMaterial3D.new()
	hot.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color=Color("#ffd9a0")
	hot.emission_enabled=true
	hot.emission=Color("#ff7a30")
	hot.emission_energy_multiplier=3.
	ray.material_override=hot
	ray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ray.top_level=true
	ray.hide()
	add_child(ray)

func dress() -> void:
	plate_mat=ShaderMaterial.new()
	plate_mat.shader=Shader.new()
	plate_mat.shader.code=PLATE_CODE.replace("uniform float flash = 0.0;","uniform float flash = 0.0;\nuniform float charge = 0.0;").replace("EMISSION = vec3(1.0, 0.45, 0.3) * flash * 0.4;",GLOWS)
	_plate("head","Head",func(g):
		City.box(g,Vector3(0,.115,.0),Vector3(.25,.25,.27),HULL)
		City.box(g,Vector3(0,.245,-.01),Vector3(.17,.05,.21),NAVY)
		City.box(g,Vector3(0,.135,.137),Vector3(.21,.045,.02),VISOR)
		City.box(g,Vector3(0,.035,.125),Vector3(.13,.075,.06),NAVY)
		for s in [-1.,1.]:
			City.box(g,Vector3(s*.140,.12,-.01),Vector3(.045,.13,.13),NAVY)
			g.tube(Vector3(s*.150,.15,-.04),Vector3(s*.165,.42,-.08),.012,.004,HULL,5))
	_plate("chest","spine_03",func(g):
		City.box(g,Vector3(0,.06,.03),Vector3(.46,.34,.32),HULL)
		City.box(g,Vector3(0,.20,.03),Vector3(.36,.07,.28),NAVY)
		City.box(g,Vector3(0,-.10,.05),Vector3(.32,.09,.26),NAVY)
		g.tube(Vector3(0,.055,.185),Vector3(0,.055,.215),.088,.080,JOINT,14)
		g.tube(Vector3(0,.055,.210),Vector3(0,.055,.222),.062,.055,CORE,14)
		for s in [-1.,1.]:
			City.box(g,Vector3(s*.15,.14,.195),Vector3(.10,.03,.02),WARN)
			for k in 3: City.box(g,Vector3(s*.16,.02-.035*k,.195),Vector3(.10,.014,.015),JOINT)
		# What it flies with.
		City.box(g,Vector3(0,.05,-.20),Vector3(.30,.32,.13),NAVY)
		for s in [-1.,1.]:
			g.tube(Vector3(s*.095,-.02,-.24),Vector3(s*.105,-.17,-.27),.055,.070,JOINT,10)
			g.tube(Vector3(s*.105,-.165,-.268),Vector3(s*.105,-.172,-.27),.058,.050,CORE,10))
	_plate("belly","pelvis",func(g):
		City.box(g,Vector3(0,.05,.0),Vector3(.34,.12,.26),NAVY)
		City.box(g,Vector3(0,-.05,.115),Vector3(.13,.17,.05),HULL)
		City.box(g,Vector3(0,.05,.137),Vector3(.10,.05,.02),WARN)
		for s in [-1.,1.]: City.box(g,Vector3(s*.165,-.04,0),Vector3(.06,.18,.20),HULL))
	for s in ["l","r"]:
		_plate("arms","upperarm_"+s,func(g):
			City.box(g,Vector3(0,.02,0),Vector3(.21,.20,.23),HULL)
			City.box(g,Vector3(0,-.075,0),Vector3(.17,.05,.19),WARN)
			City.box(g,Vector3(0,.19,0),Vector3(.12,.15,.13),NAVY))
		_plate("arms","lowerarm_"+s,func(g):
			City.box(g,Vector3(0,.115,0),Vector3(.150,.22,.155),HULL)
			City.box(g,Vector3(0,.02,0),Vector3(.115,.06,.12),JOINT)
			City.box(g,Vector3(0,.215,0),Vector3(.165,.03,.17),WARN))
		_plate("legs","thigh_"+s,func(g): City.box(g,Vector3(0,.22,0),Vector3(.19,.28,.20),NAVY))
		_plate("legs","calf_"+s,func(g):
			City.box(g,Vector3(0,.0,.03),Vector3(.15,.13,.17),WARN)
			City.box(g,Vector3(0,.21,0),Vector3(.185,.32,.20),HULL)
			City.box(g,Vector3(0,.36,.0),Vector3(.205,.07,.23),NAVY))

func core() -> Vector3:
	return point("chest")+global_transform.basis.z.normalized()*.14*who_h

func sync(f,dt:float) -> void:
	super.sync(f,dt)
	if ray==null: return
	var goal:=.15
	if f.asleep: goal=-.38
	elif f.state=="ray": goal=1.
	elif f.state in ["volley","soar"]: goal=.5
	charge=lerpf(charge,goal,1.-exp(-4.*dt))
	plate_mat.set_shader_parameter("charge",charge)
	ray.visible=f.state=="ray" and f.ray_t>f.CHARGE and f.alive()
	if not ray.visible: return
	var a:=core()
	var z:Vector3=f.beam_at-a
	var y:=z.normalized()
	var x:=y.cross(Vector3.UP).normalized()
	var w:float=f.h*(1.+.25*sin(clock*60.))
	ray.global_transform=Transform3D(Basis(x*w,z,x.cross(y)*w),a+z*.5)
