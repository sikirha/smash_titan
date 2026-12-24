extends "res://scripts/jurassic/dino_rig.gd"
# A person of the Ice Age in furs: spear thrower, archer with fire arrows, or the
# drummer. Same joints for the rules as every animal, in body heights.

const FUR := [Color("#7a5a3c"),Color("#5f4a38"),Color("#8a6f50"),Color("#4e4038")]
const SKIN := [Color("#c68a62"),Color("#a8714d"),Color("#d59c72")]
const HIP_Y := .50
const LEG := .255
const ARM := .175

var kind := "hunter"
var trunk := Node3D.new()
var head := Node3D.new()
var thigh := []
var shin := []
var foot := []
var upper := []
var fore := []
var hand := []
var tool:Node3D
var hide_mat := StandardMaterial3D.new()
var burning:Node3D

func setup(name:String) -> void:
	kind=name
	unit=1.
	phase=randf()*TAU
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=1.
	add_child(trunk)
	var n:=absi(get_instance_id())
	var fur:Color=FUR[(n/7)%FUR.size()] if kind!="shaman" else Color("#a03c2c")
	var flesh:Color=SKIN[(n/3)%SKIN.size()]
	var s:=Model.BodySurface.new()
	# A long parka with a shaggy hem.
	s.limb(Vector3(0,.31,0),Vector3(0,.02,0),.105,.085,fur,.80,10)
	s.limb(Vector3(0,.02,0),Vector3(0,-.13,0),.085,.120,fur.darkened(.08),.85,10)
	for i in 14:
		var a:=TAU*i/14.
		s.limb(Vector3(cos(a)*.10,-.10,sin(a)*.085),Vector3(cos(a)*.13,-.20,sin(a)*.11),.026,.002,fur.lightened(.12*(i%2)),1.,4)
		s.limb(Vector3(cos(a)*.085,.30,sin(a)*.07),Vector3(cos(a)*.125,.25,sin(a)*.105),.030,.003,Color("#d8c6a4").darkened(.1*(i%2)),1.,4)
	s.limb(Vector3(0,.06,0),Vector3(0,.035,0),.093,.093,Color("#3a2a1d"),.82,10)
	_mesh(trunk,s)
	trunk.add_child(head)
	head.position=Vector3(0,.335,.005)
	var c:=Model.BodySurface.new()
	c.lentil(Vector3(0,.065,.012),Vector3(.056,.072,.062),flesh)
	c.lentil(Vector3(0,.062,.076),Vector3(.011,.014,.014),flesh.darkened(.1))
	for e:float in [-1.,1.]: c.lentil(Vector3(e*.022,.078,.066),Vector3(.008,.009,.007),Color("#17120e"))
	c.lentil(Vector3(0,.085,-.018),Vector3(.072,.080,.068),fur.darkened(.12))
	for i in 9:
		var a:=-2.0+i*.5
		c.limb(Vector3(sin(a)*.060,.072+cos(a)*.066,.028),Vector3(sin(a)*.085,.072+cos(a)*.092,.045),.018,.002,Color("#e2d2b2"),1.,4)
	if kind=="shaman":
		# Antlers on the hood.
		for e:float in [-1.,1.]:
			c.limb(Vector3(e*.035,.150,-.01),Vector3(e*.095,.235,-.03),.012,.009,Color("#d9c7a0"),1.,5)
			c.limb(Vector3(e*.095,.235,-.03),Vector3(e*.085,.330,-.02),.009,.002,Color("#d9c7a0"),1.,5)
			c.limb(Vector3(e*.075,.205,-.025),Vector3(e*.135,.215,.015),.007,.002,Color("#d9c7a0"),1.,5)
	_mesh(head,c)
	for i in 2:
		for part in [[thigh,.052,.040,fur.darkened(.2)],[shin,.044,.034,Color("#4b3a2a")],[upper,.040,.034,fur],[fore,.036,.028,fur.lightened(.06)]]:
			var node:=Node3D.new()
			trunk.add_child(node)
			var m:=Model.BodySurface.new()
			m.limb(Vector3.UP*.05,Vector3.DOWN*1.03,part[1],part[2],part[3],1.,8)
			_mesh(node,m)
			part[0].append(node)
		var f:=Node3D.new()
		trunk.add_child(f)
		var b:=Model.BodySurface.new()
		b.limb(Vector3(0,.045,0),Vector3(0,.0,.002),.036,.040,Color("#5a4430"),1.1,8)
		b.lentil(Vector3(0,.016,.035),Vector3(.034,.018,.050),Color("#5a4430"))
		_mesh(f,b)
		foot.append(f)
		var h:=Node3D.new()
		trunk.add_child(h)
		var g:=Model.BodySurface.new()
		g.lentil(Vector3.ZERO,Vector3(.026,.028,.026),flesh)
		_mesh(h,g)
		hand.append(h)
	_make_tool()

func _mesh(host:Node3D,s) -> void:
	var piece:=MeshInstance3D.new()
	piece.mesh=s.surface.commit()
	piece.material_override=hide_mat
	piece.extra_cull_margin=.5
	host.add_child(piece)

