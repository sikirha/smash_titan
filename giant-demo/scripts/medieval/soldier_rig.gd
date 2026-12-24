extends "res://scripts/iceage/hunter_rig.gd"
# A man-at-arms: kettle hat, mail, red tabard, spear or sword and a painted shield.

const STEEL := Color("#9aa0a6")
const MAIL := Color("#6c7076")
var shield := Node3D.new()

func setup(name:String) -> void:
	kind=name
	unit=1.
	phase=randf()*TAU
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=.75
	add_child(trunk)
	var lead:=kind=="captain"
	var cloth:=Color("#a32a22") if not lead else Color("#27407a")
	var flesh:Color=SKIN[(absi(get_instance_id())/3)%SKIN.size()]
	var s:=Model.BodySurface.new()
	s.limb(Vector3(0,.31,0),Vector3(0,.02,0),.108,.088,cloth,.80,12)
	s.limb(Vector3(0,.02,0),Vector3(0,-.19,0),.088,.125,cloth.darkened(.06),.80,12)
	s.limb(Vector3(0,-.17,0),Vector3(0,-.23,0),.118,.128,MAIL,.80,12)
	s.limb(Vector3(0,.05,0),Vector3(0,.02,0),.096,.096,Color("#3a2a1d"),.82,12)
	s.lentil(Vector3(0,.035,.082),Vector3(.022,.020,.010),Color("#d8b24a"))
	for i in 3: s.limb(Vector3(-.035+.035*i,.235,.092),Vector3(-.035+.035*i,.13,.088),.010,.010,Color("#e8c65a") if lead else Color("#efe6d2"),.5,5)
	s.limb(Vector3(0,.335,0),Vector3(0,.29,0),.052,.092,MAIL,.9,12)
	_mesh(trunk,s)
	trunk.add_child(head)
	head.position=Vector3(0,.335,.005)
	var c:=Model.BodySurface.new()
	c.lentil(Vector3(0,.058,.012),Vector3(.054,.070,.060),flesh)
	c.lentil(Vector3(0,.056,.074),Vector3(.011,.014,.014),flesh.darkened(.1))
	for e:float in [-1.,1.]: c.lentil(Vector3(e*.022,.070,.064),Vector3(.008,.009,.007),Color("#17120e"))
	c.lentil(Vector3(0,.045,-.012),Vector3(.068,.075,.062),MAIL)
	c.lentil(Vector3(0,.108,.0),Vector3(.074,.066,.076),STEEL)
	c.limb(Vector3(0,.098,0),Vector3(0,.088,0),.074,.118,STEEL.darkened(.08),1.,14)
	if lead:
		for i in 5: c.limb(Vector3(0,.165,-.01-.012*i),Vector3(0,.255-.02*i,-.05-.035*i),.018,.004,Color("#d9b23c"),1.,5)
	_mesh(head,c)
	for i in 2:
		for part in [[thigh,.054,.042,MAIL],[shin,.044,.034,STEEL.darkened(.12)],[upper,.043,.035,MAIL],[fore,.036,.030,Color("#54412e")]]:
			var node:=Node3D.new()
			trunk.add_child(node)
			var m:=Model.BodySurface.new()
			m.limb(Vector3.UP*.05,Vector3.DOWN*1.03,part[1],part[2],part[3],1.,9)
			if is_same(part[0],upper): m.lentil(Vector3(0,.02,0),Vector3(.056,.30,.056),STEEL)
			_mesh(node,m)
			part[0].append(node)
		var f:=Node3D.new()
		trunk.add_child(f)
		var b:=Model.BodySurface.new()
		b.limb(Vector3(0,.045,0),Vector3(0,.0,.002),.036,.040,Color("#3b2d22"),1.1,8)
		b.lentil(Vector3(0,.016,.035),Vector3(.034,.018,.050),Color("#3b2d22"))
		_mesh(f,b)
		foot.append(f)
		var h:=Node3D.new()
		trunk.add_child(h)
		var g:=Model.BodySurface.new()
		g.lentil(Vector3.ZERO,Vector3(.028,.030,.028),Color("#54412e"))
		_mesh(h,g)
		hand.append(h)
	_make_tool()
	trunk.add_child(shield)
	var d:=Model.BodySurface.new()
	d.limb(Vector3(0,0,0),Vector3(0,0,.020),.150,.142,STEEL.darkened(.2),1.,16)
	d.limb(Vector3(0,0,.016),Vector3(0,0,.026),.134,.130,cloth,1.,16)
	d.limb(Vector3(-.12,0,.028),Vector3(.12,0,.028),.016,.016,Color("#efe6d2"),1.,4)
	d.limb(Vector3(0,-.12,.028),Vector3(0,.12,.028),.016,.016,Color("#efe6d2"),1.,4)
	d.lentil(Vector3(0,0,.030),Vector3(.034,.034,.026),STEEL)
	_mesh(shield,d)

