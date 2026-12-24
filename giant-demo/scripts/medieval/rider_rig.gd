extends "res://scripts/iceage/mammal_rig.gd"
# A knight on an armoured horse: the four-legged rig with a horse's proportions, a
# rider in the saddle and a lance that comes down for the charge.

const HORSE := {"mid":.60,"coat":Color("#4a3426"),"pale":Color("#5b4230"),"dark":Color("#1f1712"),
	"trunk":[Vector4(-.40,.02,.05,.07),Vector4(-.33,.03,.125,.145),Vector4(-.17,.005,.135,.155),Vector4(.0,-.005,.138,.165),Vector4(.17,.015,.132,.178),Vector4(.28,.045,.105,.155),Vector4(.35,.07,.065,.10)],
	"neck":[Vector3(0,.10,.27),[.15,.14],[.125,.095,.072],.88],"head":[.25,.056,.62],
	"tail":[Vector3(0,.09,-.38),4,.10,.040,.030,1.1],"hip":Vector3(.075,.58,-.27),"shoulder":Vector3(.078,.57,.22),
	"leg":[.088,.044,.028,.036],"hock":.17,"fur":.0}
const COATS := [["#4a3426","#5b4230"],["#8f8576","#a59b8c"],["#2c2622","#3a322c"]]

var rider := Node3D.new()
var lance := Node3D.new()
var couched := 0.

func setup(name:String) -> void:
	kind=name
	spec=HORSE.duplicate(true)
	var c:Array=COATS[absi(get_instance_id()/7)%COATS.size()]
	spec.coat=Color(c[0])
	spec.pale=Color(c[1])
	unit=1.
	phase=randf()*TAU
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=.8
	add_child(trunk)
	_build_trunk()
	_build_neck()
	_build_head()
	_build_tail()
	_build_legs()
	_build_rider()

func _build_trunk() -> void:
	super._build_trunk()
	# The caparison: a long cloth with a pale hem.
	var s:=Model.BodySurface.new()
	var red:=Color("#a32a22")
	for x:float in [-1.,1.]:
		for z in [[-.36,-.06],[.08,.30]]:
			for i in 4:
				var a:=lerpf(z[0],z[1],i/4.)
				var b:=lerpf(z[0],z[1],(i+1)/4.)
				var tone:Color=red if i%2 else Color("#e9ddc3")
				var top:=.10
				for v in [[Vector3(x*.13,top,a),Vector3(x*.13,top,b),Vector3(x*.175,-.21,b),Vector3(x*.175,-.21,a)]]:
					s.triangle(v[0],v[1],v[2],tone,Vector3(x,0,0))
					s.triangle(v[0],v[2],v[3],tone,Vector3(x,0,0))
	s.loft([Vector4(-.13,.150,.07,.03),Vector4(-.05,.165,.085,.035),Vector4(.08,.160,.080,.035),Vector4(.12,.185,.05,.05)],Color("#4c3220"),Color("#4c3220"),10)
	_mesh(trunk,s)

func _build_head() -> void:
	var l:float=spec.head[0]
	var w:float=spec.head[1]
	var s:=Model.BodySurface.new()
	var j:=Model.BodySurface.new()
	skull.add_child(jawbone)
	s.loft([Vector4(-.05,.0,w*.95,w*1.1),Vector4(.03,.006,w*1.0,w*1.15),Vector4(l*.45,-.006,w*.78,w*.80),Vector4(l*.8,-.014,w*.60,w*.58),Vector4(l,-.020,w*.46,w*.42)],spec.coat,spec.pale,12)
	# Steel over the brow and nose.
	s.loft([Vector4(-.01,.030,w*.80,w*.95),Vector4(l*.40,.020,w*.62,w*.70),Vector4(l*.75,.006,w*.42,w*.48)],Color("#9aa0a6"),Color("#7d8388"),10)
	_eyes(s,w*.86,.016,l*.28,.011,Color("#3a2414"))
	_ears(s,w*.55,.066,-.02,.075,.25)
	j.loft([Vector4(-.02,0,w*.5,.022),Vector4(l*.5,-.002,w*.42,.020),Vector4(l*.74,.004,w*.34,.014)],spec.pale,spec.pale,8)
	jawbone.position=Vector3(0,-.050,.05)
	horn=[Vector3.ZERO,Vector3(0,0,l)]
	_mesh(skull,s)
	_mesh(jawbone,j)

