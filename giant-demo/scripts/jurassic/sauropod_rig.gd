extends "res://scripts/jurassic/dino_rig.gd"
# Brachiosaurus: four pillars, a sloping back and a neck like a crane. Modelled in
# body heights (1 = crown of the head), so 12 m is simply h = 12.

const HIDE := Color("#6c7f86")
const PALE := Color("#c9c4a4")
const DARK := Color("#46565e")
const HIP := Vector3(.085,.40,-.20)
const SHOULDER := Vector3(.095,.46,.20)
const LEGS := [["foot_r",-1.,HIP,.0],["foot_l",1.,HIP,.5],["fore_r",-1.,SHOULDER,.25],["fore_l",1.,SHOULDER,.75]]
const NECK_LEN := .135

var trunk := Node3D.new()
var neck := []                  # 5 links
var skull := Node3D.new()
var jawbone := Node3D.new()
var tail := []
var legs := []                  # {thigh, shin, foot}
var hide_mat := StandardMaterial3D.new()
var gaze := Vector2.ZERO

func setup(_kind:String) -> void:
	unit=1.
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=.95
	add_child(trunk)
	var s:=Model.BodySurface.new()
	# along, height, half width, half height
	s.loft([Vector4(-.36,.015,.045,.05),Vector4(-.28,.02,.095,.10),Vector4(-.16,.01,.135,.135),Vector4(-.02,.0,.150,.150),Vector4(.12,.02,.145,.150),Vector4(.24,.055,.115,.130),Vector4(.33,.10,.075,.085)],HIDE,PALE,14,true)
	for i in 9:
		var z:=-.30+i*.07
		s.limb(Vector3(0,.13+.05*(i/9.),z),Vector3(0,.165+.05*(i/9.),z-.012),.012,.002,DARK,1.4,5)
	_mesh(trunk,s)
	var host:Node3D=trunk
	var at:=Vector3(0,.115,.30)
	for i in 5:
		var link:=Node3D.new()
		host.add_child(link)
		link.position=at
		neck.append(link)
		var r0:=lerpf(.066,.034,i/5.)
		var r1:=lerpf(.066,.034,(i+1)/5.)
		var n:=Model.BodySurface.new()
		n.loft([Vector4(-.02,0,r0*.9,r0*.95),Vector4(.03,0,r0,r0*1.05),Vector4(NECK_LEN*.6,0,lerpf(r0,r1,.6),lerpf(r0,r1,.6)*1.05),Vector4(NECK_LEN+.012,0,r1,r1)],HIDE,PALE,10,true)
		_mesh(link,n)
		host=link
		at=Vector3(0,0,NECK_LEN)
	host.add_child(skull)
	skull.position=at
	var head:=Model.BodySurface.new()
	head.loft([Vector4(-.030,.004,.024,.026),Vector4(.0,.010,.036,.040),Vector4(.035,.014,.036,.038),Vector4(.065,.004,.030,.024),Vector4(.098,-.002,.029,.018),Vector4(.112,-.004,.018,.010)],HIDE.lightened(.08),PALE,10)
	head.lentil(Vector3(0,.050,.020),Vector3(.016,.018,.030),HIDE.darkened(.1))
	for e:float in [-1.,1.]:
		head.lentil(Vector3(e*.034,.024,.026),Vector3(.008,.012,.013),DARK.darkened(.3))
		head.lentil(Vector3(e*.040,.025,.028),Vector3(.004,.007,.007),Color("#e8b84c"))
		head.lentil(Vector3(e*.0425,.025,.030),Vector3(.0025,.006,.003),Color("#1d1a16"))
	_mesh(skull,head)
	skull.add_child(jawbone)
	jawbone.position=Vector3(0,-.016,.004)
	var j:=Model.BodySurface.new()
	j.loft([Vector4(-.01,0,.024,.012),Vector4(.05,-.004,.026,.012),Vector4(.098,-.002,.022,.008)],PALE,PALE,8)
	_mesh(jawbone,j)
	host=trunk
	at=Vector3(0,.01,-.33)
	for i in 6:
		var link:=Node3D.new()
		host.add_child(link)
		link.position=at
		tail.append(link)
		var r0:=.052*pow(.70,i)
		var r1:=.052*pow(.70,i+1)
		var n:=Model.BodySurface.new()
		n.loft([Vector4(-.135,0,r1,r1),Vector4(-.07,0,(r0+r1)*.5,(r0+r1)*.5),Vector4(.015,0,r0,r0*1.05)],HIDE,PALE,9,true)
		_mesh(link,n)
		host=link
		at=Vector3(0,0,-.125)
	for l in LEGS:
		var fore:bool=l[0].begins_with("fore")
		var set_:={}
		for part in [["thigh",.062 if fore else .072,.044],["shin",.044,.036]]:
			var node:=Node3D.new()
			trunk.add_child(node)
			var m:=Model.BodySurface.new()
			m.limb(Vector3.UP*.05,Vector3.DOWN*.4,part[1]*.95,part[1],HIDE,1.1,10)
			m.limb(Vector3.DOWN*.4,Vector3.DOWN*1.02,part[1],part[2],HIDE.darkened(.06),1.1,10)
			_mesh(node,m)
			set_[part[0]]=node
		var foot:=Node3D.new()
		trunk.add_child(foot)
		var m:=Model.BodySurface.new()
		m.limb(Vector3(0,.045,0),Vector3(0,.0,.004),.037,.050,DARK,1.1,10)
		for t in 3: m.lentil(Vector3((t-1)*.024,.008,.046),Vector3(.011,.010,.013),Color("#d8cfae"))
		_mesh(foot,m)
		set_.foot=foot
		legs.append(set_)

