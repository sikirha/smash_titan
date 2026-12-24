extends "res://scripts/medieval/armour_rig.gd"
# Anubis in black basalt and Horus in sandstone, both dressed in gold. The masks and
# collars are the plates that come off.

const GILT := Color("#e2ae3a")
const LAPIS := Color("#245c93")
const TURQUOISE := Color("#3aa79a")
const LINEN := Color("#efe7d2")
const BASALT := Color("#2b2a33")
const HAWK := Color("#c9a06a")

var kind := "anubis"
var wings := []                 # one node per side, feathers along +y
var spread := 0.

func setup(name,_glow:=Color("#ff7a3a"),_hair:="Hair_Buzzed",_hair_color:=Color("#2a2622")) -> void:
	kind=String(name)
	skin_tint=Color("#3d3b4a") if kind=="anubis" else Color("#cfa873")
	super.setup(name,Color("#ffcf5a") if kind=="anubis" else Color("#5ad8ff"),_hair,_hair_color)

func dress() -> void:
	plate_mat=ShaderMaterial.new()
	plate_mat.shader=Shader.new()
	plate_mat.shader.code=PLATE_CODE
	var skin_:Color=BASALT if kind=="anubis" else HAWK
	_plate("head","Head",_jackal if kind=="anubis" else _hawk)
	_plate("chest","spine_03",func(g):
		# The broad collar, ring upon ring, and a pectoral.
		for k in 5: g.tube(Vector3(0,.235-.026*k,.01),Vector3(0,.212-.026*k,.012),.135+.022*k,.155+.022*k,[GILT,LAPIS,GILT,TURQUOISE,GILT][k],18)
		g.bulb(Vector3(0,.02,.150),Vector3(.075,.060,.030),GILT,10,5)
		g.bulb(Vector3(0,.02,.176),Vector3(.030,.030,.016),TURQUOISE,8,4)
		g.tube(Vector3(0,.10,.02),Vector3(0,-.10,.01),.196,.172,skin_.lightened(.08),16))
	_plate("belly","pelvis",func(g):
		g.tube(Vector3(0,.115,.0),Vector3(0,.045,.0),.172,.182,GILT,16)
		for i in 18:
			var a:=TAU*i/18.
			g.tube(Vector3(sin(a)*.140,.06,cos(a)*.118),Vector3(sin(a)*.225,-.27,cos(a)*.190),.034,.046,LINEN if i%2 else GILT.lightened(.25),6)
		g.quad(Vector3(-.055,.05,.180),Vector3(.055,.05,.180),Vector3(.085,-.34,.245),Vector3(-.085,-.34,.245),LAPIS,Vector3.BACK)
		for k in 4: g.tube(Vector3(-.06,-.02-.08*k,.195+.014*k),Vector3(.06,-.02-.08*k,.195+.014*k),.010,.010,GILT,5))
	for s in ["l","r"]:
		_plate("arms","upperarm_"+s,func(g):
			g.tube(Vector3(0,.10,0),Vector3(0,.18,0),.074,.070,GILT,12)
			g.tube(Vector3(0,.125,0),Vector3(0,.150,0),.077,.075,LAPIS,12))
		_plate("arms","lowerarm_"+s,func(g):
			g.tube(Vector3(0,.08,0),Vector3(0,.21,0),.062,.052,GILT,12)
			for k in 2: g.tube(Vector3(0,.11+.05*k,0),Vector3(0,.13+.05*k,0),.064,.062,[LAPIS,TURQUOISE][k],12))
		_plate("legs","calf_"+s,func(g):
			g.tube(Vector3(0,.04,0),Vector3(0,.34,0),.086,.060,skin_.lightened(.10),12)
			g.tube(Vector3(0,.30,0),Vector3(0,.36,0),.066,.062,GILT,12)
			g.tube(Vector3(0,.03,0),Vector3(0,.07,0),.090,.088,GILT,12))
	if kind=="horus": _grow_wings()

func _lappets(g,a:Color,b:Color) -> void:
	for s in [-1.,1.]:
		for k in 6: g.tube(Vector3(s*(.095+.004*k),.09-.045*k,-.01),Vector3(s*(.100+.004*k),.045-.045*k,.0),.050,.052,a if k%2 else b,8)
	g.bulb(Vector3(0,.10,-.045),Vector3(.128,.150,.120),b,14,6)
	g.tube(Vector3(0,.165,.012),Vector3(0,.190,.012),.112,.104,GILT,14)

