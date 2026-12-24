extends "res://scripts/iceage/mammal_rig.gd"
# Apophis: a cobra with a third of its length raised off the ground. The rest is a
# rope that follows where the front has been. In somebody's hands by the tail the
# whole of it becomes a whip. Height 1 is the top of the hood.

const BACK := Color("#2f5a45")
const DARK := Color("#173227")
const BELLY := Color("#d9c27c")
const GILT := Color("#e2ae3a")
const NECK := 9                 # links that stand up
const TAIL_LINKS := 19          # links on the ground
const LONG := .098              # of one link on the ground

var links := []
var path := []                  # middle of every joint, in the world
var rope := []                  # joints on the ground, in the world (flat)
var hood := Node3D.new()
var flare := .6

func setup(name:String) -> void:
	kind=name
	unit=1.
	phase=randf()*TAU
	hide_mat.vertex_color_use_as_albedo=true
	hide_mat.vertex_color_is_srgb=true
	hide_mat.roughness=.45
	spec={"tail":[Vector3.ZERO,TAIL_LINKS,LONG,.07,.02,0.],"head":[.24,.085,0.],"dark":Color("#0f1a14")}
	add_child(trunk)
	for i in NECK+TAIL_LINKS:
		var n:=_joint(self,Vector3.ZERO)
		var r0:=_fat(i)
		var r1:=_fat(i+1)
		var m:=Model.BodySurface.new()
		var c:=BACK if i%3 else DARK
		# Along -y from this joint to the next, belly toward +z.
		m.limb(Vector3.UP*.10,Vector3.DOWN*1.10,r0*1.02,r1*1.02,c,1.,12)
		m.limb(Vector3(0,.08,r0*.42),Vector3(0,-1.08,r1*.42),r0*.74,r1*.74,BELLY.darkened(.10*(i%2)),1.,10)
		if i%3==0: m.limb(Vector3(0,-.35,0),Vector3(0,-.62,0),r0*1.05,r1*1.05,GILT.darkened(.1),1.,12)
		_mesh(n,m)
		links.append(n)
	add_child(skull)
	skull.add_child(jawbone)
	var s:=Model.BodySurface.new()
	s.loft([Vector4(-.07,-.01,.060,.050),Vector4(.0,.004,.088,.062),Vector4(.08,.004,.090,.058),Vector4(.16,-.006,.066,.044),Vector4(.225,-.014,.040,.026)],BACK,DARK,14)
	s.limb(Vector3(0,.060,-.02),Vector3(0,.045,.15),.022,.012,GILT,.6,8)
	for e:float in [-1.,1.]:
		s.lentil(Vector3(e*.070,.026,.100),Vector3(.020,.020,.028),Color("#ffcf3a"))
		s.lentil(Vector3(e*.082,.027,.106),Vector3(.010,.018,.008),Color("#120c08"))
		s.limb(Vector3(e*.058,.050,.075),Vector3(e*.050,.044,.150),.014,.008,DARK,1.,6)
		s.limb(Vector3(e*.030,-.030,.185),Vector3(e*.030,-.100,.172),.009,.001,Color("#f6efdc"),1.,6)
		s.lentil(Vector3(e*.018,.0,.222),Vector3(.006,.006,.006),Color("#120c08"))
	_mesh(skull,s)
	var j:=Model.BodySurface.new()
	j.loft([Vector4(-.03,0,.060,.018),Vector4(.07,0,.062,.018),Vector4(.19,.004,.030,.010)],BELLY,BELLY.darkened(.2),10)
	j.limb(Vector3(0,.012,.08),Vector3(0,.012,.24),.007,.004,Color("#a02030"),1.,5)
	for e:float in [-1.,1.]: j.limb(Vector3(0,.012,.24),Vector3(e*.022,.010,.285),.004,.001,Color("#a02030"),1.,4)
	_mesh(jawbone,j)
	jawbone.position=Vector3(0,-.040,.0)
	add_child(hood)
	var h:=Model.BodySurface.new()
	# The hood: a wide leaf with the eyes of the god on its back.
	h.limb(Vector3(0,.17,0),Vector3.ZERO,.10,.24,BACK,.20,18)
	h.limb(Vector3.ZERO,Vector3(0,-.24,0),.24,.08,BACK,.20,18)
	h.limb(Vector3(0,.15,.020),Vector3(0,.0,.026),.07,.19,BELLY,.16,16)
	h.limb(Vector3(0,.0,.026),Vector3(0,-.22,.020),.19,.06,BELLY,.16,16)
	for k in 4: h.limb(Vector3(-.13+.012*k,.06-.075*k,.055),Vector3(.13-.012*k,.06-.075*k,.055),.007,.007,DARK,1.,5)
	for e:float in [-1.,1.]:
		h.lentil(Vector3(e*.10,.02,-.040),Vector3(.050,.050,.012),GILT)
		h.lentil(Vector3(e*.10,.02,-.050),Vector3(.026,.026,.010),Color("#120c08"))
	_mesh(hood,h)

