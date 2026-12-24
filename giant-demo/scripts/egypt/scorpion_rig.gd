extends "res://scripts/iceage/mammal_rig.gd"
# A scorpion the size of a house. Eight legs that step on their own, two pincers and
# a tail arched over the back, whose sting comes down where Beast.sting_at says.
# Height 1 is the top of the arch.

const SHELL := Color("#33241d")
const PLATE := Color("#4a3224")
const AMBER := Color("#c8742c")
const LINKS := 7

var claws := []                 # {upper, fore, hand, finger}
var steps := []                 # {thigh, shin, at, from, k, root, rest}
var stab := 0.
var turn_over := 0.

func setup(name:String) -> void:
	kind=name
	unit=1.
	phase=randf()*TAU
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=.42
	spec={"tail":[Vector3(0,.26,-.36),LINKS,.16,.055,.040,0.],"head":[.2,.12,0.]}
	add_child(trunk)
	var s:=Model.BodySurface.new()
	# Shield in front, seven overlapping plates behind.
	s.loft([Vector4(.40,.215,.10,.035),Vector4(.36,.220,.165,.065),Vector4(.22,.235,.185,.085),Vector4(.06,.240,.190,.095)],PLATE,SHELL,16)
	for i in 7:
		var z:=.09-.068*i
		var w:float=[.195,.205,.205,.195,.175,.145,.105][i]
		s.loft([Vector4(z-.085,.238,w*.90,.075),Vector4(z-.070,.243,w,.090),Vector4(z,.240,w*.96,.086)],PLATE if i%2 else SHELL.lightened(.05),AMBER.darkened(.35),16)
		s.limb(Vector3(-w*.6,.243+.076,z-.076),Vector3(w*.6,.243+.076,z-.076),.006,.006,AMBER,1.,5)
	for e:float in [-1.,1.]:
		s.lentil(Vector3(e*.030,.292,.27),Vector3(.018,.018,.020),Color("#ffb52e"))
		for k in 3: s.lentil(Vector3(e*(.100+.012*k),.262-.004*k,.365-.018*k),Vector3(.010,.010,.010),Color("#ffb52e"))
		s.limb(Vector3(e*.035,.195,.38),Vector3(e*.030,.175,.455),.032,.018,AMBER,1.,8)
	_mesh(trunk,s)
	for e:float in [-1.,1.]:
		var c:={}
		for part in [["upper",.046,.040],["fore",.044,.052]]:
			var n:=_joint(trunk,Vector3.ZERO)
			var m:=Model.BodySurface.new()
			m.limb(Vector3.UP*.06,Vector3.DOWN*1.02,part[1],part[2],PLATE,1.,10)
			m.lentil(Vector3.DOWN,Vector3(.054,.22,.054),AMBER.darkened(.2))
			_mesh(n,m)
			c[part[0]]=n
		var hand_:=_joint(trunk,Vector3.ZERO)
		var m:=Model.BodySurface.new()
		m.loft([Vector4(-.02,0,.040,.040),Vector4(.05,0,.085,.075),Vector4(.13,0,.090,.078),Vector4(.20,.0,.060,.055)],PLATE,SHELL,12)
		m.limb(Vector3(e*.045,0,.17),Vector3(e*.070,0,.30),.036,.026,AMBER.darkened(.15),1.,8)
		m.limb(Vector3(e*.070,0,.30),Vector3(e*.020,0,.41),.026,.003,SHELL,1.,8)
		for k in 3: m.lentil(Vector3(e*(.044-.006*k),0,.26+.045*k),Vector3(.010,.012,.012),Color("#e9d9b0"))
		_mesh(hand_,m)
		var finger:=_joint(hand_,Vector3(-e*.045,0,.16))
		var g:=Model.BodySurface.new()
		g.limb(Vector3.ZERO,Vector3(-e*.030,0,.13),.032,.024,AMBER.darkened(.15),1.,8)
		g.limb(Vector3(-e*.030,0,.13),Vector3(e*.020,0,.235),.024,.003,SHELL,1.,8)
		_mesh(finger,g)
		c.hand=hand_
		c.finger=finger
		claws.append(c)
	for i in 8:
		var e:=-1. if i<4 else 1.
		var k:=i%4
		var set_:={"root":Vector3(e*.16,.215,.24-.12*k),"rest":Vector3(e*[.50,.62,.64,.56][k],0,[.52,.22,-.14,-.50][k]),"at":Vector3.INF,"from":Vector3.ZERO,"k":1.}
		for part in [["thigh",.034,.028,PLATE],["shin",.028,.006,AMBER.darkened(.25)]]:
			var n:=_joint(trunk,Vector3.ZERO)
			var m:=Model.BodySurface.new()
			m.limb(Vector3.UP*.04,Vector3.DOWN,part[1],part[2],part[3],1.,8)
			m.lentil(Vector3.ZERO,Vector3(.034,.14,.034),SHELL)
			_mesh(n,m)
			set_[part[0]]=n
		steps.append(set_)
	for i in LINKS:
		var n:=_joint(trunk,Vector3.ZERO)
		var r:=lerpf(.072,.050,float(i)/LINKS)
		var m:=Model.BodySurface.new()
		m.limb(Vector3.UP*.03,Vector3.DOWN*.98,r*.86,r,PLATE if i%2 else SHELL.lightened(.05),1.,10)
		m.limb(Vector3.DOWN*.84,Vector3.DOWN*1.0,r*1.06,r*.95,AMBER.darkened(.1),1.,10)
		if i==LINKS-1:
			m.lentil(Vector3(0,-.62,0),Vector3(.078,.52,.078),AMBER)
			m.limb(Vector3(0,-.95,0),Vector3(0,-1.75,.0),.038,.002,Color("#1a0f0a"),1.,8)
		_mesh(n,m)
		tail.append(n)