func _make_tool() -> void:
	tool=Node3D.new()
	trunk.add_child(tool)
	var s:=Model.BodySurface.new()
	match kind:
		"hunter":
			s.limb(Vector3(0,0,-.62),Vector3(0,0,.58),.011,.010,Color("#8a6a44"),1.,6)
			s.limb(Vector3(0,0,.56),Vector3(0,0,.72),.026,.001,Color("#4b5157"),.4,6)
		"archer":
			for e:float in [-1.,1.]:
				s.limb(Vector3(0,0,.03),Vector3(0,e*.17,.005),.012,.010,Color("#7a5a38"),1.,6)
				s.limb(Vector3(0,e*.17,.005),Vector3(0,e*.31,-.075),.010,.005,Color("#7a5a38"),1.,6)
			s.limb(Vector3(0,.31,-.075),Vector3(0,-.31,-.075),.002,.002,Color("#e7dcc0"),1.,4)
		"shaman":
			s.limb(Vector3(0,.0,.0),Vector3(0,.0,.075),.155,.155,Color("#8c3b2a"),1.,14)
			s.limb(Vector3(0,.0,.07),Vector3(0,.0,.082),.145,.145,Color("#ecdcb8"),1.,14)
			for i in 3: s.limb(Vector3(cos(i*2.1)*.09,sin(i*2.1)*.09,.081),Vector3(cos(i*2.1)*.02,sin(i*2.1)*.02,.084),.012,.010,Color("#a03c2c"),1.,5)
	_mesh(tool,s)
	if kind=="archer":
		burning=Node3D.new()
		trunk.add_child(burning)
		var ball:=MeshInstance3D.new()
		var m:=SphereMesh.new()
		m.radius=.035
		m.height=.07
		m.radial_segments=8
		m.rings=4
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color("#ffb03a")
		m.material=mat
		ball.mesh=m
		burning.add_child(ball)
		burning.hide()

func skin() -> StandardMaterial3D:
	return hide_mat

func point(name:String) -> Vector3:
	var i:=1 if name.ends_with("_l") else 0
	match name:
		"head","jaw": return head.to_global(Vector3(0,.07,.02))
		"neck": return head.global_position
		"chest": return trunk.to_global(Vector3(0,.22,0))
		"hips","tail","tail_grip": return trunk.global_position
	match name.get_slice("_",0):
		"foot": return foot[i].global_position
		"knee": return shin[i].global_position
		"hip": return thigh[i].global_position
		"hand": return hand[i].global_position
		"elbow": return fore[i].global_position
	return trunk.global_position

func shapes() -> Array:
	var out:=[["belly",trunk.to_global(Vector3(0,-.10,0)),trunk.to_global(Vector3(0,.10,0)),.10*who_h],["chest",trunk.to_global(Vector3(0,.10,0)),trunk.to_global(Vector3(0,.28,0)),.10*who_h],
		["head",head.global_position,head.to_global(Vector3(0,.09,0)),.07*who_h]]
	for i in 2:
		var side:="leg_l" if i==1 else "leg_r"
		out.append([side,thigh[i].global_position,shin[i].global_position,.05*who_h])
		out.append([side,shin[i].global_position,foot[i].global_position,.04*who_h])
	return out

func limb(_name:String) -> Array:
	return [fore[0].global_position,tool.to_global(Vector3(0,0,.7)),.05*who_h]

func routes() -> Array:
	return [-1.,1.]

func stops(leg:float) -> Array:
	var i:=1 if leg<0. else 0
	return [[0.,foot[i].global_position,.04],[.22,shin[i].global_position,.045],[.42,thigh[i].global_position,.06],[.55,trunk.global_position,.10],[.80,trunk.to_global(Vector3(0,.27,0)),.10],[.90,head.global_position,.06],[1.,head.to_global(Vector3(0,.10,0)),.07]]

func climb_point(leg:float,s:float,phi:float) -> Dictionary:
	var here:=_route(leg,s)
	var b:Basis=trunk.global_transform.basis.orthonormalized()
	var normal:=(-b.z)*cos(phi)-b.x*sin(phi)
	return {"pos":here[0]+normal*here[1]*who_h,"normal":normal,"up":b.y}

func _place(f) -> void:
	if f.state=="held" and f.holder!=null and f.holder.spin<=0.:
		var b:=Basis(Vector3.UP,atan2(f.facing.x,f.facing.y))*Basis(Vector3.RIGHT,.25*sin(clock*13.))*Basis(Vector3.BACK,.2*sin(clock*9.))
		global_transform=Transform3D(b.scaled(Vector3.ONE*f.h),f.position)
		return
	super._place(f)