func _fat(i:int) -> float:
	if i<=NECK: return lerpf(.062,.088,smoothstep(0.,1.,float(i)/NECK))
	var k:=float(i-NECK)/TAIL_LINKS
	return lerpf(.088,.012,pow(k,1.35)) if k>.12 else .090

func joints() -> int:
	return links.size()+1

func point(name:String) -> Vector3:
	if path.is_empty(): return global_transform*Vector3(0,.9 if name in ["head","jaw"] else .4,.2)
	match name:
		"head": return skull.to_global(Vector3(0,.05,.05))
		"jaw": return skull.to_global(Vector3(0,-.02,.23))
		"neck": return path[2]
		"chest": return path[4]
		"hips": return path[NECK]
		"tail": return path[-2]
		"tail_grip": return path[-4]
	return path[NECK] if name.begins_with("foot") or name.begins_with("fore") else path[NECK-1]

func routes() -> Array:
	return [1.,TAIL_WAY]

func shapes() -> Array:
	var out:=[["head",skull.global_position,point("jaw"),.085*who_h]]
	if path.is_empty(): return out
	for i in range(0,NECK,2): out.append(["chest" if i<6 else "belly",path[i],path[i+2] if i+2<path.size() else path[i+1],_fat(i)*1.25*who_h])
	for i in range(NECK,path.size()-3,3): out.append(["tail",path[i],path[mini(i+3,path.size()-1)],_fat(i)*who_h])
	return out

func limb(name:String) -> Array:
	match name:
		"tail": return [path[-10],path[-1],.06*who_h]
		"ram": return [path[4],point("jaw"),.14*who_h]
	return [skull.global_position,point("jaw"),.10*who_h]

func stops(leg:float) -> Array:
	if leg==TAIL_WAY: return [[0.,path[-4],.03],[.20,path[NECK+9],.06],[.42,path[NECK+2],.088]]+_ridge(0.)
	return [[0.,path[NECK],.09],[.20,path[NECK-1],.09],[.42,path[NECK-2],.088]]+_ridge(0.)

func _ridge(_g:float) -> Array:
	return [[.50,path[NECK-3],.085],[.70,path[4],.08],[.84,path[2],.075],[1.,skull.global_position,.08]]

func climb_point(leg:float,s:float,phi:float) -> Dictionary:
	if path.is_empty(): return {"pos":global_position,"normal":Vector3.BACK,"up":Vector3.UP}
	var here:=_route(leg,s)
	var up:Vector3=(_route(leg,minf(1.,s+.05))[0]-_route(leg,maxf(0.,s-.05))[0])
	up=up.normalized() if up.length()>.001 else Vector3.UP
	var b:Basis=global_transform.basis.orthonormalized()
	var back:=(-b.z) if leg!=TAIL_WAY or s>.42 else b.y
	var normal:=back*cos(phi)-b.x*sin(phi)
	normal=(normal-up*normal.dot(up)).normalized()
	return {"pos":here[0]+normal*here[1]*who_h,"normal":normal,"up":up}

func _place(f) -> void:
	var yaw:=atan2(f.facing.x,f.facing.y)
	yaw_rate=lerpf(yaw_rate,clampf(angle_difference(last_yaw,yaw)*40.,-2.,2.),.15)
	last_yaw=yaw
	global_transform=Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*f.h),f.position)