func point(name:String) -> Vector3:
	match name:
		"head","neck": return trunk.to_global(Vector3(0,.28,.33))
		"jaw": return (claws[0].hand.to_global(Vector3(0,0,.25))+claws[1].hand.to_global(Vector3(0,0,.25)))*.5
		"chest": return trunk.to_global(Vector3(0,.25,.20))
		"hips": return trunk.to_global(Vector3(0,.24,-.28))
		"tail": return tail[-1].global_position
		"tail_grip": return tail[2].global_position if stab<.5 else tail[3].global_position
		"foot_l": return _toe(7)
		"foot_r": return _toe(3)
		"fore_l": return _toe(4)
		"fore_r": return _toe(0)
		"hand_l": return claws[1].hand.global_position
		"hand_r": return claws[0].hand.global_position
	return trunk.global_position

func _toe(i:int) -> Vector3:
	return steps[i].at if steps[i].at!=Vector3.INF else global_transform*steps[i].rest

func routes() -> Array:
	return [-1.,1.,TAIL_WAY]

func shapes() -> Array:
	var out:=[["belly",trunk.to_global(Vector3(0,.24,-.34)),trunk.to_global(Vector3(0,.24,.02)),.17*who_h],
		["chest",trunk.to_global(Vector3(0,.24,.02)),trunk.to_global(Vector3(0,.23,.30)),.17*who_h],
		["head",trunk.to_global(Vector3(0,.24,.32)),trunk.to_global(Vector3(0,.20,.42)),.10*who_h]]
	for i in LINKS-1: out.append(["tail",tail[i].global_position,tail[i+1].global_position,.06*who_h])
	for c in claws: out.append(["chest",c.fore.global_position,c.hand.to_global(Vector3(0,0,.2)),.07*who_h])
	return out

func limb(name:String) -> Array:
	match name:
		"tail": return [tail[3].global_position,tail[-1].global_position,.07*who_h]
		"ram": return [point("chest"),trunk.to_global(Vector3(0,.20,.62)),.24*who_h]
		"paw":
			var c:Dictionary=claws[0 if paw>0. else 1]
			return [c.fore.global_position,c.hand.to_global(Vector3(0,0,.30)),.11*who_h]
	return [point("chest"),point("jaw"),.13*who_h]