func _mesh(host:Node3D,s) -> void:
	var piece:=MeshInstance3D.new()
	piece.mesh=s.surface.commit()
	piece.material_override=hide_mat
	piece.extra_cull_margin=.5
	host.add_child(piece)

func skin() -> StandardMaterial3D:
	return hide_mat

# --- joints ------------------------------------------------------------------------------

func _leg_index(name:String) -> int:
	for i in LEGS.size():
		if LEGS[i][0]==name: return i
	return 0

func point(name:String) -> Vector3:
	match name:
		"head": return skull.to_global(Vector3(0,.035,.03))
		"jaw": return skull.to_global(Vector3(0,0,.1))
		"neck": return neck[3].global_position
		"chest": return trunk.to_global(Vector3(0,.05,.2))
		"hips": return trunk.to_global(Vector3(0,.01,-.18))
		"tail": return tail[-1].global_position
		"tail_grip": return tail[4].global_position
		"foot_l","foot_r","fore_l","fore_r": return legs[_leg_index(name)].foot.global_position
		"knee_l": return legs[1].shin.global_position
		"knee_r": return legs[0].shin.global_position
		"hand_l": return legs[3].shin.global_position
		"hand_r": return legs[2].shin.global_position
		"elbow_l": return legs[3].thigh.global_position
		"elbow_r": return legs[2].thigh.global_position
	return trunk.global_position

# leg: +-1 the hind legs, +-2 the front ones. Both ways join on the ridge of the back.
func routes() -> Array:
	return [-1.,1.,-2.,2.,TAIL_WAY]

func shapes() -> Array:
	var out:=[["belly",trunk.to_global(Vector3(0,0,-.18)),trunk.to_global(Vector3(0,.02,.16)),.135*who_h],["head",skull.global_position,point("jaw"),.034*who_h]]
	for i in 4: out.append(["chest",neck[i].global_position,neck[i+1].global_position,lerpf(.062,.040,i/3.)*who_h])
	for i in 5: out.append(["tail",tail[i].global_position,tail[i+1].global_position,.045*pow(.72,i)*who_h])
	for i in 4:
		var side:="leg_l" if LEGS[i][1]>0. else "leg_r"
		out.append([side,legs[i].thigh.global_position,legs[i].shin.global_position,.055*who_h])
		out.append([side,legs[i].shin.global_position,legs[i].foot.global_position,.043*who_h])
	return out

func limb(name:String) -> Array:
	if name=="neck": return [neck[1].global_position,point("jaw"),.045*who_h]
	if name=="tail": return [tail[1].global_position,tail[-1].to_global(Vector3(0,0,-.13)),.03*who_h]
	return [neck[3].global_position,point("jaw"),.04*who_h]

func stops(leg:float) -> Array:
	if leg==TAIL_WAY:
		return [[0.,tail[5].global_position,.012],[.14,tail[3].global_position,.022],[.28,tail[1].global_position,.040],[.42,tail[0].global_position,.055],
			[.47,trunk.to_global(Vector3(0,.0,-.16)),.135]]+_ridge(0.)
	var front:=absf(leg)>1.5
	var i:=(2 if front else 0)+(1 if leg<0. else 0)
	var l:Dictionary=legs[i]
	var x:float=LEGS[i][1]
	var top:=Vector3(x*.07,.02,.17) if front else Vector3(x*.07,.0,-.18)
	var ridge:=Vector3(0,.04,.16) if front else Vector3(0,.0,-.16)
	return [[0.,l.foot.global_position,.042],[.20,l.shin.global_position,.044],[.38,l.thigh.global_position.lerp(trunk.to_global(top),.5),.070],
		[.47,trunk.to_global(ridge),.135]]+_ridge(0.)