func _follow_rope(f) -> void:
	var base:Vector2=f.at()
	var back:Vector2=-f.facing
	if rope.size()!=TAIL_LINKS+1 or rope[0].distance_to(base)>1.2*f.h:
		rope.clear()
		for i in TAIL_LINKS+1: rope.append(base+back.rotated(.5*sin(i*.55))*LONG*f.h*i)
	rope[0]=base
	for i in range(1,TAIL_LINKS+1):
		var d:Vector2=rope[i]-rope[i-1]
		d=d.normalized() if d.length()>.0001 else back
		if i==1: d=(d+back*.8).normalized()
		rope[i]=rope[i-1]+d*LONG*f.h

func _pose(f,own:float,_pace:float) -> void:
	trunk.position=Vector3.UP*.3
	var h:float=f.h
	var b:Basis=global_transform.basis.orthonormalized()
	var at:Vector3=f.position
	var jaw:=.05
	var up:=1.                      # how much of the neck stands
	var lunge:=0.
	var back_:=0.
	var want_flare:=.45 if not f.hunting else 1.
	path.clear()
	if f.swung() or f.state=="thrown" or f.state=="held":
		_whip(f,b,h)
		_draw(f,h,.35+.15*sin(clock*13.),.25,true)
		return
	match f.state:
		"windup":
			back_=smoothstep(0.,.3,f.t)
			jaw=.15+.35*back_
			if f.planned=="charge": up=1.-.55*back_
		"cast":
			jaw=.75*(1.-smoothstep(.2,.5,f.t))
			lunge=.35*(1.-smoothstep(.15,.5,f.t))
		"charge":
			up=.38
			jaw=.55
		"hurt","teeter": want_flare=.3
	if f.state=="punch":
		var d:Dictionary=f.data()
		if f.move_name=="tail": pass
		else:
			back_=smoothstep(0.,d.hit*.6,f.t)*(1.-smoothstep(d.hit*.65,d.hit,f.t))
			lunge=smoothstep(d.hit*.6,d.hit,f.t)*(1.-smoothstep(d.until,d.end,f.t))
			jaw=.8*smoothstep(0.,d.hit*.6,f.t)*(1.-smoothstep(d.hit*.95,d.hit+.05,f.t))
	flare=lerpf(flare,want_flare,1.-exp(-5.*maxf(own,.0001)))
	_follow_rope(f)
	# The raised part: a swaying S from the ground to the head.
	var sway_:=.045*sin(clock*1.5)+.03*sin(phase*.7)*walk
	var fwd:=b.z
	var right:=b.x
	var top:Vector3=at+Vector3.UP*(.90*up+.03*sin(clock*1.1))*h+fwd*(.12+.16*(1.-up)-.16*back_)*h+right*(sway_+neck_flinch.x*.35)*h+fwd*neck_flinch.y*.3*h
	top+=Vector3(lean.x,0,lean.y)*.55*h+Vector3(sin(clock*22.),0,cos(clock*19.))*.05*h*shiver
	if lunge>0. and f.state=="punch": top=top.lerp(f.bite_at-fwd*.24*h+Vector3.UP*.04*h,lunge*.92)
	elif lunge>0.: top+=fwd*lunge*.3*h
	if down>0.:
		var out:=Vector3(f.fall_dir.x,0,f.fall_dir.y)
		var turn:=down*1.5
		top=top.lerp(at+out*sin(turn)*.92*h+Vector3.UP*(cos(turn)*.9+.09)*h,smoothstep(0.,.25,down))
	var ground:Vector3=at+Vector3.UP*.088*h
	var bow_:=Vector3.UP*.45*h*up*(1.-down)+(-fwd)*.16*h*(1.+back_)
	var bow_top:=top-(Vector3.UP*.26*up*(1.-down)+fwd*(.20-.36*lunge))*h
	for i in NECK+1:
		var k:=1.-float(i)/NECK
		path.append(ground*pow(1.-k,3.)+(ground+bow_)*3.*k*pow(1.-k,2.)+bow_top*3.*k*k*(1.-k)+top*k*k*k)
	var slither:=.035+.075*walk
	for i in range(1,TAIL_LINKS+1):
		var p:Vector2=rope[i]
		var way:Vector2=(rope[i]-rope[i-1]).normalized().orthogonal()
		var wave:=sin(phase*1.4-i*.62)*slither*minf(1.,i/5.)
		if f.state=="punch" and f.move_name=="tail":
			var d:Dictionary=f.data()
			var wind:=smoothstep(0.,d.hit*.75,f.t)*(1.-smoothstep(d.hit*.8,d.hit,f.t))
			var go:=smoothstep(d.hit*.8,d.until,f.t)*(1.-smoothstep(d.until,d.end,f.t))
			var off:Vector2=p-f.at()
			p=f.at()+off.rotated((-.6*wind+1.7*go)*f.tail_side*pow(float(i)/TAIL_LINKS,.6))
		p+=way*(wave+tail_flinch*.06*sin(i*.5))*h
		var high:=_fat(NECK+i)*h
		if f.tugged_by!=null:
			# The end is up in somebody's hands.
			var lift_:=smoothstep(TAIL_LINKS*.45,TAIL_LINKS-3.,float(i))
			high=lerpf(high,f.tugged_by.rig.point("hand_r").y-at.y,lift_)
		path.append(Vector3(p.x,at.y+high,p.y))
	_draw(f,h,jaw,flare,false)

