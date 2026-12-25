extends Node3D
# Draws a two-legged dinosaur (or the rat-like Repenomamus) for the brawl rules.
# The modelled bones come from dino_visual.gd; the pose here is driven only by the
# state of a Beast. Rules may ask it for point(), climb_point(), climb_radius()
# and closest_climb(), exactly like the giant's rig.

const Rim := preload("res://scripts/brawl/giant_rig.gd")
const TAIL_WAY := 3.            # the route along the tail, next to the two legs
const Model := preload("res://scripts/dino_visual.gd")
# Drawn height for one model unit, standing (see dino_hunt.gd; rex measured by the jurassic test).
const UNIT_HEIGHT := {"repenomamus":1.665,"compsognathus":2.084,"raptor":2.164,"dilophosaurus":2.635,"rex":2.70}
const STRIDE := 1.05            # body heights covered by one full step cycle, walking

var v                           # DinoVisual, used only for its bones
var clock := 0.
var phase := 0.
var walk := 0.                  # weight of the walking pose
var who_h := 1.
var fade := 1.
var shown_fade := 1.
var down := 0.
var side := 1.
var lean := Vector2.ZERO
var struggle := 0.
var shiver := 0.
var unit := 1.
var foot_at := {}               # planted feet in the world
var foot_down := {}
var far := false                # too far away to pose every tick
var skipped := 0.
var yaw_rate := 0.
var last_yaw := 0.
var glow := Color(1.,.45,.3)
var jar := 0.
var seen_blow := 0
var flinch := Vector2.ZERO      # the body giving way to a blow
var flinch_v := Vector2.ZERO
var neck_flinch := Vector2.ZERO
var neck_v := Vector2.ZERO
var tail_flinch := 0.
var tail_v := 0.
# From the feet to the part that is held, in heights, facing +z. Measured on the drawn pose.
var hold_off:={"tail":Vector3(0,.32,-.62),"head":Vector3(0,.8,.5),"body":Vector3(0,.5,0)}
var tail_aim := 0.              # held tail pointing at the hands that hold it
var stance_yaw := 0.
var outline:ShaderMaterial
var outline_band := -1

func setup(kind:String) -> void:
	v=Model.new()
	add_child(v)
	v.setup_species(kind)
	unit=UNIT_HEIGHT[kind]
	phase=randf()*TAU
	for m in v.find_children("*","MeshInstance3D",true,false): m.extra_cull_margin=.5

func skin() -> StandardMaterial3D:
	return v.skin_material

# Coloured rim, as on the giants: can the player overpower this one right now?
func set_outline(band:int) -> void:
	if band==outline_band: return
	outline_band=band
	if outline==null:
		outline=ShaderMaterial.new()
		outline.shader=Shader.new()
		outline.shader.code=Rim.RIM_CODE
		outline.set_shader_parameter("width",.006*unit)
	if band>=0: outline.set_shader_parameter("ink",Rim.RIM_INK[band])
	skin().next_pass=outline if band>=0 else null

# --- joints for the rules -------------------------------------------------------------

func point(name:String) -> Vector3:
	var i:=1 if name.ends_with("_l") else 0
	match name:
		"head": return v.skull.to_global(Vector3(0,.12,.10))
		"jaw": return v.skull.to_global(Vector3(0,.0,v.snout_length*.85))
		"neck": return v.throat.to_global(Vector3(0,.24,v.neck_len*.5))
		"chest": return v.trunk.to_global(Vector3(0,.16,.42))
		"hips": return v.trunk.to_global(Vector3(0,.12,-.38))
		"tail": return v.tail[-1].global_position
		"tail_grip": return v.tail[2].global_position
	match name.get_slice("_",0):
		"foot": return v.ankles[i].global_position
		"knee": return v.shins[i].global_position
		"hip": return v.thighs[i].global_position
		"hand","elbow": return v.arms[i].global_position
	return v.trunk.global_position