func _ridge(_g:float) -> Array:
	return [[.62,trunk.to_global(Vector3(0,.05,.22)),.120],
		[.70,neck[0].global_position,.068],[.78,neck[1].global_position,.060],[.86,neck[3].global_position,.046],
		[.94,neck[4].to_global(Vector3(0,0,NECK_LEN*.8)),.036],[1.,skull.to_global(Vector3(0,.010,.03)),.038]]

func climb_point(leg:float,s:float,phi:float) -> Dictionary:
	var here:=_route(leg,s)
	var up:Vector3=(_route(leg,minf(1.,s+.04))[0]-_route(leg,maxf(0.,s-.04))[0]).normalized()
	var b:Basis=trunk.global_transform.basis.orthonormalized()
	var ridge:=(-b.z).lerp(b.y,smoothstep(.36,.47,s)).normalized() if leg!=TAIL_WAY else b.y
	var normal:=ridge*cos(phi)-b.x*sin(phi)
	normal=(normal-up*normal.dot(up)).normalized()
	return {"pos":here[0]+normal*here[1]*who_h,"normal":normal,"up":up}

# --- pose ------------------------------------------------------------------------------------

func _pose(f,own:float,pace:float) -> void:
	var beside:=Vector2(f.facing.y,-f.facing.x)
	var tip_side:=lean.dot(beside)*(1.-down)
	var tip_ahead:=lean.dot(f.facing)*(1.-down)
	var rear:=0.
	var whip:=0.
	var wind:=0.
	var bow:=0.
	match f.state:
		"slam": rear=smoothstep(0.,.30,f.t)*(1.-smoothstep(.36,.44,f.t))
		"punch":
			var d:Dictionary=f.data()
			wind=smoothstep(0.,d.hit*.8,f.t)*(1.-smoothstep(d.hit*.8,d.hit,f.t))
			whip=smoothstep(d.hit*.8,d.until,f.t)*(1.-smoothstep(d.until,d.end,f.t))
		"stomp": bow=smoothstep(0.,.3,f.t)*(1.-smoothstep(.5,.8,f.t))
	var shake_:=sin(clock*17.)*shiver
	var breath:=sin(clock*1.1)*.004
	trunk.position=Vector3(tip_side*.05-side*down*.10,lerpf(.45+breath+.006*cos(phase*2.)*walk+rear*.10-struggle*.012,.145,down),-rear*.05)
	trunk.rotation=Vector3(tip_ahead*.5-rear*.55,shake_*.10+(wind*.12-whip*.25)*-f.tail_side,-tip_side*.55+side*down*1.36+.02*sin(phase)*walk+shake_*.12)
	# The head follows whatever it is after.
	var goal:=Vector2.ZERO
	if f.hunting and f.intent.aim!=Vector3.ZERO and down<.1:
		var to:Vector3=global_transform.affine_inverse()*f.intent.aim
		goal=Vector2(clampf(atan2(to.x,to.z),-1.1,1.1),clampf(1.-to.y,0.,1.))
	gaze=gaze.lerp(goal,1.-exp(-2.2*maxf(own,.0001)))
	var graze:=.5+.5*sin(clock*.23+1.)
	for i in 5:
		var up:float=[-.50,-.10,.02,.06,.10][i]
		var low:float=gaze.y*[.42,.16,.10,.08,.06][i] if f.hunting else -.05*graze
		neck[i].rotation=Vector3(lerpf(up+low+bow*.10-rear*.05-tip_ahead*.25,[-.20,-.05,.0,.05,.05][i],down)+.015*sin(clock*.9-i*.6),
			gaze.x*.20+tip_side*.30+shake_*.22+.02*sin(clock*.7-i*.5)-yaw_rate*.03+sin(clock*7.-i)*.08*struggle,side*down*.06)
	_lay_neck(f)
	skull.rotation=Vector3(lerpf(.72-gaze.y*.25+rear*.2,.1,down),gaze.x*.15-shake_*.3,0)
	if "laid" in f: skull.rotation.x=lerpf(skull.rotation.x,-.35,f.laid*(1.-down))
	jawbone.rotation.x=.05+.03*maxf(0.,sin(clock*2.3))+(.35 if f.state in ["windup","slam","teeter","shake"] else 0.)+.3*down*float(f.state=="ko")
	for i in 6:
		var k:float=1./(1.+.3*i)
		tail[i].rotation=Vector3((-.13 if i<3 else .05)*(1.-down)-rear*.05,.05*sin(clock*.9-i*.7)+.05*sin(phase-i*.5)*walk+(wind*.28-whip*.62)*(.7+.12*i)*-f.tail_side-tail_flinch*.12+tip_side*.25*k+shake_*.28+sin(clock*6.-i)*.08*struggle,0)
	for i in 4: _pillar(i,f,pace,rear)