func _pose(f,_own:float,pace:float) -> void:
	var beside:=Vector2(f.facing.y,-f.facing.x)
	var over:=Vector2(f.fall_dir.dot(beside),f.fall_dir.dot(f.facing)) if down>.01 else Vector2.ZERO
	var tip:=Vector2(lean.dot(beside),lean.dot(f.facing))*(1.-down)
	var run:=smoothstep(.3,1.6,pace)
	var bob:=.018*absf(cos(phase))*walk
	trunk.position=Vector3(over.x*.30*down,lerpf(HIP_Y-.03*walk+bob-.02*struggle,.09,down),over.y*.30*down)
	trunk.rotation=Vector3(tip.y*.8+.22*run*walk+over.y*1.5*down,.10*sin(phase)*walk,-tip.x*.8-over.x*1.5*down)
	head.rotation=Vector3(-.15*run,.0,.0)
	var aim:=0.
	var let:=0.
	if f.state=="windup": aim=smoothstep(0.,.3,f.t)
	elif f.state=="cast": 
		let=1.-smoothstep(.25,.5,f.t)
	if aim>0.: trunk.rotation.y+=(-.55 if kind=="hunter" else -.35)*aim
	if let>0.: trunk.rotation.y+=.45*let
	var drum:=1. if f.state=="drum" else 0.
	var beat_:=absf(sin(f.t*TAU*1.25)) if drum>0. else 0.
	for i in 2:
		var x:=-1. if i==0 else 1.
		var stride:=fposmod(phase/TAU+i*.5,1.)
		var swing:=clampf((stride-.58)/.42,0.,1.)
		var travel:=walk*.24*lerpf(1.,1.5,run)
		var along:=lerpf(1.,-1.,stride/.58) if stride<.58 else lerpf(-1.,1.,smoothstep(0.,1.,swing))
		var ground:=Vector3(x*.055,.0+.10*sin(swing*PI)*walk*(1.+run),along*travel)
		if f.state in ["held","thrown"]: ground+=Vector3(0,.10+.06*sin(clock*14.+i*2.),.12*sin(clock*14.+i*PI))
		if aim>0. or let>0.: ground.z+=(.13 if i==1 else -.11)*maxf(aim,let)
		var to:=trunk.to_local(global_transform*ground).lerp(Vector3(x*.08,-.47,.05*x),down)
		_two(thigh[i],shin[i],Vector3(x*.050,-.02,0),to+Vector3(0,.045,0),LEG,Vector3.BACK)
		foot[i].position=to
		foot[i].quaternion=trunk.quaternion.inverse().slerp(Quaternion.IDENTITY,down)
		# Arms.
		var root:=Vector3(x*.100,.265,0)
		var goal:=root+Vector3(x*.05,-.29,.06-.14*x*sin(phase)*walk*(1.+run))
		if kind=="hunter" and i==0:
			goal=root+Vector3(-.05,-.14,.12)
			goal=goal.lerp(root+Vector3(-.08,.13,-.20),aim).lerp(root+Vector3(-.02,.06,.30),let)
		if kind=="archer":
			if i==1: goal=root+Vector3(.03,-.12,.16)
			goal=goal.lerp(Vector3(.02,.27,.34) if i==1 else Vector3(-.03,.27,.34-.30*aim),maxf(aim,let))
		if kind=="shaman":
			goal=root+(Vector3(.0,-.12,.24) if i==1 else Vector3(.04,-.04+.10*beat_,.22))
		if f.state in ["held","thrown","teeter"]: goal=root+Vector3(x*.20,.18+.08*sin(clock*15.+i*2.),.05)
		if down>.5: goal=root+Vector3(x*.22,-.05,.03)
		_two(upper[i],fore[i],root,goal,ARM,Vector3(x*.4,-.3,-.8))
		hand[i].position=goal if goal.distance_to(root)<ARM*2. else root+(goal-root).normalized()*ARM*2.
	match kind:
		"hunter":
			tool.position=hand[0].position
			tool.rotation=Vector3(lerpf(-1.15,-.12,maxf(aim,let)),0,0)
			tool.visible=let<=0. or f.t<.04
		"archer":
			tool.position=hand[1].position
			tool.rotation=Vector3(0,0,.25*(1.-aim))
			burning.visible=aim>.2
			burning.position=hand[1].position+Vector3(0,0,.10)
		"shaman":
			tool.position=Vector3(.02,.13,.19)
			tool.rotation=Vector3(-.35,0,0)

func _two(a_node:Node3D,b_node:Node3D,a:Vector3,goal:Vector3,part:float,fold:Vector3) -> void:
	var reach:=goal-a
	var length:=clampf(reach.length(),.03,part*1.998)
	var axis:=reach.normalized() if reach.length()>.001 else Vector3.DOWN
	var bend:=(fold-axis*axis.dot(fold)).normalized()
	var mid:=a+axis*length*.5+bend*sqrt(maxf(0.,part*part-length*length*.25))
	_link(a_node,a,mid)
	_link(b_node,mid,a+axis*length)

func _link(node:Node3D,a:Vector3,b:Vector3) -> void:
	var segment:=a-b
	var y:=segment.normalized()
	var x:=(Vector3.RIGHT-y*y.x).normalized()
	node.transform=Transform3D(Basis(x,segment,x.cross(y)),a)
