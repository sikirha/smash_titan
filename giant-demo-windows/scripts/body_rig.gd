extends RefCounted

const Fighter = preload("res://scripts/fighter.gd")

# Each triplet is forward, height and lateral distance from the root in rig units.
const PARTS := ["head","torso","torso","legs","legs","arms","arms","arms","arms"]
const IDS := ["head","chest","hips","left_foot","right_foot","left_hand","right_hand","left_arm","right_arm"]
const STANDING := [Vector3(.10,2.66,0),Vector3(.19,1.86,0),Vector3(.06,1.11,0),Vector3(.05,.46,-.29),Vector3(-.04,.46,.29),Vector3(.18,1.32,-.64),Vector3(.18,1.32,.64),Vector3(.14,1.96,-.48),Vector3(.14,1.96,.48)]
const CROUCHED := [Vector3(.38,1.21,0),Vector3(.43,1.02,0),Vector3(-.36,.67,0),Vector3(.10,.32,-.46),Vector3(.02,.32,.46),Vector3(.47,.76,-.46),Vector3(.47,.76,.46),Vector3(.25,1.04,-.44),Vector3(.25,1.04,.44)]
const DIVING := [Vector3(1.03,1.02,0),Vector3(.38,.94,0),Vector3(-.43,.76,0),Vector3(-1.58,.54,-.26),Vector3(-1.49,.52,.26),Vector3(1.55,.85,-.31),Vector3(1.55,.85,.31),Vector3(.77,.93,-.45),Vector3(.77,.93,.45)]
const SLIDING := [Vector3(-.60,1.44,0),Vector3(-.32,1.04,0),Vector3(.04,.48,0),Vector3(1.10,.18,-.15),Vector3(.62,.25,.34),Vector3(-.20,.47,-.65),Vector3(-.20,.47,.65),Vector3(-.32,1.0,-.46),Vector3(-.32,1.0,.46)]
const RADII := [.30,.53,.40,.32,.32,.22,.22,.32,.32]

static func estimated_points(f: Fighter) -> Array[Dictionary]:
	var pose: Array = STANDING
	var upright := 0.0
	var lift := f.launch_lift+f.mount_lift
	match f.state:
		"jump":
			pose=DIVING
			upright=1.0-smoothstep(0,.20,f.action_time)
			lift+=f.jump_height
		"slide":
			pose=SLIDING
			upright=1.0-smoothstep(0,.16,f.action_time)
		"down","rise":
			pose=SLIDING if f.landing_style=="slide" else DIVING
			upright=f.recovery_fraction() if f.state=="rise" else 0.0
		_:
			pose=CROUCHED
			upright=1.0-f.brace_amount
	var facing:=f.facing
	if f.landing_style=="buck_roll" and f.grounded_target() and not f.fall_dir.is_zero_approx():
		facing=f.fall_dir.slerp(facing,f.recovery_fraction()).normalized()
	var facing3:=Vector3(facing.x,0,facing.y)
	var side3:=Vector3(facing.y,0,-facing.x)
	var result: Array[Dictionary] = []
	for i in IDS.size():
		var local: Vector3 = pose[i]
		if f.grounded_target():
			local.y=local.y*.50
		local=local.lerp(STANDING[i],upright)
		if i in [5,6] and f.state=="shove":
			var reach:=f.shove_extension(f.action_time)
			local=local.lerp(Vector3(1.43,1.73,signf(local.z)*.30),reach)
		elif i in [5,6] and f.state=="grab":
			var reach:=Fighter.grab_extension(f.action_time)
			local=local.lerp(Vector3(1.46,1.92,signf(local.z)*.40),reach)
		elif i==6 and f.state=="punch":
			local=local.lerp(Vector3(1.34,2.04,.19),smoothstep(.06,.25,f.action_time)*(1.0-smoothstep(.36,.58,f.action_time)))
		elif i==4 and f.state=="kick":
			local=local.lerp(Vector3(1.38,1.0,.18),smoothstep(.11,.35,f.action_time)*(1.0-smoothstep(.44,.78,f.action_time)))
		elif i in [6,8] and f.state=="clothesline":
			local=local.lerp(Vector3(.22,2.43,1.66 if i==6 else .87),smoothstep(0,.18,f.action_time))
		elif i==4 and f.state=="stomp":
			local=Vector3(.75,lerpf(1.30,.19,smoothstep(.23,.49,f.action_time)),.13)
		var center:=f.global_position+(facing3*local.x+Vector3.UP*local.y+side3*local.z)*f.size_factor+Vector3.UP*lift
		result.append({"center":center,"radius":RADII[i]*f.size_factor,"part":PARTS[i],"id":IDS[i]})
	# Isolated simulations can build the same articulated chains without a renderer.
	# The arena instead samples the transformed mesh attachment points every tick.
	for i in 2:
		var side:float=-1.0 if i==0 else 1.0
		var label:="left_" if i==0 else "right_"
		var shoulder:Vector3=result[7+i].center+Vector3.UP*.11*f.size_factor
		var hand:Vector3=result[5+i].center
		var hip:Vector3=result[2].center+side3*side*.25*f.size_factor
		var foot:Vector3=result[3+i].center
		var elbow:=shoulder.lerp(hand,.49)-facing3*.14*f.size_factor
		var knee:=hip.lerp(foot,.50)+facing3*lerpf(.10,.33,f.brace_amount)*f.size_factor
		_append(result,label+"shoulder",shoulder,.23,f,"arms")
		_append(result,label+"elbow",elbow,.17,f,"arms")
		_append(result,label+"forearm",elbow.lerp(hand,.55),.16,f,"arms")
		_append(result,label+"hip",hip,.21,f,"legs")
		_append(result,label+"thigh",hip.lerp(knee,.50),.20,f,"legs")
		_append(result,label+"knee",knee,.17,f,"legs")
		_append(result,label+"shin",knee.lerp(foot,.5),.15,f,"legs")
		_append(result,label+"heel",foot-facing3*.24*f.size_factor,.125,f,"legs")
		_append(result,label+"achilles",foot+(Vector3.UP*.17-facing3*.23)*f.size_factor,.115,f,"legs")
	_append(result,"back",result[1].center-facing3*.36*f.size_factor,.235,f,"torso")
	_append(result,"neck",result[0].center-Vector3.UP*.25*f.size_factor,.18,f,"head")
	_append(result,"nape",result[0].center-(Vector3.UP*.21+facing3*.24)*f.size_factor,.137,f,"head")
	return result

