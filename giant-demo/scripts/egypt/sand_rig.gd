extends "res://scripts/medieval/soldier_rig.gd"
# The Pharaoh's men on foot: bare chest, broad collar, white kilt and a striped
# headcloth. A spearman carries a hide shield, an overseer his whip.

const LINEN := Color("#efe7d2")
const BRONZE := Color("#8f5534")
const GILT := Color("#e2ae3a")
const LAPIS := Color("#245c93")
var lash := []                  # links of the whip

func setup(name:String) -> void:
	kind=name
	unit=1.
	phase=randf()*TAU
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=.8
	add_child(trunk)
	var lead:=kind=="overseer"
	var flesh:=BRONZE.darkened(.06*(absi(get_instance_id()/7)%4))
	var s:=Model.BodySurface.new()
	s.limb(Vector3(0,.31,0),Vector3(0,.10,0),.104,.078,flesh,.80,12)
	s.limb(Vector3(0,.10,0),Vector3(0,.0,0),.078,.086,flesh,.80,12)
	for e:float in [-1.,1.]: s.lentil(Vector3(e*.045,.235,.055),Vector3(.046,.040,.034),flesh.lightened(.06))
	s.limb(Vector3(0,.335,0),Vector3(0,.25,0),.055,.112,GILT,.86,16)
	s.limb(Vector3(0,.312,0),Vector3(0,.268,0),.080,.110,LAPIS,.89,16)
	s.limb(Vector3(0,.035,0),Vector3(0,.0,0),.090,.094,GILT if lead else LAPIS,.84,14)
	s.limb(Vector3(0,.012,0),Vector3(0,-.185,0),.090,.140,LINEN,.84,16)
	for i in 16:
		var a:=TAU*i/16.
		s.limb(Vector3(cos(a)*.092,.0,sin(a)*.078),Vector3(cos(a)*.142,-.187,sin(a)*.120),.006,.010,LINEN.darkened(.16),1.,4)
	s.triangle(Vector3(-.035,.0,.088),Vector3(.035,.0,.088),Vector3(0,-.175,.135),GILT if lead else LAPIS,Vector3.BACK)
	_mesh(trunk,s)
	trunk.add_child(head)
	head.position=Vector3(0,.335,.005)
	var c:=Model.BodySurface.new()
	c.lentil(Vector3(0,.058,.012),Vector3(.054,.070,.060),flesh.lightened(.05))
	c.lentil(Vector3(0,.054,.074),Vector3(.011,.014,.014),flesh)
	for e:float in [-1.,1.]:
		c.lentil(Vector3(e*.022,.070,.064),Vector3(.013,.008,.006),Color("#17120e"))
		c.limb(Vector3(e*.030,.070,.062),Vector3(e*.050,.064,.042),.004,.002,Color("#17120e"),1.,4)
		# The headcloth falls to the shoulders in stripes.
		for k in 5: c.limb(Vector3(e*(.056+.004*k),.095-.030*k,-.004),Vector3(e*(.060+.004*k),.066-.030*k,-.002),.026,.027,[LINEN,LAPIS][k%2],1.3,7)
	c.lentil(Vector3(0,.090,-.010),Vector3(.068,.062,.070),LINEN)
	for k in 4: c.limb(Vector3(0,.142-.022*k,-.012),Vector3(0,.134-.022*k,-.012),.040+.012*k,.044+.012*k,LAPIS if k%2 else GILT,1.03,14)
	c.limb(Vector3(0,.092,.008),Vector3(0,.080,.008),.063,.064,GILT if lead else LAPIS,1.,14)
	if lead: c.limb(Vector3(0,-.005,.045),Vector3(0,-.055,.055),.014,.009,Color("#17120e"),1.,6)
	_mesh(head,c)
	for i in 2:
		for part in [[thigh,.052,.040],[shin,.042,.028],[upper,.040,.033],[fore,.034,.025]]:
			var node:=Node3D.new()
			trunk.add_child(node)
			var m:=Model.BodySurface.new()
			m.limb(Vector3.UP*.05,Vector3.DOWN*1.03,part[1],part[2],flesh,1.,9)
			if is_same(part[0],upper): m.lentil(Vector3(0,.02,0),Vector3(.046,.25,.046),flesh.lightened(.05))
			if is_same(part[0],fore) or is_same(part[0],upper): m.limb(Vector3(0,-.62,0),Vector3(0,-.82,0),part[2]+.010,part[2]+.008,GILT,1.,9)
			_mesh(node,m)
			part[0].append(node)
		var f:=Node3D.new()
		trunk.add_child(f)
		var b:=Model.BodySurface.new()
		b.limb(Vector3(0,.045,0),Vector3(0,.0,.002),.030,.034,flesh,1.1,8)
		b.lentil(Vector3(0,.014,.035),Vector3(.030,.014,.050),flesh)
		b.lentil(Vector3(0,.004,.030),Vector3(.036,.006,.058),Color("#5c4128"))
		_mesh(f,b)
		foot.append(f)
		var h:=Node3D.new()
		trunk.add_child(h)
		var g:=Model.BodySurface.new()
		g.lentil(Vector3.ZERO,Vector3(.026,.028,.026),flesh)
		_mesh(h,g)
		hand.append(h)
	_make_tool()
	trunk.add_child(shield)
	var d:=Model.BodySurface.new()
	# A cowhide shield, round at the top.
	d.limb(Vector3(0,.10,0),Vector3(0,-.17,0),.105,.100,LINEN,.14,14)
	d.lentil(Vector3(0,.10,0),Vector3(.105,.085,.015),LINEN)
	for p in [Vector3(-.05,.06,.014),Vector3(.04,-.05,.014),Vector3(-.03,-.12,.014),Vector3(.05,.12,.012)]: d.lentil(p,Vector3(.036,.028,.006),Color("#5a3520"))
	_mesh(shield,d)
	shield.visible=not lead