# Capsules for blows that have to touch: [part, from, to, radius].
func shapes() -> Array:
	var g:float=v.girth/unit*who_h
	var hips:=point("hips")
	var chest:=point("chest")
	var throat:Vector3=v.throat.to_global(Vector3(0,.10,.12))
	var nape:Vector3=v.throat.to_global(Vector3(0,.38,v.neck_len*.8))
	var out:=[["belly",hips,chest,.42*g],["chest",chest,throat,.36*g],["chest",throat,nape,.26*g],
		["head",v.skull.global_position,point("jaw"),v.skull_width/unit*who_h*.8]]
	for i in v.tail.size()-1: out.append(["tail",v.tail[i].global_position,v.tail[i+1].global_position,[.28,.20,.13,.08][mini(i,3)]*g])
	for i in 2:
		var side:="leg_l" if i==1 else "leg_r"
		out.append([side,v.thighs[i].global_position,v.shins[i].global_position,.17*g])
		out.append([side,v.shins[i].global_position,v.ankles[i].global_position,.10*g])
	return out

# What it strikes with: [joint behind, far end, radius].
func limb(name:String) -> Array:
	match name:
		"tail": return [v.tail[1].global_position,v.tail[-1].to_global(Vector3(0,0,-.4)),.10*v.girth/unit*who_h]
		"ram": return [point("chest"),point("jaw"),.36*v.girth/unit*who_h]
	return [v.skull.global_position,point("jaw"),v.skull_width/unit*who_h]

# [distance along the route, joint, radius in body heights]: up a leg, along the
# back, up the neck.
func stops(leg:float) -> Array:
	var l:="_l" if leg<0. else "_r"
	var i:=1 if leg<0. else 0
	var g:float=v.girth/unit
	if leg==TAIL_WAY:
		var t:Array=v.tail
		return [[0.,t[3].global_position,.10*g],[.14,t[2].global_position,.16*g],[.28,t[1].global_position,.23*g],[.42,t[0].global_position,.32*g]]+_ridge(g)
	return [[0.,point("foot"+l),.10*g],[.10,v.hocks[i].global_position,.09*g],[.22,point("knee"+l),.15*g],
		[.42,point("hip"+l),.24*g]]+_ridge(g)

# From the hips on, every way up is the same: back, neck, head.
func _ridge(g:float) -> Array:
	return [[.50,v.trunk.to_global(Vector3(0,.15,-.42)),.42*g],[.68,v.trunk.to_global(Vector3(0,.14,.44)),.44*g],
		[.80,v.throat.to_global(Vector3(0,.10,.12)),.32*g],[.91,v.throat.to_global(Vector3(0,.38,v.neck_len*.8)),.25*g],
		[1.,v.skull.to_global(Vector3(0,.12,.14)),v.skull_width/unit]]

func _route(leg:float,s:float) -> Array:
	var list:=stops(leg)
	for i in list.size()-1:
		if s<=list[i+1][0]:
			var k:=inverse_lerp(list[i][0],list[i+1][0],s)
			return [list[i][1].lerp(list[i+1][1],k),lerpf(list[i][2],list[i+1][2],k)]
	return [list[-1][1],list[-1][2]]

func climb_radius(s:float,leg:=1.) -> float:
	return float(_route(leg,s)[1])*who_h

func _spine_at(leg:float,s:float) -> Vector3:
	return _route(leg,s)[0]

func climb_point(leg:float,s:float,phi:float) -> Dictionary:
	var here:=_route(leg,s)
	var up:Vector3=(_route(leg,minf(1.,s+.04))[0]-_route(leg,maxf(0.,s-.04))[0]).normalized()
	var b:Basis=v.trunk.global_transform.basis.orthonormalized()
	# On the legs "behind" is the tail side, on the trunk it is the ridge of the back.
	var ridge:=(-b.z).lerp(b.y,smoothstep(.36,.48,s)).normalized() if leg!=TAIL_WAY else b.y
	var normal:=ridge*cos(phi)-b.x*sin(phi)
	normal=(normal-up*normal.dot(up)).normalized()
	return {"pos":here[0]+normal*here[1]*who_h,"normal":normal,"up":up}

func closest_climb(from:Vector3,s:float) -> Dictionary:
	var best:={"leg":1.,"phi":0.}
	var gap:=INF
	for leg in routes():
		for k in 12:
			var phi:=TAU*k/12.-PI
			var d:float=climb_point(leg,s,phi).pos.distance_to(from)
			if d<gap:
				gap=d
				best={"leg":leg,"phi":phi}
	return best