static func _append(out:Array[Dictionary], id:String, at:Vector3, thickness:float, f:Fighter, part:String) -> void:
	out.append({"id":id,"center":at,"radius":thickness*f.size_factor,"part":part})

static func separation(a:Array[Dictionary], b:Array[Dictionary], axis:Vector2, shift:Vector2, link:String) -> float:
	# With height fixed by the pose, two intersecting spheres bound an interval
	# along the escape axis. Walk to the far edge, then recheck the other limbs.
	var largest:=0.0
	var reach_a:float
	var center_a:Vector3
	var held:=link=="hold"
	var mounted:=link=="mount"
	var centers_b:=PackedVector3Array()
	var radii_b:=PackedFloat64Array()
	var bounds:=AABB()
	for sphere_b in b:
		if link=="reach_b" and sphere_b.part=="arms": continue
		if link=="punch_b" and sphere_b.id in ["right_hand","right_forearm","right_elbow"]: continue
		if sphere_b.part=="arms" and (held or mounted or link=="slam_b"): continue
		if link=="stomp_b" and sphere_b.id in ["right_knee","right_shin","right_ankle","right_foot"]: continue
		if mounted and sphere_b.part=="legs": continue
		var center:Vector3=sphere_b.center
		var radius:float=sphere_b.get("separation_radius",sphere_b.radius)
		var box:=AABB(center,Vector3.ZERO).grow(radius+.0001)
		bounds=box if centers_b.is_empty() else bounds.merge(box)
		centers_b.append(center)
		radii_b.append(radius)
	if centers_b.is_empty(): return 0.
	var relative_shift:=Vector3(shift.x,0,shift.y)
	for sphere_a in a:
		if link=="reach_a" and sphere_a.part=="arms": continue
		if link=="punch_a" and sphere_a.id in ["right_hand","right_forearm","right_elbow"]: continue
		if sphere_a.part=="arms" and (held or mounted or link=="slam_a"): continue
		if link=="stomp_a" and sphere_a.id in ["right_knee","right_shin","right_ankle","right_foot"]: continue
		if mounted and sphere_a.part=="legs": continue
		center_a=sphere_a.center
		reach_a=sphere_a.get("separation_radius",sphere_a.radius)
		if not bounds.grow(reach_a+.0001).has_point(center_a-relative_shift): continue
		for j in centers_b.size():
			var target:=centers_b[j]
			var radius:=reach_a+radii_b[j]
			var vertical:=target.y-center_a.y
			if absf(vertical)>=radius: continue
			var offset:=Vector2(target.x-center_a.x,target.z-center_a.z)+shift
			var planar_sq:=radius*radius-vertical*vertical
			if offset.length_squared()>=planar_sq-.00001: continue
			var sideways:=axis.cross(offset)
			var escape:=sqrt(maxf(0.,planar_sq-sideways*sideways))-axis.dot(offset)
			largest=maxf(largest,escape+.0002)
	return largest

static func shift_history(samples:Array[Dictionary],delta:Vector2) -> void:
	if samples.is_empty() or delta.is_zero_approx(): return
	var change:=Vector3(delta.x,0,delta.y)
	for i in samples.size():
		if samples[i].is_read_only(): samples[i]=samples[i].duplicate()
		samples[i].center+=change
	samples[0].root+=change

# First contact along a sphere/box relative sweep, including rounded corners.
static func box_joint_entry(offset:Vector3,direction:Vector3,half:Vector3,radius:float,limit:float) -> float:
	var travel:=0.
	for i in 12:
		var local:=offset-direction*travel
		var delta:=local-local.clamp(-half,half)
		var distance:=delta.length()
		var gap:=distance-radius
		if gap<=.0001: return travel
		var closing:=direction.dot(delta)/distance
		if closing<=.00001: return INF
		travel+=gap/closing
		if travel>limit: return INF
	return INF