func _jackal(g) -> void:
	var c:=BASALT
	_lappets(g,LAPIS,Color("#1c1b22"))
	g.bulb(Vector3(0,.10,.035),Vector3(.098,.105,.115),c,12,6)
	g.tube(Vector3(0,.085,.10),Vector3(0,.035,.30),.070,.034,c,10)
	g.bulb(Vector3(0,.030,.305),Vector3(.034,.028,.030),Color("#121217"),8,4)
	g.tube(Vector3(-.03,.028,.16),Vector3(-.012,.012,.29),.012,.008,GILT,5)
	g.tube(Vector3(.03,.028,.16),Vector3(.012,.012,.29),.012,.008,GILT,5)
	for s in [-1.,1.]:
		g.tube(Vector3(s*.058,.17,.0),Vector3(s*.080,.42,-.015),.046,.006,c,8)
		g.tube(Vector3(s*.060,.19,.022),Vector3(s*.079,.37,.004),.026,.004,GILT,6)
		g.bulb(Vector3(s*.068,.125,.115),Vector3(.022,.014,.024),Color("#ffd24a"),7,4)
		g.tube(Vector3(s*.076,.122,.095),Vector3(s*.098,.105,.02),.009,.004,GILT,5)

func _hawk(g) -> void:
	var c:=HAWK
	_lappets(g,TURQUOISE,LAPIS)
	g.bulb(Vector3(0,.105,.035),Vector3(.108,.118,.122),c,12,6)
	g.bulb(Vector3(0,.070,.065),Vector3(.096,.080,.095),LINEN,10,5)
	g.tube(Vector3(0,.095,.130),Vector3(0,.075,.215),.046,.028,GILT,9)
	g.tube(Vector3(0,.075,.215),Vector3(0,.015,.232),.028,.004,Color("#2a2622"),8)
	for s in [-1.,1.]:
		g.bulb(Vector3(s*.082,.125,.110),Vector3(.024,.024,.026),Color("#5ad8ff"),8,4)
		g.tube(Vector3(s*.088,.100,.110),Vector3(s*.080,.020,.105),.012,.004,Color("#2a2622"),5)
		g.tube(Vector3(s*.095,.125,.100),Vector3(s*.115,.110,.01),.010,.004,Color("#2a2622"),5)
	# The double crown.
	g.tube(Vector3(0,.19,-.01),Vector3(0,.29,-.02),.108,.120,Color("#b0382a"),14)
	g.tube(Vector3(0,.26,-.08),Vector3(0,.47,-.115),.045,.030,Color("#b0382a"),8)
	g.tube(Vector3(0,.25,-.01),Vector3(0,.45,-.04),.088,.040,LINEN,12)
	g.bulb(Vector3(0,.465,-.042),Vector3(.042,.045,.042),LINEN,9,5)

func _grow_wings() -> void:
	if not bone.has("spine_03"): return
	var hold:=BoneAttachment3D.new()
	skel.add_child(hold)
	hold.bone_name="spine_03"
	hold.bone_idx=bone["spine_03"]
	var base:=Node3D.new()
	hold.add_child(base)
	base.transform.basis=skel.get_bone_global_rest(bone["spine_03"]).basis.orthonormalized().inverse()
	for s in [-1.,1.]:
		var g:=Geo.new()
		g.tube(Vector3.ZERO,Vector3(s*.42,.16,0),.045,.030,GILT,8)
		g.tube(Vector3(s*.42,.16,0),Vector3(s*.95,.06,0),.030,.010,GILT,8)
		for row in 2:
			for i in 11:
				var k:=i/10.
				var root:=Vector3(s*(.06+.86*k),(.03+.13*sin(minf(1.,k*2.1)*PI*.5)-.06*maxf(0.,k-.5)),.008*row)
				var long:=lerpf(.42,.60,k)*(1.-.42*row)
				g.leaf(root,root+Vector3(s*(.05+.38*k*k),-long,0),.055,.05,([LAPIS,TURQUOISE] if row==0 else [GILT,Color("#b0382a")])[i%2])
		var m:=MeshInstance3D.new()
		m.mesh=g.finish()
		m.material_override=plate_mat
		m.extra_cull_margin=1.
		m.position=Vector3(s*.06,.08,-.13)
		base.add_child(m)
		wings.append(m)

func shed(part:String) -> Array:
	return super.shed(part)

func sync(f,dt:float) -> void:
	super.sync(f,dt)
	if wings.is_empty(): return
	var goal:=0.
	if f.state=="soar": goal=1.
	spread=lerpf(spread,goal,1.-exp(-6.*dt))
	var beat:=0.
	if f.state=="soar" and "air_t" in f: beat=.45*sin(f.air_t*11.)*(1. if f.air_t<f.AIR[2] else 0.)
	for i in 2:
		var s:=-1. if i==0 else 1.
		# Folded down the back, or wide open.
		wings[i].rotation=Vector3(lerpf(.10,0.,spread),s*lerpf(.95,.15+beat*.4,spread),s*lerpf(-1.05,.18+beat,spread))