func stops(leg:float) -> Array:
	if leg==TAIL_WAY: return [[0.,tail[4].global_position,.06],[.20,tail[2].global_position,.07],[.42,tail[0].global_position,.09]]+_ridge(0.)
	var i:=6 if leg<0. else 2
	return [[0.,_toe(i),.03],[.20,steps[i].shin.global_position,.04],[.40,steps[i].thigh.global_position,.07],[.47,trunk.to_global(Vector3(0,.24,-.10)),.13]]+_ridge(0.)

func _ridge(_g:float) -> Array:
	return [[.50,trunk.to_global(Vector3(0,.24,-.20)),.10],[.80,trunk.to_global(Vector3(0,.24,.12)),.10],[1.,trunk.to_global(Vector3(0,.24,.32)),.08]]

func _pose(f,own:float,_pace:float) -> void:
	var crouch:=0.
	var open:=.15+.08*sin(clock*1.7)
	var reach:=0.
	var rear:=0.
	var goal_stab:=0.
	match f.state:
		"windup":
			crouch=.5
			open=.55+.1*sin(clock*14.)
			if f.planned=="sting": rear=smoothstep(0.,.3,f.t)
		"charge": open=.6
		"sting": goal_stab=1.
		"hurt": goal_stab=1. if f.stuck else 0.
		"hold","held","thrown": open=.3+.2*sin(clock*16.)
	if f.state=="punch":
		var d:Dictionary=f.data()
		reach=smoothstep(d.hit*.5,d.hit,f.t)*(1.-smoothstep(d.until,d.end,f.t))
		open=.6*(1.-smoothstep(d.hit*.9,d.hit+.04,f.t))
	stab=lerpf(stab,goal_stab,1.-exp(-(26. if goal_stab>.5 else 6.)*maxf(own,.0001)))
	var over:=smoothstep(0.,1.,down)
	turn_over=over
	var tip:=Vector2(lean.dot(Vector2(f.facing.y,-f.facing.x)),lean.dot(f.facing))*(1.-down)
	var shake_:=sin(clock*23.)*shiver
	trunk.position=Vector3(flinch.x*.06,-.05*crouch-.02*struggle+.012*sin(phase*2.)*walk+.36*over,flinch.y*.08+reach*.05)
	trunk.rotation=Vector3(tip.y*.5+flinch.y*.2-.10*stab,shake_*.12+flinch.x*.2,-tip.x*.6+side*over*PI*.94+shake_*.1)
	# Pincers: held out in front, one lashes out or both close.
	for i in 2:
		var e:=-1. if i==0 else 1.
		var root:=Vector3(e*.13,.215,.33)
		var rest_:=Vector3(e*.27,.23+.02*sin(clock*1.6+i),.60)
		var out_:=0.
		if f.state=="punch" and (f.move_name!="swipe" or (paw>0.)==(i==0)): out_=reach
		if out_>0.:
			var hit:=trunk.to_local(f.bite_at)
			rest_=rest_.lerp(Vector3(hit.x+e*(.10 if f.move_name!="swipe" else .02),clampf(hit.y,.12,.7),clampf(hit.z-.22,.45,.95)),out_)
		if over>.5 or f.state in ["held","thrown"]: rest_=Vector3(e*.30,.30+.06*sin(clock*9.+i),.55)
		var elbow:=(root+rest_)*.5+Vector3(e*.15,.07,-.03)
		var c:Dictionary=claws[i]
		v_link(c.upper,root,elbow)
		v_link(c.fore,elbow,rest_)
		c.hand.position=rest_
		var way:Vector3=(rest_-elbow).normalized().lerp(Vector3.BACK,.65).normalized()
		c.hand.basis=Basis.looking_at(-way,Vector3.UP)
		c.finger.rotation.y=-e*open
	_tail(f,rear,tip)
	for i in 8: _walk_leg(i,f,own,over)
	if f.state=="held": tail_off=(point("tail_grip")-global_position).rotated(Vector3.UP,-atan2(f.facing.x,f.facing.y))/f.h
	skull.position=Vector3(0,.25,.33)