func _build_rider() -> void:
	trunk.add_child(rider)
	rider.position=Vector3(0,.19,-.02)
	var steel:=Color("#a7adb3")
	var dark:=Color("#6f757b")
	var red:=Color("#a32a22")
	var s:=Model.BodySurface.new()
	s.limb(Vector3(0,.29,0),Vector3(0,.02,0),.095,.075,steel,.80,12)
	s.limb(Vector3(0,.05,0),Vector3(0,-.05,0),.078,.105,red,.85,12)
	s.lentil(Vector3(0,.20,.03),Vector3(.082,.10,.066),steel.lightened(.08))
	# Great helm with a slit and a plume.
	s.limb(Vector3(0,.31,.005),Vector3(0,.44,.005),.058,.062,steel,1.,12)
	s.limb(Vector3(0,.44,.005),Vector3(0,.475,.005),.062,.02,steel.lightened(.05),1.,12)
	s.limb(Vector3(-.036,.405,.060),Vector3(.036,.405,.060),.007,.007,Color("#111111"),1.,4)
	for i in 6: s.limb(Vector3(0,.47,-.012*i),Vector3(0,.56-.016*i,-.05-.034*i),.018,.003,red.lightened(.05*(i%2)),1.,5)
	for x:float in [-1.,1.]:
		s.lentil(Vector3(x*.105,.265,0),Vector3(.046,.046,.046),steel.lightened(.05))
		s.limb(Vector3(x*.06,.0,.02),Vector3(x*.155,-.10,.11),.048,.040,dark,1.,9)
		s.limb(Vector3(x*.155,-.10,.11),Vector3(x*.165,-.27,.06),.036,.028,steel,1.,9)
		s.limb(Vector3(x*.165,-.27,.05),Vector3(x*.165,-.285,.12),.024,.016,dark,1.,7)
	s.limb(Vector3(.105,.255,0),Vector3(.135,.13,.05),.034,.030,dark,1.,8)
	s.limb(Vector3(.135,.13,.05),Vector3(.09,.10,.15),.030,.024,steel,1.,8)
	s.limb(Vector3(-.105,.255,0),Vector3(-.15,.14,-.02),.034,.030,dark,1.,8)
	s.limb(Vector3(-.15,.14,-.02),Vector3(-.135,.12,.10),.030,.024,steel,1.,8)
	# Shield on the left arm.
	s.triangle(Vector3(.165,.23,-.01),Vector3(.165,.23,.17),Vector3(.185,.02,.08),red,Vector3.RIGHT)
	s.triangle(Vector3(.168,.20,.05),Vector3(.168,.20,.11),Vector3(.188,.05,.08),Color("#e9ddc3"),Vector3.RIGHT)
	_mesh(rider,s)
	rider.add_child(lance)
	lance.position=Vector3(-.135,.12,.10)
	var p:=Model.BodySurface.new()
	p.limb(Vector3(0,0,-.22),Vector3(0,0,.0),.016,.018,Color("#e9ddc3"),1.,7)
	p.limb(Vector3(0,0,.0),Vector3(0,0,.05),.046,.018,steel,1.,9)
	p.limb(Vector3(0,0,.05),Vector3(0,0,.88),.018,.009,red,1.,7)
	p.limb(Vector3(0,0,.86),Vector3(0,0,.97),.020,.001,steel,1.,6)
	p.triangle(Vector3(0,.01,.78),Vector3(0,-.10,.74),Vector3(0,-.03,.58),Color("#e9ddc3"),Vector3.RIGHT)
	_mesh(lance,p)

func limb(name:String) -> Array:
	if name=="ram": return [lance.to_global(Vector3(0,0,.2)),lance.to_global(Vector3(0,0,.95)),.10*who_h]
	return super.limb(name)

func _pose(f,own:float,pace:float) -> void:
	super._pose(f,own,pace)
	couched=move_toward(couched,1. if f.state=="charge" or f.state=="windup" and f.planned=="charge" else 0.,.06)
	lance.rotation=Vector3(lerpf(-1.05,.10,couched),lerpf(.0,.10,couched),0)
	rider.rotation=Vector3(.22*couched-.05*sin(phase*2.)*walk,0,.25*side*down)
	rider.position.y=.19+.012*absf(sin(phase))*walk
