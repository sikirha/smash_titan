extends Node3D
# The drawn giant: a skinned body posed from animation clips, then bent by the
# fight itself (lean, reach, climbing hands). The rules ask it only for
# point(), climb_point(), climb_radius() and closest_climb(); a dinosaur needs
# the same four plus sync() to join a brawl (see README.md).

const MODEL_HEIGHT := 1.82
const UPPER_BONES := ["spine_01"]
const POINTS := {"head":"Head","neck":"neck_01","chest":"spine_03","hips":"pelvis","hand_l":"hand_l","hand_r":"hand_r","foot_l":"foot_l","foot_r":"foot_r","knee_l":"calf_l","knee_r":"calf_r","hip_l":"thigh_l","hip_r":"thigh_r","elbow_l":"lowerarm_l","elbow_r":"lowerarm_r","ball_l":"ball_l","ball_r":"ball_r"}
# Body lengths travelled in one loop of each walking clip.
# Measured from the planted foot, so the ground does not slip under it.
const STRIDE := {"walk":.70,"jog":3.17,"crouch_walk":.80}
const ANKLE := .0475            # height of the ankle joint above the sole
const STANCED := ["punch","kick","grab","push","hurt","teeter","lock","slam","stomp","shake","pluck","hammer","uplift","tug","coil"]
const PLANTED := ["move","brace","hurt","teeter","punch","push","grab","hold","kick","lock","cast","eat","slam","pluck","shake","stomp","win","arm","hammer","uplift","tug","coil"]

static var clips:AnimationLibrary
static var body_scene:PackedScene
static var tracks := {}          # clip -> [[bone, track], ...], pelvis track, length
static var skin_shader:Shader