func _make_tool() -> void:
	if kind!="overseer":
		super._make_tool()
		return
	tool=Node3D.new()
	trunk.add_child(tool)
	var s:=Model.BodySurface.new()
	s.limb(Vector3(0,0,-.06),Vector3(0,0,.10),.013,.011,Color("#54301c"),1.,7)
	s.limb(Vector3(0,0,.085),Vector3(0,0,.10),.016,.016,GILT,1.,7)
	_mesh(tool,s)
	var host:Node3D=tool
	for i in 9:
		var link:=Node3D.new()
		host.add_child(link)
		link.position=Vector3(0,0,.10 if i==0 else .075)
		var m:=Model.BodySurface.new()
		m.limb(Vector3(0,0,-.004),Vector3(0,0,.079),.0085-.0007*i,.0080-.0007*i,Color("#2e1a10"),1.,5)
		_mesh(link,m)
		lash.append(link)
		host=link

func _pose(f,own:float,pace:float) -> void:
	super._pose(f,own,pace)
	if lash.is_empty(): return
	shield.visible=false
	# Hangs in a loop, trails behind the arm, cracks out straight.
	var out:=0.
	if f.state=="punch": out=smoothstep(.16,.32,f.t)*(1.-smoothstep(.45,.75,f.t))
	var back:=1. if f.state=="windup" else 0.
	tool.rotation.x=lerpf(lerpf(-.35,-1.6,back),-.05,out)
	for i in lash.size():
		var hang:=(.62 if i<2 else .22) if back<.5 else -.34
		lash[i].rotation=Vector3(lerpf(hang,.04*sin(f.t*30.-i),out),.12*sin(clock*2.4-i*.6)*(1.-out),0)

func limb(_name:String) -> Array:
	if lash.is_empty(): return super.limb(_name)
	return [fore[0].global_position,tool.to_global(Vector3(0,0,.55)),.05*who_h]