func _make_tool() -> void:
	tool=Node3D.new()
	trunk.add_child(tool)
	var s:=Model.BodySurface.new()
	if kind=="captain":
		s.limb(Vector3(0,0,-.07),Vector3(0,0,.03),.014,.014,Color("#54412e"),1.,6)
		s.limb(Vector3(-.075,0,.04),Vector3(.075,0,.04),.012,.012,Color("#d8b24a"),1.,6)
		s.limb(Vector3(0,0,.04),Vector3(0,0,.52),.026,.018,Color("#c9ced3"),.28,6)
		s.limb(Vector3(0,0,.52),Vector3(0,0,.58),.018,.001,Color("#c9ced3"),.28,6)
	else:
		s.limb(Vector3(0,0,-.55),Vector3(0,0,.62),.012,.011,Color("#8a6a44"),1.,6)
		s.limb(Vector3(0,0,.60),Vector3(0,0,.80),.032,.001,Color("#c9ced3"),.35,6)
	_mesh(tool,s)

func limb(_name:String) -> Array:
	return [fore[0].global_position,tool.to_global(Vector3(0,0,.55)),.05*who_h]

func _pose(f,own:float,pace:float) -> void:
	super._pose(f,own,pace)
	var aim:=0.
	var out:=0.
	if f.state=="windup": aim=smoothstep(0.,.3,f.t)
	if f.state=="punch":
		aim=1.-smoothstep(.55,.80,f.t)
		out=smoothstep(.18,.30,f.t)*(1.-smoothstep(.42,.70,f.t))
	var loose:bool=f.state in ["held","thrown","teeter"] or down>.5
	if not loose:
		# Right hand low with the weapon levelled, left arm behind the shield.
		var root:=Vector3(-.100,.265,0)
		var goal:=root+Vector3(-.03,-.17,.10)
		goal=goal.lerp(root+Vector3(-.02,-.08,-.12),aim).lerp(root+Vector3(.03,-.02,.31),out)
		if f.state=="windup" and f.planned=="spear": goal=root+Vector3(-.08,.13,-.20)
		_two(upper[0],fore[0],root,goal,ARM,Vector3(-.4,-.3,-.8))
		hand[0].position=goal
		root=Vector3(.100,.265,0)
		goal=root+Vector3(-.03,-.10+.06*aim,.22)
		_two(upper[1],fore[1],root,goal,ARM,Vector3(.4,-.3,-.8))
		hand[1].position=goal
	tool.position=hand[0].position
	var ready_:=clampf(maxf(aim,1. if f.hunting else 0.),0.,1.)
	tool.rotation=Vector3(lerpf(-1.25,-.10,ready_),0,0)
	tool.visible=not (f.state=="cast" and f.t>.04)
	shield.position=hand[1].position+Vector3(.02,0,.035)
	shield.rotation=Vector3(0,.25,0)
