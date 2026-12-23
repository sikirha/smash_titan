extends Camera3D
# Perspective view that keeps a giant looking like one: low and close, sky above.
# Against an equal it holds one direction and frames both; against something many
# times taller it drops behind the player and looks up; while climbing it hangs
# off the big body's skin.

var hero
var rival
var world                       # set where houses can stand in the way: clear_eye()
var yaw := 0.                   # view direction on the ground, 0 = looking toward -z
var eye := Vector3.ZERO
var look := Vector3.ZERO
var shake := 0.
var shake_t := 0.
var shove := Vector3.ZERO       # a blow pushes the view the way it went
var shove_vel := Vector3.ZERO
var pinch := 0.                 # and closes in on it for a moment
var started := false
var zoom := 1.
var tilt := -1.                 # fixed view angle for worlds where the player grows
var roam := 1.                  # step back this much further while nobody is near

func kick(amount:float) -> void:
	shake=minf(1.4,maxf(shake,amount))

# A landed blow: `dir` on the ground, amount 0..1.5.
func thump(dir:Vector2,amount:float) -> void:
	shove_vel+=Vector3(dir.x,-.25,dir.y)*amount*1.5
	pinch=maxf(pinch,amount)

func forward() -> Vector2:
	return Vector2(-sin(yaw),-cos(yaw))

# Screen stick to ground direction.
func to_world(stick:Vector2) -> Vector2:
	var f:=forward()
	return Vector2(-f.y,f.x)*stick.x+f*stick.y

func follow(dt:float) -> void:
	if hero==null: return
	var h:float=hero.h
	var at:Vector3=hero.position
	var want_eye:Vector3
	var want_look:Vector3
	var speed:=7.
	var angle:=48.
	var giant:bool=rival!=null and is_instance_valid(rival) and rival.h>h*1.7 and rival.alive()
	if hero.state=="climb" and hero.climb_on!=null:
		var spot:Dictionary=hero.climb_spot()
		var n:Vector3=spot.normal
		var flat:=Vector3(n.x,0,n.z)
		if flat.length()<.2: flat=-Vector3(hero.facing.x,0,hero.facing.y)
		flat=flat.normalized()
		yaw=lerp_angle(yaw,atan2(flat.x,flat.z),1.-exp(-5.*dt))
		var back:=Vector3(sin(yaw),0,cos(yaw))
		# Higher up, step back so the sway of the whole body shows.
		var far:=lerpf(3.6,6.4,smoothstep(.6,.95,hero.climb_s))
		want_eye=spot.pos+back*far*h+Vector3.UP*lerpf(.5,1.5,hero.climb_s)*h
		want_look=spot.pos+Vector3.UP*lerpf(.7,-.4,hero.climb_s)*h
		speed=6.
		angle=56.
	elif giant:
		var to:Vector2=rival.at()-hero.at()
		if to.length()>.7*h and hero.state!="held": yaw=lerp_angle(yaw,atan2(-to.x,-to.y),1.-exp(-1.5*dt))
		var back:=Vector3(sin(yaw),0,cos(yaw))
		var tall:Vector3=rival.position+Vector3.UP*rival.h*.62*(1.-.8*rival.lying_amount())
		var side:=Vector3(back.z,0,-back.x)
		want_eye=at+back*3.5*h+Vector3.UP*.95*h+side*.8*h
		want_look=(at+Vector3.UP*.8*h).lerp(tall,.36)
		# Keep the fighter on screen when standing right under the big one.
		var reach:=want_look-want_eye
		var rise:=atan2(reach.y,Vector2(reach.x,reach.z).length())
		if rise>.33: want_look=want_eye+Vector3(reach.x,Vector2(reach.x,reach.z).length()*tan(.33),reach.z)
		angle=66.
		speed=5.
	else:
		var span:=0.
		var mid:=at
		if rival!=null and is_instance_valid(rival):
			var off:Vector3=rival.position-at
			off.y=0
			span=minf(off.length(),7.*h)
			mid=at+off.limit_length(5.*h)*(.42 if roam==1. else .32)
		yaw=lerp_angle(yaw,0.,1.-exp(-1.2*dt))
		var back:=Vector3(sin(yaw),0,cos(yaw))
		# Bigger bodies are seen from lower down.
		var pitch:=lerpf(.44,.15,clampf(log(h/1.8)/log(28.),0.,1.))
		if tilt>0.: pitch=tilt
		var far:=lerpf(2.7,5.2,smoothstep(.9*h,6.*h,span))*h*(1. if hero.h>=h else 1.)
		if rival==null: far*=roam
		elif is_instance_valid(rival) and rival.h*1.7<h: far*=.9 if roam==1. else roam*.8
		want_eye=mid+back*cos(pitch)*far+Vector3.UP*(sin(pitch)*far+.5*h)
		want_look=mid+Vector3.UP*.52*h
	want_eye=want_look+(want_eye-want_look)*zoom
	want_eye.y=maxf(want_eye.y,.25*h)
	if world!=null and hero.state!="climb": want_eye.y=world.clear_eye(want_eye,at+Vector3.UP*.7*h)
	if not started:
		eye=want_eye
		look=want_look
		fov=angle
		started=true
	eye=eye.lerp(want_eye,1.-exp(-speed*dt))
	look=look.lerp(want_look,1.-exp(-(speed+3.)*dt))
	fov=lerpf(fov,angle,1.-exp(-3.*dt))
	shake=maxf(0.,shake-dt*1.9)
	shake_t+=dt*38.
	var amp:=shake*shake*.09*h
	var jolt:=Vector3(sin(shake_t*1.1),sin(shake_t*1.37+1.),0)*amp
	shove_vel+=(-260.*shove-22.*shove_vel)*dt
	shove+=shove_vel*dt
	pinch=maxf(0.,pinch-dt*5.)
	position=eye+shove*h
	if amp>0.: position+=global_transform.basis*jolt
	if position.distance_to(look)>.01: look_at(look+Vector3.UP*jolt.y*.4)
	if pinch>0.: fov-=pinch*pinch*1.1
	near=maxf(.002,.05*h)
	far=1500.

# Bodies between the eye and the fighter thin out.
func clear_view(bodies:Array,dt:float) -> void:
	for f in bodies:
		if f==hero or f.rig==null: continue
		var goal:=1.
		if f.h>hero.h*1.5:
			var chest:Vector3=hero.position+Vector3.UP*hero.h*.55
			var parts:=["knee_l","knee_r","foot_l","foot_r","hips","chest"]
			if hero.climb_on==f: parts=["knee_l","foot_l"] if hero.climb_leg>0. else ["knee_r","foot_r"]
			if hero.climb_on==f and hero.climb_s>.45: parts=["hand_l","hand_r","elbow_l","elbow_r"]
			for part in parts:
				var p:Vector3=f.rig.point(part)
				var c:=Geometry3D.get_closest_point_to_segment(p,global_position,chest)
				if c.distance_to(p)<.06*f.h and c.distance_to(chest)>.4*hero.h: goal=.35
		elif f.has_method("jaw_spot") and f!=hero.carry:
			# Long animals lie across the view more easily than a standing giant.
			var chest:Vector3=hero.position+Vector3.UP*hero.h*.55
			for part in ["hips","chest","head"]:
				var p:Vector3=f.rig.point(part)
				var c:=Geometry3D.get_closest_point_to_segment(p,global_position,chest)
				if c.distance_to(p)<.24*f.h and c.distance_to(chest)>.2*hero.h: goal=.32
		f.rig.fade=move_toward(f.rig.fade,goal,dt*3.5)
