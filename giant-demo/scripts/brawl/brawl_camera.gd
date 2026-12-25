extends Camera3D
# One fixed view, like the first duel: always the same direction and slope, so W is
# always up the screen. Nothing in a fight turns it or pulls it in. It follows the
# giant, and steps back only as the giant itself grows, which keeps the giant the
# same framed in the picture; the mouse wheel sets the distance (`zoom`).
# What stands in the way is seen through instead (world.watch, clear_view).

const PITCH := .545             # 31 degrees down
const ANGLE := 48.
const FAR := 4.8                # eye distance in body heights: the giant takes a fifth of the picture
const NEAREST := .6
const FARTHEST := 2.4

var hero
var yaw := 0.                   # view direction on the ground, 0 = looking toward -z
var room := 1.                  # chosen once per fight: further back when the rival is a colossus
var zoom := 1.
var framed := 0.                  # height the picture is framed for, trails the giant's own
var eye := Vector3.ZERO
var look := Vector3.ZERO
var shake := 0.
var shake_t := 0.
var shove := Vector3.ZERO       # a blow pushes the view a little the way it went
var shove_vel := Vector3.ZERO
var started := false
var sight := 1500.              # how far the eye sees; a city wants more

func kick(amount:float) -> void:
	shake=minf(1.,maxf(shake,amount*.7))

# A landed blow: `dir` on the ground, amount 0..1.5.
func thump(dir:Vector2,amount:float) -> void:
	shove_vel+=Vector3(dir.x,-.25,dir.y)*amount*.6

func wheel(steps:float) -> void:
	zoom=clampf(zoom*pow(1.08,steps),NEAREST,FARTHEST)

func forward() -> Vector2:
	return Vector2(-sin(yaw),-cos(yaw))

# Screen stick to ground direction.
func to_world(stick:Vector2) -> Vector2:
	var f:=forward()
	return Vector2(-f.y,f.x)*stick.x+f*stick.y

# The key that leans away from `lean`.
func key_against(lean:Vector2) -> String:
	var best:="S"
	var score:=-INF
	for k in [["W",Vector2(0,1)],["S",Vector2(0,-1)],["A",Vector2(-1,0)],["D",Vector2(1,0)]]:
		var s:float=to_world(k[1]).dot(-lean)
		if s>score:
			score=s
			best=k[0]
	return best

func follow(dt:float) -> void:
	if hero==null: return
	var h:float=hero.h
	if not started: framed=h
	framed=lerpf(framed,h,1.-exp(-1.2*dt))
	var back:=Vector3(sin(yaw)*cos(PITCH),sin(PITCH),cos(yaw)*cos(PITCH))
	var want_look:Vector3=hero.position+Vector3.UP*.55*framed
	var want_eye:=want_look+back*FAR*framed*zoom*room
	if not started:
		eye=want_eye
		look=want_look
		fov=ANGLE
		started=true
	# Eye and target move as one, so the slope never changes on the way.
	var k:=1.-exp(-11.*dt)
	eye=eye.lerp(want_eye,k)
	look=look.lerp(want_look,k)
	fov=lerpf(fov,ANGLE,1.-exp(-4.*dt))
	shake=maxf(0.,shake-dt*2.2)
	shake_t+=dt*38.
	var amp:=shake*shake*.05*h
	shove_vel+=(-260.*shove-22.*shove_vel)*dt
	shove+=shove_vel*dt
	position=eye
	if eye.distance_to(look)>.01: look_at(look)
	position+=shove*h+global_transform.basis*Vector3(sin(shake_t*1.1),sin(shake_t*1.37+1.),0)*amp
	near=maxf(.002,.05*h)
	far=sight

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