func routes() -> Array:
	return [-1.,1.,TAIL_WAY]

# --- pose ------------------------------------------------------------------------------

func sync(f,dt:float) -> void:
	who_h=f.h
	if far and dt>0.:
		# Beyond the trees a few poses a second are enough.
		skipped+=dt
		if skipped<.10: 
			global_position=f.position
			return
		dt=skipped
	skipped=0.
	clock+=dt
	var own:float=dt*f.tempo if f.freeze<=0. else 0.
	var pace:float=f.vel.length()/(f.h*f.tempo)
	if f.lift>0. or f.state in ["held","thrown","climb"]: pace=0.
	walk=lerpf(walk,smoothstep(.02,.25,pace) if f.on_feet() else 0.,1.-exp(-12.*own))
	var stride:float=STRIDE*lerpf(1.,2.1,smoothstep(.4,2.,pace))
	var before:=phase
	phase+=TAU*pace*own/stride
	if floorf(phase/PI)!=floorf(before/PI) and f.grounded() and f.on_feet(): f.arena.note("step",f,clampf(pace*1.6,.4,2.),f.position)
	var lying:float=f.lying_amount()
	# Rolls onto the side it is falling to; decided once, as the fall starts.
	if lying<=.01 or f.state=="fall" and f.t<.1: side=-1. if f.lying_side().dot(Vector2(f.facing.y,-f.facing.x))>0. else 1.
	down=move_toward(down,smoothstep(0.,1.,lying),dt*6.) if dt>0. else lying
	lean=lean.lerp(f.tilt,1.-exp(-dt*16.))
	struggle=lerpf(struggle,1. if f.state=="teeter" else smoothstep(.12,.5,lean.length()),1.-exp(-9.*dt))
	shiver=lerpf(shiver,1. if f.state=="shake" else (.7 if f.state=="down" and f.pinned_by!=null else 0.),1.-exp(-10.*dt))
	_feel(f,dt)
	_place(f)
	_pose(f,own,pace)
	_writhe(f)
	if f.state=="held": _settle(f)
	_flatten(f)
	_look(f,dt)

# The pose moved the held part: bring it back into the hands within the same frame.
func _settle(f) -> void:
	var before:=hold_off.duplicate()
	_measure(f)
	var by=f.holder
	if by==null or by.state!="hold" or not f.has_method("held_part") or by.spin<=0. and by.hold_kind!="tail" and not by.light_load(): return
	var part:String=f.held_part()
	var off:Vector3=(hold_off[part]-before[part]).rotated(Vector3.UP,atan2(f.facing.x,f.facing.y))*f.h
	if off.length()<.02*f.h: return
	f.position-=off
	f.position.y=maxf(f.position.y,by.position.y-.6*f.h)
	global_position=f.position

func _measure(f) -> void:
	var back:=-atan2(f.facing.x,f.facing.y)
	var spots:={"tail":point("tail_grip"),"head":point("head"),"body":point("chest").lerp(point("hips"),.5)}
	for part in spots: hold_off[part]=(spots[part]-global_position).rotated(Vector3.UP,back)/f.h

# Swung round in the giant's hands by this part, or "".
func _swung(f) -> String:
	return f.held_part() if f.state=="held" and f.holder!=null and f.holder.spin>0. else ""