# Held by the tail end: straight out from the hands, the head lagging behind the turn.
func _whip(f,b:Basis,h:float) -> void:
	var from:Vector3
	var out:Vector3=b.z
	var n:=links.size()
	var step:=LONG*h
	var lag:=0.
	var fall:=.0
	rope.clear()
	if f.swung():
		var by=f.holder
		from=by.rig.point("hand_r") if by.rig!=null else by.chest_point()
		out=Vector3(by.facing.x,0,by.facing.y)
		lag=.55*smoothstep(0.,.6,by.spin)
		fall=1.-smoothstep(0.,.5,by.spin)
	else:
		out=Vector3(f.fall_dir.x,0,f.fall_dir.y) if f.state=="thrown" else b.z
		from=f.position-out*1.4*h+Vector3.UP*.2*h
	var p:=from
	var chain:=[p]
	for i in n:
		var k:=float(i)/n
		var way:=out.rotated(Vector3.UP,-lag*k*1.6+.20*sin(clock*9.-i*.45)*k)
		way=(way+Vector3.DOWN*fall*(1.2 if p.y>f.arena.ground(p)+.12*h else 0.)).normalized()
		p+=way*step
		p.y=maxf(p.y,f.arena.ground(p)+.07*h)
		chain.append(p)
	chain.reverse()
	path.append_array(chain)

func _draw(f,h:float,jaw:float,open:float,loose:bool) -> void:
	for i in links.size():
		var a:Vector3=path[i]
		var c:Vector3=path[i+1]
		var seg:=a-c
		if seg.length()<.0001: seg=Vector3.UP*.001
		var y:=seg.normalized()
		# Belly forward where it stands, down where it lies.
		var belly:Vector3=global_transform.basis.z.normalized() if absf(y.y)>.35 and not loose else Vector3.DOWN
		var z:=(belly-y*y.dot(belly)).normalized()
		if z.length()<.5: z=y.cross(Vector3.RIGHT).normalized()
		var x:=y.cross(z)
		links[i].global_transform=Transform3D(Basis(x*h,seg,z*h),a)
	var look_:Vector3=global_transform.basis.z.normalized()
	if loose or down>.4: look_=(path[0]-path[1]).normalized()
	elif f.hunting and f.intent.aim!=Vector3.ZERO: look_=look_.lerp((f.intent.aim-path[0]).normalized(),.6).normalized()
	var up_:=Vector3.UP if absf(look_.y)<.95 else Vector3.RIGHT
	if down>.4: up_=(Vector3.UP+global_transform.basis.x.normalized()*side*.8).normalized()
	var hb:=Basis.looking_at(-look_,up_)
	skull.global_transform=Transform3D(hb.scaled(Vector3.ONE*h),path[0]+look_*.03*h)
	jawbone.rotation.x=jaw
	var spine:Vector3=(path[1]-path[4]).normalized()
	var front:Vector3=global_transform.basis.z.normalized() if not loose else Vector3.UP
	front=(front-spine*spine.dot(front)).normalized()
	var wide:=lerpf(.42,1.,clampf(open,0.,1.))
	hood.global_transform=Transform3D(Basis(spine.cross(front)*h*wide,spine*h,front*h),path[2].lerp(path[3],.3))