# The neck brought down to the ground in front, and swung across it.
func _lay_neck(f) -> void:
	if not "laid" in f or f.laid<=.001: return
	var k:float=smoothstep(0.,1.,f.laid)*(1.-down)
	for i in 5:
		var flat:=Vector3([.50,.30,.12,-.12,-.20][i],f.swept*[.38,.26,.18,.12,.08][i],0)
		neck[i].rotation=neck[i].rotation.lerp(flat,k)
	trunk.rotation.x+=.10*k

func _pillar(i:int,f,pace:float,rear:float) -> void:
	var name:String=LEGS[i][0]
	var x:float=LEGS[i][1]
	var hip:Vector3=LEGS[i][2]
	var fore:=i>1
	var stride:=fposmod(phase/TAU+LEGS[i][3],1.)
	var swing:=clampf((stride-.68)/.32,0.,1.)
	var travel:=walk*STRIDE*.30
	var along:=lerpf(1.,-1.,stride/.68) if stride<.68 else lerpf(-1.,1.,smoothstep(0.,1.,swing))
	var local:=Vector3(hip.x*x,.0+.07*sin(swing*PI)*walk,hip.z+.02+along*travel)
	var tip:=Vector2(lean.dot(Vector2(f.facing.y,-f.facing.x)),lean.dot(f.facing))
	if struggle>.05: local+=Vector3(tip.x,0,tip.y)*.16*struggle+Vector3.UP*.05*struggle*maxf(0.,sin(clock*5.+i*1.7))
	if fore and rear>0.: local+=Vector3(0,.30*rear,.05*rear)
	var goal:Vector3=global_transform*local
	if f.state=="stomp" and f.pinning==null and i==(2 if f.stomp_at.distance_to(point("fore_r"))<f.stomp_at.distance_to(point("fore_l")) else 3):
		# The telegraphed foot rises over its mark and comes down on it.
		var up:=smoothstep(0.,.26,f.t)*(1.-smoothstep(.36,.46,f.t))
		var k:=smoothstep(.0,.30,f.t)*(1.-smoothstep(.62,.86,f.t))
		goal=goal.lerp(f.stomp_at,k)+Vector3.UP*.20*up*f.h
	var stand:bool=walk>.12 and swing<=0. and f.on_feet() and struggle<.3 and not (f.state in ["stomp","slam"])
	if stand:
		if not foot_down.get(i,false) or foot_at[i].distance_to(goal)>.35*f.h: foot_at[i]=goal
		goal=Vector3(foot_at[i].x,goal.y,foot_at[i].z)
	elif walk>.12 and swing>0. and foot_at.has(i) and foot_at[i].distance_to(goal)<.35*f.h:
		var k:=smoothstep(0.,1.,swing)
		goal=Vector3(lerpf(foot_at[i].x,goal.x,k),goal.y,lerpf(foot_at[i].z,goal.z,k))
	foot_down[i]=stand
	var a:=Vector3(hip.x*x,hip.y-.45,hip.z)
	var foot:=trunk.to_local(goal)
	foot=foot.lerp(Vector3(x*.07+side*.02,-.34+.04*sin(clock*6.+i)*float(f.state!="ko"),hip.z+.05*x),down)
	var ankle:=foot+Vector3.UP*.045*(1.-down)
	var reach:=ankle-a
	var up_len:=.215
	var low_len:=.215 if fore else .200
	var length:=clampf(reach.length(),.02,(up_len+low_len)*.999)
	var axis:=reach.normalized()
	var k2:=clampf((up_len*up_len-low_len*low_len+length*length)/(2.*length),0.,up_len)
	var bend:=((Vector3.FORWARD if fore else Vector3.BACK)-axis*axis.dot(Vector3.FORWARD if fore else Vector3.BACK)).normalized()
	var knee:=a+axis*k2+bend*sqrt(maxf(0.,up_len*up_len-k2*k2))
	v_link(legs[i].thigh,a,knee)
	v_link(legs[i].shin,knee,a+axis*maxf(length,reach.length()*.0+length))
	legs[i].foot.position=a+axis*length-Vector3.UP*.045*(1.-down)
	legs[i].foot.quaternion=trunk.quaternion.inverse().slerp(Quaternion.IDENTITY,down)

func v_link(node:Node3D,a:Vector3,b:Vector3) -> void:
	var segment:=a-b
	var y:=segment.normalized()
	var x:=(Vector3.RIGHT-y*y.x).normalized()
	node.transform=Transform3D(Basis(x,segment,x.cross(y)),a)