func _tail(f,rear:float,tip:Vector2) -> void:
	var a:=Vector3(0,.255,-.37)
	var end:=Vector3(.05*sin(clock*1.3),.80,-.10+.03*sin(clock*1.1)).lerp(Vector3(0,.96,-.34),rear)
	var b:=Vector3(0,.42,-.88)
	var c:=Vector3(.04*sin(clock*.9),1.18,-.62).lerp(Vector3(0,1.30,-.80),rear)
	if stab>.01:
		var spot:Vector3=trunk.to_local(Vector3(f.sting_at.x,global_position.y,f.sting_at.z))
		end=end.lerp(spot+Vector3.UP*.13,stab)
		c=c.lerp(Vector3(spot.x*.5,1.15,minf(.30,spot.z*.5)),stab)
		b=b.lerp(Vector3(0,.62,-.62),stab)
	if f.tugged_by!=null:
		var hand:Vector3=trunk.to_local(f.tugged_by.rig.point("hand_r"))
		end=hand.lerp(end,.3)+Vector3.UP*.15
		c=(a+end)*.5+Vector3.UP*.35
	end.x+=tail_flinch*.4+tip.x*.2
	c.x+=tail_flinch*.25
	if f.state in ["held","thrown"]: end+=Vector3(.10*sin(clock*11.),.05*sin(clock*13.),0)
	var last:=a
	for i in LINKS:
		var k:=float(i+1)/LINKS
		var p:=a*pow(1.-k,3.)+b*3.*k*pow(1.-k,2.)+c*3.*k*k*(1.-k)+end*k*k*k
		v_link(tail[i],last,p)
		last=p

# Each foot stays where it is until the body has moved on, then hops to its place.
func _walk_leg(i:int,f,own:float,over:float) -> void:
	var l:Dictionary=steps[i]
	var goal:Vector3=global_transform*(l.rest+Vector3(0,0,.0))
	goal.y=global_position.y
	var loose:bool=over>.05 or f.state in ["held","thrown","dive"] or f.lift>.02*f.h
	if loose:
		var curl:=Vector3(l.root.x*2.3,.02+.08*sin(clock*12.+i*1.9)*float(f.state!="ko"),l.root.z*1.4)
		l.at=trunk.to_global(curl.lerp(Vector3(l.rest.x*.7,-.05,l.rest.z*.8),1.-over))
		l.k=1.
	elif l.at==Vector3.INF or l.at.distance_to(goal)>.9*f.h: l.at=goal
	elif l.k<1.:
		l.k=minf(1.,l.k+maxf(own,.0)/.11*(1.+pace_of(f)))
		l.at=l.from.lerp(goal,l.k)+Vector3.UP*.13*sin(PI*l.k)*f.h
	else:
		var mates:=0
		for j in 8: if j%2!=(i+int(i>3))%2 and steps[j].k<1.: mates+=1
		var gap:float=l.at.distance_to(goal)/f.h
		if gap>.10 and mates==0 or gap>.26:
			l.from=l.at
			l.k=0.
			goal+=Vector3(f.vel.x,0,f.vel.y)*.05
	var a:Vector3=l.root
	var b:=trunk.to_local(l.at)
	var knee:=(a+b)*.5
	knee=knee+Vector3(signf(a.x)*.03,maxf(.12,.34-a.distance_to(b)*.35),0)
	v_link(l.thigh,a,knee)
	v_link(l.shin,knee,b)

func pace_of(f) -> float:
	return f.vel.length()/(f.h*f.tempo)

func _place(f) -> void:
	if f.state=="held" and f.holder!=null and f.holder.hold_kind=="tail" and f.holder.spin<=0.:
		var b:=Basis(Vector3.UP,atan2(f.facing.x,f.facing.y))*Basis(Vector3.RIGHT,.5+.12*sin(clock*11.))
		global_transform=Transform3D(b.scaled(Vector3.ONE*f.h),f.position)
		return
	super._place(f)