# Springs that answer each blow at the part it struck, as on the giants.
func _feel(f,dt:float) -> void:
	if f.blow_id!=seen_blow:
		seen_blow=f.blow_id
		jar=clampf(f.blow.force,.3,1.4)
		var b:Dictionary=f.blow
		var k:float=9.*clampf(.3+.7*b.force,.4,1.3)
		var here:=Vector2(b.dir.dot(Vector2(f.facing.y,-f.facing.x)),b.dir.dot(f.facing))   # to its left, ahead
		match b.part:
			"head": neck_v+=here*k*1.6
			"tail": tail_v+=here.x*k*1.3
			"chest":
				neck_v+=here*k*.7
				flinch_v+=here*k*.8
			_: flinch_v+=here*k
	var step:float=dt*f.tempo*(1. if f.freeze<=0. else .45)
	if f.freeze<=0.: jar=maxf(0.,jar-dt*6.)
	flinch_v+=(-150.*flinch-14.*flinch_v)*step
	flinch=(flinch+flinch_v*step).limit_length(.8)
	neck_v+=(-130.*neck_flinch-12.*neck_v)*step
	neck_flinch=(neck_flinch+neck_v*step).limit_length(1.1)
	tail_v+=(-110.*tail_flinch-10.*tail_v)*step
	tail_flinch=clampf(tail_flinch+tail_v*step,-1.,1.)
	var goal:=0.
	if f.tugged_by!=null:
		# The tail bends toward whoever has hold of it.
		var to:Vector2=(f.tugged_by.at()-f.ahead(-.3)).normalized()
		goal=clampf((-f.facing).angle_to(to),-1.3,1.3)
	tail_aim=lerpf(tail_aim,goal,1.-exp(-9.*dt))

# Under somebody's knees: throws itself over to one side, or bends round to bite.
func _writhe(f) -> void:
	if not "tussle" in f or f.tussle==null or f.pinned_by==null or f.tussle.what=="": return
	var k:float=f.tussle.heave()
	if k!=0.:
		var way:Vector2=f.tussle.dir
		var turn:=Basis(Vector3(way.y,0,-way.x),.42*k)
		var low:Vector3=f.position
		global_transform=Transform3D(Basis.IDENTITY,low+Vector3.UP*.07*f.h*absf(k))*Transform3D(turn,Vector3.ZERO)*Transform3D(Basis.IDENTITY,-low)*global_transform
	var out:float=f.tussle.reach()
	if out>0.:
		f.bite_at=f.pinned_by.chest_point()
		_gape(.75*smoothstep(.1,.8,out)*(1.-smoothstep(.93,1.,out)))
		_aim_jaws(f,out)
		_aim_jaws(f,out)

func _gape(wide:float) -> void:
	v.mandible.rotation.x+=wide

# Trodden on: pressed into the ground.
func _flatten(f) -> void:
	if f.flat: scale.y=maxf(.12,1.-6.*f.t)*scale.x

func _place(f) -> void:
	var yaw:=atan2(f.facing.x,f.facing.y)
	yaw_rate=lerpf(yaw_rate,clampf(angle_difference(last_yaw,yaw)*40.,-2.,2.),.15)
	last_yaw=yaw
	var b:=Basis(Vector3.UP,yaw)
	var at:Vector3=f.position
	if f.state=="held" and f.holder!=null and f.holder.spin>0.:
		var out:=Vector3(f.holder.facing.x,0,f.holder.facing.y)
		var fast:=smoothstep(0.,.7,f.holder.spin)
		match f.held_part():
			"tail": b=Basis(Vector3.UP,atan2(out.x,out.z))
			"head": b=Basis(Vector3.UP,atan2(-out.x,-out.z))*Basis(Vector3.RIGHT,-.08)
			_:
				# Clasped round the middle, back to the chest: legs and tail fly outward.
				var ahead_:=Vector3(f.facing.x,0,f.facing.y)
				var up:=(Vector3.UP*lerpf(1.,.45,fast)-out*fast).normalized()
				b=Basis(up.cross(ahead_).normalized(),up,ahead_)
	elif f.state=="held" and f.holder!=null and f.holder.hold_kind=="tail":
		# Hangs nose down only as steeply as its length leaves room for under the hand.
		var room:float=f.holder.rig.point("hand_r").y-f.arena.ground(f.holder.position)-.12*f.h if f.holder.rig!=null else 0.
		var long_:float=maxf(.1,(hold_off.head-hold_off.tail).length()*f.h)
		b=b*Basis(Vector3.RIGHT,minf(1.35,asin(clampf(room/long_,.03,.97)))+(.05*sin(clock*11.) if f.limp<=0. else 0.))
	elif f.state=="held" and f.holder!=null and f.holder.state=="finish":
		# Up in the arms and over, nose going down first.
		var k:=smoothstep(.02,.40,f.holder.t)
		b=b*Basis(Vector3.RIGHT,1.25*k)
		at+=Vector3.UP*(.35*f.holder.h*k+.35*f.h*k)
	elif f.state=="held" and f.holder!=null and f.holder.hold_kind=="head":
		b=b*Basis(Vector3.RIGHT,.10+(.07*sin(clock*13.) if f.limp<=0. else .10))*Basis(Vector3.UP,.10*sin(clock*9.) if f.limp<=0. else 0.)
	elif f.state=="held" and f.holder!=null and f.holder.light_load() and f.has_method("held_part"):
		# Dangling from one hand: by the neck it hangs straight down, by the back it lies level.
		b=b*Basis(Vector3.RIGHT,(-1.05 if f.held_part()=="head" else -.12)+(.12*sin(clock*13.) if f.limp<=0. else 0.))
	elif f.state=="held": b=b*Basis(Vector3.RIGHT,-.35+(.12*sin(clock*13.) if f.limp<=0. else .30))
	elif f.state=="thrown":
		var out:=Vector3(f.fall_dir.x,0,f.fall_dir.y)
		b=Basis(out.cross(Vector3.UP).normalized(),-f.t*6.5)*b
		at+=Vector3.UP*.3*f.h-b.y*.3*f.h
	elif f.state=="dive": b=b*Basis(Vector3.RIGHT,clampf(-f.lift_vel/(2.*f.h*f.tempo),-.5,.6))
	# The blow stands still for a moment and shakes in the body.
	if f.freeze>0. and jar>0.: at+=b.x*sin(clock*105.)*.014*f.h*jar
	global_transform=Transform3D(b.scaled(Vector3.ONE*f.h/unit),at)