var skel:Skeleton3D
var bone := {}
var rest:Array[Quaternion]=[]
var is_upper:=PackedByteArray()
var pose:Array[Quaternion]=[]    # result of the clip layer
var from_pose:Array[Quaternion]=[]
var pelvis:=Vector3.ZERO
var from_pelvis:=Vector3.ZERO
var pelvis_rest:=Vector3.ZERO
var mix_left:=0.
var mix_time:=.12
var pose_key:=""
var loop_time:=0.
var gait:=0.
var clock:=0.
var step_side:=0
var mats:Array[ShaderMaterial]=[]
var ik_weight:=0.
var fade:=1.
var beam:MeshInstance3D
var yaw:=0.
var ready_pose:=false
var who_h:=8.
var foot := [{"on":false,"at":Vector3.ZERO,"off":Vector3.ZERO,"step":0.,"from":Vector3.ZERO},{"on":false,"at":Vector3.ZERO,"off":Vector3.ZERO,"step":0.,"from":Vector3.ZERO}]
var gaiting:=false              # legs follow a walking clip
var spin_yaw:=0.                # the body winding into a low spinning kick
# What a blow does to the body: springs that bend it at the part that was hit.
var seen_blow:=0
var bend_head:=Vector2.ZERO
var bend_head_v:=Vector2.ZERO
var bend_body:=Vector2.ZERO
var bend_body_v:=Vector2.ZERO
var fold:=0.                    # doubling over a blow to the belly
var fold_v:=0.
var twist:=0.
var twist_v:=0.
var sink:=0.                    # knees giving way
var sink_v:=0.
var jar:=0.                     # shudder while the blow stands still
var drop := 0.                  # how far the shoulder is down for a charge
# Changes of footing (standing, lying, diving, hanging) melt into each other.
var ground_kind:=""
var ease_left:=0.
var ease_at:=Vector3.ZERO
var ease_turn:=Quaternion.IDENTITY
var shown:=Transform3D.IDENTITY
# Every new move starts from the pose the last one left, not from its own first frame.
var act_key:=""
var act_t:=0.
var act_left:=0.
var act_from:Array[Quaternion]=[]
var outline:ShaderMaterial      # coloured rim: can the player hurt this one right now
var outline_band:=-1
const RIM_CODE := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform vec3 ink : source_color = vec3(1.0);
uniform float width = 0.011;
void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = ink; }
"""
const RIM_INK := [Color(.24,1.,.43),Color(1.,.83,.15),Color(1.,.22,.22)]

const SKIN_CODE := """
shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool use_normal = false;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.2, 0.9, 0.8);
uniform float markings = 0.0;
uniform float flash = 0.0;
uniform float stone = 0.0;
uniform float fade = 1.0;
uniform float rough = 0.72;
uniform float wear = 0.0;
varying vec3 rest_pos;
void vertex() { rest_pos = VERTEX; }
float bayer(vec2 frag) {
	int m[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	ivec2 q = ivec2(mod(floor(frag), 4.0));
	return (float(m[q.y * 4 + q.x]) + 0.5) / 16.0;
}
void fragment() {
	if (fade < 0.99 && bayer(FRAGCOORD.xy) >= fade) discard;
	vec3 c = texture(albedo_tex, UV).rgb;
	float top = max(c.r, max(c.g, c.b));
	float sat = (top - min(c.r, min(c.g, c.b))) / max(top, 0.01);
	float cloth = wear * (1.0 - smoothstep(0.10, 0.22, sat)) * step(0.45, rest_pos.y) * step(rest_pos.y, 1.15);
	float skin = 1.0 - cloth;
	c = mix(mix(c, vec3(dot(c, vec3(0.35, 0.5, 0.15))) * 1.15, 0.55 * wear) * tint, vec3(0.16, 0.11, 0.08) * (0.6 + top), cloth);
	// Alien markings run along the limbs and spine.
	float band = abs(sin(rest_pos.y * 17.0 + sin(rest_pos.x * 9.0) * 1.4));
	float mark = smoothstep(0.965, 0.995, band) * step(0.12, abs(rest_pos.x)) * skin * markings;
	c = mix(c, vec3(0.42, 0.41, 0.39) * (0.8 + 0.4 * band), stone * 0.85);
	ALBEDO = mix(c, glow, mark * 0.6);
	EMISSION = glow * mark * 0.55 + vec3(1.0, 0.45, 0.3) * flash * 0.55;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	RIM = 0.35;
	RIM_TINT = 0.6;
	if (use_normal) NORMAL_MAP = texture(normal_tex, UV).rgb;
}
"""

func setup(tint:Color,glow:Color,hair:="Hair_Beard",hair_color:=Color("#2a2320")) -> void:
	if clips==null:
		clips=load("res://assets/brawl/clips.res")
		body_scene=load("res://assets/brawl/giant.scn")
	var body:=body_scene.instantiate()
	add_child(body)
	skel=body.get_node("Skeleton")
	for i in skel.get_bone_count():
		bone[skel.get_bone_name(i)]=i
		rest.append(skel.get_bone_rest(i).basis.get_rotation_quaternion())
	is_upper.resize(rest.size())
	for i in rest.size():
		var p:=skel.get_bone_parent(i)
		is_upper[i]=1 if skel.get_bone_name(i) in UPPER_BONES or (p>=0 and is_upper[p]==1) else 0
	pelvis_rest=skel.get_bone_rest(bone.pelvis).origin
	pose=rest.duplicate()
	from_pose=rest.duplicate()
	pelvis=pelvis_rest
	from_pelvis=pelvis_rest
	if tracks.is_empty(): _index_clips()
	if skin_shader==null:
		skin_shader=Shader.new()
		skin_shader.code=SKIN_CODE
	for mi:MeshInstance3D in skel.find_children("*","MeshInstance3D",true,false):
		if String(mi.name).begins_with("Hair_") and mi.name!=hair:
			mi.queue_free()
			continue
		var mat:=ShaderMaterial.new()
		mat.shader=skin_shader
		if mi.name=="Eyes":
			mat.set_shader_parameter("albedo_tex",load("res://assets/brawl/eye_albedo.res"))
			mat.set_shader_parameter("rough",.2)
		elif String(mi.name).begins_with("Hair") or mi.name=="Eyebrows":
			mat.set_shader_parameter("albedo_tex",load("res://assets/brawl/hair_albedo.res"))
			mat.set_shader_parameter("tint",hair_color)
		else:
			mat.set_shader_parameter("albedo_tex",load("res://assets/brawl/skin_albedo.res"))
			mat.set_shader_parameter("normal_tex",load("res://assets/brawl/skin_normal.res"))
			mat.set_shader_parameter("use_normal",true)
			mat.set_shader_parameter("tint",tint)
			mat.set_shader_parameter("glow",glow)
			mat.set_shader_parameter("markings",1.)
			mat.set_shader_parameter("wear",1.)
		mats.append(mat)
		mi.material_override=mat
		# Leans and climbs move far from the rest box.
		mi.custom_aabb=AABB(Vector3(-1.6,-1.2,-1.6),Vector3(3.2,4.2,3.2))
	beam=MeshInstance3D.new()
	var tube:=CylinderMesh.new()
	tube.top_radius=1.
	tube.bottom_radius=1.
	tube.height=1.
	tube.radial_segments=10
	beam.mesh=tube
	var hot:=StandardMaterial3D.new()
	hot.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color=Color(1.,.42,.28)
	hot.emission_enabled=true
	hot.emission=Color(1.,.5,.3)
	beam.material_override=hot
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.top_level=true
	beam.hide()
	add_child(beam)

func _index_clips() -> void:
	for name in clips.get_animation_list():
		var clip:=clips.get_animation(name)
		var list:=[]
		var hip:=-1
		for i in clip.get_track_count():
			var b:String=clip.track_get_path(i).get_concatenated_subnames()
			if not bone.has(b): continue
			if clip.track_get_type(i)==Animation.TYPE_ROTATION_3D: list.append(PackedInt32Array([bone[b],i]))
			elif b=="pelvis" and clip.track_get_type(i)==Animation.TYPE_POSITION_3D: hip=i
		tracks[name]={"list":list,"hip":hip,"length":clip.length,"clip":clip}

func _read(name:String,at:float,into:Array[Quaternion],upper_only:bool,weight:=1.) -> void:
	var info:Dictionary=tracks[name]
	var clip:Animation=info.clip
	for pair:PackedInt32Array in info.list:
		var b:=pair[0]
		if upper_only and is_upper[b]==0: continue
		var q:=clip.rotation_track_interpolate(pair[1],at)
		into[b]=q if weight>=.999 else into[b].slerp(q,weight)
	if not upper_only and info.hip>=0:
		var p:=clip.position_track_interpolate(info.hip,at)
		pelvis=p if weight>=.999 else pelvis.lerp(p,weight)

func _write() -> void:
	for i in pose.size(): skel.set_bone_pose_rotation(i,pose[i])
	skel.set_bone_pose_position(bone.pelvis,pelvis)

# --- joints for the rules ---------------------------------------------------------------------

func point(name:String) -> Vector3:
	var b:int=bone[POINTS.get(name,name)]
	var at:=skel.global_transform*skel.get_bone_global_pose(b).origin
	if name=="head": at+=skel.global_transform.basis*(skel.get_bone_global_pose(b).basis.y*.12)
	return at

# Capsules for blows that have to touch: [part, from, to, radius].
func shapes() -> Array:
	var h:=who_h
	var neck:=point("neck")
	var chest:=point("chest")
	var hips:=point("hips")
	var out:=[["head",neck.lerp(point("head"),.5),point("head"),.062*h],["chest",chest,neck,.088*h],["belly",hips,chest,.080*h]]
	for s in ["_l","_r"]:
		var knee:=point("knee"+s)
		out.append(["leg"+s,point("hip"+s).lerp(knee,.2),knee,.050*h])
		out.append(["leg"+s,knee,point("foot"+s),.038*h])
	return out

# A striking limb: [joint behind it, its far end, radius].
func limb(name:String) -> Array:
	match name:
		"arm_r": return [point("upperarm_r"),point("hand_r")+(point("hand_r")-point("elbow_r")).normalized()*.045*who_h,.040*who_h]
		"hand_l","hand_r":
			var elbow:=point("elbow"+name.right(2))
			var fist:=point(name)
			return [elbow.lerp(fist,.6),fist+(fist-elbow).normalized()*.045*who_h,.036*who_h]
		"foot_l","foot_r":
			var ankle:=point(name)
			return [point("knee"+name.right(2)).lerp(ankle,.5),ankle.lerp(point("ball"+name.right(2)),.6),.045*who_h]
		"fists":
			var both:=point("hand_l").lerp(point("hand_r"),.5)
			return [point("chest").lerp(both,.5),both,.085*who_h]
		"feet":
			var soles:=point("foot_l").lerp(point("foot_r"),.5)
			return [point("hips").lerp(soles,.6),soles,.085*who_h]
		"legs": return [point("hips"),point("foot_r"),.12*who_h]     # both shins, spread to hook
	return [point("chest"),point("head"),.075*who_h]

# Route from a foot (0) over the knee (.22) and hip (.45), up the trunk to the crown (1).
# phi 0 is the back, +-PI the front, positive toward the giant's right.
const ROUTE := [[0.,.060],[.05,.040],[.22,.050],[.44,.068],[.52,.100],[.68,.115],[.80,.110],[.86,.052],[.93,.066],[1.,.045]]

func climb_radius(s:float,_leg_:=1.) -> float:
	for i in ROUTE.size()-1:
		if s<=ROUTE[i+1][0]:
			return lerpf(ROUTE[i][1],ROUTE[i+1][1],inverse_lerp(ROUTE[i][0],ROUTE[i+1][0],s))*who_h
	return .045*who_h

func _spine_at(leg:float,s:float) -> Vector3:
	var side:="_r" if leg>0. else "_l"
	var stops:=[[0.,point("foot"+side)],[.22,point("knee"+side)],[.44,point("hip"+side)],[.52,point("hips")],[.68,point("spine_02")],[.80,point("chest").lerp(point("neck"),.7)],[.87,point("neck")],[1.,point("head")+(point("head")-point("neck")).normalized()*.035*who_h]]
	for i in stops.size()-1:
		if s<=stops[i+1][0]: return stops[i][1].lerp(stops[i+1][1],inverse_lerp(stops[i][0],stops[i+1][0],s))
	return stops[-1][1]

func climb_point(leg:float,s:float,phi:float) -> Dictionary:
	var core:=_spine_at(leg,s)
	var up:=(_spine_at(leg,minf(1.,s+.05))-_spine_at(leg,maxf(0.,s-.05))).normalized()
	var b:=skel.global_transform.basis.orthonormalized()
	if s>.47: b=(skel.global_transform.basis*skel.get_bone_global_pose(bone.spine_02).basis*skel.get_bone_global_rest(bone.spine_02).basis.inverse()).orthonormalized()
	var right:=-b.x
	var back:=-b.z
	var normal:=(back*cos(phi)+right*sin(phi))
	normal=(normal-up*normal.dot(up)).normalized()
	var r:=climb_radius(s)
	# The trunk is wider than deep.
	if s>.45 and s<.86: r*=lerpf(.80,1.25,absf(sin(phi)))
	return {"pos":core+normal*r,"normal":normal,"up":up}

func closest_climb(from:Vector3,s:float) -> Dictionary:
	var best:={"leg":1.,"phi":0.}
	var gap:=INF
	for leg in ([-1.,1.] if s<.47 else [1.]):
		for k in 12:
			var phi:=TAU*k/12.-PI
			var d:float=climb_point(leg,s,phi).pos.distance_to(from)
			if d<gap:
				gap=d
				best={"leg":leg,"phi":phi}
	return best

# --- choosing the pose --------------------------------------------------------------------------

func _base(name:String,key:String,at:float,blend:float) -> void:
	if key!=pose_key:
		from_pose=pose.duplicate()
		from_pelvis=pelvis
		mix_left=blend
		mix_time=maxf(blend,.001)
		pose_key=key
	var info:Dictionary=tracks[name]
	_read(name,fposmod(at,info.length),pose,false)

func sync(f,dt:float) -> void:
	who_h=f.h
	clock+=dt
	var own:float=dt*f.tempo if f.freeze<=0. else 0.
	loop_time+=own
	var size:float=f.h/MODEL_HEIGHT
	mix_left=maxf(0.,mix_left-dt)
	_feel(f,dt)
	drop=move_toward(drop,1. if f.charged and f.state=="move" else 0.,dt*f.tempo*6.)
	var moving:float=f.pace()
	# Clip layer ----------------------------------------------------------------------
	gaiting=false
	var gait_clip:="idle"
	if f.state in STANCED or f.prone>0. and f.state!="dive": gait_clip="stance"
	elif f.state in ["move","hold","eat","cast","brace","arm"] and moving>.12: gait_clip="crouch_walk" if f.state=="brace" else "gait"
	elif f.state=="brace": gait_clip="crouch"
	elif f.state in ["move","hold"] and _foe_near(f): gait_clip="stance"
	if f.state=="lock" or f.state=="push" and moving<.9: gait_clip="crouch"
	# Between a walk and a run the clips are mixed, and so is the length of a step.
	var run:=0.
	if gait_clip in ["gait","crouch_walk"]:
		gaiting=true
		run=0. if gait_clip=="crouch_walk" else clampf((moving-.75)*.55,0.,.8)
		var stride:float=STRIDE.crouch_walk if gait_clip=="crouch_walk" else lerpf(STRIDE.walk,STRIDE.jog,run)
		var sign_:=-1. if f.vel.dot(f.facing)<0. else 1.
		var before:=gait
		gait+=sign_*moving*own/stride
		if floorf(gait*2.-.2)!=floorf(before*2.-.2) and f.grounded():
			f.arena.note("step",f,clampf(moving,.4,2.),f.position)
	match f.state:
		"climb":
			_base("jump","climb",.2,.15)
		"leap":
			_base("jump","leap",.45,.10)
		"mount":
			_base("sit","mount",.2,.12)
		"held" when f.holder!=null and f.holder.spin>0.:
			_base("jab","swung",0.,.2)
			pose=_lying_pose()
		"held" when _stood_up(f):
			_base("jab","stance",0.,.15)
		"held","thrown":
			_base("jump","flail",loop_time*2.6,.12)
		"fall":
			# Knees go first, then the body stretches out for the ground.
			_base("jab","fall",0.,.12)
			var flat:=smoothstep(.35,.95,f.lying_amount())
			var hips:=pelvis
			var there:=_lying_pose()
			for i in pose.size(): pose[i]=pose[i].slerp(there[i],flat)
			pelvis=hips.lerp(pelvis,flat)
		"down","ko":
			_base("jab","lying",0.,.15)
			pose=_lying_pose()
		"rise":
			_base("jab","rise",0.,.3)
		"dive":
			_base("jump","dive",.3,.08)
		"ride": _base("jump","dive",.3,.10)
		"roll": _base("sit","roll",.2,.08)
		"finish": _base("jab","stance",0.,.10)
		"slide":
			_base("sit","slide",.2,.08)
		"win":
			_base("dance","win",loop_time,.3)
		_:
			match gait_clip:
				"gait":
					var phase:=fposmod(gait,1.)
					_base("walk","gait",phase*tracks.walk.length,.18)
					if run>0.: _read("jog",phase*tracks.jog.length,pose,false,run)
				"crouch_walk": _base("crouch_walk","crouch_walk",fposmod(gait,1.)*tracks.crouch_walk.length,.16)
				"stance": _base("jab","stance",0.,.12)
				_: _base(gait_clip,gait_clip,loop_time,.2)
	# Fists up while an enemy is near and nothing else is going on.
	if f.state in ["move","brace","hurt"] and moving<1.75 and _foe_near(f):
		_read("jab",0.,pose,true,.65)
	elif f.state=="mount" and f.spent: _read("jab",0.,pose,true,1.)
	elif f.state=="eat": _read("interact",.5+f.t,pose,true,.6)
	if mix_left>0.:
		var w:=1.-smoothstep(0.,1.,mix_left/mix_time)
		for i in pose.size(): pose[i]=from_pose[i].slerp(pose[i],w)
		pelvis=from_pelvis.lerp(pelvis,w)
	_write()
	_bulk(f)
	_place(f,size,dt)
	_bend(f)
	_feet(f,own)
	_hands(f,size)
	_flow(f,own)
	_look(f,dt)

# Melts the finished pose of the last move into the new one.
func _flow(f,own:float) -> void:
	var key:String=f.state+"/"+f.move_name
	if act_from.is_empty(): act_from.resize(pose.size())
	elif key!=act_key or f.t<act_t-.02:
		if not (f.state in ["held","thrown","climb"]): act_left=1.
	act_key=key
	act_t=f.t
	if act_left>0.:
		act_left=maxf(0.,act_left-own/.10)
		var k:=smoothstep(0.,1.,act_left)
		for i in pose.size():
			var now:=skel.get_bone_pose_rotation(i)
			skel.set_bone_pose_rotation(i,now.slerp(act_from[i],k))
	for i in pose.size(): act_from[i]=skel.get_bone_pose_rotation(i) if act_left<=0. or act_from[i]==Quaternion() else act_from[i]

func set_outline(band:int) -> void:
	if band==outline_band: return
	outline_band=band
	if outline==null:
		outline=ShaderMaterial.new()
		outline.shader=Shader.new()
		outline.shader.code=RIM_CODE
	if band>=0: outline.set_shader_parameter("ink",RIM_INK[band])
	for m in mats: m.next_pass=outline if band>=0 else null

# Gripped by someone of its own size, still on its feet.
func _stood_up(f) -> bool:
	return f.state=="held" and f.holder!=null and f.holder.spin<=0. and not f.holder.light_load() and not f.holder.has_method("jaw_spot")

func _foe_near(f) -> bool:
	for o in f.arena.fighters:
		if o.team!=f.team and o.alive() and o.at().distance_to(f.at())<3.5*maxf(f.h,o.h): return true
	return false

# Springs answer each new blow at the part it struck. They run a little even while
# both bodies stand frozen in the hit, so the blow reads at once.
func _feel(f,dt:float) -> void:
	if f.blow_id!=seen_blow:
		seen_blow=f.blow_id
		var b:Dictionary=f.blow
		var k:float=21.*clampf(.25+.75*b.force,.45,1.4)
		var dir:Vector2=b.dir
		var across:float=dir.dot(Vector2(-f.facing.y,f.facing.x))
		jar=clampf(b.force,.3,1.4)
		match b.part:
			"head":
				bend_head_v+=dir*k*1.15
				bend_body_v+=dir*k*.45
				twist_v-=across*k*1.2
			"chest":
				bend_body_v+=dir*k*.75
				bend_head_v-=dir*k*.45
				twist_v-=across*k*.8
				sink_v+=k*.25
			"belly":
				fold_v+=k*1.1*(1. if dir.dot(f.facing)<.3 else -.6)
				bend_head_v+=dir*k*.2
				sink_v+=k*.5
			_:
				sink_v+=k*1.1
				bend_body_v-=dir*k*.55
				fold_v+=k*.35
	var step:float=dt*f.tempo*(1. if f.freeze<=0. else .45)
	if f.freeze<=0.: jar=maxf(0.,jar-dt*6.)
	var stiff:=170.
	var drag:=15.
	bend_head_v+=(-stiff*bend_head-drag*bend_head_v)*step
	bend_head=(bend_head+bend_head_v*step).limit_length(1.1)
	bend_body_v+=(-stiff*bend_body-drag*bend_body_v)*step
	bend_body=(bend_body+bend_body_v*step).limit_length(.9)
	fold_v+=(-stiff*.6*fold-drag*fold_v)*step
	fold=clampf(fold+fold_v*step,-.7,1.2)
	twist_v+=(-stiff*twist-drag*twist_v)*step
	twist=clampf(twist+twist_v*step,-1.,1.)
	sink_v+=(-stiff*.7*sink-drag*sink_v)*step
	sink=clampf(sink+sink_v*step,-.1,1.)

func _tip(name:String,dir:Vector2,angle:float) -> void:
	_twist(name,Vector3(dir.y,0,-dir.x),angle)

func _lying_pose() -> Array[Quaternion]:
	# Arms and legs thrown out a little from the standing rest.
	var out:=rest.duplicate()
	out[bone.upperarm_l]=rest[bone.upperarm_l]*Quaternion(Vector3.RIGHT,.5)
	out[bone.upperarm_r]=rest[bone.upperarm_r]*Quaternion(Vector3.RIGHT,.4)
	out[bone.lowerarm_l]=rest[bone.lowerarm_l]*Quaternion(Vector3.RIGHT,.4)
	out[bone.calf_l]=rest[bone.calf_l]*Quaternion(Vector3.RIGHT,.35)
	pelvis=pelvis_rest
	return out

# Upper and lower weight show in the silhouette.
func _bulk(f) -> void:
	var top:float=1.+(f.upper_share-.5)*.75
	var legs:float=1.-(f.upper_share-.5)*.85
	skel.set_bone_pose_scale(bone.spine_02,Vector3(top,1.,top))
	skel.set_bone_pose_scale(bone.neck_01,Vector3(1./top,1.,1./top))
	for s in ["_l","_r"]:
		skel.set_bone_pose_scale(bone["thigh"+s],Vector3(legs,1.,legs))
		skel.set_bone_pose_scale(bone["foot"+s],Vector3.ONE*lerpf(1.,1./legs,.5))

# Where the whole body stands, leans, lies, hangs or flies.
func _place(f,size:float,dt:float) -> void:
	var own:float=dt*f.tempo if f.freeze<=0. else 0.
	var goal:float=atan2(f.facing.x,f.facing.y)
	if not ready_pose or f.state in ["dive","slide","held","thrown","climb"] or f.state=="hold" and f.spin>0.: yaw=goal
	elif own>0.: yaw=lerp_angle(yaw,goal,1.-exp(-24.*own))
	spin_yaw=0.
	if f.state=="kick" and f.move_name=="trip": spin_yaw=-_trip_angle(f)*.5*smoothstep(0.,.08,f.t)*(1.-smoothstep(.5,.74,f.t))
	var turn:=Basis(Vector3.UP,yaw+spin_yaw)
	var spot:=_footing(f,size,turn)
	var at:Vector3=spot.origin
	var b:=spot.basis
	var kind:String={"fall":"stand","down":"lie","ko":"lie","rise":"lie","climb":"climb","held":"held","thrown":"fly","dive":"dive","ride":"dive","roll":"roll","slide":"slide"}.get(f.state,"stand")
	if f.state=="held" and f.holder!=null and f.holder.spin>0.: kind="swung"
	# Falling keeps the standing pivot and ends exactly where lying begins.
	if ready_pose and kind!=ground_kind and dt>0. and shown.origin.distance_to(at)<1.3*f.h and kind!="climb":
		ease_left=1.
		ease_at=shown.origin-at
		ease_turn=(shown.basis.get_rotation_quaternion()*b.get_rotation_quaternion().inverse()).normalized()
	if kind=="climb": ease_left=0.
	ground_kind=kind
	ready_pose=true
	if ease_left>0.:
		ease_left=maxf(0.,ease_left-dt*f.tempo/.20)
		var k:=smoothstep(0.,1.,ease_left)
		at+=ease_at*k
		b=Basis(Quaternion.IDENTITY.slerp(ease_turn,k))*b
	shown=Transform3D(b,at)
	if f.freeze>0. and jar>0.: at+=shown.basis.x*sin(clock*105.)*.011*f.h*jar
	# Trodden on: pressed into the ground, and slowly round again.
	var press:=Basis.from_scale(Vector3(1.,1.-.40*smoothstep(0.,1.,f.squash),1.))
	global_transform=Transform3D(press*b.scaled(Vector3.ONE*size),at)

func _footing(f,size:float,turn:Basis) -> Transform3D:
	var at:Vector3=f.position
	var b:=turn
	if f.state=="climb" and f.climb_on!=null:
		var spot:Dictionary=f.climb_spot()
		var back:Vector3=spot.normal
		var up:Vector3=(spot.up*.85+Vector3.UP*.15).normalized()
		up=(up-back*up.dot(back)).normalized()
		b=Basis(up.cross(-back),up,-back)
		at=spot.pos+back*.085*f.h-up*.52*f.h
		# Low on a leg not much longer than its own: down on the knees around it.
		at.y=maxf(at.y,f.climb_on.position.y-.27*f.h)
		if f.climb_on.state=="shake": at+=Vector3(sin(clock*31.),cos(clock*27.),sin(clock*23.))*.05*f.h
		var hop:=smoothstep(0.,.22,f.t) if f.move_name=="" and f.climb_phase==0. else 1.
		if hop<1.:
			var start:Transform3D=f.climb_from
			return Transform3D(Basis(start.basis.orthonormalized().get_rotation_quaternion().slerp(b.get_rotation_quaternion(),hop)),start.origin.lerp(at,hop)+Vector3.UP*sin(hop*PI)*.25*f.h)
		return Transform3D(b,at)
	if f.state=="held" and f.holder!=null:
		var by=f.holder
		if by.state=="finish":
			# Tipped over backwards, head going down first.
			var k:float=smoothstep(.02,.40,by.t) if not by.spent else 1.
			b=Basis(turn.x,-2.5*k)*turn
			at+=Vector3.UP*(.50+.30*k)*f.h-b.y*.50*f.h
			return Transform3D(b,at)
		if by.spin>0.:
			# Swung by the feet: the body points away from the spinner, head low at first.
			var high:float=clampf((f.position.y-by.position.y)/f.h-.09,0.,.6)
			var out:=Vector3(by.facing.x,-high*(1.-smoothstep(.25,.9,by.spin)),by.facing.y).normalized()
			if by.hold_kind=="head": out=-out
			var side:=out.cross(Vector3.UP).normalized()
			b=Basis(side,out,side.cross(out))
		return Transform3D(b,at)
	if f.state=="thrown":
		var out:Vector3=Vector3(f.fall_dir.x,0,f.fall_dir.y)
		var roll:=Basis(out.cross(Vector3.UP).normalized(),-f.t*5.5)
		b=roll*Basis(Vector3.UP.cross(out),1.35)*turn
		at+=Vector3.UP*.35*f.h
		at-=b.y*.5*f.h
		return Transform3D(b,at)
	if f.state=="leap":
		var k:=smoothstep(0.,1.,clampf(f.t/f.leap_time,0.,1.))
		b=Basis(turn.x,.35*sin(PI*k))*turn
		return Transform3D(b,at-b.y*.52*f.h*k)
	if f.state=="mount":
		var k:=smoothstep(0.,1.,clampf(f.t/f.leap_time,0.,1.)) if not f.spent else 1.
		var both:float=0. if not f.ending else -.45*smoothstep(0.,.22,f.t)*(1.-smoothstep(.26,.38,f.t))+.55*smoothstep(.26,.38,f.t)*(1.-smoothstep(.55,.80,f.t))
		b=Basis(turn.x,.30*k+.12*_pound_down(f)+both)*turn
		# Thrown over by a buck, or leaning against it.
		if f.rocked.length()>.01: b=Basis(Vector3(f.rocked.y,0,-f.rocked.x).normalized(),.55*f.rocked.length())*b
		return Transform3D(b,at+Vector3.DOWN*.27*f.h*k)
	var amount:float=f.lying_amount()
	if amount>0.:
		var axis:=Vector3(f.fall_dir.y,0,-f.fall_dir.x)
		var flat:=Transform3D(Basis(axis,PI*.5)*turn,at+Vector3.UP*.075*f.h)
		if f.state=="rise": return _rising(f,size,turn,flat)
		b=Basis(axis,amount*PI*.5)*turn
		at+=Vector3.UP*.075*f.h*sin(amount*PI*.5)
		# Buckling knees on the way down, a bounce on landing.
		if f.state=="fall": at+=Vector3.DOWN*.10*f.h*sin(PI*clampf(amount*1.5,0.,1.))
		if f.state=="down" and f.t<.26: at+=Vector3.UP*.045*f.h*sin(PI*f.t/.26)
	elif f.state=="slide":
		var k:=smoothstep(0.,.09,f.t)
		b=Basis(turn.x,-.95*k)*turn
		at+=Vector3(f.facing.x,0,f.facing.y)*.35*f.h*k+Vector3.DOWN*.12*f.h*k
	elif f.state=="dive" and f.move_name=="smash":
		# Upright, arched back over the raised fists, then folding down with them.
		b=Basis(turn.x,lerpf(-.35,.65,smoothstep(.10,.26,f.t)))*turn
	elif f.state=="dive" and f.move_name=="dropkick":
		var k:=smoothstep(0.,.13,f.t)
		b=Basis(turn.x,-1.25*k)*turn
		at+=Vector3.UP*.30*f.h*k+Vector3(f.facing.x,0,f.facing.y)*.42*f.h*k
	elif f.state=="roll":
		# One turn over the shoulder, curled up.
		var k:=clampf(f.t/.42,0.,1.)
		b=Basis(turn.x,lerpf(1.2,TAU,smoothstep(0.,1.,k)))*turn
		at+=Vector3.UP*lerpf(.26,.50,k*k)*f.h-b.y*.50*f.h*lerpf(.75,1.,k)
	elif f.prone>0.:
		var k:=smoothstep(0.,1.,f.prone)
		b=Basis(turn.x,1.22*k)*turn
		at+=Vector3.UP*.12*f.h*k-Vector3(f.facing.x,0,f.facing.y)*.25*f.h*k
		if f.state!="dive": at.y=lerpf(at.y,f.position.y+.02*f.h,1.-k)-.16*f.h*sin(PI*k)
	else:
		var m:float=f.tilt.length()
		if m>.005:
			# Pivot on the edge of the foot the body tips over.
			var d:Vector2=f.tilt/m
			b=Basis(Vector3(d.y,0,-d.x),f.lean_angle(minf(m,1.1)))*turn
			at+=Vector3(d.x,0,d.y)*.03*f.h*m
		var run:=clampf(f.pace()/2.2,0.,1.)*(.16 if f.vel.dot(f.facing)>0. else -.08)
		run+=.10*f.rush+.10*drop
		if f.state in ["hurt","teeter"]: run=0.
		if run!=0.: b=Basis(b.x,run)*b
		var low:=.09*sink+.05*maxf(0.,fold)
		if f.state=="teeter": low+=.05
		if f.state=="tug":
			var k:=.8 if f.braced_tug() else .3
			low+=.10*k
			b=Basis(b.x,-.22*k)*b
		if f.state=="coil":
			var k:float=smoothstep(0.,.08,f.t)*(1.+.35*f.dive_charge)
			low+=.15*k
			b=Basis(b.x,.42*k)*b
		if f.state=="finish":
			var k:float=smoothstep(0.,.12,f.t) if not f.spent else 1.-smoothstep(1.12,1.42,f.t)
			if f.spent:
				low+=.20*k
				b=Basis(b.x,.60*k)*b
			else: b=Basis(b.x,-.28*k)*b
		if f.state=="brace" and f.full(): low+=.10*smoothstep(0.,.10,f.t)
		if f.state=="hammer":
			var k:=smoothstep(.10,.24,f.t)*(1.-smoothstep(.34,.52,f.t))
			low+=.22*k
			b=Basis(b.x,.35*k)*b
		if f.state=="uplift": low+=.12*(1.-smoothstep(0.,.09,f.t))-.03*sin(PI*clampf(f.t/.3,0.,1.))
		if f.state=="kick":
			if f.move_name=="trip":
				var k:=smoothstep(0.,.14,f.t)*(1.-smoothstep(.46,.74,f.t))
				low+=.19*k
				b=Basis(b.x,.22*k)*b
			else: b=Basis(b.x,-.26*_kick_out(f))*b
		at+=Vector3.DOWN*low*f.h
	return Transform3D(b,at)

# Getting up: hips stay on the ground while the chest comes up, then travel over the
# planted feet. Face down it is a push-up first.
func _rising(f,size:float,turn:Basis,flat:Transform3D) -> Transform3D:
	var k:=clampf(f.t/(f.rise_time()*f.nimble),0.,1.)
	var hips:=skel.get_bone_global_pose(bone.pelvis).origin*size
	var from:Vector3=flat*hips
	var to:Vector3=f.position+turn*hips
	var q0:=flat.basis.get_rotation_quaternion()
	var q1:=turn.get_rotation_quaternion()
	var over:float
	var high:float
	var up:float
	if f.fall_dir.dot(f.facing)>.5:
		over=smoothstep(.05,.70,k)
		high=smoothstep(.08,.95,k)
		up=smoothstep(.30,1.,k)
	else:
		over=smoothstep(.22,.82,k)
		high=smoothstep(.38,1.,k)
		up=smoothstep(0.,.42,k)
	var b:=Basis(q0.slerp(q1,up))
	# Bent forward over the knees while the weight comes onto the feet.
	b=Basis(turn.x,.75*sin(PI*smoothstep(.25,1.,k)))*b if f.fall_dir.dot(f.facing)<=.5 else b
	var p:=from.lerp(to,over)
	p.y=lerpf(from.y,to.y,high)
	return Transform3D(b,p-b*hips)

# 0..1..0 as the foot goes out and comes back.
func _kick_out(f) -> float:
	var d:Dictionary=f.data()
	return pow(clampf((f.t-d.hit*.45)/(d.hit*.60),0.,1.),1.5)*(1.-smoothstep(d.until,lerpf(d.until,d.end,.7),f.t))

# Low spin: from behind on the right (+) across the front to the left (-).
func _trip_angle(f) -> float:
	var d:Dictionary=f.data()
	return lerpf(2.1,-1.7,clampf((f.t-d.hit*.45)/(d.hit*1.05),0.,1.))

func _twist(name:String,axis_world:Vector3,angle:float) -> void:
	if absf(angle)<.001: return
	var b:int=bone[name]
	var g:=skel.get_bone_global_pose(b)
	var axis:=(skel.global_transform.basis.orthonormalized().inverse()*axis_world).normalized()
	g.basis=Basis(axis,angle)*g.basis
	_turn(b,g.basis)

# 0..1..0 as a fist comes down on whoever is sat on.
func _pound_down(f) -> float:
	if not f.spent or f.t>=.27: return 0.
	return smoothstep(.05,.12,f.t)*(1.-smoothstep(.16,.27,f.t))

# Spine and head follow the aim and the blows.
func _bend(f) -> void:
	var up:=global_transform.basis.y.normalized()
	var side:=global_transform.basis.x.normalized()
	if f.state in ["move","brace","cast"]:
		var turn:float=clampf(-f.facing.angle_to(f.look),-1.1,1.1)
		_twist("spine_01",up,turn*.4)
		_twist("spine_03",up,turn*.4)
		_twist("Head",up,turn*.25)
	# The way the blow went: head snaps, chest caves, belly folds.
	if f.state in ["move","hurt","teeter","brace","punch","kick","hold"] and f.tilt.length()>.03:
		# The trunk gives first; hips and feet come after.
		var m:float=minf(f.tilt.length(),1.)
		var d:Vector2=f.tilt/f.tilt.length()
		_tip("spine_01",d,.24*m*(1.-.5*m))
		_tip("spine_03",d,.20*m*(1.-.5*m))
		_tip("Head",d,-.28*m)
	if f.state!="climb":
		var soft:=.45 if f.lying_amount()>.5 else 1.
		if bend_body.length()>.004:
			_tip("spine_01",bend_body.normalized(),bend_body.length()*.45*soft)
			_tip("spine_03",bend_body.normalized(),bend_body.length()*.40*soft)
		if absf(fold)>.004:
			_twist("spine_01",side,fold*.55*soft)
			_twist("spine_03",side,fold*.45*soft)
		if absf(twist)>.004:
			_twist("spine_01",up,twist*.45*soft)
			_twist("Head",up,twist*.5*soft)
		if bend_head.length()>.004:
			_tip("neck_01",bend_head.normalized(),bend_head.length()*.45*soft)
			_tip("Head",bend_head.normalized(),bend_head.length()*.55*soft)
	if f.state=="punch":
		# Hips and shoulders drive the fist.
		var d:Dictionary=f.data()
		var s:=-1. if d.touch=="hand_l" else 1.
		var big:=1.5 if f.move_name=="hook" else 1.
		var wind:=smoothstep(0.,d.hit*.5,f.t)
		var go:=_punch_out(f)
		var back:=smoothstep(d.until,d.end,f.t)
		var a:=s*big*(lerpf(-.30*wind,.52,go))*(1.-back)
		_twist("spine_01",up,a*.5)
		_twist("spine_03",up,a*.5)
		# Lean in as far as the arm falls short.
		var short:float=point("upperarm"+d.touch.right(2)).distance_to(f.aim_spot)/f.h-.27
		_twist("spine_01",side,(.10+clampf(short,0.,.20)*2.2)*go*(1.-back))
		_twist("Head",up,-a*.7)
	if f.state=="kick":
		var out:=_kick_out(f)
		_twist("spine_01",up,.35*out)
		_twist("spine_02",side,.22*out)
	if f.state=="hold" and f.move_name=="knee":
		_twist("spine_01",side,-.25*_knee_up(f))
	if f.state=="slam":
		var k:=-.45*smoothstep(0.,.28,f.t)+1.35*smoothstep(.30,.44,f.t)-.9*smoothstep(.55,.86,f.t)
		_twist("spine_01",side,k*.6)
		_twist("spine_03",side,k*.4)
	if f.state=="hold" and f.move_name=="headbutt":
		var k:=-.5*smoothstep(0.,.08,f.t)+1.5*smoothstep(.08,.15,f.t)-1.*smoothstep(.2,.46,f.t)
		_twist("spine_02",side,k*.55)
		_twist("neck_01",side,k*.5)
	if f.state=="push": _twist("spine_01",side,.28)
	if f.state=="tug":
		# Weight thrown back against the tail.
		_twist("spine_01",side,(-.42 if f.braced_tug() else -.12)-.5*smoothstep(.35,.60,f.hack))
		_twist("spine_03",up,clampf(-f.facing.angle_to(f.aim_dir()),-.6,.6)*(1. if f.braced_tug() else .3))
	if f.state=="brace" and f.full():
		_twist("spine_01",side,.40)
		_twist("Head",side,.20)
	if drop>.01:
		# Shoulder down and forward, head tucked behind it, eyes still on the way.
		_twist("spine_01",up,-.55*drop)
		_twist("spine_02",side,.40*drop)
		_twist("Head",up,.40*drop)
		_twist("Head",side,-.30*drop)
	if f.state=="arm":
		_twist("spine_01",up,-.30)
		_twist("Head",up,.25)
	if f.state=="mount" and f.spent:
		var s:=1. if f.hand==0 else -1.
		_twist("spine_01",up,s*(.45*_pound_down(f)-.20*smoothstep(0.,.05,f.t)*(1.-smoothstep(.05,.12,f.t))))
		_twist("spine_03",side,.30*_pound_down(f))
	if f.state=="hammer": _twist("spine_01",side,-.35*smoothstep(0.,.12,f.t)+.95*smoothstep(.14,.24,f.t)-.6*smoothstep(.34,.52,f.t))
	if f.state=="uplift": _twist("spine_01",side,-.22*sin(PI*clampf(f.t/.42,0.,1.)))
	if f.state=="hold" and f.move_name=="face":
		var s:=1. if f.hand==0 else -1.
		_twist("spine_02",up,s*.45*_face_out(f))
	if f.state=="hold" and f.move_name=="club":
		var k:=smoothstep(0.,.14,f.t)*(1.-smoothstep(.17,.27,f.t))
		var out:=smoothstep(.17,.27,f.t)*(1.-smoothstep(.40,.60,f.t))
		_twist("spine_01",up,-.55*k+.55*out)
		_twist("spine_02",side,-.20*k+.40*out)
	if f.state=="hold" and f.spin>0.: _twist("spine_01",side,lerpf(.45,-.38,smoothstep(0.,.6,f.spin)))
	if f.state=="cast":
		match f.move_name:
			"inhale": _twist("spine_02",side,-.30*smoothstep(0.,.2,f.t))
			"roar":
				_twist("spine_02",side,-.35*smoothstep(0.,.2,f.t)+.6*smoothstep(.2,.3,f.t))
	if f.state=="shake":
		var k:float=sin(f.t*26.)*.55*(1.-smoothstep(.8,1.,f.t))
		_twist("spine_01",up,k)
		_twist("spine_03",up,k)
	if f.state=="climb" and f.move_name=="bite": _twist("neck_01",side,.7*sin(minf(f.t/.5,1.)*PI))
	if f.dizzy>0.: _twist("neck_01",Vector3(sin(clock*7.),0,cos(clock*7.)),.35*minf(1.,f.dizzy))

func _punch_out(f) -> float:
	var d:Dictionary=f.data()
	return pow(clampf((f.t-d.hit*.45)/(d.hit*.62),0.,1.),1.7)

func _face_out(f) -> float:
	return smoothstep(.03,.10,f.t)*(1.-smoothstep(.13,.23,f.t))

func _knee_up(f) -> float:
	var d:Dictionary=f.data()
	return smoothstep(d.hit*.25,d.hit,f.t)*(1.-smoothstep(d.until,d.end,f.t))-.35*sin(PI*clampf(f.t/(d.hit*.6),0.,1.))

# Feet stay where they were put. A planted foot holds its place on the ground until
# the body has moved too far, then takes a step there.
func _feet(f,own:float) -> void:
	if not (f.state in PLANTED or _stood_up(f)) or not f.grounded() or f.prone>.35:
		for m in foot:
			m.on=false
			m.off=Vector3.ZERO
			m.step=0.
		return
	var turn:=Basis(Vector3.UP,yaw)
	var ahead:=turn.z
	var ground:float=f.position.y+ANKLE*f.h
	for i in 2:
		var side:String=["_l","_r"][i]
		var m:Dictionary=foot[i]
		if i==1 and f.state in ["kick","stomp"] or i==1 and f.state=="hold" and f.move_name=="knee":
			m.on=false
			m.off=Vector3.ZERO
			m.step=0.
			continue
		var b:int=bone["foot"+side]
		var clip:=skel.get_bone_global_pose(b)
		var goal:Vector3=skel.global_transform*clip.origin
		# Under a leaning body the feet still want to be under the hips.
		var flat_goal:=Vector3(goal.x,ground,goal.z)
		if f.state in ["hurt","teeter"] and f.tilt.length()>.05:
			# Stepping under the weight that is going over, one foot further than the other.
			var out:Vector2=f.tilt.limit_length(1.)*(.20 if i==f.blow_id%2 else .07)*f.h
			flat_goal+=Vector3(out.x,0,out.y)
		var other:Dictionary=foot[1-i]
		var high:=0.
		if gaiting:
			m.step=0.
			var carries:bool=skel.get_bone_global_pose(bone["ball"+side]).origin.y<.035
			if carries:
				if not m.on: m.at=flat_goal+m.off
				m.on=true
				m.off=(m.at-flat_goal).limit_length(.17*f.h)
				m.off.y=0.
				m.at=flat_goal+m.off
			else:
				m.on=false
				m.off*=exp(-13.*own)
			goal.y=maxf(goal.y,ground)
		else:
			goal=flat_goal
			if m.step>0.:
				m.step=maxf(0.,m.step-own/.15)
				var k:=1.-smoothstep(0.,1.,m.step)
				var lead:=Vector3(f.vel.x,0,f.vel.y)*.07
				var at:Vector3=m.from.lerp(goal+lead,k)
				high=sin(PI*k)*.055*f.h
				m.off=at-goal
				m.off.y=0.
				if m.step<=0.:
					m.at=goal+m.off
					m.on=true
			else:
				if not m.on: m.at=goal+m.off
				m.on=true
				m.off=m.at-goal
				m.off.y=0.
				var far:float=m.off.length()/f.h
				if far>.45: 
					m.off=Vector3.ZERO
					m.at=goal
				elif far>.24 or far>.095 and other.step<=0.:
					m.step=1.
					m.from=m.at
		var target:Vector3=goal+m.off+Vector3.UP*high
		_leg(side,target,1.,ahead+turn.x*(.18 if i==0 else -.18))
		if not gaiting:
			# Soles stay flat however the body leans.
			var level:=skel.global_transform.basis.orthonormalized().inverse()*turn*clip.basis.orthonormalized()
			_turn(b,level)

# Two-bone reach toward a world point.
func _reach(upper:String,lower:String,tip:String,target:Vector3,pole:Vector3,weight:float) -> void:
	if weight<=.01: return
	var inv:=skel.global_transform.affine_inverse()
	var goal:=inv*target
	var hint:=(inv.basis*pole).normalized()
	var a:=skel.get_bone_global_pose(bone[upper])
	var b:=skel.get_bone_global_pose(bone[lower])
	var c:=skel.get_bone_global_pose(bone[tip])
	goal=c.origin.lerp(goal,weight)
	var l1:=a.origin.distance_to(b.origin)
	var l2:=b.origin.distance_to(c.origin)
	var line:=goal-a.origin
	var d:=clampf(line.length(),absf(l1-l2)+.01,(l1+l2)*.995)
	var dir:=line.normalized()
	var k:=(l1*l1-l2*l2+d*d)/(2.*d)
	var out:=(hint-dir*hint.dot(dir)).normalized()
	var elbow:=a.origin+dir*k+out*sqrt(maxf(0.,l1*l1-k*k))
	var q1:=Quaternion((b.origin-a.origin).normalized(),(elbow-a.origin).normalized())
	a.basis=Basis(q1)*a.basis
	_turn(bone[upper],a.basis)
	b=skel.get_bone_global_pose(bone[lower])
	c=skel.get_bone_global_pose(bone[tip])
	var q2:=Quaternion((c.origin-b.origin).normalized(),(a.origin+dir*d-b.origin).normalized())
	b.basis=Basis(q2)*b.basis
	_turn(bone[lower],b.basis)

func _arm(side:String,target:Vector3,weight:float,pole:=Vector3.ZERO) -> void:
	var out:=global_transform.basis.x.normalized()*(1. if side=="_l" else -1.)
	_reach("upperarm"+side,"lowerarm"+side,"hand"+side,target,pole if pole!=Vector3.ZERO else (out*.7-global_transform.basis.y.normalized()),weight)

func _leg(side:String,target:Vector3,weight:float,pole:=Vector3.ZERO) -> void:
	_reach("thigh"+side,"calf"+side,"foot"+side,target,pole if pole!=Vector3.ZERO else global_transform.basis.z.normalized(),weight)

func _local(f,right:float,up:float,ahead:float) -> Vector3:
	# Body-relative point in heights; right is the giant's right hand side.
	var b:=global_transform.basis.orthonormalized()
	return global_position+(-b.x*right+b.y*up+b.z*ahead)*f.h

func _hands(f,_size:float) -> void:
	var t:float=f.t
	match f.state:
		"push":
			# Palms on the other body for as long as it is within reach.
			var k:=smoothstep(.0,.05,t)
			var out:=smoothstep(.02,.13,t)
			for s in [["_l",-.09],["_r",.09]]:
				var on:Vector3=f.aim_spot-global_transform.basis.x.normalized()*s[1]*f.h-Vector3(f.facing.x,0,f.facing.y)*.05*f.h
				_arm(s[0],_local(f,s[1],.72,.14).lerp(on,out),k)
		"punch": _fists(f)
		"kick": _boot(f)
		"tug":
			if f.tail_of!=null and is_instance_valid(f.tail_of):
				var hold_at:Vector3=f.tail_of.rig.point("tail_grip")
				for s in [["_l",-.05],["_r",.05]]: _arm(s[0],hold_at-global_transform.basis.x.normalized()*s[1]*f.h,smoothstep(0.,.08,t))
		"lock":
			var foe=f.lock_with
			for s in [["_l",-.15],["_r",.15]]:
				var hand:=_local(f,s[1],.80+.02*sin(clock*17.),.30)
				# An animal is held by the head: horn in one hand, jaw in the other.
				if foe!=null and foe.has_method("grip_spot"): hand=foe.grip_spot(s[1]>0.)
				_arm(s[0],hand,1.)
			if foe!=null: _twist("spine_01",global_transform.basis.x.normalized(),.25)
		"brace" when f.full():
			# Forearms over the head, down low.
			var crown:Vector3=point("head")+Vector3.UP*.075*f.h+global_transform.basis.z.normalized()*.05*f.h
			for s in [["_l",-1.],["_r",1.]]: _arm(s[0],crown-global_transform.basis.x.normalized()*s[1]*.05*f.h,.95,global_transform.basis.z.normalized()-global_transform.basis.x.normalized()*s[1]*.8)
		"arm":
			var k:=smoothstep(0.,.12,t)
			_arm("_r",_local(f,.42,.92,.12),k,-global_transform.basis.z.normalized())
			_arm("_l",_local(f,-.13,.62,.12+.06*sin(gait*TAU)),.6*k)
		"leap":
			var goal:Vector3=f.position
			if f.leap_big!=null and is_instance_valid(f.leap_big): goal=f.leap_big.rig.climb_point(f.leap_part.leg,f.leap_part.s,f.leap_part.phi).pos
			for s in [["_l",-.09],["_r",.09]]:
				_arm(s[0],_local(f,s[1],1.02,.26).lerp(goal+global_transform.basis.x.normalized()*-s[1]*f.h+Vector3.UP*.2*f.h,smoothstep(.5,1.,t/f.leap_time)),smoothstep(0.,.1,t))
		"mount": _straddle(f)
		"hammer":
			var up_:=smoothstep(0.,.12,t)
			var down_:=smoothstep(.14,.24,t)
			var back:=smoothstep(.34,.52,t)
			for s in [["_l",-.04],["_r",.04]]:
				var high:=_local(f,s[1],1.10,.05)
				var low_:Vector3=f.aim_spot-global_transform.basis.x.normalized()*s[1]*f.h
				_arm(s[0],_local(f,s[1],.76,.17).lerp(high,up_).lerp(low_,down_).lerp(_local(f,s[1]*1.6,.78,.16),back),1.)
		"uplift":
			var k:=smoothstep(0.,.09,t)*(1.-smoothstep(.26,.42,t))
			for s in [["_l",-.12],["_r",.12]]: _arm(s[0],_local(f,s[1],lerpf(.80,1.20,k),.10),1.)
		"brace":
			for s in [["_l",-.09],["_r",.07]]: _arm(s[0],_local(f,s[1],.74,.19),.85)
		"grab":
			var k:=smoothstep(0.,.10,t)*(1.-smoothstep(.36,.58,t))
			var wide:=lerpf(.24,.08,smoothstep(.10,.30,t))
			for s in [["_l",-wide],["_r",wide]]: _arm(s[0],_local(f,s[1],.70,.40),k)
		"hold":
			_carry_hands(f)
			if f.move_name=="knee" and f.spin<=0.:
				var k:=_knee_up(f)
				var rest_at:=point("foot_r")
				var raised:=_local(f,.05,.30,.04) if k>=0. else _local(f,.09,.10,-.32)
				_leg("_r",rest_at.lerp(raised,absf(k)),1.)
		"rise": _get_up(f)
		"held":
			if f.holder!=null and f.holder.spin>0. and f.holder.hold_kind!="head" and f.holder.rig!=null:
				# Ankles in the spinner's grip, arms trailing outward.
				var grip_at:Vector3=f.holder.position+Vector3(f.holder.facing.x,0,f.holder.facing.y)*.29*f.holder.h+Vector3.UP*lerpf(.06,.60,smoothstep(0.,.5,f.holder.spin))*f.holder.h
				for s in [["_l",-1.],["_r",1.]]:
					_leg(s[0],grip_at+global_transform.basis.x.normalized()*-s[1]*.05*f.h+global_transform.basis.y.normalized()*.04*f.h,1.)
					_arm(s[0],_local(f,s[1]*(.16+.04*sin(clock*9.)),1.16,.05*sin(clock*7.+s[1])),smoothstep(.05,.5,f.holder.spin))
			elif f.holder!=null and f.holder.spin<=0. and not f.holder.light_load():
				for s in [["_l",-.12],["_r",.12]]: _arm(s[0],_local(f,s[1]+.03*sin(clock*13.),.74,.20),.7)
		"coil":
			# Arms back, ready to throw the body forward.
			var k:=smoothstep(0.,.08,t)
			for s in [["_l",-.22],["_r",.22]]: _arm(s[0],_local(f,s[1],.58,-.26),k)
		"ride":
			for s in [["_l",-1.],["_r",1.]]:
				var on:Vector3=_local(f,s[1]*.16,1.02,.16)
				if f.ride_on!=null and is_instance_valid(f.ride_on): on=f.ride_on.chest_point()-global_transform.basis.x.normalized()*s[1]*minf(.18*f.h,f.ride_on.radius())
				_arm(s[0],on,1.)
		"finish":
			if not f.spent:
				for s in [["_l",-.13],["_r",.13]]: _arm(s[0],_local(f,s[1],lerpf(.80,1.02,smoothstep(0.,.25,t)),.24),1.)
			else:
				for s in [["_l",-.12],["_r",.12]]: _arm(s[0],_local(f,s[1],.50,.36),1.-smoothstep(1.1,1.4,t))
		"roll":
			for s in [["_l",-1.],["_r",1.]]:
				_leg(s[0],_local(f,s[1]*.08,.26,.16),1.-smoothstep(.30,.42,t))
				_arm(s[0],_local(f,s[1]*.10,.48,.24),1.-smoothstep(.30,.42,t))
		"dive" when f.move_name=="smash":
			# Fists locked over the head and down on whoever is below.
			var up_:=smoothstep(0.,.10,t)
			var down_:=smoothstep(.12,.26,t)
			for s in [["_l",-.035],["_r",.035]]: _arm(s[0],_local(f,s[1],1.18,-.02).lerp(_local(f,s[1],.70,.42),down_),up_)
			for s in [["_l",-.10],["_r",.10]]: _leg(s[0],_local(f,s[1],.16,-.10),.8)
		"dive" when f.move_name=="dropkick":
			var out:=smoothstep(.05,.15,t)
			for s in [["_l",-.07],["_r",.07]]: _leg(s[0],_local(f,s[1],lerpf(.30,.0,out),lerpf(.20,.02,out)),smoothstep(0.,.05,t))
			for s in [["_l",-.30],["_r",.30]]: _arm(s[0],_local(f,s[1],.95,-.06),smoothstep(0.,.10,t))
		"dive":
			# Arms wide open, closing once there is somebody to close them on.
			var wide:=lerpf(.10,.34,smoothstep(0.,.14,t))
			for s in [["_l",-wide],["_r",wide]]: _arm(s[0],_local(f,s[1],1.06,.17),smoothstep(0.,.10,t))
		"slide":
			_leg("_r",_local(f,.05,.02,.16),1.)
			_arm("_l",_local(f,-.30,.45,-.20),.8)
		"stomp":
			var ground_goal:Vector3=f.stomp_at
			var lift_t:=.24
			if f.pinning!=null:
				var prey=f.pinning
				ground_goal=Vector3(prey.lying_spot().x,prey.position.y,prey.lying_spot().y)+Vector3.UP*.13*prey.h
			else: lift_t=.46
			var up_k:=smoothstep(0.,lift_t*.55,t)*(1.-smoothstep(lift_t*.72,lift_t,t))
			var hold_k:=1. if f.pinning!=null and f.spent else 1.-smoothstep(lift_t+.1,lift_t+.3,t)
			var foot:Vector3=ground_goal+Vector3.UP*(.05+.42*up_k)*f.h
			_leg("_r",foot,smoothstep(0.,.08,t)*hold_k)
			for s in [["_l",-.30],["_r",.28]]: _arm(s[0],_local(f,s[1],.62+.1*up_k,.05),.6)
		"slam":
			var k:=smoothstep(0.,.10,t)*(1.-smoothstep(.62,.86,t))
			var high:=lerpf(lerpf(.6,1.22,smoothstep(0.,.26,t)),.20,smoothstep(.30,.44,t))
			var ahead:=lerpf(.05,.34,smoothstep(.28,.44,t))
			for s in [["_l",-.05],["_r",.05]]: _arm(s[0],_local(f,s[1],high,ahead),k)
		"teeter":
			# Windmilling arms.
			var w:=smoothstep(0.,.12,t)
			for s in [["_l",-1.],["_r",1.]]:
				var a:float=clock*11.*f.tempo+(0. if s[1]<0. else PI*.8)
				_arm(s[0],_local(f,s[1]*(.33+.06*cos(a)),.70+.15*sin(a),.03+.13*cos(a)),w)
		"fall":
			for s in [["_l",-1.],["_r",1.]]: _arm(s[0],_local(f,s[1]*.36,.72+.05*sin(clock*13.+s[1]),.10 if f.fall_dir.dot(f.facing)<0. else .22),.75)
		"cast":
			if f.move_name=="roar":
				var k:=smoothstep(.15,.3,t)*(1.-smoothstep(.55,.75,t))
				for s in [["_l",-.36],["_r",.36]]: _arm(s[0],_local(f,s[1],.62,.05),k)
			elif f.move_name=="harden":
				for s in [["_l",.05],["_r",-.05]]: _arm(s[0],_local(f,s[1],.72,.17),smoothstep(0.,.15,t))
		"pluck":
			var k:=smoothstep(.05,.55,t)*(1.-smoothstep(.65,.85,t))
			var side:="_l" if global_transform.basis.x.dot(f.pluck_from-global_position)>0. else "_r"
			_arm(side,f.pluck_from,k)
		"climb": _climb_limbs(f)

# Fist from the guard, back, and out to the spot it was thrown at.
func _fists(f) -> void:
	var d:Dictionary=f.data()
	var hook:bool=f.move_name=="hook"
	var s:=-1. if d.touch=="hand_l" else 1.
	var side:="_l" if s<0. else "_r"
	var other:="_r" if s<0. else "_l"
	var fwd:=Vector3(f.facing.x,0,f.facing.y)
	var right:=Vector3(-f.facing.y,0,f.facing.x)
	var guard:=_local(f,s*.07,.79,.17)
	var wind:=_local(f,s*.30,.76,.04) if hook else _local(f,s*.12,.73,.03)
	var go:=_punch_out(f)
	var p:=guard.lerp(wind,smoothstep(0.,d.hit*.45,f.t)).lerp(f.aim_spot+fwd*.03*f.h,go)
	if hook: p+=right*s*.20*f.h*sin(PI*go)
	p=p.lerp(guard,smoothstep(d.until,d.end,f.t))
	_arm(side,p,1.,right*s*(1. if hook else .5)-Vector3.UP*(.15 if hook else 1.))
	_arm(other,_local(f,-s*.06,.80,.15),.9)

func _boot(f) -> void:
	var d:Dictionary=f.data()
	var t:float=f.t
	var fwd:=Vector3(f.facing.x,0,f.facing.y)
	var right:=Vector3(-f.facing.y,0,f.facing.x)
	var rest_at:=point("foot_r")
	rest_at.y=f.position.y+ANKLE*f.h
	var back:=smoothstep(d.until,d.end,t)
	var p:Vector3
	match f.move_name:
		"trip":
			var a:=_trip_angle(f)
			var reach:=clampf(Vector2(f.aim_spot.x-f.position.x,f.aim_spot.z-f.position.z).length()+.05*f.h,.36*f.h,.47*f.h)
			p=f.position+(fwd*cos(a)+right*sin(a))*reach+Vector3.UP*.075*f.h
			p=rest_at.lerp(p,smoothstep(0.,d.hit*.4,t)).lerp(rest_at,back)
			_leg("_r",p,1.,Vector3.UP+fwd*.3)
			_arm("_l",_local(f,-.30,.55,.12),.8)
			_arm("_r",_local(f,.28,.62,-.05),.8)
			return
		"boot","punt":
			var go:=_kick_out(f)
			var wind:=smoothstep(0.,d.hit*.5,t)
			var behind:Vector3=f.position+right*.07*f.h-fwd*.26*f.h+Vector3.UP*.20*f.h
			var through:Vector3=f.aim_spot+fwd*.08*f.h
			through.y=maxf(through.y,f.position.y+.05*f.h)
			p=rest_at.lerp(behind,wind).lerp(through,go)
			p.y-=.08*f.h*sin(PI*go)
			p.y=maxf(p.y,f.position.y+.045*f.h)
		_:
			var knee:=_local(f,.07,.36,.17)
			p=rest_at.lerp(knee,smoothstep(0.,d.hit*.5,t)).lerp(f.aim_spot+fwd*.02*f.h,_kick_out(f))
	p=p.lerp(rest_at,smoothstep(lerpf(d.until,d.end,.45),d.end,t))
	_leg("_r",p,1.,fwd+Vector3.UP*.5)
	var out:=_kick_out(f)
	_arm("_l",_local(f,-.10-.06*out,.78,.18+.05*out),.85)
	_arm("_r",_local(f,.14+.16*out,.70,.10-.18*out),.85)

# Kneeling over a fallen body, one fist up while the other comes down.
func _straddle(f) -> void:
	var prey=f.pinning
	var k:=smoothstep(0.,1.,clampf(f.t/f.leap_time,0.,1.)) if not f.spent else 1.
	var fwd:=Vector3(f.facing.x,0,f.facing.y)
	var right:=Vector3(-f.facing.y,0,f.facing.x)
	for s in [["_l",-1.],["_r",1.]]:
		var shin:Vector3=f.position+right*s[1]*.16*f.h-fwd*.20*f.h+Vector3.UP*.045*f.h
		_leg(s[0],point("foot"+s[0]).lerp(shin,k),1.,fwd+right*s[1]*.55-Vector3.UP*.25)
	if prey==null or not is_instance_valid(prey) or prey.rig==null or not f.spent:
		for s in [["_l",-.12],["_r",.12]]: _arm(s[0],_local(f,s[1],1.0,.18),k)
		return
	var head:Vector3=prey.rig.point("head")+Vector3.UP*.05*f.h
	if f.ending:
		var lift_:=smoothstep(0.,.22,f.t)*(1.-smoothstep(.26,.38,f.t))
		var fall_:=smoothstep(.26,.38,f.t)*(1.-smoothstep(.62,.80,f.t))
		for s in [["_l",-.035],["_r",.035]]: _arm(s[0],_local(f,s[1]*2.,.82,.16).lerp(_local(f,s[1],1.20,-.06),lift_).lerp(head-right*-s[1]*f.h,fall_),1.)
		return
	var down_:=_pound_down(f)
	var wind:=smoothstep(0.,.05,f.t)*(1.-smoothstep(.05,.12,f.t)) if f.t<.27 else 0.
	for s in [["_l",-1.],["_r",1.]]:
		var mine:bool=(s[1]>0.)==(f.hand==0)
		var guard:=_local(f,s[1]*.13,.82,.16)
		if mine: _arm(s[0],guard.lerp(_local(f,s[1]*.17,1.06,-.02),wind).lerp(head,down_),1.)
		else: _arm(s[0],guard.lerp(prey.rig.point("chest")+right*s[1]*.05*f.h+Vector3.UP*.06*f.h,.75),1.)

func _get_up(f) -> void:
	var k:=clampf(f.t/(f.rise_time()*f.nimble),0.,1.)
	var fwd:=Vector3(f.facing.x,0,f.facing.y)
	var right:=Vector3(-f.facing.y,0,f.facing.x)
	var prone_:bool=f.fall_dir.dot(f.facing)>.5
	var out:=Vector3(f.fall_dir.x,0,f.fall_dir.y)
	var base:Vector3=f.position+Vector3.UP*(ANKLE+.02*(1.-k))*f.h
	for s in [["_l",-1.],["_r",1.]]:
		_leg(s[0],base+right*s[1]*.075*f.h,1.,(fwd-Vector3.UP*.6 if prone_ else fwd+Vector3.UP*.8)+right*s[1]*.3)
		# Hands push off the ground.
		var hand:Vector3=f.position+out*(.70 if prone_ else .66)*f.h+right*s[1]*.17*f.h+Vector3.UP*.04*f.h
		_arm(s[0],hand,(1.-smoothstep(.32,.55,k)))

func _carry_hands(f) -> void:
	var load_=f.carry
	if load_==null or not is_instance_valid(load_): return
	if f.spin>0.:
		var out:=Vector3(f.facing.x,0,f.facing.y)
		var mid:Vector3=f.position+out*.30*f.h+Vector3.UP*lerpf(.30,.60,smoothstep(0.,.5,f.spin))*f.h
		if load_.has_method("held_part") and load_.rig!=null and load_.rig.has_method("shapes"):
			match load_.held_part():
				"tail": mid=load_.rig.point("tail_grip")
				"head": mid=load_.head_point()
				_:
					# Arms round the middle: one hand behind the shoulders, one at the hips.
					var there:Vector3=load_.rig.point("chest")
					var here:Vector3=load_.rig.point("hips")
					for s in [["_l",-1.],["_r",1.]]:
						var on:=there if (there-here).dot(-global_transform.basis.x*s[1])>0. else here
						_arm(s[0],_onto(load_,on.lerp((there+here)*.5,.35)-out*.1*f.h+Vector3.DOWN*.04*f.h),1.)
					return
		elif f.hold_kind=="head" and load_.has_method("take_blow"): mid=load_.head_point()
		for s in [["_l",-.03],["_r",.03]]: _arm(s[0],mid-global_transform.basis.x.normalized()*s[1]*f.h,1.)
	elif f.move_name=="club":
		var back_:=smoothstep(0.,.14,f.t)*(1.-smoothstep(.17,.27,f.t))
		var out_:=smoothstep(.17,.27,f.t)*(1.-smoothstep(.40,.60,f.t))
		for s in [["_l",-.09],["_r",.09]]:
			_arm(s[0],_local(f,s[1],.70,.24).lerp(_local(f,.20+s[1],1.08,-.10),back_).lerp(_local(f,-.10+s[1],.62,.42),out_),1.)
	elif f.move_name=="face":
		var out_:=_face_out(f)
		for s in [["_l",-1.],["_r",1.]]:
			var hold_at:Vector3=load_.head_point()+global_transform.basis.x.normalized()*-s[1]*.05*f.h if not f.light_load() else _local(f,.10,.78,.34)
			var mine:bool=(s[1]>0.)==(f.hand==0)
			if mine: _arm(s[0],_local(f,s[1]*.20,.78,.02).lerp(load_.head_point(),out_),1.)
			else: _arm(s[0],hold_at,1.)
	elif f.hold_kind=="head" and not f.light_load():
		for s in [["_l",-.06],["_r",.06]]: _arm(s[0],load_.head_point()-global_transform.basis.x.normalized()*s[1]*f.h,1.)
	elif "raised" in load_ and load_.raised>.05:
		# A house rests on both palms over the head.
		for s in [["_l",-.15],["_r",.15]]: _arm(s[0],_local(f,s[1],.74,.24).lerp(_local(f,s[1],1.10,.08),load_.raised),1.)
	elif f.light_load():
		if "food" in load_:
			for s in [["_l",-.09],["_r",.09]]: _arm(s[0],_local(f,s[1],.64,.24),1.)
		else: _arm("_r",_local(f,.10,.78,.34),1.)
	else:
		if "food" in load_:
			for s in [["_l",-.14],["_r",.14]]: _arm(s[0],_local(f,s[1],1.02,.10),1.)
		else:
			for s in [["_l",-.11],["_r",.11]]: _arm(s[0],_onto(load_,_local(f,s[1],.78,.27)),1.)

# The nearest place on the skin of a body, so that hands lie on it and not beside it.
func _onto(load_,from:Vector3) -> Vector3:
	if load_.rig==null or not load_.rig.has_method("shapes"): return from
	var best:=from
	var gap:=INF
	for s in load_.rig.shapes():
		if s[0].begins_with("leg") or s[0]=="tail": continue
		var p:=Geometry3D.get_closest_point_to_segment(from,s[1],s[2])
		var d:float=p.distance_to(from)-s[3]
		if d<gap:
			gap=d
			best=p+(from-p).normalized()*s[3]*.85
	return best

func _climb_limbs(f) -> void:
	if f.climb_on==null: return
	var big=f.climb_on
	var step:float=f.climb_phase
	var ring:float=big.rig.climb_radius(f.climb_s,f.climb_leg)
	var spread:=minf(1.1,.13*f.h/maxf(ring,.01))
	var per:float=f.h/(big.h*1.02)
	for i in 2:
		var side:="_l" if i==0 else "_r"
		var s:=-1. if i==0 else 1.
		var swing:=sin(step*PI+(0. if i==0 else PI))
		var high:float=f.climb_s+(.27+.09*swing)*per
		var grab_:Dictionary=big.rig.climb_point(f.climb_leg,clampf(high,.0,1.),f.climb_phi+s*spread)
		var goal:Vector3=grab_.pos
		if i==1 and f.move_name=="hack":
			var k:=1.-smoothstep(.0,.13,f.t)+smoothstep(.16,.27,f.t)*.4
			goal+=grab_.normal*.38*f.h*k+Vector3.UP*.1*f.h*k
		if f.climb_pull!=Vector2.ZERO: goal+=Vector3(f.climb_pull.x,0,f.climb_pull.y)*.04*f.h*sin(clock*12.)
		_arm(side,goal,1.,grab_.normal*.6-global_transform.basis.y+global_transform.basis.x*-s)
		var low:float=f.climb_s-(.23-.07*swing)*per
		var toe:Dictionary=big.rig.climb_point(f.climb_leg,clampf(low,.0,1.),f.climb_phi+s*spread*.8)
		var foot:Vector3=toe.pos+toe.normal*.03*f.h
		if low<0.: foot+=big.rig.climb_point(f.climb_leg,0.,0.).up*low*big.h
		_leg(side,foot,1.,toe.normal+global_transform.basis.x*-s*.8)

# --- surface: hit flash, stone skin, fading when it blocks the view --------------------------------

func _look(f,_dt:float) -> void:
	for m in mats:
		m.set_shader_parameter("flash",f.flash if f.grace<=0. else .5+.5*sin(clock*34.))
		m.set_shader_parameter("stone",smoothstep(0.,.3,f.harden))
		m.set_shader_parameter("fade",fade)
	beam.visible=f.beam_on
	if f.beam_on:
		var from:Vector3=point("head")+Vector3(f.facing.x,0,f.facing.y)*.06*f.h
		var line:Vector3=f.beam_end-from
		if line.length()>.01:
			var y:=line.normalized()
			var x:=y.cross(Vector3.UP).normalized()
			var r:float=.018*f.h*(1.+.25*sin(clock*60.))
			beam.global_transform=Transform3D(Basis(x*r,line,x.cross(y)*r),from+line*.5)

# Rotation only: writing whole matrices back would pile up the bulk scaling.
func _turn(b:int,goal:Basis) -> void:
	var above:=skel.get_bone_global_pose(skel.get_bone_parent(b)).basis.orthonormalized()
	skel.set_bone_pose_rotation(b,(above.inverse()*goal.orthonormalized()).get_rotation_quaternion().normalized())