# 0..1..0 over a bite: jaws forward.
func _strike(f) -> float:
	if f.state!="punch" or f.move_name=="tail": return 0.
	var d:Dictionary=f.data()
	return smoothstep(d.hit*.45,d.hit,f.t)*(1.-smoothstep(d.until,d.end,f.t))-.35*sin(PI*clampf(f.t/(d.hit*.7),0.,1.))

func _pose(f,own:float,pace:float) -> void:
	var g:float=v.girth
	var right:=Vector2(-f.facing.y,f.facing.x)     # drawn +x is the left hand side
	var tip_side:=-lean.dot(right)*(1.-down)
	var tip_ahead:=lean.dot(f.facing)*(1.-down)
	var run:=clampf(pace/2.,0.,1.)
	var bite:=_strike(f)
	var low:float=maxf(0.,bite)*f.bite_low
	var crouch:=0.
	var pitch:=0.
	var neck_up:=0.
	var jaw:=.08+.02*sin(clock*2.1)
	var tail_yaw:=0.
	var body_yaw:=0.
	var windup:=0.
	match f.state:
		"windup":
			windup=smoothstep(0.,.25,f.t)
			crouch=windup
			match f.planned:
				"charge":
					pitch=.22*windup
					neck_up=.35*windup
					crouch=.5*windup+.12*absf(sin(f.t*11.))
				"pounce": pitch=-.10*windup
				"spit":
					neck_up=-.45*windup
					jaw+=.2*windup
		"charge":
			pitch=.20
			neck_up=.30
			jaw+=.12
		"dive":
			neck_up=-.15
			jaw+=.5
		"cast":
			neck_up=.40*(1.-smoothstep(.2,.5,f.t))
			jaw+=.55*(1.-smoothstep(.2,.5,f.t))
		"hold": jaw+=.18
		"hurt": neck_up=-.2*(1.-smoothstep(0.,.35,f.t))
		"held","thrown":
			jaw+=.35+.1*sin(clock*17.)
			# Hauled along by the head the neck comes out straight.
			if _swung(f)=="head": neck_up=.70*smoothstep(0.,.15,f.holder.spin)
		"teeter": jaw+=.3
	if f.state=="punch":
		if f.move_name=="tail":
			var d:Dictionary=f.data()
			var wind:=smoothstep(0.,d.hit*.75,f.t)*(1.-smoothstep(d.hit*.8,d.hit,f.t))
			var whip:=smoothstep(d.hit*.8,d.until,f.t)*(1.-smoothstep(d.until,d.end,f.t))
			body_yaw=(-.55*wind+1.05*whip)*f.tail_side
			tail_yaw=(-.40*wind+.75*whip)*f.tail_side
		else: jaw+=.62*smoothstep(0.,f.data().hit*.6,f.t)*(1.-smoothstep(f.data().hit*.85,f.data().hit+.03,f.t))
	if down>.5 and f.state=="ko": jaw=.35
	var breath:=sin(clock*2.)*.016
	var worry:=sin(f.t*15.)*.5 if f.state=="hold" else 0.
	var shake_:=sin(clock*24.)*shiver
	v.trunk.position=Vector3(tip_side*.12,lerpf(v.rest_height-.28*crouch+breath+.045*cos(phase*2.)*walk,g*.46,down)-low*.35-struggle*.05,tip_ahead*.1+maxf(0.,bite)*.27+low*.22)
	v.trunk.rotation=Vector3(.08*run+pitch+low*.38+tip_ahead*.62,.05*sin(phase)*walk+body_yaw*(1.-down)+shake_*.16,-yaw_rate*.10*run*(1.-down)-tip_side*.60+side*down*1.30+.05*sin(phase)*walk+shake_*.24)
	v.throat.position=Vector3(0,.20,(.46 if v.mammal() else .59)+maxf(0.,bite)*.18)
	v.throat.rotation=Vector3(.12*run+neck_up+maxf(0.,bite)*.18-maxf(0.,-bite)*.8+low*.55-tip_ahead*.5+down*.15,yaw_rate*.2+.04*sin(clock*1.3)+worry-body_yaw*.7+tip_side*.4-shake_*.3,0)
	v.skull.rotation=Vector3(-maxf(0.,bite)*.12-pitch*.8-neck_up*.35+.04*cos(phase*2.)*walk,worry*.4-shake_*.2,-side*down*.3)
	v.mandible.rotation.x=jaw
	v.trunk.rotation+=Vector3(flinch.y*.45,flinch.x*.25,-flinch.x*.55)
	v.trunk.position+=Vector3(flinch.x*.12,-absf(flinch.y)*.06,flinch.y*.14)
	v.throat.rotation+=Vector3(neck_flinch.y*.4-absf(neck_flinch.x)*.1,neck_flinch.x*.8,-neck_flinch.x*.3)
	v.skull.rotation+=Vector3(-neck_flinch.y*.3,neck_flinch.x*.4,0)
	if bite>0. and f.move_name!="tail": _aim_jaws(f,bite)
	for i in v.tail.size():
		var k:float=1./(1.+.3*i)
		v.tail[i].rotation=Vector3(.03+.028*sin(clock*1.3-i*.65)-tip_ahead*.25*k-pitch*.35*k,
			.067*sin(clock*1.55-i*.65)+.115*sin(phase-i*.48)*walk-yaw_rate*.09+tail_yaw*(1.+.15*i)*.8+tip_side*.4*k+sin(clock*8.-i*.9)*.14*struggle+shake_*.35-tail_flinch*(.35+.1*i)-tail_aim*(.55 if i==0 else .22),0)
		if v.species=="rex": v.tail[i].rotation.x-=[.18,.18,.14,.08][i]*(1.-down)
	for i in 2:
		var s:=-1. if i==0 else 1.
		if v.mammal(): v.arms[i].rotation=Vector3(-s*.55*sin(phase)*walk-down*.9-(.8 if f.state=="dive" else 0.),0.,s*down*.45)
		else: v.arms[i].rotation=Vector3(-.12+s*.19*sin(phase)*walk-down*.31-(1.1 if f.state=="dive" else 0.),s*.09,s*(.15+down*.32+.5*struggle))
		v.wrists[i].rotation.x=-.12+maxf(0.,bite)*.3
		_leg(i,s,f,pace)
	v.gait_valid=true

# The last of the way the jaws take themselves: shoulders forward, neck round and down.
func _aim_jaws(f,out:float) -> void:
	for pass_ in 2:
		var goal:=to_local(f.bite_at)
		var tip:=to_local(point("jaw"))
		var base:Vector3=to_local(v.throat.global_position)
		v.trunk.position.z+=clampf(goal.z-tip.z+.10,-.35,.40)*out*.6
		v.throat.rotation.y+=clampf(atan2(goal.x-base.x,maxf(.3,goal.z-base.z))-atan2(tip.x-base.x,maxf(.3,tip.z-base.z)),-.7,.7)*out*.7
		v.throat.rotation.x+=clampf((tip.y-goal.y)/(tip.distance_to(base)+.2),-.6,.8)*out*.6

# One foot of a biped: planted while it carries, swinging forward in between.
func _leg(i:int,s:float,f,pace:float) -> void:
	var stride:=fposmod(phase/TAU+i*.5,1.)
	var swing:=clampf((stride-.58)/.42,0.,1.)
	var travel:=walk*unit*STRIDE*lerpf(1.,1.35,smoothstep(.4,2.,pace))*.27
	var along:=lerpf(1.,-1.,stride/.58) if stride<.58 else lerpf(-1.,1.,smoothstep(0.,1.,swing))
	var local:=Vector3(s*(v.hip_spacing+.055),.053+(.32+.12*pace)*sin(swing*PI)*walk,-.23+along*travel)
	var tip:=Vector2(-lean.dot(Vector2(-f.facing.y,f.facing.x)),lean.dot(f.facing))
	if struggle>.05:
		var catching:=1. if s*tip.x>=0. else .35
		local+=Vector3(tip.x,0.,tip.y)*.55*struggle*catching+Vector3.UP*.12*struggle*catching*maxf(0.,sin(clock*9.+s))
	if f.state=="dive" or f.lift>.02*f.h: local+=Vector3(0,.35,.42)
	var standing:bool=f.state=="held" and f.holder!=null and f.holder.hold_kind=="head" and f.holder.spin<=0. and f.holder.state=="hold" and not f.holder.light_load()
	if standing and f.limp<=0.: local+=Vector3(0,.10*maxf(0.,sin(clock*11.+s*1.6)),.10*sin(clock*7.+s*1.6))
	elif _swung(f)!="":
		# The legs trail away from the hands.
		var kick:=Vector3(0,.10*sin(clock*14.+s*1.7),.10*cos(clock*14.+s*1.7)) if f.limp<=0. else Vector3.ZERO
		local+=kick+{"tail":Vector3(0,.30,.55),"head":Vector3(0,.25,-.65),"body":Vector3(0,-.05,-.20)}[_swung(f)]
	elif f.state in ["held","thrown"] and not standing: local+=Vector3(0,.35+.2*sin(clock*14.+s*1.7),.2*cos(clock*14.+s*1.7))
	if down>.1 and f.state!="ko": local+=Vector3(0,.0,.2*sin(clock*11.+s))*down
	if f.state=="windup" and f.planned=="charge" and i==1: local.z-=.35*maxf(0.,sin(f.t*11.))
	var goal:Vector3=global_transform*local
	var stand:bool=walk>.12 and swing<=0. and f.on_feet() and f.lift<=0. and struggle<.3 and f.state in ["move","brace","punch","charge","hurt","windup"]
	if stand:
		if not foot_down.get(i,false) or foot_at[i].distance_to(goal)>.55*f.h: foot_at[i]=goal
		goal=Vector3(foot_at[i].x,goal.y,foot_at[i].z)
	elif foot_down.get(i,false) or swing>0. and foot_at.has(i) and walk>.12:
		var k:=smoothstep(0.,1.,swing)
		if foot_at.has(i) and foot_at[i].distance_to(goal)<.55*f.h: goal=Vector3(lerpf(foot_at[i].x,goal.x,k),goal.y,lerpf(foot_at[i].z,goal.z,k))
	foot_down[i]=stand
	v._place_leg(i,goal,down)
	v.ankles[i].rotate_x(-.23*sin(swing*PI)*walk)

func _look(f,dt:float) -> void:
	var m:=skin()
	m.emission_enabled=f.flash>.02 or f.state=="windup"
	if m.emission_enabled:
		# Announced attacks warm the hide, hits flash it.
		var warn:float=.35+.35*sin(clock*22.) if f.state=="windup" else 0.
		m.emission=glow
		m.emission_energy_multiplier=maxf(f.flash*.8,warn*.6)
	if absf(fade-shown_fade)>.01:
		shown_fade=fade
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_HASH if fade<.98 else BaseMaterial3D.TRANSPARENCY_DISABLED
		m.albedo_color.a=fade
