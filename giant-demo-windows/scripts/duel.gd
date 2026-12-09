extends Node

signal event(text: String)
signal shed(pos: Vector3, amount: float)
signal mass_hit(victim: Fighter, position: Vector3, lost: float, direction: Vector2)
signal weak_hit(victim:Fighter, joint:String, position:Vector3, lost:float, direction:Vector2)
signal defeated(loser: Node)
signal impact(pos: Vector3, direction: Vector2, strength: float, part: String)
signal technique(kind: String, actor: Fighter, target: Fighter)

const Fighter = preload("res://scripts/fighter.gd")
var contact_lock := 0.0
var touching := false
var walk_separation_left:=INF
var clash := false
var contest := 0.0
var remaining := 0.0
var tap_a := 0.0
var tap_b := 0.0
var rider: Fighter
var partner: Fighter
var connection := ""
var hold_axis := Vector2.ZERO
var mount_from := Vector2.ZERO
var mount_to := Vector2.ZERO
var mount_target_origin := Vector2.ZERO
var mount_duration := 0.0
var mount_seat_height := 0.0
var dismounting:Fighter
var dismount_left:=0.0
var dismount_step:=0.0
var relink_delay:=0.0
var initial_height := 0.0
var hold_clock := 0.0
var grip_radius := 0.0
var ride_joint:=""
var ride_part:=""
var giant_cling:=false
var ride_skin_local:=Vector3.ZERO
var spine_position:=-1.
var back_start:=""
var back_progress:=0.
var back_step_phase:=0.
var back_climbing:=false
var climb_tangent:=Vector3.UP
var host_jump_height:=-1.
var host_descent:=0.
var spine_landing_left:=0.
var ride_side:=0.0
var buck_strain:=0.0
var buck_angle:=0.0
var dino_buck_phase:=-1.
var dino_buck_side:=1.
var dino_buck_force:=0.
var dino_buck_wait:=0.
var dino_buck_count:=0
var buck_pose:=Vector2.ZERO
var rider_lean:=Vector2.ZERO
var rider_lean_velocity:=Vector2.ZERO
var buck_fatigue:=0.
var buck_stroke_dir:=Vector2.ZERO
var buck_stroke_length:=0.
var buck_repeat_left:=0.
var buck_tap_side:=1.
var neck_stress:=0.0
var footing_load:=0.
var last_cling_phase:=-1.
var falling_with_host:=0.0
var swing_speed := 0.0
var spin_active:=false
var spin_rate:=0.
var spin_sign:=1.
var spin_body_offset:=0.
var spin_inertia:=1.
var spin_walk:=Vector2.ZERO
var slam_windup:=-1.
var swing_lock_left:=0.
var grip_strain := 0.0
var blocked_speed:=0.0
var stretched_time:=0.0
var ride_sample_valid:=false
var ride_last_center:=Vector3.ZERO
var ride_velocity:=Vector3.ZERO
var tail_planted:=false
var tail_pull:=Vector2.ZERO
var tail_rest_span:=0.
var tail_holder_velocity:=Vector2.ZERO
var tail_turn_inertia:=0.
var dual_clinch:=false
func one_hand() -> bool:
	return connection=="hold" and (partner.mass<=rider.mass*.20 or partner.size_factor<rider.size_factor*.5)

func can_spin_monster() -> bool:
	if connection not in ["hold","ride"] or not is_instance_valid(rider) or not is_instance_valid(partner): return false
	if rider.get_meta("dinosaur",false) or not (partner.get_meta("dinosaur",false) or partner.versus_rules): return false
	if rider.eliminated() or partner.eliminated() or rider.stun_left>0. or is_instance_valid(rider.swallow_target): return false
	return partner.size_factor>=rider.size_factor*.5 and partner.mass<=rider.mass*1.25

func monster_swing_locked() -> bool:
	return connection=="hold" and (spin_active or swing_lock_left>0.)

func can_swallow() -> bool:
	if not one_hand() or partner.get_meta("test_survivor",false): return false
	if partner.arena_survival and partner.mass<=Fighter.ARENA_MIN_MASS: return false
	return partner.mass<=rider.mass*.045 and partner.size_factor<=rider.size_factor*.5

var head_grip := false
var grip_joint:=""
var grip_part:=""
var grip_root_span:=0.
var rear_grip := false
var takedown_progress := 0.0
var captive_heading_offset := PI
var swing_peak := 0.0
var previous_swing_strength := 0.0
var escape_cooldown := 0.0
var escape_effort := 0.0
var swing_direction := 0
var swing_travel := 0.0
var holder_velocity := Vector2.ZERO
var captive_velocity := Vector2.ZERO
var captive_spin:=0.0
var pivot_hand:=Vector3.ZERO
var carry_hand_index:=0

func carrying_hand() -> String:
	return "left_hand" if carry_hand_index==0 else "right_hand"

func captive_speed_at(point:Vector3) -> Vector2:
	var arm:=Vector2(point.x,point.z)-partner.planar_position()
	return captive_velocity+Vector2(-arm.y,arm.x)*captive_spin
var dive_source: Fighter
var dive_target: Fighter
var dive_window := 0.0
var dive_serial := 0
var source_serial := 0
var dive_axis := Vector2.ZERO
var first_strike := false
var follow_queued := false
var pin_clock := 0.0
var pounder: Fighter
var last_points_a: Array[Dictionary] = []
var last_points_b: Array[Dictionary] = []
var track_diver: Fighter
var track_direction := Vector2.ZERO
var track_pass := ""
var track_crossed := false
var dive_approach := {}
var combatants:Array=[]

const BodyRig = preload("res://scripts/body_rig.gd")
const GROUND_GRIP_MAX_HEIGHT:=3.02
const HEAD_FALL_MASS_RATIO:=.75

static func body_points(f: Fighter) -> Array[Dictionary]:
	if f.has_meta("joint_rig"):
		var rig:Node=f.get_meta("joint_rig")
		if is_instance_valid(rig) and rig.has_method("joint_contacts"):
			return rig.joint_contacts(f)
	return BodyRig.estimated_points(f)

static func contact_pose(f:Fighter) -> Array[Dictionary]:
	if f.has_meta("joint_rig"):
		var rig:Node=f.get_meta("joint_rig")
		if is_instance_valid(rig) and rig.has_method("contact_pose"): return rig.contact_pose(f)
	return body_points(f)

func _contact_feedback(target: Fighter, dir: Vector2, power: float, part: String) -> void:
	var height := 0.43 if part=="legs" else (2.65 if part=="head" else 1.76)
	if target.grounded_target(): height = 0.48
	var position := target.global_position + Vector3.UP * height * target.size_factor
	impact.emit(position - Vector3(dir.x,0,dir.y)*target.radius()*0.6, dir, power, part)

func environment_hit(target: Fighter, direction: Vector2, strength: float, part: String, source: Node=null, contact:Dictionary={}, projectile_mass:=18.) -> void:
	if target.grace>0.0 or target.eliminated() or strength<=0.0: return
	if source is Fighter and target.overlooks(source): return
	if direction.is_zero_approx() and contact.is_empty(): return
	var dir:=direction.normalized()
	if contact.get("carry_charge",false) and source is Fighter:
		strength*=source.attack_effect_against(target)
		if strength<=0.: return
	var load_scale:=clampf(sqrt(projectile_mass/18.),.04,2.4)
	var impulse:=clampf(strength,.08,1.6)
	var torque:= -direction if part=="legs" else direction
	if not contact.is_empty():
		# A downward hit on one side loads that side of the support polygon.
		var lever:Vector3=(contact.point-target.global_position)/target.size_factor
		torque-=Vector2(lever.x,lever.z)*float(contact.normal.y)*.60
	var torque_size:=torque.length()
	if target.state=="rise" and impulse*load_scale>.24:
		target.fall(torque,1.20,target.landing_style)
		target.record_impact(dir,part)
	elif torque_size>.02:
		var leverage:=1.15 if part=="head" else (.78 if part=="arms" else 1.0)
		target.imbalance(torque,impulse*leverage*load_scale*minf(1.35,torque_size),part)
	var speed_delta:=impulse*10.0*2.0*projectile_mass*minf(direction.length(),1.0)/(projectile_mass+maxf(target.mass,1.0))
	target.absorb_impulse(dir,speed_delta,projectile_mass,false,source)
	if contact.has("joint"):
		target.record_joint_contact(contact.joint,contact.point,contact.normal,impulse)
		impact.emit(contact.point,dir,impulse,part)
	else:
		_contact_feedback(target,dir,impulse,part)
	target.weakpoint_hit(dir,part,impulse*9.4,projectile_mass,"rock")
	var label:="물체 타격" if contact.get("weapon_contact",false) else "지형 충돌"
	event.emit(label+" · "+("하단 지지 상실" if part=="legs" else "상체 흔들림"))
	var damage:=impulse*5.0*load_scale
	if contact.get("shattered",false): damage*=3.
	_damage(target,damage,dir,false,source as Fighter,true)

func _strike_scale(striker:Fighter, target:Fighter) -> float:
	# Ordinary strikes are authored at a 100 kg reference mass. Scale both
	# bodies in a dinosaur fight; a juvenile's bite should take grams from a
	# small player, while a solid hit on a ton-sized body can shed kilograms.
	if not (striker.get_meta("dinosaur",false) or target.get_meta("dinosaur",false)): return 1.0
	return sqrt(striker.mass*target.mass)/100.0

static func throw_damage(mass_kg:float, speed_loss:float) -> float:
	var abrupt_speed:=maxf(0.,speed_loss-.80)
	return mass_kg*minf(1.,.009*abrupt_speed*abrupt_speed)

static func achilles_exposed(target:Fighter,attacker:Fighter,joint:String) -> bool:
	return joint.ends_with("_achilles") and not target.get_meta("dinosaur",false) and is_instance_valid(attacker) and target.size_factor>=1.6*attacker.size_factor

static func nape_exposed(target:Fighter,attacker:Fighter,joint:String) -> bool:
	return joint=="nape" and not target.get_meta("dinosaur",false) and is_instance_valid(attacker) and target.size_factor>=1.6*attacker.size_factor

func _weak_contact(target:Fighter,attacker:Fighter,region:Dictionary,point:Vector3,drive_speed:float) -> float:
	if drive_speed<1.35 or target.grace>0. or not is_instance_valid(attacker): return 0.
	if target.get_meta("dinosaur",false) or target.size_factor<1.6*attacker.size_factor: return 0.
	var name_id:String=region.get("id","")
	if not (achilles_exposed(target,attacker,name_id) or nape_exposed(target,attacker,name_id)):
		# Neighboring foot/head spheres overlap the tendon or nape. Resolve the
		# actual impact point on the rear skin, never the attacker's selected lock.
		var test_id:="nape" if region.get("part","")=="head" else ""
		if region.get("part","")=="legs" and name_id.contains("_"): test_id=name_id.get_slice("_",0)+"_achilles"
		if test_id.is_empty(): return 0.
		var area:=target.joint_sample(test_id)
		if area.is_empty(): return 0.
		var nearest:Vector3=area.center
		if test_id.ends_with("_achilles"):
			# The tendon continues down the back of the ankle to the heel.
			# Sample this strip on the posed leg so a low tackle can reach it.
			var heel:=target.joint_sample(test_id.get_slice("_",0)+"_heel")
			if not heel.is_empty():
				var insertion:=nearest.lerp(heel.center,.76)
				nearest=Geometry3D.get_closest_point_to_segment(point,nearest,insertion)
		if point.distance_to(nearest)>float(area.radius)+.045*target.size_factor: return 0.
		name_id=test_id
	var into:Vector2=attacker.planar_position().direction_to(target.planar_position())
	if into.dot(target.facing)<-.10: return 0.
	var nape:=name_id=="nape"
	target.record_joint_contact(name_id,point,Vector3(into.x,-.12,into.y),.72)
	var effort:=clampf(drive_speed/Fighter.TOP_SPEED,.20,1.35)
	if nape:
		target.stun_left=maxf(target.stun_left,.22+.44*effort)
		target.stun_span=maxf(target.stun_span,target.stun_left)
	return minf(target.mass*(.08 if nape else .065),attacker.mass*(.95 if nape else .70))*effort

func _damage(who: Fighter, hit: float, dir: Vector2, critical:=false, striker:Fighter=null, environment:=false, crushed:=false, weak:=false) -> void:
	var already_out := who.eliminated()
	var struck_joint:=who.contact_joint
	if striker!=null and not environment: hit*=_strike_scale(striker,who)
	var center:=who.global_position+Vector3.UP*who.size_factor*(.43 if who.grounded_target() else 1.45)
	if who.contact_age<.055 and who.contact_world.distance_to(who.global_position)<4.6*who.size_factor:
		center=who.contact_world
	if not critical and not who.get_meta("dinosaur",false) and who.finisher_floor<=0.0 and hit<who.mass*.5:
		hit*=lerpf(.40,1.0,smoothstep(.03,.65,who.mass/who.start_mass))
	var lost := who.lose_mass(hit,crushed)
	if lost > 0.0:
		# A thrown rock can be resolved by the same duel node as the
		# occupied mount. Use the actual recipient, not the active pair.
		var owner=who.link_owner
		if is_instance_valid(owner) and (environment or owner!=self):
			if owner.connection=="ride" and owner.attachment_security()>=1.25:
				owner._load_ride_on_hit(who,dir,striker,lost)
			elif owner.connection in ["mount","ride","head_fall"] or owner.dual_clinch:
				owner._interrupt_link(who,dir,striker,lost)
			elif owner.connection=="hold":
				owner._load_grip_on_hit(who,dir,striker,lost)
		elif who.state=="pound" and not is_instance_valid(owner):
			who.enter_action("recover")
		mass_hit.emit(who,center,lost,dir)
		if weak: weak_hit.emit(who,struck_joint,center,lost,dir)
		shed.emit(center,lost*.5)
	if not already_out and who.eliminated():
		event.emit("몸을 지탱할 질량이 남지 않았다")
		defeated.emit(who)

func _fall(who: Fighter, direction: Vector2, duration: float = 2.65) -> void:
	who.fall(direction, duration)

func _score(who: Fighter, dir: Vector2) -> float:
	return who.move_speed * maxf(0.0, who.facing.dot(dir))

static func crushable_size(big:Fighter,small:Fighter) -> bool:
	return small.mass>0. and big.mass>=5.*small.mass and big.size_factor>=1.65*small.size_factor and not small.get_meta("test_survivor",false) and not small.overlooks(big)

func _crush(big:Fighter,small:Fighter,dir:Vector2,point:Vector3) -> void:
	if big.state=="jump" or (big.state=="down" and big.landing_style=="dive" and big.action_time<=.22):
		big.jump_miss_target=null
		big.jump_miss_offset=-INF
	if is_instance_valid(small.link_owner): small.link_owner._release()
	small.contact_world=point
	small.contact_age=0.
	technique.emit("crush",big,small)
	if small.scaled_world and big.scaled_world:
		# Prologue: being stepped on hurts but is survivable, and the foot that
		# came down on a lump rolls off it. The bigger the lump, the worse it rocks.
		var lump:=clampf(small.size_factor/maxf(.01,big.size_factor),0.,1.)
		var roll:=big.facing.rotated(rng_roll.randf_range(-1.1,1.1))
		big.imbalance(roll,.30+.9*sqrt(lump),"legs")
		big.record_joint_contact("left_foot" if rng_roll.randf()<.5 else "right_foot",point,Vector3(roll.x,0,roll.y),.9)
		event.emit("밟혔다 · 하지만 밟은 쪽도 이물질에 발이 꺾여 휘청여.")
		_damage(small,small.mass*.30,dir,false)
		small.fall(dir)
		small._start_escape_grace()
		return
	event.emit("체급 압도 · 1 kg으로 줄어들었어." if small.arena_survival else "체급 압도 · 질량 파편으로 흩어졌어.")
	_damage(small,small.mass,dir,true,null,false,true)

func _kick_away(actor:Fighter,body:Fighter,axis:Vector2,speed:float) -> void:
	if is_instance_valid(body.link_owner): body.link_owner._release()
	var relative_mass:=actor.mass/(actor.mass+body.mass)
	var launch_speed:=clampf((7.8+.52*speed)*relative_mass+maxf(0.,actor.drive.dot(axis))*.38,8.,15.)
	body.enter_action("launched")
	body.fatal_kick_flight=true
	body.throw_source=actor
	body.impulse_source=actor
	body.throw_spin=3.4*signf(actor.facing.cross(body.planar_position()-actor.planar_position())+.001)
	body.fall_dir=axis
	body.launch_start_height=body.jump_height+body.mount_lift+body.launch_lift
	body.launch_lift=body.launch_start_height
	body.jump_height=0.
	body.mount_lift=0.
	body.launch_duration=clampf(.52+.014*launch_speed,.62,.76)
	body.launch_peak=.78+.15*actor.size_factor
	body.launch_knockdown=true
	body.drive=Vector2.ZERO
	body.move_speed=0.
	body.recoil=axis*launch_speed
	technique.emit("kick",actor,body)

# Use closing body speed for ordinary brushes. The outside shoulder can move
# several times faster than the pelvis when two walkers turn past each other.
func _walking_contact(a:Fighter,b:Fighter,axis:Vector2,hit:Dictionary) -> bool:
	if a.state not in ["idle","run","brake","brace"] or b.state not in ["idle","run","brake","brace"]: return false
	if minf(a.size_factor,b.size_factor)<.78*maxf(a.size_factor,b.size_factor): return false
	var approach_a:=a.drive.dot(axis)
	var approach_b:=b.drive.dot(-axis)
	var closing:=maxf(0.,approach_a+approach_b)
	if closing>2.9 or (a.shoulder_in_line(axis) and approach_a>2.9) or (b.shoulder_in_line(-axis) and approach_b>2.9): return false
	var push:=maxf(0.,minf(closing*.55,1.30)-maxf(0.,(b.recoil-a.recoil).dot(axis)))
	var a_share:=b.mass/(a.mass+b.mass)
	a.recoil-=axis*push*a_share
	b.recoil+=axis*push*(1.-a_share)
	a.tilt_velocity-=axis*push*a_share*.28
	b.tilt_velocity+=axis*push*(1.-a_share)*.28
	if push>.18:
		a.record_joint_contact(hit.a.id,hit.point,-hit.normal,.11*push*a_share)
		b.record_joint_contact(hit.b.id,hit.point,hit.normal,.11*push*(1.-a_share))
	return true

func stabilize(a: Fighter, b: Fighter) -> bool:
	if a.eliminated() or b.eliminated(): return false
	if a.fatal_kick_flight or b.fatal_kick_flight: return false
	# The hand opens at a real contact point. A departing projectile
	# clears its thrower through flight instead of a second overlap shove.
	if (a.state=="launched" and a.throw_source==b) or (b.state=="launched" and b.throw_source==a): return false
	if walk_separation_left<=.00001: return false
	# Sitting astride the other fighter requires horizontal overlap. The
	# mount trajectory sets the vertical clearance for this pair.
	if connection in ["mount","ride","head_fall"] and a.link_owner==self and b.link_owner==self: return false
	# The carry constraint already places the gripping palm on the limb.
	# Separating these two roots again would tear that contact apart.
	if connection=="hold" and is_instance_valid(rider) and (one_hand() or spin_active or rider.swallow_target==partner): return false
	var delta:=b.planar_position()-a.planar_position()
	if delta.length_squared()>pow(2.45*(a.size_factor+b.size_factor),2): return false
	var axis:=delta.normalized() if delta.length_squared()>.00001 else a.facing
	# A planted host or a seated rider stays anchored through a visitor's
	# overlap correction. Actual blows can still break the seat.
	var anchor_a:bool=a.overlooks(b) or (a.grounded_target() and not b.grounded_target()) or (a.link_owner!=null and a.link_owner!=self and a.link_owner.connection in ["mount","ride"] and a.link_owner.rider==a)
	var anchor_b:bool=b.overlooks(a) or (b.grounded_target() and not a.grounded_target()) or (b.link_owner!=null and b.link_owner!=self and b.link_owner.connection in ["mount","ride"] and b.link_owner.rider==b)
	if anchor_a and anchor_b: return false
	var samples_a:=contact_pose(a)
	var samples_b:=contact_pose(b)
	var linked:=a.link_owner==self and b.link_owner==self
	var contact_mode:=connection if linked else ""
	if contact_mode=="hold":
		# A knee in a clinch must be allowed to enter its strike window.
		# Keep torso/head/other leg solid, just as for a standing stomp.
		if a.held_strike=="kick": samples_a=samples_a.filter(func(p): return p.id not in ["right_knee","right_shin","right_ankle","right_foot"])
		if b.held_strike=="kick": samples_b=samples_b.filter(func(p): return p.id not in ["right_knee","right_shin","right_ankle","right_foot"])
	if a.state=="pound" and a.slam_target==b: contact_mode="slam_a"
	elif b.state=="pound" and b.slam_target==a: contact_mode="slam_b"
	elif a.state=="stomp" and a.slam_target==b: contact_mode="stomp_a"
	elif b.state=="stomp" and b.slam_target==a: contact_mode="stomp_b"
	elif a.state=="punch": contact_mode="punch_a"
	elif b.state=="punch": contact_mode="punch_b"
	elif a.state=="grab" and (a.grab_target==b or a.grab_target==null): contact_mode="reach_a"
	elif b.state=="grab" and (b.grab_target==a or b.grab_target==null): contact_mode="reach_b"
	# A planted body takes up less displacement than a light incoming one.
	var weight_a:=b.mass/maxf(a.mass+b.mass,1.0)
	if anchor_a: weight_a=0.0
	if anchor_b: weight_a=1.0
	var shift_a:=Vector2.ZERO
	var shift_b:=Vector2.ZERO
	for iteration in 3:
		var apart:=BodyRig.separation(samples_a,samples_b,axis,shift_b-shift_a,contact_mode)
		apart=minf(apart,walk_separation_left)
		# Take a step off the grounded fighter over several frames. Other
		# pairs can call stabilize again this tick, so share one step budget.
		if dismount_left>0.: apart=minf(apart,dismount_step)
		if apart<.001: break
		var origin_a:=a.planar_position()
		var origin_b:=b.planar_position()
		a.nudge(-axis*apart*weight_a)
		b.nudge(axis*apart*(1.0-weight_a))
		var moved_a:=origin_a.distance_to(a.planar_position())
		var moved_b:=origin_b.distance_to(b.planar_position())
		var still_needed:=apart-moved_a-moved_b
		# If terrain stopped one giant, take up the remaining space on the free side.
		if still_needed>.002:
			if moved_a+.001<apart*weight_a:
				if not anchor_b: b.nudge(axis*still_needed)
			elif not anchor_a: a.nudge(-axis*still_needed)
		var step_a:=a.planar_position()-origin_a
		var step_b:=b.planar_position()-origin_b
		walk_separation_left=maxf(0.,walk_separation_left-step_a.length()-step_b.length())
		if dismount_left>0.: dismount_step=maxf(0.,dismount_step-step_a.length()-step_b.length())
		shift_a+=step_a
		shift_b+=step_b
		if (step_b-step_a).dot(axis)<.001: break
	# Constraint correction is not arm velocity in the next combat sample.
	BodyRig.shift_history(last_points_a,shift_a)
	BodyRig.shift_history(last_points_b,shift_b)
	return shift_a!=Vector2.ZERO or shift_b!=Vector2.ZERO

func _block_contact(attacker:Fighter,defender:Fighter,kind:String,limb:Dictionary,received:Dictionary,point:Vector3,direction:Vector2,speed:float) -> bool:
	if not defender.guarding() or attacker.grace>0. or crushable_size(attacker,defender): return false
	var axis:=direction.normalized()
	var share:=defender.mass/maxf(.01,attacker.mass+defender.mass)
	var impulse:=clampf(speed*.30,.45,3.8)
	defender.recoil+=axis*impulse*(1.-share)*.25
	defender.record_impact(axis,received.part)
	defender.record_joint_contact(received.id,point,Vector3(axis.x,0.,axis.y),.36)
	attacker.recoil-=axis*impulse*share
	attacker.impulse_source=defender
	if kind=="kick":
		attacker.hand_spent=true
		attacker.queued_strike=""
		attacker.record_joint_contact(limb.id,point,Vector3(-axis.x,.12,-axis.y),.65)
		_damage(attacker,attacker.mass*clampf((.035+.008*speed)*share,.018,.085),-axis,false,defender,true)
		if not attacker.eliminated() and attacker.grace<=0.:
			attacker.enter_action("stagger")
			attacker.stun_left=maxf(attacker.stun_left,clampf(.47+.78*share+.025*speed,.58,1.45))
			attacker.stun_span=maxf(attacker.stun_span,attacker.stun_left)
	elif kind=="slide":
		attacker.special_hit=true
		attacker.slide_contact_time=attacker.action_time
		attacker.move_speed*=.43
	elif kind=="jump":
		attacker.special_hit=true
		attacker.move_speed*=.63
	else:
		attacker.spend_charge()
		attacker.move_speed*=.62
	impact.emit(point,axis,.56,received.part)
	technique.emit("crouch_block",defender,attacker)
	touching=true
	contact_lock=.46
	return true

func _hit(attacker: Fighter, defender: Fighter, axis: Vector2, hit: Dictionary, attacker_is_a: bool) -> void:
	var struck:Dictionary=hit.b if attacker_is_a else hit.a
	var striking:Dictionary=hit.a if attacker_is_a else hit.b
	var point:Vector3=hit.point
	var part:String=struck.part
	var normal:Vector3=hit.normal if attacker_is_a else -hit.normal
	var sideways:=Vector2(normal.x,normal.z)
	if sideways.length_squared()<.01: return
	var direction:=sideways.normalized()
	var local_velocity:Vector3=hit.va-hit.vb if attacker_is_a else hit.vb-hit.va
	# A passing wrist can graze a shoulder while the roots approach at full speed.
	# Only velocity into the sampled surface drives the bounce.
	var closing:=clampf(local_velocity.dot(normal),0.0,14.0)
	if closing<.65: return
	var speed := attacker.move_speed
	if attacker.shoulder_in_line(axis) and _block_contact(attacker,defender,"shoulder",striking,struck,point,axis,closing): return
	var effect:=attacker.attack_effect_against(defender)
	var relative := attacker.mass/maxf(1.0,defender.mass)
	var approach := clampf(closing/Fighter.TOP_SPEED,.0,1.25)
	var incidence:=clampf(closing/maxf(speed,.65),.0,1.0)
	var braced := defender.brace_amount*clampf((defender.facing.dot(-direction)-.2)/.6,0.0,1.0)
	var severity := (.18+.76*approach)*sqrt(relative)*(1.0-.50*braced)
	var loss := (2.0*incidence+6.0*approach)*clampf(relative,.35,2.5)*(1.0-.28*braced)
	if part=="legs":
		var height:=clampf((point.y-defender.global_position.y)/defender.size_factor,.0,1.5)
		# Knocking a leg out from under a body still depends on how much body hits it:
		# a much lighter runner rocks the leg hard, but one bump rarely fells it alone.
		var footing:=clampf(.35+.9*sqrt(relative),.35,1.0)
		severity+=(.72-.16*height)*approach*(1.0-braced)*footing
	elif part=="arms":
		severity*=.80
		loss*=.83
	elif part=="head":
		severity*=1.12
	var charged:=attacker.shoulder_in_line(axis) and incidence>=.46
	if charged:
		loss*=Fighter.CHARGE_DAMAGE
		severity*=Fighter.CHARGE_IMPULSE
		attacker.spend_charge()
	var transfer:=clampf(1.9*incidence+closing*.97,.25,13.0)*(Fighter.CHARGE_IMPULSE if charged else 1.0)
	var total:=attacker.mass+defender.mass
	attacker.move_speed*=1.0-.65*incidence
	defender.move_speed*=1.0-.45*incidence*effect
	var sway:=maxf(effect,.6 if attacker.attack_ratio_against(defender)>0. else 0.)
	if sway>0.0: defender.imbalance(-direction if part=="legs" else direction,severity*sway,part)
	attacker.record_impact(-direction,"recoil")
	if relative<.62:
		attacker.imbalance(-direction,approach*clampf(.8/relative,.9,2.1),"torso")
	attacker.record_joint_contact(striking.id,point,-normal,clampf(transfer*defender.mass/total*.20,.10,1.6))
	if sway>0.0: defender.record_joint_contact(struck.id,point,normal,severity*sway)
	attacker.absorb_impulse(-direction,transfer*defender.mass/total,defender.mass,false,attacker)
	defender.absorb_impulse(direction,transfer*attacker.mass/total*(1.0-.22*braced)*effect,attacker.mass,false,attacker)
	defender.weakpoint_hit(direction,part,closing*effect,attacker.mass,"shoulder")
	if effect>0.0: technique.emit("shoulder",attacker,defender)
	if charged and effect==1.0: technique.emit("shoulder_charge",attacker,defender)
	if braced>.55: technique.emit("brace_block",defender,attacker)
	impact.emit(point,direction,clampf(severity,.14,1.5),part)
	var weak:=_weak_contact(defender,attacker,struck,point,closing)
	_damage(defender,loss*effect+weak,direction,false,attacker,false,false,weak>0.)
	if weak>0.: event.emit("돌격으로 약점을 맞혔어.")
	elif effect==0.0: event.emit("몸이 튕겨 나왔어 · 상대가 돌격을 버텼어.")
	else: event.emit("낮은 자세로 충격 분산" if braced>.55 else ("어깨 돌격 · 추가 충격" if charged else "몸통 충돌 · 양쪽에 반동"))

func _begin_clash(a: Fighter, b: Fighter, axis: Vector2) -> void:
	clash = true
	remaining = 3.0
	contest = clampf((_score(a, axis) - _score(b, -axis)) / Fighter.TOP_SPEED * 0.55, -0.60, 0.60)
	for p: Fighter in [a, b]:
		p.state = "clash"
		p.move_speed = 0.0
		p.drive = Vector2.ZERO
		p.recoil = Vector2.ZERO
		p.tilt_velocity = Vector2.ZERO
		p.clash_time_left = remaining
	tap_a = 0.0
	tap_b = 0.0
	a.clash_meter = contest
	b.clash_meter = -contest
	event.emit("힘겨루기 · 좌클릭을 반복해 밀어내기")

func _contest(dt: float, a: Fighter, b: Fighter, ia: Dictionary, ib: Dictionary, axis: Vector2) -> void:
	remaining = maxf(0.0, remaining - dt)
	var pair_mass := maxf(1.0, a.mass + b.mass)
	contest += dt * (a.mass - b.mass) / pair_mass * 1.1
	tap_a = maxf(0.0, tap_a - dt)
	tap_b = maxf(0.0, tap_b - dt)
	if ia.get("act", false) and tap_a <= 0.0:
		contest += 0.095 * clampf(a.mass * 2.0 / pair_mass, 0.6, 1.5)
		tap_a = 0.13
	if ib.get("act", false) and tap_b <= 0.0:
		contest -= 0.095 * clampf(b.mass * 2.0 / pair_mass, 0.6, 1.5)
		tap_b = 0.13
	a.clash_time_left = remaining
	b.clash_time_left = remaining
	a.clash_meter = clampf(contest, -1.0, 1.0)
	b.clash_meter = -a.clash_meter
	a.lean = axis * (0.48 - 0.24 * a.clash_meter)
	b.lean = -axis * (0.48 + 0.24 * a.clash_meter)
	var step := axis * contest * dt * 0.45
	a.nudge(step)
	b.nudge(step)
	if absf(contest) < 1.0 and remaining > 0.0:
		return
	clash = false
	contact_lock = 0.65
	for p: Fighter in [a,b]:
		p.state = "idle"
		p.clash_time_left = 0.0
		p.clash_meter = 0.0
		p.lean = Vector2.ZERO
	if absf(contest) >= 1.0:
		var loser: Fighter = b if contest > 0.0 else a
		var dir := axis if contest > 0.0 else -axis
		_fall(loser,dir)
		loser.recoil = dir * 2.3
		loser.impulse_source=a if loser==b else b
		_damage(loser,8.0,dir,false,a if loser==b else b)
		technique.emit("clash_win",a if loser==b else b,loser)
		event.emit("힘겨루기 승부 · 넘어진 상대 곁에서 좌클릭으로 파운딩")
	else:
		a.recoil = -axis * 3.6
		b.recoil = axis * 3.6
		a.impulse_source=b
		b.impulse_source=a
		event.emit("힘겨루기 무승부 · 서로 밀려났다")


func _claim(kind: String, actor: Fighter, target: Fighter, axis: Vector2) -> void:
	dismounting=null
	dismount_left=0.
	spin_active=false
	spin_rate=0.
	swing_lock_left=0.
	last_points_a.clear()
	last_points_b.clear()
	track_diver=null
	connection=kind
	spine_position=-1.
	back_start=""
	back_progress=0.
	back_step_phase=0.
	back_climbing=false
	host_jump_height=-1.
	host_descent=0.
	spine_landing_left=0.
	slam_windup=-1.
	giant_cling=false
	dual_clinch=false
	grip_joint=""
	grip_part=""
	blocked_speed=0.
	stretched_time=0.
	ride_sample_valid=false
	ride_velocity=Vector3.ZERO
	tail_planted=false
	tail_pull=Vector2.ZERO
	tail_rest_span=0.
	tail_holder_velocity=Vector2.ZERO
	tail_turn_inertia=0.
	neck_stress=0.
	footing_load=0.
	last_cling_phase=-1.
	buck_strain=0.
	buck_angle=0.
	dino_buck_phase=-1.
	dino_buck_force=0.
	dino_buck_wait=.78
	dino_buck_count=0
	buck_pose=Vector2.ZERO
	rider_lean=Vector2.ZERO
	rider_lean_velocity=Vector2.ZERO
	buck_fatigue=0.
	buck_stroke_dir=Vector2.ZERO
	buck_stroke_length=0.
	buck_repeat_left=0.
	buck_tap_side=1.
	falling_with_host=0.
	head_grip=false
	rear_grip=false
	takedown_progress=0.0
	escape_cooldown=0.0
	escape_effort=0.0
	rider=actor
	partner=target
	rider.link_owner=self
	partner.link_owner=self
	hold_axis=axis
	hold_clock=0.0
	first_strike=false
	follow_queued=false
	for body: Fighter in [rider,partner]:
		body.drive=Vector2.ZERO
		body.move_speed=0.0
	rider.facing=axis
	rider.recoil=Vector2.ZERO
	partner.recoil*=.20

func _release(changing_seat:=false) -> void:
	slam_windup=-1.
	spin_active=false
	spin_rate=0.
	swing_lock_left=0.
	if is_instance_valid(rider) and rider.swallow_target!=null and rider.swallow_target==partner:
		rider.cancel_swallow()
	if not changing_seat and connection=="ride" and is_instance_valid(rider) and rider.state in ["mounted","pound"]:
		# Transfer the current seat height into a real falling arc.
		var lifted:=rider.mount_lift
		rider.enter_action("launched")
		rider.launch_start_height=lifted
		rider.launch_lift=lifted
		rider.launch_duration=clampf(.25+lifted*.11,.28,.88)
		rider.launch_peak=0.
		rider.launch_knockdown=lifted>1.5*rider.size_factor
		if giant_cling and lifted>.8*rider.size_factor: rider.throw_source=partner
		rider.fall_dir=rider.facing.orthogonal()*(1. if ride_side>=0. else -1.)
		if ride_part=="tail": rider.recoil+=tail_holder_velocity
		elif is_instance_valid(partner): rider.recoil+=partner.drive+partner.recoil
		if lifted<.12*rider.size_factor:
			rider.enter_action("recover")
			rider.launch_lift=0.
		dismounting=rider
		dismount_left=.32
		dismount_step=.055*rider.size_factor
		rider.mount_lift=0.
		rider.slam_target=null
	if connection=="mount" and is_instance_valid(rider) and rider.state in ["mount","mounted","pound"]:
		dismounting=rider
		dismount_left=.36
		dismount_step=.055*rider.size_factor
	dual_clinch=false
	if is_instance_valid(partner) and partner.link_owner==self:
		partner.end_finisher()
		partner.remove_ground_load(rider)
	if is_instance_valid(rider) and rider.slam_target==partner: rider.slam_target=null
	follow_queued=false
	first_strike=false
	dive_source=null
	dive_target=null
	pin_clock=0.
	head_grip=false
	rear_grip=false
	takedown_progress=0.0
	escape_effort=0.0
	escape_cooldown=0.0
	grip_strain=0.0
	last_points_a.clear()
	last_points_b.clear()
	for body: Fighter in [rider,partner]:
		if body==null or body.link_owner!=self: continue
		body.link_owner=null
		body.held_strike=""
		body.queued_held_strike=""
		if body!=dismounting: body.mount_lift=0.0
		if body.state in ["holding","held","throwing","caught","mount","mounted","pound"]:
			body.enter_action("recover")
			body.launch_lift=0.0
	rider=null
	partner=null
	connection=""
	pounder=null

func _interrupt_link(hit_body:Fighter, dir:Vector2, source:Fighter, loss:float) -> void:
	var seated:=rider
	var lower:=partner
	var dislodged:=connection in ["mount","ride"]
	if not is_instance_valid(seated) or not is_instance_valid(lower): return
	var incoming:=seated.recoil
	if hit_body==lower and dislodged:
		incoming+=(lower.drive+lower.recoil-seated.recoil)*clampf(lower.mass/(seated.mass+lower.mass),.12,.75)
	_release()
	if dislodged and not seated.eliminated() and seated.grace<=0.:
		seated.recoil=incoming.limit_length(13.5)
		if source!=null: seated.impulse_source=source
	relink_delay=.48
	contact_lock=maxf(contact_lock,.32)
	technique.emit("pin_interrupt" if dislodged else "clinch_interrupt",source,hit_body)
	event.emit("외부 타격에 올라타기가 풀렸어." if dislodged else "외부 타격에 맞잡기가 풀렸어.")

static func _grip_purchase(part:String, joint:String) -> float:
	if part=="tail":
		if joint=="tail_tip": return 1.48
		return clampf(2.05-.11*joint.get_slice("_",1).to_int(),1.52,2.05)
	if part=="arms":
		return .87 if joint.ends_with("hand") else 1.14
	if part=="legs":
		return .88 if joint.ends_with("foot") else 1.10
	return 1.08 if part=="head" else 1.0

static func _behind_target(actor:Fighter, target:Fighter) -> bool:
	return target.facing.dot(actor.planar_position().direction_to(target.planar_position()))>.50

func attachment_security() -> float:
	if connection=="mount": return 1.92 if rear_grip and partner.versus_rules else 1.
	if connection not in ["hold","ride"] or not is_instance_valid(rider) or not is_instance_valid(partner): return 1.
	var part:=ride_part if connection=="ride" else grip_part
	var joint:=ride_joint if connection=="ride" else grip_joint
	var purchase:=_grip_purchase(part,joint) if connection=="hold" or part in ["head","tail"] else 1.
	if _small_foot_grip(): purchase*=1.8
	if part=="head":
		# A small body can tuck against the neck and wrap its arms around
		# the head. Give the arms time to close after first contact.
		var tucked:=1.-smoothstep(.12,.72,rider.mass/maxf(.01,partner.mass))
		purchase*=1.+tucked*(1.08+.70*smoothstep(.06,.35,hold_clock))
	if part=="tail" and partner.get_meta("dinosaur",false):
		# Hands on both sides of a tail have to be pried apart. A rider
		# large enough to encircle it keeps better purchase at equal load.
		var wrap:=smoothstep(.16,.8,rider.size_factor/maxf(.01,partner.size_factor))
		purchase*=1.+.50*wrap
	if rear_grip: purchase*=2.25
	if rider.scaled_world and connection=="ride":
		# Prologue: a tiny rider clings like an insect; the smaller it is
		# against its host, the harder it is to shake off.
		var smallness:=1.-smoothstep(.08,.6,rider.size_factor/maxf(.01,partner.size_factor))
		purchase*=1.+2.2*smallness
		return minf(purchase,9.)
	return minf(purchase,5.3)

func _small_foot_grip() -> bool:
	return connection=="ride" and is_instance_valid(rider) and is_instance_valid(partner) and ride_part=="legs" and rider.size_factor<partner.size_factor*.55 and ride_joint.get_slice("_",1) in ["foot","heel","ankle","achilles","shin"]

func _reset_dino_buck() -> void:
	dino_buck_phase=-1.
	dino_buck_force=0.
	dino_buck_wait=.60
	buck_angle=0.

func _advance_dino_buck(dt:float,braced:bool) -> bool:
	if partner.stun_left>0. or partner.grounded_target() or partner.state in ["held","launched","caught","out"]:
		_reset_dino_buck()
		return false
	if dino_buck_phase<0.:
		dino_buck_wait-=dt
		buck_angle=move_toward(buck_angle,0.,dt*4.)
		if dino_buck_wait>0.: return false
		dino_buck_count+=1
		dino_buck_side=-dino_buck_side
		dino_buck_phase=0.
	var before:=dino_buck_phase
	dino_buck_phase+=dt/(.96 if partner.get_meta("rex",false) else .82)
	var coil:=smoothstep(0.,.42,dino_buck_phase)
	var heave:=smoothstep(.42,.62,dino_buck_phase)
	var settle:=1.-smoothstep(.64,1.,dino_buck_phase)
	dino_buck_force=clampf(.72+.12*dino_buck_count,0.,1.)
	buck_angle=dino_buck_side*(-.48*coil+1.48*heave)*settle*dino_buck_force
	var release_now:=false
	if before<.59 and dino_buck_phase>=.59:
		var axis:=partner.facing.orthogonal()*dino_buck_side
		var weight:=clampf(sqrt(partner.mass/maxf(1.,rider.mass)),.85,1.9)
		var load:=weight*dino_buck_force*(.57 if braced else .91)/attachment_security()
		if tail_planted: load*=.72
		buck_fatigue=clampf(buck_fatigue+load,0.,1.)
		rider_lean_velocity+=axis*(4.+6.*load)
		partner.record_impact(-axis,"torso")
		release_now=buck_fatigue>=1. or rider_lean.length()>.90
	if dino_buck_phase>=1.:
		dino_buck_phase=-1.
		dino_buck_wait=.58 if dino_buck_count%2==1 else 1.05
		dino_buck_force=0.
	return release_now

func _load_ride_on_hit(body:Fighter,dir:Vector2,source:Fighter,loss:float) -> void:
	# A blow to the host travels through the joint. A blow to the rider
	# pulls directly on its arms. Repeated hits consume the same reserve
	# as a buck, but a disabled rider can no longer support its own weight.
	var fraction:=loss/maxf(.01,body.mass+loss)
	var relative_speed:=absf((rider.recoil-partner.recoil).dot(dir.normalized()))
	var load:=(fraction*12.+minf(relative_speed,14.)*.08)*(.72 if body==partner else 1.)
	buck_fatigue=clampf(buck_fatigue+load/attachment_security(),0.,1.)
	buck_strain=maxf(buck_strain,buck_fatigue)
	if buck_strain<1. and rider.state in ["mounted","pound"] and rider.stun_left<=0. and rider.grace<=0. and partner.grace<=0. and not partner.eliminated(): return
	_interrupt_link(body,dir,source,loss)

func _load_grip_on_hit(body:Fighter,dir:Vector2,source:Fighter,loss:float) -> void:
	# The relevant impulse pulls the two bodies apart or torques the wrist.
	# A light captive transfers only its share of an external blow to the arm.
	var separation:=dir.dot(hold_axis)*(1. if body==partner else -1.)
	var angle_load:=.55+.65*maxf(0.,separation)+.48*absf(dir.cross(hold_axis))
	var transfer:=2.*partner.mass/(rider.mass+partner.mass) if body==partner else 1.
	var delta_v:=absf((partner.recoil-rider.recoil).dot(dir))
	var load:=(5.5*loss/maxf(.01,body.mass+loss)+minf(delta_v,12.)*.065)*angle_load*transfer
	grip_strain=clampf(grip_strain+load/attachment_security(),0.,1.)
	if grip_strain<1. and rider.state=="holding" and partner.state=="held" and rider.stun_left<=0.: return
	var hit_recoil:=body.recoil
	_let_go(true,"충격에 팔이 벌어져 손이 풀렸어.")
	if not body.eliminated():
		body.recoil=hit_recoil
		body.impulse_source=source

func _catch(actor: Fighter, target: Fighter, axis: Vector2, touched:Dictionary={}, hoisting:=false) -> void:
	actor.hand_spent=true
	var airborne:=target.state=="jump"
	var actor_motion:=actor.drive+actor.recoil
	var target_motion:=target.drive+target.recoil
	initial_height=target.jump_height+target.launch_lift
	var picked:=touched
	if picked.is_empty(): picked=target.nearest_grip_joint(actor.grip_reach_point())
	var joint_id:String=picked.get("id","")
	var category:String="tail" if joint_id.begins_with("tail") else picked.get("part","")
	if not hoisting and category=="tail" and _uses_tail_cling(actor,target) and target.state not in ["jump","launched","slide"]:
		_attach_to_joint(actor,target,picked,false)
		return
	var catch_head:=category=="head" or (target.stun_left>0.0 and category=="")
	var approach_from_rear:=_behind_target(actor,target)
	var mutually_facing:=actor.facing.dot(axis)>.50 and target.facing.dot(-axis)>.50
	var countergrip:=mutually_facing and not airborne and target.stun_left<=0. and target.state in ["idle","run","brace","brake","grab","punch","kick","clothesline"]
	countergrip=countergrip and category not in ["legs","tail"] and not (target.get_meta("dinosaur",false) or actor.get_meta("dinosaur",false))
	var heading_at_contact:=axis.angle_to(target.facing)
	_claim("hold",actor,target,axis)
	dual_clinch=countergrip and not one_hand()
	grip_joint=joint_id
	grip_part=category if not category.is_empty() else ("head" if catch_head else "torso")
	grip_root_span=actor.position.distance_to(target.position)
	head_grip=catch_head
	rear_grip=approach_from_rear
	captive_heading_offset=PI if dual_clinch else heading_at_contact
	if head_grip and target.stun_left>0.: target.begin_finisher()
	grip_radius=actor.planar_position().distance_to(target.planar_position())
	var relative:=target_motion-actor_motion
	holder_velocity=actor_motion
	captive_velocity=target_motion
	captive_spin=0.
	var palm:=actor.joint_sample("left_hand")
	var right_palm:=actor.joint_sample("right_hand")
	carry_hand_index=0
	if one_hand() and not picked.is_empty() and not palm.is_empty() and not right_palm.is_empty():
		if Vector3(right_palm.center).distance_squared_to(picked.center)<Vector3(palm.center).distance_squared_to(picked.center):
			carry_hand_index=1
			palm=right_palm
	pivot_hand=palm.get("center",actor.global_position+Vector3.UP*actor.size_factor)
	var combined:=(actor_motion*actor.mass+target_motion*target.mass)/(actor.mass+target.mass)
	rider.recoil=combined
	partner.recoil=combined
	swing_speed=clampf(axis.cross(relative)/maxf(.1,grip_radius),-3.4,3.4)
	grip_strain=clampf(relative.length()*target.mass/(actor.mass+target.mass)*.11/attachment_security(),0.0,.76)
	if target.get_meta("dinosaur",false) and not (head_grip or rear_grip or grip_part=="tail"):
		grip_strain=maxf(grip_strain,.32*smoothstep(.55,1.25,target.mass/actor.mass))
	swing_direction=0
	swing_travel=0
	swing_peak=0
	previous_swing_strength=0.0
	rider.enter_action("holding")
	partner.enter_action("held")
	partner.jump_height=0.0
	partner.launch_lift=initial_height
	if hoisting: return
	partner.record_impact(axis,grip_part)
	if not picked.is_empty():
		var contact:Vector3=picked.center+picked.center.direction_to(actor.global_position+Vector3.UP*actor.size_factor)*float(picked.radius)
		partner.record_joint_contact(joint_id,contact,Vector3(axis.x,0.,axis.y),.48)
		impact.emit(contact,axis,.48,grip_part)
	else: _contact_feedback(partner,axis,.48,grip_part)
	technique.emit("grab_hold",actor,target)
	if airborne: technique.emit("catch_jump",actor,target)
	if dual_clinch:
		technique.emit("mutual_grab",actor,target)
		event.emit("정면 맞잡기 · 양쪽 모두 주먹과 발을 쓸 수 있어.")
	elif head_grip:
		technique.emit("head_grip",actor,target)
		event.emit("머리 제압 · 좌클릭 주먹 · W 무릎찍기 · 우클릭 놓기")
	elif grip_part=="tail": event.emit("꼬리를 잡았어 · 좌우로 휘둘러 몸통을 돌려.")
	elif grip_part=="legs": event.emit("다리를 잡았어 · 반대쪽으로 당겨 지지발을 빼.")
	else: event.emit(("등 뒤를 잡았어." if rear_grip else "두 손으로 잡았어.")+" 커서를 좌우로 크게 흔들어 중심을 무너뜨려.")

func _start_mount() -> void:
	if _mount_pair(dive_source,dive_target,dive_axis):
		event.emit("덮치기 연계 · 올라타기")
	dive_source=null

static func _uses_tail_cling(actor:Fighter,target:Fighter) -> bool:
	return target.get_meta("dinosaur",false) and target.mass>=actor.mass*.4

static func precise_grip_target(actor:Fighter,target:Fighter) -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(target) or target.grounded_target() or target.eliminated(): return false
	if target.get_meta("dinosaur",false): return target.size_factor>=.80*actor.size_factor
	return target.versus_rules and target.size_factor>=1.6*actor.size_factor

static func air_grip_in_front(actor:Fighter,joint:Dictionary) -> bool:
	# Reaching forward on a dive never scoops an animal up from under the body.
	var offset:Vector3=joint.center-actor.global_position
	return joint.center.y+float(joint.radius)>=actor.air_grip_height() and Vector2(offset.x,offset.z).dot(actor.facing)>=.12*actor.size_factor

static func selected_grip_reachable(actor:Fighter,target:Fighter,joint_id:String,airborne:=false) -> Dictionary:
	if joint_id.is_empty() or target.grace>0.: return {}
	if not precise_grip_target(actor,target) and not (airborne and joint_id in ["neck","head","jaw","muzzle"]): return {}
	var joint:=target.joint_sample(joint_id)
	if joint.is_empty(): return {}
	return _grip_surface_in_reach(actor,target,joint,airborne)

static func _grip_surface_in_reach(actor:Fighter,target:Fighter,joint:Dictionary,airborne:bool) -> Dictionary:
	var center:Vector3=joint.center
	var size:=actor.size_factor
	var origin:=actor.global_position+Vector3.UP*(actor.jump_height+1.65*size)
	var toward:=Vector2(center.x,center.z)-actor.planar_position()
	var large_target:=target.size_factor>=.8*size
	var reach:=2.55 if airborne and large_target else 1.78
	reach*=actor.reach_scale
	if toward.length()>reach*size+float(joint.radius): return {}
	if toward.length()>.58*size+float(joint.radius) and toward.normalized().dot(actor.facing)<-.10: return {}
	if airborne:
		if not air_grip_in_front(actor,joint): return {}
		# A diving body extends along its flight path. Both the actual palm
		# altitude and its horizontal distance to the skin have to match.
		var reached:=false
		for hand in contact_pose(actor):
			if hand.id not in ["left_hand","right_hand"]: continue
			var span:float=float(hand.radius)+float(joint.radius)+(.70 if large_target else .36)*size
			if center.distance_squared_to(hand.center)<=span*span:
				reached=true
				break
		if not reached: return {}
	else:
		# Crouch to the ankle or extend above the head. At the limits of
		# vertical reach less of the arm length remains for crossing a gap.
		var base:=actor.global_position+Vector3(actor.facing.x*.50,.55,actor.facing.y*.50)*size
		var top:=actor.global_position+Vector3(actor.facing.x*.50,GROUND_GRIP_MAX_HEIGHT-.93,actor.facing.y*.50)*size
		var hand:Vector3=Geometry3D.get_closest_point_to_segment(center,base,top)
		if hand.distance_to(center)>.93*size*actor.reach_scale+float(joint.radius): return {}
	var surface:=center+center.direction_to(origin)*float(joint.radius)
	var ray:=PhysicsRayQueryParameters3D.create(origin,surface,1,[actor.get_rid(),target.get_rid()])
	if not actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return {}
	return joint

static func ground_grip_in_height(actor:Fighter,joint:Dictionary) -> bool:
	return float(joint.center.y)-float(joint.radius)<=actor.global_position.y+GROUND_GRIP_MAX_HEIGHT*actor.size_factor

static func ground_grip_for_request(actor:Fighter,target:Fighter,joint_id:String) -> Dictionary:
	if not precise_grip_target(actor,target): return {}
	var desired:=target.joint_sample(joint_id)
	if desired.is_empty() or target.grace>0.: return {}
	# When walking can reach the requested limb, passing another foot must
	# not consume the grab. A handhold below an out-of-reach limb is valid.
	if ground_grip_in_height(actor,desired):
		return _grip_surface_in_reach(actor,target,desired,false)
	var at:=actor.grip_reach_point()
	var best:Dictionary={}
	var closest:=INF
	for candidate in contact_pose(target):
		if not ground_grip_in_height(actor,candidate): continue
		var gap:float=maxf(0.,at.distance_to(candidate.center)-float(candidate.radius))
		if gap>=closest: continue
		var reachable:=_grip_surface_in_reach(actor,target,candidate,false)
		if not reachable.is_empty():
			best=reachable
			closest=gap
	return best

static func ground_grip_approach(actor:Fighter,target:Fighter,joint_id:String) -> Dictionary:
	var desired:=target.joint_sample(joint_id)
	if desired.is_empty() or ground_grip_in_height(actor,desired): return desired
	var best:Dictionary={}
	var closest:=INF
	for joint in contact_pose(target):
		if not ground_grip_in_height(actor,joint): continue
		var gap:float=Vector3(desired.center).distance_to(joint.center)-float(joint.radius)
		gap+=.25*actor.grip_reach_point().distance_to(joint.center)
		if gap<closest:
			closest=gap
			best=joint
	return best

static func ground_grip_waypoint(actor:Fighter,target:Fighter,joint:Dictionary) -> Vector3:
	var center:Vector3=joint.center
	var point:=center+center.direction_to(actor.global_position)*float(joint.radius)*.55
	var root:=target.planar_position()
	var limb:=Vector2(center.x,center.z)-root
	if limb.length()<.25*target.size_factor: return point
	var offset:=actor.planar_position()-root
	if offset.is_zero_approx(): return point
	# A direct line to the far heel crosses the other planted leg. Follow
	# the short outside arc until the requested surface faces the approach.
	var angle:=offset.angle_to(limb)
	var clearance:=maxf(target.radius(),limb.length())+.38*target.size_factor+actor.radius()
	if absf(angle)>.85 and offset.length()<clearance+3.*actor.size_factor:
		var waypoint:=root+offset.normalized().rotated(clampf(angle,-.56,.56))*clearance
		return Vector3(waypoint.x,point.y,waypoint.y)
	return point

static func reachable_cling_joint(actor:Fighter, target:Fighter) -> Dictionary:
	var much_larger:=target.mass>=4.5*actor.mass
	var big_giant:bool=not target.get_meta("dinosaur",false) and precise_grip_target(actor,target)
	if (not much_larger and not big_giant and not _uses_tail_cling(actor,target)) or target.grounded_target() or target.grace>0. or target.eliminated(): return {}
	if actor.planar_position().distance_squared_to(target.planar_position())>pow(4.9*target.size_factor+1.8*actor.size_factor,2): return {}
	# R can reach down to a foot or lift both hands overhead. Rank the
	# actual skin surfaces in world space, including the tail's height.
	var base:=actor.global_position+Vector3(actor.facing.x,.40,actor.facing.y)*actor.size_factor*.55
	var top:=base+Vector3.UP*2.35*actor.size_factor
	var closest:=1.12*actor.size_factor
	var picked:Dictionary={}
	for joint in contact_pose(target):
		if much_larger and not big_giant and joint.part!="legs" and not str(joint.id).begins_with("tail_"): continue
		var toward:Vector3=Geometry3D.get_closest_point_to_segment(joint.center,base,top)
		var gap:float=toward.distance_to(joint.center)-float(joint.radius)
		if gap<closest:
			closest=gap
			picked=joint
	# At comparable sizes the arms can reach the whole animal. Keep its
	# ordinary head or leg grab when that surface is closer than the tail.
	if big_giant and not picked.is_empty(): return selected_grip_reachable(actor,target,picked.id)
	if not much_larger and not str(picked.get("id","")).begins_with("tail_"): return {}
	return picked

func _try_ground_cling(actor:Fighter,target:Fighter,command:Dictionary) -> bool:
	if relink_delay>0. or actor.state!="grab" or (not command.get("grab",false) and not actor.hand_active()): return false
	if actor.aimed_enemy!=null and actor.aimed_enemy!=target: return false
	if actor.link_owner!=null or target.link_owner!=null or target.state in ["jump","launched","slide"]: return false
	# The R press and animated feet are sampled at opposite ends of one
	# physics step. A moving tail already inside the hands when R was
	# pressed can transfer that step of motion to the new passenger.
	var joint:Dictionary={}
	if actor.has_meta("selected_grip_target"):
		if actor.get_meta("selected_grip_target")!=target: return false
		joint=ground_grip_for_request(actor,target,actor.get_meta("selected_grip_joint",""))
	else:
		if command.get("grab",false) and actor.aimed_enemy==target: joint=command.get("ground_cling_joint",{})
		if joint.is_empty(): joint=reachable_cling_joint(actor,target)
	if joint.is_empty(): return false
	var origin:=actor.global_position+Vector3.UP*1.55*actor.size_factor
	var surface:Vector3=joint.center+joint.center.direction_to(origin)*float(joint.radius)
	var ray:=PhysicsRayQueryParameters3D.create(origin,surface,1,[actor.get_rid(),target.get_rid()])
	if not actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	if _jaw_checks_approach(actor,target,joint): return true
	_attach_to_joint(actor,target,joint,false)
	ride_last_center=joint.center
	ride_sample_valid=true
	return true

func _try_air_ride(actor:Fighter, target:Fighter, command:Dictionary, attacking:Array[Dictionary], skin:Array[Dictionary]) -> bool:
	if relink_delay>0.: return false
	if actor.state!="jump" or actor.jump_height<.08*actor.size_factor or not command.get("air_grab",false): return false
	if command.get("air_target")!=null and command.air_target!=target: return false
	if actor.link_owner!=null or target.link_owner!=null or target.grounded_target() or target.state in ["jump","launched","slide"]: return false
	if actor.has_meta("selected_grip_target"):
		if actor.get_meta("selected_grip_target")!=target: return false
		var joint_id:String=actor.get_meta("selected_grip_joint","")
		var selected:=selected_grip_reachable(actor,target,joint_id,true)
		if not selected.is_empty():
			if _jaw_checks_approach(actor,target,selected): return true
			_attach_to_joint(actor,target,selected,true)
			return true
		if joint_id=="back" and _behind_target(actor,target):
			# Catch the waist as it passes the extended hands. Waiting for
			# the apex can let a reachable hip slip behind the diver.
			var waist:=_air_waist_contact(actor,target,attacking,skin)
			if not waist.is_empty():
				_attach_to_joint(actor,target,waist,true)
				return true
		var desired:=target.joint_sample(joint_id)
		if not desired.is_empty() and actor.action_time<Fighter.JUMP_DURATION*.45:
			# Keep reaching for an attainable high lock on ascent. If its
			# skin is above even the apex, accept a real lower handhold now.
			var bottom:float=desired.center.y-float(desired.radius)-actor.global_position.y
			if bottom>actor.jump_height+1.6*actor.size_factor and bottom<actor.jump_apex()+2.35*actor.size_factor: return false
	var best:Dictionary={}
	var closest:=INF
	var margin:=.44 if target.size_factor>=1.6*actor.size_factor else .24
	for hand in attacking:
		if hand.id not in ["left_hand","right_hand"]: continue
		for joint in skin:
			if not air_grip_in_front(actor,joint): continue
			var delta:Vector3=joint.center-hand.center
			var contact_gap:=delta.length()-float(joint.radius)-float(hand.radius)
			if contact_gap>margin*actor.size_factor: continue
			if contact_gap<closest:
				best=joint
				closest=contact_gap
	if best.is_empty(): return false
	var center:Vector3=best.center
	var origin:=actor.global_position+Vector3.UP*(actor.jump_height+1.15*actor.size_factor)
	if not actor.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,center,1)).is_empty(): return false
	if _jaw_checks_approach(actor,target,best): return true
	_attach_to_joint(actor,target,best,true)
	return true

static func _waist_joint(id:String) -> bool:
	return id in ["hips","abdomen","left_hip","right_hip","left_thigh","right_thigh","left_ribs","right_ribs"]

static func _air_waist_contact(actor:Fighter,target:Fighter,hands:Array[Dictionary],skin:Array[Dictionary]) -> Dictionary:
	var best:Dictionary={}
	var closest:=INF
	for limb in skin:
		if not _waist_joint(limb.id) or not air_grip_in_front(actor,limb): continue
		var gap:=INF
		for palm in hands:
			if palm.id in ["left_hand","right_hand"]:
				gap=minf(gap,palm.center.distance_to(limb.center)-float(palm.radius)-float(limb.radius))
		if gap>=closest or gap>.55*actor.size_factor: continue
		if _grip_surface_in_reach(actor,target,limb,true).is_empty(): continue
		closest=gap
		best=limb
	return best

func _jaw_checks_approach(actor:Fighter,target:Fighter,joint:Dictionary) -> bool:
	if joint.part!="head" or not target.get_meta("dino_bite",false) or target.stun_left>0. or target.hand_spent: return false
	if target.state!="punch" or target.action_time<.095 or target.action_time>.34: return false
	var jaw:=target.joint_sample("jaw")
	if jaw.is_empty(): return false
	var approach:=actor.planar_position()-Vector2(jaw.center.x,jaw.center.z)
	if target.facing.dot(approach)<-.16*target.size_factor: return false
	var reach:=float(jaw.radius)+.20*actor.size_factor
	# The hands close at the selected surface, not the centre of the skull.
	var origin:=actor.grip_reach_point()
	var grasp:Vector3=joint.center+joint.center.direction_to(origin)*float(joint.radius)
	if grasp.distance_to(jaw.center)>reach: return false
	var direction:=target.facing if approach.is_zero_approx() else approach.normalized()
	target.hand_spent=true
	actor.hand_spent=true
	if actor.state=="jump":
		actor.fall(direction)
	else:
		actor.enter_action("recover")
	actor.recoil+=direction*minf(5.,2.4*target.mass/(target.mass+actor.mass)*2.)*actor.size_factor
	actor.imbalance(direction,.48,"arms")
	actor.record_joint_contact("right_hand",grasp,Vector3(direction.x,0,direction.y),.80)
	_damage(actor,7.2,direction,false,target)
	impact.emit(grasp,direction,.82,"head")
	technique.emit("jaw_counter",target,actor)
	event.emit("닫히는 턱에 손을 물렸어. 옆으로 접근하거나 턱이 지나간 뒤 잡아.")
	return true

func _attach_to_joint(actor:Fighter,target:Fighter,best:Dictionary,airborne:bool) -> void:
	if airborne and best.part=="head" and actor.mass>=target.mass*HEAD_FALL_MASS_RATIO:
		_fall_from_head_grip(actor,target,best)
		return
	var center:Vector3=best.center
	var axis:=actor.planar_position().direction_to(Vector2(center.x,center.z))
	var host_drive:=target.drive
	var host_speed:=target.move_speed
	var host_recoil:=target.recoil
	var incoming:=actor.drive+actor.recoil
	_claim("ride",actor,target,axis if not axis.is_zero_approx() else actor.facing)
	target.drive=host_drive
	target.move_speed=host_speed
	target.recoil=host_recoil
	ride_joint=best.id
	ride_part="tail" if str(best.id).begins_with("tail_") else best.part
	giant_cling=target.versus_rules and not target.get_meta("dinosaur",false) and target.size_factor>=1.6*actor.size_factor
	rear_grip=_behind_target(actor,target)
	if giant_cling or (target.get_meta("dinosaur",false) and (best.id=="back" or str(best.id).ends_with("_heel") or (_waist_joint(best.id) and rear_grip))):
		_set_skin_anchor(best,actor.global_position+Vector3.UP*(actor.jump_height+1.55*actor.size_factor))
	if ride_part=="tail" and target.get_meta("dinosaur",false):
		tail_holder_velocity=incoming
		tail_planted=not airborne
		tail_rest_span=clampf(actor.planar_position().distance_to(Vector2(center.x,center.z)),.35*actor.size_factor,.66*actor.size_factor+float(best.radius)*.5)
		ride_last_center=center
		ride_velocity=Vector3(host_drive.x,0.,host_drive.y)
		ride_sample_valid=true
		tail_turn_inertia=_tail_inertia(Vector2(center.x,center.z)-target.planar_position())
	ride_side=signf(target.facing.orthogonal().dot(actor.planar_position()-Vector2(center.x,center.z)))
	actor.mount_lift=actor.jump_height
	actor.jump_height=0.
	actor.special_hit=true
	actor.enter_action("mounted")
	dive_source=null
	actor.slam_target=target
	technique.emit("air_ride" if airborne else "limb_cling",actor,target)
	var label:String={"head":"머리","torso":"몸통","legs":"다리","arms":"팔","tail":"꼬리"}.get(ride_part,"몸통")
	if ride_joint=="neck": label="목"
	event.emit(label+"에 매달렸어 · Q를 누르고 커서를 옆으로 당겨." if ride_part=="head" and target.get_meta("dinosaur",false) else label+"에 매달렸어 · 좌클릭으로 내려쳐.")

func _fall_from_head_grip(actor:Fighter,target:Fighter,joint:Dictionary) -> void:
	var height:=actor.jump_height
	var incoming:=actor.drive+actor.recoil
	var combined:=(incoming*actor.mass+(target.drive+target.recoil)*target.mass)/(actor.mass+target.mass)
	var direction:=incoming.normalized() if incoming.length()>.25 else actor.facing
	_claim("head_fall",actor,target,actor.facing)
	grip_joint=joint.id
	actor.special_hit=true
	dive_source=null
	target.impulse_source=actor
	actor.recoil=combined
	target.recoil=combined
	target.fall(direction)
	actor.fall(direction)
	actor.launch_lift=height
	target.record_impact(direction,"head")
	target.record_joint_contact(grip_joint,joint.center,Vector3(direction.x,-.65,direction.y),1.)
	target.stun_left=maxf(target.stun_left,.72)
	target.stun_span=maxf(target.stun_span,target.stun_left)
	_advance_head_fall(1./Engine.physics_ticks_per_second)
	technique.emit("neck_collapse",actor,target)
	impact.emit(joint.center,direction,.94,"head")
	event.emit("점프 머리잡기 · 머리를 끌어안고 함께 넘어졌어.")

func _advance_head_fall(dt:float) -> void:
	var joint:=partner.joint_sample(grip_joint)
	var rig:Node=rider.get_meta("joint_rig",null)
	if hold_clock>=.53 or rider.state!="down" or partner.state!="down" or joint.is_empty():
		dismounting=rider
		dismount_left=.30
		dismount_step=3.4*rider.size_factor*dt
		_release()
		contact_lock=maxf(contact_lock,.30)
		return
	if not is_instance_valid(rig) or not rig.has_method("seat_falling_hands"): return
	rig.seat_falling_hands(joint,rider)
	var palm:=rider.joint_sample("right_hand")
	var other:=rider.joint_sample("left_hand")
	var lift:=0.
	if not palm.is_empty() and not other.is_empty():
		var hands:Vector3=(palm.center+other.center)*.5
		var offset:Vector3=joint.center-hands
		var remaining:=maxf(0.,offset.length()-float(joint.radius)-.12*rider.size_factor)
		var follow:=offset.normalized()*minf(remaining,8.*rider.size_factor*dt)
		rider.nudge(Vector2(follow.x,follow.z))
		lift=clampf(follow.y,-rider.launch_lift,maxf(0.,partner.size_factor-rider.launch_lift))
		rider.launch_lift+=lift
	rig.seat_falling_hands(joint,rider,lift)

func _cling_unbalances_host(dt:float, input:Dictionary, center:Vector3) -> bool:
	if rear_grip and ride_part in ["torso","arms"]:
		# From behind, a rider can shift weight to one flank while the host
		# turns. Pulling straight along the spine gives no sideways torque.
		var pull:Vector2=input.get("tail_pull",Vector2.ZERO) if rider.state=="mounted" and input.get("defend",false) else Vector2.ZERO
		var side:=partner.facing.rotated(PI*.5)
		var lateral:=pull.dot(side)
		if absf(lateral)<.12:
			footing_load=move_toward(footing_load,0.,dt*.35)
			return false
		var ratio:=rider.mass/maxf(1.,partner.mass)
		var supported:=ratio/(ratio+.65)
		var angle:=lateral*dt*supported
		partner.contact_yaw_speed=clampf(partner.contact_yaw_speed+angle*8.,-1.6,1.6)
		partner.tilt_velocity+=side*angle*2.3
		var overstep:=clampf(partner.move_speed/3.+absf(partner.turning_rate)*.27,0.,1.6)
		footing_load=clampf(footing_load+dt*(absf(lateral)*supported*overstep-.18),0.,1.)
		if footing_load+partner.lean.dot(side)*signf(lateral)*.42<1.: return false
		partner.fall(side*signf(lateral))
		technique.emit("rear_trip",rider,partner)
		impact.emit(center,partner.fall_dir,.86,ride_part)
		return true
	if not partner.get_meta("dinosaur",false) or ride_part not in ["legs","tail"]: return false
	# The animal supplies the momentum. A rider hanging on a stationary ankle
	# cannot topple the same animal just by waiting.
	var pace:=smoothstep(.18,1.30,partner.move_speed)
	var ratio:=rider.mass/maxf(.01,partner.mass)
	var weight:=clampf(sqrt(ratio),.015,1.2)
	var braced:bool=input.get("defend",false) and rider.state=="mounted"
	var phase:=fposmod(partner.foot_phase/TAU+(.5 if ride_joint.begins_with("right_") else 0.),1.)
	var planted:=last_cling_phase>=0. and phase<last_cling_phase-.45
	last_cling_phase=phase
	var turn:=clampf(absf(partner.turning_rate)/2.0,0.,1.4)
	var radial:=Vector2(center.x,center.z)-partner.planar_position()
	var side:=partner.facing.orthogonal()*signf(radial.dot(partner.facing.orthogonal()))
	var existing:=clampf(partner.lean.length(),0.,1.)
	var low:=ride_part=="legs"
	var leverage:=clampf(radial.length()/partner.size_factor,.3,3.6)
	footing_load=move_toward(footing_load,0.,dt*(.09 if pace>.1 else .65))
	if low and planted and hold_clock>.10:
		var clipped:=.14+weight*.55+(.40 if braced else 0.)+turn*.47+existing*.55
		footing_load+=pace*clipped
	elif not low:
		var sideways:=absf(tail_pull.dot(partner.facing.orthogonal()))
		var off_balance:=clampf(.24+pace*.85+turn*.64+existing*.60,.24,2.2)
		footing_load+=dt*sideways*leverage*off_balance*(.62 if braced else .095)
		footing_load+=dt*pace*turn*leverage*(.08+weight*.34)*.26
	# The pull follows the outside of a turning tail, or the loaded leg.
	var outside:Vector2=-partner.facing.rotated(PI*.5)*signf(partner.turning_rate)
	var axis:Vector2=(partner.facing*.65+side*.68).normalized() if low else (outside*.22+tail_pull+radial.normalized()*.12).normalized()
	partner.tilt_velocity+=axis*dt*minf(1.8,footing_load)*(.5+weight)
	if footing_load+existing*.45<1. or (pace<.12 and (low or not braced or tail_pull.length()<.55)): return false
	partner.fall(axis)
	partner.record_joint_contact(ride_joint,center,Vector3(axis.x,-.28,axis.y),1.)
	technique.emit("cling_trip",rider,partner)
	impact.emit(center,axis,.84,ride_part)
	event.emit("발을 헛디뎠어!" if low else "꼬리가 회전을 따라가지 못해 옆으로 넘어졌어.")
	return true

func _neck_yields(dt:float, suspended:bool, head_point:Vector3, pull:=Vector2.ZERO) -> bool:
	var arm:=Vector2(head_point.x,head_point.z).distance_to(partner.planar_position())/partner.size_factor
	var leverage:=clampf(.93+.16*arm,.95,1.55)*(1. if suspended else .67)
	var load:=rider.mass/maxf(.01,partner.mass)*leverage
	if suspended and partner.get_meta("dinosaur",false):
		var lateral:=pull.dot(partner.facing.orthogonal())
		var side:=partner.facing.orthogonal()*signf(lateral)
		var torque:=clampf(load,0.,2.)*absf(lateral)*clampf(.42+arm*.44,.53,1.55)
		partner.tilt_velocity+=side*dt*torque*1.9
		# A sideways heave, or a neck already carrying more than its own
		# support, draws down the head. A light stationary rider can hang on.
		var stress_rate:=maxf(0.,load-.92)*1.32+torque*1.6-.36
		neck_stress=clampf(neck_stress+dt*stress_rate,0.,.68)
		footing_load=neck_stress/.68
		if neck_stress<.68 and footing_load+maxf(0.,partner.lean.dot(side))*.35<1.: return false
		partner.fall((partner.facing*.30+side*absf(lateral)).normalized())
		partner.record_joint_contact(ride_joint,head_point,Vector3(side.x,-.70,side.y),1.)
		return true
	if load<=1.06:
		neck_stress=maxf(0.,neck_stress-dt)
		return false
	neck_stress+=dt*clampf(.8+(load-1.)*2.,.85,3.)
	return neck_stress>=.48

func _shake_rider_off() -> void:
	var actor:=rider
	var host:=partner
	var ground_pin:=connection=="mount"
	var from_giant:=giant_cling
	var lift:=actor.mount_lift
	# The side of the seat is only a fallback. A shove across the host's
	# centre line must carry the rider through to the opposite side.
	var outward:=rider_lean.normalized() if rider_lean.length()>.12 else rider_lean_velocity.normalized()
	if outward.is_zero_approx(): outward=buck_pose.normalized()
	if outward.is_zero_approx(): outward=host.planar_position().direction_to(actor.planar_position())
	if outward.is_zero_approx(): outward=host.facing.orthogonal()
	var mass_ratio:=sqrt(host.mass/maxf(.01,actor.mass))
	var launch_speed:=clampf(2.6+1.35*mass_ratio+maxf(0.,rider_lean_velocity.dot(outward))*.16,3.,7.5)*actor.size_factor
	technique.emit("buck_off",host,actor)
	_release()
	actor.enter_action("launched")
	if from_giant: actor.throw_source=host
	actor.mount_lift=0.
	actor.launch_start_height=lift
	actor.launch_lift=lift
	actor.launch_duration=clampf(.40+.12*lift/maxf(.1,actor.size_factor),.42,.85)
	actor.launch_peak=.26*actor.size_factor
	actor.launch_knockdown=true
	actor.fall_dir=outward
	actor.buck_roll_dir=outward
	actor.buck_roll_duration=actor.launch_duration
	actor.recoil=outward*launch_speed
	actor.impulse_source=host
	actor.slam_target=null
	if ground_pin:
		# Throwing a rider off frees the hips; the host still has to get up.
		host.stun_left=0.
		if not host.versus_rules:
			var progress:=host.action_time if host.state=="rise" else 0.
			host.down_time=0.
			host.enter_action("rise")
			host.action_time=maxf(.12,progress)
		elif host.state=="down":
			host.down_time=maxf(host.down_time,clampf(.34*pow(host.mass/100.,.18),.23,.65))
	if not host.get_meta("dinosaur",false): host.grace=maxf(host.grace,.9)
	relink_delay=.42
	contact_lock=maxf(contact_lock,.22)
	event.emit("몸부림에 균형을 잃고 굴러떨어졌어!")

func _resist_rider(dt:float, command:Dictionary, bracing:=false, passive_effort:=0.) -> void:
	buck_pose*=exp(-dt*8.)
	buck_repeat_left=maxf(0.,buck_repeat_left-dt)
	var strength:=clampf(sqrt(partner.mass/maxf(.01,rider.mass)),.32,2.2)/attachment_security()
	var seat_weight:=0.
	if connection=="mount" and partner.versus_rules:
		seat_weight=smoothstep(.18,1.25,rider.mass/maxf(1.,partner.mass))
		# Early heaves open the seated rider's base before they can overturn it.
		strength*=lerpf(1.,lerpf(.35,.75,buck_fatigue),seat_weight)
	strength*=.72 if partner.stun_left>0. else 1.
	strength*=.66 if bracing else 1.
	buck_fatigue=maxf(0.,buck_fatigue-dt*(.12 if bracing else .055))
	var impulse:=Vector2.ZERO
	if command.get("escape_taps",0)>0 and buck_repeat_left<=0.:
		buck_repeat_left=.115
		buck_tap_side=-buck_tap_side
		var side:=partner.facing.orthogonal()*buck_tap_side
		buck_pose=(buck_pose+side*.90).limit_length(1.)
		impulse+=side*5.8
		buck_fatigue+=.155*strength
	var travel:=0.
	var signed_travel:=Vector2.ZERO
	for stroke:Vector2 in command.get("buck_strokes",[]):
		var length:=stroke.length()
		if length<=.0001: continue
		var dir:=stroke/length
		buck_pose=(buck_pose+stroke*6.).limit_length(1.)
		if dir.dot(buck_stroke_dir)<.35:
			buck_stroke_dir=dir
			buck_stroke_length=0.
		var before:=clampf(buck_stroke_length-.012,0.,.36)
		buck_stroke_length+=length
		var accepted:=clampf(buck_stroke_length-.012,0.,.36)-before
		travel+=accepted
		signed_travel+=dir*accepted
	# Cursor displacement is in viewport heights. A slow drag can visibly
	# twist the host while giving the rider time to follow it.
	var sharpness:=smoothstep(.38,4.2,travel/maxf(.001,dt))
	impulse+=signed_travel.limit_length(.36)*lerpf(5.,42.,sharpness)
	buck_fatigue+=minf(travel,.36)*lerpf(.25,1.24,sharpness)*strength
	if travel==0. and buck_pose.length()<.12:
		buck_stroke_length=0.
		buck_stroke_dir=Vector2.ZERO
	var natural:=partner.facing.orthogonal()*buck_angle
	buck_fatigue+=absf(buck_angle)*passive_effort*dt*strength
	rider_lean_velocity+=(impulse+natural*dt*24.)*strength
	rider_lean_velocity-=rider_lean*(54. if bracing else 41.)*dt
	rider_lean_velocity*=exp(-dt*(8.8 if bracing else 5.7))
	rider_lean+=rider_lean_velocity*dt
	buck_fatigue=clampf(buck_fatigue,0.,1.)
	# Tired fingers leave a narrower base of support. Momentum is signed,
	# so a timely counter-motion can still draw a tilting rider upright.
	var support:=1.-.40*buck_fatigue+seat_weight*.68*(1.-buck_fatigue)
	buck_strain=clampf(maxf(rider_lean.length()/support,buck_fatigue),0.,1.)

func _tail_inertia(lever:Vector2) -> float:
	# Added point mass at the hand contributes m*r² to the dinosaur's yaw inertia.
	var gyration:=1.45*partner.size_factor
	return rider.mass/partner.mass*lever.length_squared()/(gyration*gyration)

func _advance_tail(dt:float, input:Dictionary, seat:Dictionary) -> bool:
	var center:Vector3=seat.center
	var anchor:=Vector2(center.x,center.z)
	var lever:=anchor-partner.planar_position()
	var span:=anchor-rider.planar_position()
	var gap:=span.length()
	var axis:=span.normalized()
	var host_scale:=partner.size_factor
	var holder_scale:=rider.size_factor
	var radius:=float(seat.radius)
	var joint_velocity:Vector3=(center-ride_last_center)/dt
	ride_last_center=center
	ride_velocity=ride_velocity.lerp(joint_velocity,1.-exp(-dt*23.))
	var local_height:=center.y-partner.global_position.y
	# A low segment can be held from the ground. Even an airborne grab can
	# regain footing when the feet actually reach the ground.
	var desired_lift:=maxf(0.,local_height-1.83*holder_scale-radius)
	rider.mount_lift=move_toward(rider.mount_lift,desired_lift,dt*6.*holder_scale)
	tail_planted=rider.mount_lift<=.10*holder_scale
	tail_turn_inertia=_tail_inertia(lever)
	var braced:=tail_planted and bool(input.get("defend",false)) and rider.state=="mounted"
	var steering:Vector2=input.get("tail_pull",Vector2.ZERO) if braced else Vector2.ZERO
	steering=steering.limit_length(1.)
	var traction:=7.2 if braced else (2.8 if tail_planted else .32)
	tail_holder_velocity=tail_holder_velocity.move_toward(Vector2.ZERO,traction*holder_scale*dt)
	var inertia:=partner.mass*pow(1.45*host_scale,2.)
	var arm:=lever.cross(axis)
	var inv_mass:=1./rider.mass+1./partner.mass+arm*arm/inertia
	var stretch:=maxf(0.,gap-tail_rest_span)
	var normal_speed:=(Vector2(ride_velocity.x,ride_velocity.z)-tail_holder_velocity).dot(axis)
	var pull_impulse:=0.
	if stretch>0.:
		var arm_force:=(32.+16.*attachment_security())*holder_scale*rider.mass
		pull_impulse=clampf((stretch*108.+normal_speed*13.)/inv_mass,0.,arm_force)*dt
	var on_host:Vector2=-axis*pull_impulse
	if braced:
		# The planted feet supply traction for an intentional sideways heave.
		var heave:=steering*minf(rider.mass,partner.mass*2.)*6.8*holder_scale*dt
		on_host+=heave
		tail_holder_velocity+=heave/rider.mass
	tail_holder_velocity-=on_host/rider.mass
	var host_dv:=on_host/partner.mass
	partner.recoil+=host_dv
	var yaw_impulse:=lever.cross(on_host)/inertia
	partner.contact_yaw_speed=clampf(partner.contact_yaw_speed-yaw_impulse,-2.4,2.4)
	partner.tilt_velocity+=host_dv*.17
	var pull_direction:=host_dv/(maxf(.001,dt)*7.5*host_scale)
	tail_pull=tail_pull.lerp(pull_direction.limit_length(1.),1.-exp(-dt*11.))
	# If the arms reach full extension, share the remaining positional
	# correction across both bodies and the dinosaur's rotation. A planted
	# equal-weight holder cannot be transported by one animation sample.
	var excess:=maxf(0.,stretch-.24*holder_scale)
	var correction:=minf(excess,(9.*host_scale+minf(ride_velocity.length(),8.*host_scale))*dt)*.64/inv_mass
	var holder_step:=tail_holder_velocity*dt+axis*(correction/rider.mass)
	var before:=rider.planar_position()
	rider.nudge(holder_step)
	var blocked:=holder_step-(rider.planar_position()-before)
	if blocked.length()>.01:
		var wall:=blocked.normalized()
		tail_holder_velocity-=wall*maxf(0.,wall.dot(tail_holder_velocity))
	if correction>0.:
		partner.nudge(-axis*(correction/partner.mass))
		partner.facing=partner.facing.rotated(clampf(-arm*correction/inertia,-dt*1.4,dt*1.4))
	# A persistent, physically unreachable grip can fail; one fast turn or
	# a single joint sample on the wrong side of a wall is insufficient.
	var hard_reach:=radius+1.48*holder_scale
	var outside:=axis.dot(anchor-rider.planar_position())-hard_reach
	stretched_time=maxf(0.,stretched_time+dt*(1. if outside>.12*holder_scale else -3.))
	if stretched_time>.23:
		_release()
		event.emit("꼬리에 몸이 끌리다 팔이 끝까지 펴져 놓쳤어.")
		return false
	var face:Vector2=rider.planar_position().direction_to(anchor)
	if not face.is_zero_approx():
		rider.facing=rider.facing.rotated(clampf(rider.facing.angle_to(face),-dt*7.,dt*7.))
	var rig=rider.get_meta("joint_rig",null)
	if is_instance_valid(rig) and rig.has_method("seat_tail_hands"):
		rig.seat_tail_hands(partner.joint_sample(ride_joint),rider)
	return true

func _skin_basis(joint:Dictionary) -> Basis:
	if joint.has("basis"): return joint.basis
	return Basis(Vector3.UP,atan2(partner.facing.x,partner.facing.y))

func _set_skin_anchor(joint:Dictionary,from:Vector3) -> void:
	var normal:Vector3=joint.center.direction_to(from)
	if normal.is_zero_approx(): normal=Vector3(-rider.facing.x,0.,-rider.facing.y)
	ride_skin_local=_skin_basis(joint).inverse()*normal
	spine_position=-1.
	back_start=""
	back_progress=0.
	back_step_phase=0.
	back_climbing=false
	if rear_grip and _waist_joint(joint.id) and not partner.joint_sample("back").is_empty():
		back_start=joint.id
	elif joint.id=="back":
		back_start="back"
		back_progress=1.
	if giant_cling and joint.id in ["back","nape"]:
		spine_position=1. if joint.id=="nape" else 0.

func can_climb_back() -> bool:
	return connection=="ride" and not back_start.is_empty() and back_progress<1.

func climbing_to_back() -> bool:
	return can_climb_back() and back_climbing

func follows_skin() -> bool:
	return giant_cling or not back_start.is_empty() or ride_joint.ends_with("_heel")

func back_hand_offset(side:float) -> Vector3:
	if not can_climb_back(): return Vector3.ZERO
	var reach:=.27*rider.size_factor*sin(back_step_phase)*side
	return climb_tangent*reach*smoothstep(0.,.12,back_progress)*smoothstep(0.,.14,1.-back_progress)

func _back_surface(start:Dictionary,back:Dictionary,fraction:float) -> Dictionary:
	var first:=_skin_basis(start)*ride_skin_local
	var normal:=_skin_basis(back)*(Vector3.UP if partner.get_meta("dinosaur",false) else Vector3.FORWARD)
	var joint:=start.duplicate()
	joint.center=Vector3(start.center).lerp(back.center,fraction)
	joint.radius=lerpf(start.radius,back.radius,fraction)
	joint.skin_normal=first.slerp(normal,fraction).normalized()
	return joint

func _crawl_back(dt:float,seat:Dictionary) -> Dictionary:
	var back:=partner.joint_sample("back")
	if back.is_empty(): return seat
	var start:=seat
	var current:=_back_surface(start,back,back_progress)
	var begin:=ride_skin_point(current)
	var finish:=ride_skin_point(_back_surface(start,back,1.))
	var remaining:=maxf(begin.distance_to(finish),Vector3(start.center).distance_to(back.center)*(1.-back_progress))
	var step:=1.65*rider.size_factor*dt
	var progress:=move_toward(back_progress,1.,(1.-back_progress)*step/maxf(.0001,remaining))
	var next:=_back_surface(start,back,progress)
	var movement:=ride_skin_point(next)-begin
	if movement.length_squared()>.000001:
		var ray:=PhysicsRayQueryParameters3D.create(begin,begin+movement,1,[rider.get_rid(),partner.get_rid()])
		if not rider.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return current
		climb_tangent=movement.normalized()
		back_step_phase+=movement.length()/(.36*rider.size_factor)*PI
	back_progress=progress
	back_climbing=true
	if back_progress<1.: return next
	ride_joint="back"
	ride_part="torso"
	back_start="back"
	ride_skin_local=_skin_basis(back).inverse()*Vector3(next.skin_normal)
	if giant_cling: spine_position=0.
	return back

func ride_contact_joint() -> Dictionary:
	if connection!="ride" or not is_instance_valid(partner): return {}
	var joint:=partner.joint_sample(ride_joint)
	if can_climb_back() and back_progress>0. and not joint.is_empty():
		var upper:=partner.joint_sample("back")
		if not upper.is_empty(): return _back_surface(joint,upper,back_progress)
	if spine_position<=0. or spine_position>=1. or joint.is_empty(): return joint
	var back:=partner.joint_sample("back")
	var neck:=partner.joint_sample("nape")
	if back.is_empty() or neck.is_empty(): return joint
	joint.center=Vector3(back.center).lerp(neck.center,spine_position)
	joint.radius=lerpf(back.radius,neck.radius,spine_position)
	joint.basis=_skin_basis(back).slerp(_skin_basis(neck),spine_position)
	return joint

func _crawl_spine(dt:float,input:Dictionary) -> void:
	if rider.state!="mounted" or not input.has("climb_aim"): return
	var back:=partner.joint_sample("back")
	var neck:=partner.joint_sample("nape")
	if back.is_empty() or neck.is_empty(): return
	var from:=ride_skin_point(back)
	var to:=ride_skin_point(neck)
	var span:=to-from
	if span.length_squared()<.0001: return
	var aim:Vector3=input.climb_aim
	var goal:=clampf((aim-from).dot(span)/span.length_squared(),0.,1.)
	var joint:String=input.get("climb_joint","")
	if joint in ["nape","head","neck"]: goal=1.
	elif joint in ["back","hips"]: goal=0.
	# Measure travel on the moving back, not cursor speed.
	spine_position=move_toward(spine_position,goal,dt*1.75*rider.size_factor/span.length())
	if spine_position>=.86:
		ride_joint="nape"
		ride_part="head"
	elif spine_position<=.73:
		ride_joint="back"
		ride_part="torso"

func _spine_landing(dt:float,braced:bool) -> bool:
	spine_landing_left=maxf(0.,spine_landing_left-dt)
	if partner.state=="jump":
		if host_jump_height>=0.: host_descent=maxf(0.,(host_jump_height-partner.jump_height)/dt)
		host_jump_height=partner.jump_height
		return false
	if host_jump_height<0.: return false
	var speed:=host_descent
	host_jump_height=-1.
	host_descent=0.
	if not partner.grounded_target(): return false
	spine_landing_left=.42
	var load:=maxf(0.,speed-1.5)/(.72*attachment_security()+1.)
	load*=.38 if braced else 1.
	buck_fatigue=clampf(buck_fatigue+load*.30,0.,1.)
	buck_strain=maxf(buck_strain,buck_fatigue)
	if load<1.75 and buck_strain<1.: return false
	_shake_rider_off()
	return true

func ride_skin_point(joint:Dictionary) -> Vector3:
	if joint.has("skin_normal"): return joint.center+Vector3(joint.skin_normal)*float(joint.radius)
	return joint.center+(_skin_basis(joint)*ride_skin_local)*float(joint.radius)

func reachable_regrip(joint_id:String) -> Dictionary:
	if connection!="ride" or rider.state!="mounted" or joint_id==ride_joint or joint_id.is_empty(): return {}
	if not giant_cling and not partner.get_meta("dinosaur",false): return {}
	var joint:=partner.joint_sample(joint_id)
	var current:=ride_contact_joint()
	if joint.is_empty() or current.is_empty(): return {}
	# One arm stays hooked while the other reaches. Overlapping host
	# surfaces still need to be within reach of the rider's actual body.
	var from:=rider.global_position+Vector3.UP*(rider.mount_lift+1.55*rider.size_factor)
	var to:Vector3=joint.center+joint.center.direction_to(from)*float(joint.radius)
	var anchor:Vector3=ride_skin_point(current) if follows_skin() else current.center+current.center.direction_to(from)*float(current.radius)
	if from.distance_to(to)>1.48*rider.size_factor or anchor.distance_to(to)>2.10*rider.size_factor: return {}
	var ray:=PhysicsRayQueryParameters3D.create(from,to,1,[rider.get_rid(),partner.get_rid()])
	if not rider.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return {}
	return joint

func regrip_for_lock(joint_id:String) -> Dictionary:
	var next:=reachable_regrip(joint_id)
	if not next.is_empty() or joint_id==ride_joint or connection!="ride": return next
	var desired:=partner.joint_sample(joint_id)
	var current:=ride_contact_joint()
	if current.is_empty() or desired.is_empty(): return {}
	var closest:float=current.center.distance_to(desired.center)
	for candidate in contact_pose(partner):
		var gap:float=candidate.center.distance_to(desired.center)
		if gap+.045*rider.size_factor>=closest: continue
		var available:=reachable_regrip(candidate.id)
		if not available.is_empty():
			next=available
			closest=gap
	return next

func _advance_ride(dt:float, input:Dictionary, captive_input:Dictionary) -> void:
	back_climbing=false
	if rider.state not in ["mounted","pound"] or rider.stun_left>0 or input.get("release",false):
		_release()
		return
	var seat:=partner.joint_sample(ride_joint)
	if input.has("regrip_joint"):
		var next:=regrip_for_lock(input.regrip_joint)
		if not next.is_empty():
			_set_skin_anchor(next,rider.global_position+Vector3.UP*(rider.mount_lift+1.55*rider.size_factor))
			ride_joint=next.id
			ride_part="tail" if ride_joint.begins_with("tail_") else next.part
			ride_last_center=next.center
			ride_sample_valid=false
			if ride_part=="tail":
				tail_holder_velocity=Vector2(ride_velocity.x,ride_velocity.z).limit_length(partner.move_speed+2.*rider.size_factor)
				tail_rest_span=clampf(rider.planar_position().distance_to(Vector2(next.center.x,next.center.z)),.35*rider.size_factor,.66*rider.size_factor+float(next.radius)*.5)
			else: tail_turn_inertia=0.
			seat=next
			technique.emit("limb_cling",rider,partner)
	if seat.is_empty():
		_release()
		return
	if can_climb_back() or spine_position>=0. or back_start=="back":
		if _spine_landing(dt,input.get("defend",false) and rider.state=="mounted"): return
		if can_climb_back() and rider.state=="mounted" and input.get("climb_back",false):
			seat=_crawl_back(dt,seat)
		else:
			if spine_position>=0. and (not input.get("climb_back",false) or back_start.is_empty()): _crawl_spine(dt,input)
			seat=ride_contact_joint()
	var center:Vector3=seat.center
	var top:=ride_skin_point(seat) if follows_skin() else center+Vector3.UP*float(seat.radius)
	if ride_part=="tail" and partner.get_meta("dinosaur",false):
		if not _advance_tail(dt,input,seat): return
	else:
		if not _follow_seat(dt,input,seat): return
	rider.slam_aim=top
	rider.slam_target=partner
	if partner.grounded_target():
		if partner.get_meta("dinosaur",false): _reset_dino_buck()
		falling_with_host+=dt
		partner.add_ground_load(rider,rider.mass)
		if not giant_cling and falling_with_host>=.42 and relink_delay<=0. and can_leap_mount(rider,partner,true):
			var actor:=rider
			var host:=partner
			var height:=actor.mount_lift
			var was_behind:=rear_grip
			_release(true)
			actor.jump_height=height
			actor.launch_lift=0.
			_mount_pair(actor,host,actor.facing,was_behind)
			host.begin_finisher()
			return
	elif _cling_unbalances_host(dt,input,center):
		pass
	elif ride_part=="head" and _neck_yields(dt,true,center,input.get("tail_pull",Vector2.ZERO) if input.get("defend",false) and rider.state=="mounted" else Vector2.ZERO):
		if not partner.grounded_target(): partner.fall(partner.facing)
		impact.emit(center,partner.fall_dir,.95,"head")
		technique.emit("neck_collapse",rider,partner)
		event.emit("머리에 실린 하중을 견디지 못하고 넘어졌어.")
	else:
		var animal:bool=partner.get_meta("dinosaur",false)
		var braced:bool=input.get("defend",false) and rider.state=="mounted"
		var release_on_buck:=_advance_dino_buck(dt,braced) if animal else false
		if not animal:
			buck_angle=sin(maxf(0.,hold_clock-.30)*5.2)*smoothstep(.30,.78,hold_clock) if not _small_foot_grip() and partner.stun_left<=0. and captive_input.get("move",false) else 0.
		_resist_rider(dt,captive_input,braced,0. if animal else .44)
		if release_on_buck or (not animal and buck_strain>=1. and not ((spine_position>=0. or can_climb_back()) and partner.state=="jump")):
			_shake_rider_off()
			return
	if input.get("act",false): follow_queued=true
	if rider.state=="mounted" and follow_queued and hold_clock>.16:
		follow_queued=false
		rider.begin_pound()
		pounder=rider
	if rider.state=="pound" and pounder==rider and rider.action_time>=.32:
		pounder=null
		var actor:=rider
		var host:=partner
		var ratio:=actor.mass/maxf(.01,host.mass)
		var force:=.74*clampf(sqrt(ratio),.10,1.) if giant_cling else .74
		var normal:=top.direction_to(center) if giant_cling else Vector3.DOWN
		partner.record_joint_contact(ride_joint,top,normal,force)
		impact.emit(top,rider.facing,force,ride_part)
		technique.emit("ride_strike",actor,host)
		if not host.overlooks(actor):
			var damage:=8.*clampf(ratio,.35,1.6)
			if giant_cling:
				var part_scale:=1.4 if ride_part=="head" else (.75 if ride_part=="legs" else 1.)
				damage=minf(actor.mass*.055,host.mass*.08)*part_scale
				if achilles_exposed(host,actor,ride_joint): damage=maxf(damage,minf(host.mass*.045,actor.mass*.55))
				if nape_exposed(host,actor,ride_joint):
					damage=maxf(damage,minf(host.mass*.06,actor.mass*.80))
					var stun:=clampf(.07+.45*sqrt(ratio),.08,.24)
					host.stun_left=maxf(host.stun_left,stun)
					host.stun_span=maxf(host.stun_span,host.stun_left)
			var weak:=achilles_exposed(host,actor,ride_joint) or nape_exposed(host,actor,ride_joint)
			_damage(host,damage,actor.facing,false,actor,false,false,weak)

func _follow_seat(dt:float,input:Dictionary,seat:Dictionary) -> bool:
	var center:Vector3=seat.center
	var airborne_spine:=(spine_position>=0. or can_climb_back() or ride_joint=="back") and (partner.state=="jump" or spine_landing_left>0.)
	if ride_sample_valid:
		var carried:=center-ride_last_center
		var speed:Vector3=carried/dt
		var change:float=speed.distance_to(ride_velocity)
		if _small_foot_grip() and ride_joint.begins_with("right_") and partner.state in ["kick","stomp"]:
			var striking:=partner.action_time>=.19 and partner.action_time<=.42
			var travel:=Vector2(speed.x,speed.z)-(partner.drive+partner.recoil)
			var snapped:=travel.length()>2.1*rider.size_factor or absf(speed.y)>2.6*rider.size_factor
			if striking and snapped:
				var release:=partner.facing if travel.length()<rider.size_factor else travel.normalized()
				var exit_speed:=clampf(speed.length()*.68,2.8*rider.size_factor,9.*partner.size_factor)
				var small:=rider
				var host:=partner
				rider_lean_velocity=release*exit_speed
				_shake_rider_off()
				small.recoil=host.drive+release*exit_speed
				small.launch_peak=clampf(absf(speed.y)*.10,.24*small.size_factor,.9*host.size_factor)
				return false
		if hold_clock>.30 and not partner.get_meta("dinosaur",false) and not airborne_spine:
			var jerk_load:=maxf(0.,change-16.*partner.size_factor*dt)/(30.*partner.size_factor)
			var load:=minf(.12,jerk_load)/attachment_security()*(.66 if input.get("defend",false) else 1.)
			var walking_foot:=_small_foot_grip() and partner.state in ["run","brake","idle","brace"]
			buck_fatigue+=load*(.025 if walking_foot else .56)
			var lag:=ride_velocity-speed
			rider_lean_velocity+=Vector2(lag.x,lag.z).normalized()*load*3.2
		ride_velocity=speed
		# Move with the contacted surface first. The remaining correction
		# below still has limited reach, and terrain can block the carry.
		var host_step:=partner.planar_position()-partner.before_move
		var follow_limit:=host_step.length()+dt*3.2*partner.size_factor
		if airborne_spine:
			# The entire host moves on takeoff. Carry this displacement through
			# the hand before evaluating the remaining distance to the skin.
			follow_limit=carried.length()
			rider.mount_lift=maxf(0.,rider.mount_lift+carried.y)
		if _small_foot_grip() and partner.state in ["run","idle","brace","brake"]: follow_limit=host_step.length()+dt*12.*partner.size_factor
		rider.nudge(Vector2(carried.x,carried.z).limit_length(follow_limit))
	ride_last_center=center
	ride_sample_valid=true
	var top:=center+Vector3.UP*float(seat.radius)
	var across:=partner.facing.orthogonal()
	var lateral:float=ride_side*minf(float(seat.radius)*.40,.33*rider.size_factor)
	var goal:=Vector2(center.x,center.z)+across*lateral
	var height:=maxf(.05,top.y-partner.global_position.y-.39*rider.size_factor)
	var direction:=partner.facing
	if follows_skin():
		var skin:=ride_skin_point(seat)
		var outward:=Vector2(skin.x-center.x,skin.z-center.z).normalized()
		if outward.is_zero_approx(): outward=-rider.facing
		goal=Vector2(skin.x,skin.z)+outward*.54*rider.size_factor
		height=maxf(0.,skin.y-rider.global_position.y-1.55*rider.size_factor)
		direction=-outward
	var delta:=goal-rider.planar_position()
	var reach:float=2.75*rider.size_factor+float(seat.radius)
	if delta.length()>reach:
		if _small_foot_grip() and ride_joint.begins_with("right_") and partner.state in ["kick","stomp"]:
			rider_lean_velocity=Vector2(ride_velocity.x,ride_velocity.z)
			_shake_rider_off()
			return false
		_release()
		event.emit("몸이 멀어져 잡았던 부위에서 떨어졌어.")
		return false
	rider.nudge(delta.limit_length((partner.move_speed+9.*rider.size_factor)*dt))
	rider.mount_lift=move_toward(rider.mount_lift,height,dt*7.5*rider.size_factor)
	rider.facing=rider.facing.rotated(clampf(rider.facing.angle_to(direction),-dt*4.,dt*4.))
	return true

static func _mount_seat(target:Fighter,actor:Fighter=null) -> Vector3:
	var seat:=target.global_position+Vector3.UP*.48*target.size_factor
	var nearest:=INF
	for joint in contact_pose(target):
		if joint.id not in ["chest","hips","abdomen"]: continue
		var center:Vector3=joint.center
		var rank:=actor.planar_position().distance_squared_to(Vector2(center.x,center.z)) if actor!=null else center.distance_squared_to(target.global_position)
		if rank<nearest:
			nearest=rank
			seat=center+Vector3.UP*float(joint.radius)*.6
	return seat

func _mount_pair(actor:Fighter, target:Fighter, axis:Vector2, from_rear:=false) -> bool:
	if relink_delay>0. or not can_leap_mount(actor,target): return false
	var seat:=_mount_seat(target,actor)
	mount_from=actor.planar_position()
	mount_to=Vector2(seat.x,seat.z)
	mount_target_origin=target.planar_position()
	mount_duration=.30+.26*clampf(mount_from.distance_to(mount_to)/(3.3*actor.size_factor),0.,1.)
	mount_seat_height=clampf(seat.y,.30*target.size_factor,.68*target.size_factor)
	var behind:=from_rear or _behind_target(actor,target)
	_claim("mount",actor,target,axis)
	rear_grip=behind
	initial_height=rider.jump_height
	rider.jump_height=0.0
	rider.mount_lift=initial_height
	rider.enter_action("mount")
	return true

func _chase_dive(dt: float) -> void:
	if dive_source==null: return
	dive_window-=dt
	if dive_window<=0 or dive_source.state not in ["jump","recover"] or dive_target.state not in ["stagger","launched","down"] or dive_target.impact_serial!=dive_serial or dive_source.impact_serial!=source_serial or dive_source.link_owner!=null or dive_target.link_owner!=null:
		dive_source=null
		return
	var delta:=dive_target.planar_position()-dive_source.planar_position()
	var distance:=delta.length()
	# Keep following the struck fighter through the tipping step, but only
	# mount on the descending arc when the outstretched body reaches them.
	if distance>2.1*(dive_source.size_factor+dive_target.size_factor):
		dive_source=null
		return
	if dive_target.state=="down":
		if dive_source.action_time>=Fighter.JUMP_DURATION*.48 and dive_source.facing.dot(delta)>-.42*dive_source.size_factor and _can_land_on(dive_source,dive_target):
			_start_mount()
		return

func _can_land_on(actor:Fighter, target:Fighter) -> bool:
	var prone:=contact_pose(target)
	for limb in contact_pose(actor):
		if limb.id not in ["left_hand","right_hand","left_arm","right_arm","chest"]: continue
		for surface in prone:
			var delta:Vector3=limb.center-surface.center
			var reach:float=limb.radius+surface.radius+.14*actor.size_factor
			if Vector2(delta.x,delta.z).length_squared()<=reach*reach and delta.y<=reach+.70*actor.size_factor:
				return true
	return false

func _let_go(slipped: bool, cause:="") -> void:
	var holder:=rider
	var captive:=partner
	# Start from the last constrained step, including travel stopped by a wall.
	var was_spinning:=spin_active
	var can_throw:=one_hand() or was_spinning
	var release_spin:=captive_spin
	var height:=captive.launch_lift
	var holder_exit:=holder_velocity if holder.state=="holding" else holder.recoil
	var captive_exit:=captive_velocity if captive.state=="held" else captive.recoil
	if was_spinning and not slipped and captive.state=="held":
		var radius:=captive.planar_position()-holder.planar_position()
		var tangent:=Vector2(-radius.y,radius.x).normalized()*signf(spin_rate)
		var tangential_speed:=maxf(0.,(captive_exit-holder_exit).dot(tangent))
		# Finish the turn by pushing through the arms. Use only momentum
		# already traveling around the pivot, so a quick tap or wall cannot launch.
		var extension:=.36*tangential_speed*smoothstep(1.8,5.4,absf(spin_rate))
		captive_exit+=tangent*extension
		holder_exit-=tangent*(extension*captive.mass/holder.mass*.34)
	_release()
	holder.recoil=holder_exit
	captive.recoil=captive_exit
	if can_throw and captive.state=="recover" and (not slipped or height>.15*captive.size_factor):
		captive.enter_action("launched")
		captive.throw_source=holder
		captive.throw_spin=release_spin
		captive.launch_start_height=height
		captive.launch_lift=height
		captive.launch_peak=minf(.75,captive_exit.length()*.055)
		captive.launch_duration=clampf(.28+height*.085,.28,.65)
		if not slipped:
			var upward:=minf(6.8,captive_exit.length()*.61)
			var gravity:=15.5
			captive.launch_duration=clampf((upward+sqrt(upward*upward+2.*gravity*height))/gravity,.22,1.35)
			captive.launch_peak=gravity*captive.launch_duration*captive.launch_duration/8.
		captive.launch_knockdown=captive_exit.length()>3.
		captive.fall_dir=captive_exit.normalized() if not captive_exit.is_zero_approx() else holder.facing
		if was_spinning and not slipped and captive_exit.length()>1.:
			holder.prop_throw_dir=captive_exit.normalized()
			holder.prop_throw_age=0.
			holder.prop_throw_power=clampf(captive_exit.length()/8.,.16,1.)
	holder.impulse_source=captive if holder_exit.length()>.35 else null
	captive.impulse_source=holder if captive_exit.length()>.35 else null
	contact_lock=.22
	if slipped: relink_delay=maxf(relink_delay,.32)
	technique.emit("grab_slip" if slipped else "grab_release",holder,captive)
	event.emit(cause if not cause.is_empty() else ("몸부림과 관성에 손이 풀렸어." if slipped else "손을 놓았어."))

func _slam_to_floor() -> void:
	var holder:=rider
	var body:=partner
	var height:=body.launch_lift
	var strike:=6.8*sqrt(holder.size_factor)
	var direction:=holder.facing
	var travel:=holder_velocity+direction*1.85*holder.size_factor
	_release()
	body.enter_action("launched")
	body.launch_start_height=height
	body.launch_lift=height
	# y(t)=height-strike*t-g*t²/2, expressed in the common flight arc.
	body.launch_duration=maxf(.06,2.*height/(sqrt(strike*strike+31.*height)+strike))
	body.launch_peak=15.5*body.launch_duration*body.launch_duration/8.
	body.ground_slam_speed=strike+15.5*body.launch_duration
	body.throw_source=holder
	body.throw_spin=.65
	body.recoil=travel
	body.impulse_source=holder
	body.launch_knockdown=true
	body.fall_dir=direction
	holder.prop_throw_dir=direction
	holder.prop_throw_age=0.
	holder.prop_throw_power=.85
	contact_lock=.22
	technique.emit("ground_slam",holder,body)

func _grip_step(body:Fighter, step:Vector2, dt:float) -> float:
	if step.length_squared()<.0000001: return 0.0
	var hit:=body.move_planar(Vector3(step.x,0,step.y))
	if hit==null: return 0.0
	var velocity:=step/dt
	var outward:=Vector2(hit.get_normal().x,hit.get_normal().z)
	var speed:=maxf(0.0,-velocity.dot(outward))
	if body.hit_structure(hit,velocity):
		if hit.get_collider().broken: return 0.0
	else:
		var tangent:=hit.get_remainder().slide(hit.get_normal())
		tangent.y=0.0
		if tangent.length_squared()>.000001: body.move_planar(tangent)
		if speed>2.8 and body.impact_age>.20:
			var force:=clampf(speed*.19,.3,1.35)
			body.imbalance(-outward,force,"torso")
			body.recoil+=outward*minf(speed*.22,1.5)
			impact.emit(hit.get_position(),-outward,force,"torso")
	return speed

func _takedown(direction:Vector2, effort:float) -> void:
	var holder:=rider
	var captive:=partner
	var exit_velocity:=captive_velocity
	var leverage:=holder.mass/maxf(1.0,captive.mass)
	var shock:=clampf(.30+effort*.23+leverage*.12,.42,.95)
	_release()
	holder.recoil=holder_velocity.limit_length(4.0)
	captive.record_impact(direction,"torso")
	captive.recoil=(exit_velocity+direction*minf(2.5,1.15*sqrt(leverage))).limit_length(7.0)
	captive.impulse_source=holder
	captive.fall(direction)
	captive.stun_left=maxf(captive.stun_left,shock)
	captive.stun_span=maxf(captive.stun_left,captive.stun_span)
	contact_lock=.38
	technique.emit("grab_takedown",holder,captive)
	impact.emit(captive.global_position+Vector3.UP*captive.size_factor*.42,direction,shock,"ground")
	event.emit("흔들어 넘어뜨렸어 · 지지발이 미끄러졌어.")

func _shake_balance(dt:float, steering:bool, moved:float, ratio:float) -> bool:
	# Measure the two bodies' actual arc, not pointer distance. A single
	# sweep drags the feet along. Loading the opposite foot on a reversal
	# can take the center of mass outside the stance.
	takedown_progress=move_toward(takedown_progress,0.0,dt*(.056 if steering else .22))
	if not steering or absf(moved)<.0002: return false
	var turn_sign:=1 if moved>0.0 else -1
	if turn_sign!=swing_direction:
		previous_swing_strength=smoothstep(.42,1.0,swing_travel)*smoothstep(.85,2.40,swing_peak)
		swing_direction=turn_sign
		swing_travel=0.0
		swing_peak=0.0
	var old_travel:=swing_travel
	swing_travel+=absf(moved)
	swing_peak=maxf(swing_peak,absf(moved)/dt)
	if old_travel<.32 and swing_travel>=.32:
		technique.emit("grab_swing",rider,partner)
		if previous_swing_strength>.001:
			var leverage:=clampf(pow(1.0/ratio,1.05),.32,3.2)
			if grip_part=="legs": leverage*=1.55
			elif grip_part=="tail": leverage*=1.25
			var unbraced:=2.18 if rear_grip else 1.0
			var reversal:=previous_swing_strength*smoothstep(.55,2.0,swing_peak)
			takedown_progress+=.36*leverage*unbraced*reversal
			if takedown_progress>=1.0:
				var direction:=hold_axis.orthogonal()*turn_sign
				_takedown(direction,reversal)
				return true
	return false

func _struggle(dt:float, captive_input:Dictionary, feeding:=false) -> void:
	escape_cooldown=maxf(0.,escape_cooldown-dt)
	escape_effort=move_toward(escape_effort,0.,dt*5.5)
	if partner.stun_left>0. or escape_cooldown>0. or int(captive_input.get("escape_taps",0))<=0: return
	var ratio:=partner.mass/maxf(rider.mass,1.)
	var purchase:=clampf(pow(ratio,1.06),.12,2.6)/attachment_security()
	if partner.get_meta("dinosaur",false):
		purchase*=lerpf(.80,1.65,smoothstep(.45,1.25,ratio))
		if head_grip: purchase*=.82
	var leverage:=lerpf(.42,.79,smoothstep(.025,.20,ratio)) if one_hand() else 1.
	if feeding:
		var phase:=clampf(rider.swallow_time/Fighter.SWALLOW_BITE,0.,1.)
		leverage*=lerpf(.45,.12,phase)
	escape_cooldown=.14 if feeding else .105
	escape_effort=leverage
	grip_strain+=.16*purchase*leverage
	takedown_progress=maxf(0.,takedown_progress-.035*purchase*leverage)

# Constrain the gripped joint to the moving fist. The center of the captive
# continues along its previous velocity; this creates rotation around the
# joint during reversals instead of locking both fighters into the same yaw.
func _carry_from_joint(dt:float, next_axis:Vector2, previous_speed:float) -> void:
	var held:=partner
	var holder:=rider
	var rig:Node=held.get_meta("joint_rig",null)
	var hand_rig:Node=holder.get_meta("joint_rig",null)
	var ratio:=held.mass/maxf(.01,holder.mass)
	var previous_root:=held.planar_position()
	var previous_facing:=held.facing
	var sz:=holder.size_factor
	hold_axis=next_axis
	holder.facing=next_axis
	var right:=Vector2(next_axis.y,-next_axis.x)
	var hand_side:=1. if carry_hand_index==1 else -1.
	var arm:=next_axis*(1.16*sz)+right*(hand_side*.33*sz)
	var level:=1.86*sz
	if slam_windup>=0.:
		var lift:=smoothstep(0.,.35,slam_windup)
		arm=next_axis*lerpf(1.16,.31,lift)*sz+right*hand_side*.33*sz
		level+=lift*1.05*sz
	if holder.held_strike=="kick":
		var knee:=smoothstep(0.,.18,holder.held_strike_time)*(1.-smoothstep(.40,.66,holder.held_strike_time))
		level-=knee*1.18*sz
		arm-=next_axis*(knee*.28*sz)
	if holder.held_strike=="head":
		var haul:=smoothstep(0.,.22,holder.held_strike_time)*(1.-smoothstep(.52,.78,holder.held_strike_time))
		arm=arm.lerp(next_axis*(.62*sz)+right*(hand_side*.12*sz),haul)
		level=lerpf(level,2.38*sz,haul)
	var target:=holder.global_position+Vector3(arm.x,level,arm.y)
	pivot_hand=pivot_hand.move_toward(target,(6.+absf(swing_speed)*1.6)*sz*dt)
	if hand_rig!=null and hand_rig.has_method("seat_carry_hand"):
		hand_rig.seat_carry_hand(carry_hand_index,pivot_hand,sz)
		pivot_hand=holder.joint_sample(carrying_hand()).get("center",pivot_hand)
	var anchor:=held.joint_sample(grip_joint)
	if anchor.is_empty():
		anchor={"center":held.global_position+Vector3.UP*(held.launch_lift+held.size_factor),"radius":.16*held.size_factor}
	var palm:=Vector2(pivot_hand.x,pivot_hand.z)
	var offset:=Vector2(anchor.center.x,anchor.center.z)-previous_root
	var damping:=lerpf(7.5,1.3,smoothstep(.1,3.,absf(swing_speed)))
	var predicted:=previous_root+captive_velocity*exp(-damping*dt)*dt
	var lever:=offset.length()
	# Positive pitch hangs the captive downward from the captured end.
	# A fast moving arm lofts the torso outward, stretching the arc.
	var pitch:=0.
	if grip_part=="legs": pitch=lerpf(2.62,1.63,smoothstep(.0,7.,absf(swing_speed)))
	elif grip_part=="tail": pitch=lerpf(-.83,-.12,smoothstep(.0,7.,absf(swing_speed)))
	held.carry_pitch=move_toward(held.carry_pitch,pitch,dt*(4.5+absf(swing_speed)*.32))
	var turn:=0.
	if lever>.08*held.size_factor:
		turn=offset.angle_to(palm-predicted)
	else:
		turn=held.facing.angle_to(next_axis.rotated(captive_heading_offset))
	var target_spin:=clampf(turn/maxf(dt,.001),-13.,13.)
	captive_spin=lerpf(captive_spin,target_spin,1.-exp(-dt*16.))
	held.facing=previous_facing.rotated(captive_spin*dt)
	if rig!=null and rig.has_method("apply_carry_pose"): rig.apply_carry_pose(held)
	anchor=held.joint_sample(grip_joint)
	var at:Vector3=anchor.get("center",held.global_position+Vector3.UP*(held.launch_lift+held.size_factor))
	var correction:=palm-Vector2(at.x,at.z)
	held.launch_lift=maxf(0.,held.launch_lift+pivot_hand.y-at.y)
	if rig!=null and rig.has_method("apply_carry_pose"): rig.apply_carry_pose(held)
	var blocked:=_grip_step(held,correction,dt)
	if connection!="hold": return
	# Use the constrained step, including the actual collision travel, as
	# release velocity. The hand cannot create speed by pulling into a wall.
	captive_velocity=((held.planar_position()-held.before_move)/dt).limit_length(23.)
	holder_velocity=((holder.planar_position()-holder.before_move)/dt).limit_length(12.)
	var actual:=held.joint_sample(grip_joint)
	if not actual.is_empty():
		var gap:float=Vector3(actual.center).distance_to(pivot_hand)
		# A captive can brush a wall or floor as the hand brings it in.
		# Let the elbow flex back to the contact before testing whether the
		# wrist has actually run out of reach.
		if gap>.08*sz and hand_rig!=null and hand_rig.has_method("seat_carry_hand"):
			hand_rig.seat_carry_hand(carry_hand_index,actual.center,sz)
			pivot_hand=holder.joint_sample(carrying_hand()).get("center",pivot_hand)
			gap=Vector3(actual.center).distance_to(pivot_hand)
		stretched_time=stretched_time+dt if gap>float(actual.radius)+.34*sz else 0.
		if stretched_time>=.12:
			_let_go(true,"몸이 걸려 잡은 손이 풀렸어.")
			return
	var strain:=0. if monster_swing_locked() else ratio*(.014*swing_speed*swing_speed+.010*absf(previous_speed-swing_speed)/dt)
	var sudden:=maxf(0.,blocked-blocked_speed-.55*sz)
	blocked_speed=blocked
	var purchase:=attachment_security()
	grip_strain=clampf(grip_strain+(strain*dt+.14*sudden*ratio/sz)/purchase-dt*.08,0.,1.)
	if grip_strain>=1.:
		if escape_effort>0.: technique.emit("grab_escape",holder,held)
		_let_go(true,"몸이 장애물에 걸려 손이 풀렸어." if blocked>1. else "휘두르던 몸의 관성에 손이 풀렸어.")

func _swing_grip(dt:float, input:Dictionary, captive_input:Dictionary) -> void:
	var old_delta:=partner.planar_position()-rider.planar_position()
	if not one_hand() and old_delta.length_squared()>.0001: hold_axis=old_delta.normalized()
	var ratio:=partner.mass/maxf(rider.mass,1.0)
	# Meet the extended palms first, then bend the elbows and bring the
	# opponent in. A running catch starts at greater reach than a clinch.
	var close_radius:=maxf(rider.radius()+partner.radius()+.04,1.30*rider.size_factor)
	if grip_part in ["tail","arms","legs"] and not grip_joint.is_empty():
		close_radius=maxf(grip_root_span,rider.radius()+partner.radius())
	if head_grip and not rear_grip:
		# A bent neck projects beyond the captive's pelvis. With the same
		# palm contact, the two roots must stand farther apart than in a hug.
		close_radius=maxf(close_radius,(rider.size_factor+partner.size_factor)*.89)
	grip_radius=move_toward(grip_radius,close_radius,dt*2.3*rider.size_factor)
	var aim:Vector2=input.get("hold_aim",hold_axis)
	var steering:bool=input.get("has_hold_aim",false) and not aim.is_zero_approx()
	var error:=hold_axis.angle_to(aim) if steering else 0.0
	var carried:=one_hand()
	var dinosaur:bool=partner.get_meta("dinosaur",false)
	var light_captive:bool=(dinosaur or partner.versus_rules) and partner.size_factor<.5*rider.size_factor
	# A lifted body is swung by the arm against its own inertia: the heavier it
	# is relative to the holder, the lower the top speed and the slower it winds up.
	var heft:=1.+7.*clampf(ratio-.12,0.,2.)
	var max_speed:=13. if light_captive else (10./heft if carried else clampf(3.5/sqrt(ratio),1.6,4.4))
	if carried: max_speed=maxf(max_speed,1.3)
	var wanted:=clampf(error*(13. if carried else 5.),-max_speed,max_speed)
	var old_speed:=swing_speed
	var angular_accel:=96. if light_captive else (maxf(6.,75./heft) if carried else clampf(11.5/ratio,4.2,18.0))
	swing_speed=move_toward(swing_speed,wanted,dt*angular_accel)
	var next_axis:=hold_axis.rotated(swing_speed*dt)
	if steering and absf(error)>.11 and absf(swing_speed)>.42 and (dinosaur or light_captive):
		swing_lock_left=.40
	else: swing_lock_left=maxf(0.,swing_lock_left-dt)
	if monster_swing_locked(): escape_effort=0.
	else: _struggle(dt,captive_input)
	if carried:
		_carry_from_joint(dt,next_axis,old_speed)
		return
	var escape:Vector2=captive_input.get("aim",hold_axis)
	if escape.is_zero_approx(): escape=hold_axis
	var away:=maxf(.3,escape.dot(hold_axis))*escape_effort
	var across:=escape.dot(hold_axis.orthogonal())*escape_effort
	var captive_share:=rider.mass*2.3/(rider.mass*2.3+partner.mass)
	if not steering and escape_effort<=0.0:
		captive_share=rider.mass/(rider.mass+partner.mass)
	var correction:=(next_axis*grip_radius-old_delta).limit_length((grip_radius*absf(swing_speed)+4.5)*dt)
	var pull:=(hold_axis*away+hold_axis.orthogonal()*across*.44)*clampf(.72*ratio,.2,1.4)*dt
	var blocked_body:=_grip_step(partner,correction*captive_share+pull,dt)
	var blocked_foot:=_grip_step(rider,-correction*(1.0-captive_share)+pull,dt)
	var new_delta:=partner.planar_position()-rider.planar_position()
	if new_delta.length_squared()>.001: hold_axis=new_delta.normalized()
	rider.facing=hold_axis
	if not grip_joint.is_empty():
		var anchor:=partner.joint_sample(grip_joint)
		if not anchor.is_empty():
			var hand_axis:=rider.planar_position().direction_to(Vector2(anchor.center.x,anchor.center.z))
			if not hand_axis.is_zero_approx(): rider.facing=hand_axis
	var twist_limit:=.52 if grip_part=="tail" else (.24 if grip_part in ["arms","legs"] else 0.)
	partner.facing=hold_axis.rotated(captive_heading_offset+clampf(swing_speed*.15,-twist_limit,twist_limit))
	partner.launch_lift=move_toward(partner.launch_lift,0.,dt*5.0)
	var moved:=old_delta.angle_to(new_delta)
	var obstruction:=maxf(0.0,absf(swing_speed)-absf(moved)/dt)
	var reversal:=clampf(-signf(old_speed)*wanted,0.,max_speed)*absf(old_speed)/max_speed
	# A held direction alone does not earn escape progress. Hard turns and
	# an actual obstacle still load the arms even if the captive is passive.
	var blocked:=maxf(blocked_body,blocked_foot)
	var load:=ratio*(swing_speed*swing_speed*.005+reversal*.028+obstruction*.14+blocked*.17)
	if monster_swing_locked(): load=ratio*(obstruction*.14+blocked*.17)
	# Charge only newly stopped speed as a collision impulse. Sustained
	# pressure against the same wall contributes the slower load above.
	var sudden_stop:float=maxf(0.,blocked-blocked_speed-.55*rider.size_factor)
	blocked_speed=blocked
	var capacity:=attachment_security()
	grip_strain=clampf(grip_strain+(load*dt+.16*sudden_stop*ratio/rider.size_factor)/capacity-.078*dt,0.0,1.0)
	holder_velocity=((rider.planar_position()-rider.before_move)/dt).limit_length(12.0)
	captive_velocity=((partner.planar_position()-partner.before_move)/dt).limit_length(12.0)
	# Even a still holder loses the grip if the bodies are wrenched apart
	# by a sufficiently strong hit, or an obstruction takes up all reach.
	var torn_apart:=new_delta.length()>grip_radius+.65*maxf(rider.size_factor,partner.size_factor)
	if torn_apart:
		# The pelvis can be far from the hand still gripping a tail, limb
		# or swinging head. Use the actual anchor before declaring a slip.
		var anchor:=partner.joint_sample(grip_joint)
		if not anchor.is_empty():
			for palm in contact_pose(rider):
				if palm.id not in ["left_hand","right_hand"]: continue
				var reach:float=palm.radius+anchor.radius+.24*rider.size_factor
				if palm.center.distance_squared_to(anchor.center)<=reach*reach:
					torn_apart=false
					break
	stretched_time=stretched_time+dt if torn_apart else 0.
	torn_apart=stretched_time>=.08
	if grip_strain>=1.0 or torn_apart:
		var struggled:=escape_effort>0.0 and grip_strain>=1.0
		if struggled: technique.emit("grab_escape",rider,partner)
		var cause:="팔 길이 밖으로 몸이 벌어져 놓쳤어." if torn_apart else "휘두르던 몸의 관성을 버티지 못해 놓쳤어."
		if struggled: cause="상대가 몸을 비틀어 손을 풀었어."
		if blocked>1.: cause="장애물에 걸린 충격으로 손이 풀렸어."
		_let_go(true,cause)
		return
	if not monster_swing_locked(): _shake_balance(dt,steering,moved,ratio)

func _begin_spin(input:Dictionary) -> void:
	var actor:=rider
	var body:=partner
	var joint:=body.joint_sample(ride_joint if connection=="ride" else grip_joint)
	if joint.is_empty(): return
	var hand:Vector3=joint.center
	var aim:=actor.planar_position().direction_to(Vector2(hand.x,hand.z))
	if aim.is_zero_approx(): aim=actor.facing
	if connection=="ride":
		_catch(actor,body,aim,joint,true)
	dual_clinch=false
	for fighter:Fighter in [actor,body]:
		fighter.held_strike=""
		fighter.queued_held_strike=""
	spin_active=true
	spin_rate=0.
	spin_walk=Vector2.ZERO
	hold_axis=aim
	pivot_hand=hand
	var toward_cursor:Vector2=input.get("hold_aim",aim)
	var initial_turn:=aim.cross(toward_cursor) if input.get("has_hold_aim",false) else 0.
	spin_sign=signf(initial_turn) if absf(initial_turn)>.12 else (signf(swing_speed) if absf(swing_speed)>.6 else 1.)
	var joint_arm:=Vector2(hand.x,hand.z)-body.planar_position()
	var lever:=joint_arm.length()/actor.size_factor
	spin_inertia=1.+body.mass/actor.mass*(1.+lever*lever*.40)
	if body.get_meta("dinosaur",false):
		spin_body_offset=joint_arm.angle_to(body.facing) if not joint_arm.is_zero_approx() else 0.
	else:
		spin_body_offset=PI if grip_part=="legs" else 0.
	swing_speed=0.
	escape_effort=0.
	partner.control_locked_time=0.
	holder_velocity=Vector2.ZERO
	captive_velocity=Vector2.ZERO
	captive_spin=0.
	technique.emit("spin_start",actor,body)

func _advance_spin(dt:float,input:Dictionary) -> void:
	var holder:=rider
	var body:=partner
	var size:=holder.size_factor
	# The longer joint-to-hips lever on a tail costs more angular acceleration.
	var anchor:=body.joint_sample(grip_joint)
	if anchor.is_empty():
		_let_go(true)
		return
	var hand:Vector3=anchor.center
	var lever:=Vector2(hand.x,hand.z).distance_to(body.planar_position())/size
	var limit:=9.6/sqrt(spin_inertia)
	var drive:=lerpf(3.25,6.8,smoothstep(0.,.72,absf(spin_rate)/limit))
	spin_rate=move_toward(spin_rate,spin_sign*limit,dt*drive/spin_inertia)
	swing_speed=spin_rate
	hold_axis=hold_axis.rotated(spin_rate*dt).normalized()
	var heading:Vector2=input.get("spin_move_aim",Vector2.ZERO)
	var walking:bool=input.get("spin_move",false) and not heading.is_zero_approx()
	var walk_speed:=3.5*sqrt(size/spin_inertia)
	var wanted:=heading.normalized()*walk_speed if walking else Vector2.ZERO
	spin_walk=spin_walk.move_toward(wanted,dt*(4.1 if walking else 8.2)/sqrt(spin_inertia))
	var from:=holder.planar_position()
	_grip_step(holder,spin_walk*dt,dt)
	if not spin_active: return
	var footwork:=holder.planar_position()-from
	spin_walk=footwork/dt
	pivot_hand+=Vector3(footwork.x,0.,footwork.y)
	holder.facing=hold_axis
	holder.mount_lift=move_toward(holder.mount_lift,0.,dt*3.*size)
	var rig=body.get_meta("joint_rig",null)
	var arms=holder.get_meta("joint_rig",null)
	var swing_height:=clampf(1.57+absf(spin_rate)*.052,1.57,1.84)*size
	var goal:=holder.global_position+Vector3(hold_axis.x*1.09*size,swing_height,hold_axis.y*1.09*size)
	pivot_hand=pivot_hand.move_toward(goal,(3.6+absf(spin_rate)*1.65)*size*dt)
	var bearing:=(-hold_axis).rotated(spin_body_offset)
	var previous_facing:=body.facing
	var yaw:=body.facing.angle_to(bearing)
	var settling:=minf(1.,absf(spin_rate)*.65)
	# As tension builds the hips trail the gripping hands and swing out.
	body.facing=body.facing.rotated(clampf(yaw,-dt*(1.4+absf(spin_rate)),dt*(1.4+absf(spin_rate))))
	var pitch:=.52*(1.-settling)+.24 if grip_part=="legs" else (-.36*(1.-settling)-.09 if grip_part=="tail" else 0.)
	if not body.get_meta("dinosaur",false):
		# The body trails the gripped end as centrifugal load straightens it.
		# An ankle hold inverts the legs; a chest or head hold raises the feet outward.
		pitch=lerpf(2.62,1.69,settling) if grip_part=="legs" else lerpf(.28,1.25,settling)
	body.carry_pitch=move_toward(body.carry_pitch,pitch,dt*2.4)
	if is_instance_valid(rig): rig.apply_carry_pose(body)
	anchor=body.joint_sample(grip_joint)
	hand=anchor.center
	var correction:=Vector2(pivot_hand.x-hand.x,pivot_hand.z-hand.z)
	body.launch_lift=move_toward(body.launch_lift,maxf(0.,body.launch_lift+pivot_hand.y-hand.y),3.6*size*dt)
	if is_instance_valid(rig): rig.apply_carry_pose(body)
	var blocked:=_grip_step(body,correction.limit_length((4.+absf(spin_rate)*(lever+1.4))*size*dt),dt)
	if not spin_active: return
	var measured:=(body.planar_position()-body.before_move)/dt
	captive_velocity=measured.limit_length(23.)
	captive_spin=previous_facing.angle_to(body.facing)/dt
	holder_velocity=((holder.planar_position()-holder.before_move)/dt).limit_length(12.)
	var actual:=body.joint_sample(grip_joint)
	if is_instance_valid(arms) and arms.has_method("seat_spin_hands"): arms.seat_spin_hands(actual,holder)
	# The wall or a separate attack can still break a hold. Angular speed
	# and the captive's own struggle do not count as an external impact.
	var excess:=maxf(0.,Vector3(actual.center).distance_to(pivot_hand)-float(actual.radius)-.42*size)
	stretched_time=stretched_time+dt if blocked>.5 and excess>.15*size else 0.
	if blocked>.5: spin_rate=move_toward(spin_rate,0.,minf(dt*15.,blocked*.2))
	if stretched_time>.21: _let_go(true,"몸이 장애물에 걸려 손이 풀렸어.")

func _advance_link(dt: float, input: Dictionary, captive_input: Dictionary) -> bool:
	if connection=="": return false
	if rider.eliminated() or partner.eliminated() or rider.link_owner!=self or partner.link_owner!=self:
		_release()
		return false
	hold_clock+=dt
	if connection=="head_fall":
		_advance_head_fall(dt)
		return true
	if not spin_active and (input.get("spin_press",false) or input.get("spin_monster",false)) and can_spin_monster():
		if input.get("spin_release",false) and connection=="ride":
			_release()
			return true
		_begin_spin(input)
	if connection=="ride":
		_advance_ride(dt,input,captive_input)
		return true
	if connection=="hold":
		if rider.state!="holding" or partner.state!="held" or rider.stun_left>0.:
			_let_go(true,"균형을 잃어 잡은 손이 풀렸어.")
			return false
		if spin_active:
			if input.get("spin_release",false) or not input.get("spin_monster",false):
				_let_go(false)
			else: _advance_spin(dt,input)
			return true
		if one_hand() and rider.swallow_target==null and (input.get("ground_slam",false) or slam_windup>=0.):
			slam_windup=maxf(0.,slam_windup)+dt
			_swing_grip(dt,{},captive_input)
			if connection=="hold" and slam_windup>=.44: _slam_to_floor()
			return true
		if input.get("release",false) or (dual_clinch and captive_input.get("release",false)): _let_go(false)
		elif rider.swallow_target==partner or (input.get("grab",false) and can_swallow()):
			_feed_captive(dt,captive_input)
		else:
			_swing_grip(dt,input,captive_input)
			var neck_at:Vector3=partner.joint_sample(grip_joint).get("center",partner.global_position+Vector3.UP*2.*partner.size_factor) if connection=="hold" and head_grip else Vector3.ZERO
			if connection=="hold" and head_grip and not one_hand() and _neck_yields(dt,false,neck_at):
				technique.emit("neck_collapse",rider,partner)
				_takedown(hold_axis,.8)
			if connection=="hold":
				_hold_attacks(dt,input,captive_input)
		return true
	if rider.state not in ["mount","pound","mounted"] or not partner.grounded_target():
		_release()
		return false
	var pinned_dino:bool=partner.get_meta("dinosaur",false)
	if pinned_dino and rider.state!="mount" and input.get("grab",false):
		_release()
		return true
	_resist_rider(dt,captive_input,input.get("defend",false) and rider.state=="mounted")
	if buck_strain>=1.:
		_shake_rider_off()
		return true
	if partner.planar_position().distance_to(mount_target_origin)>.60*partner.size_factor or rider.stun_left>0:
		_release()
		return false
	if rider.state=="mount":
		var phase:=clampf(rider.action_time/mount_duration,0.0,1.0)
		var step_to:=mount_from.lerp(mount_to,smoothstep(0.,1.,phase))
		var stride:=11.*rider.size_factor*dt
		rider.nudge((step_to-rider.planar_position()).limit_length(stride))
		rider.mount_lift=lerpf(initial_height,mount_seat_height,phase)+sin(PI*phase)*.56*rider.size_factor
		if rider.planar_position().distance_to(step_to)>.25*rider.size_factor:
			_release()
			return false
	elif rider.planar_position().distance_to(mount_to)>.44*rider.size_factor:
		_release()
		return false
	var supported:=smoothstep(.48,1.,rider.action_time/maxf(.01,mount_duration)) if rider.state=="mount" else 1.
	partner.add_ground_load(rider,rider.mass*supported)
	if pinned_dino and partner.state=="rise" and supported>0. and rider.mass>=partner.mass*Fighter.PIN_HOLD_RATIO:
		partner.fall(partner.fall_dir)
	if partner.state=="rise":
		# Once the hips rise past the rider's base of support, the seat
		# slips off. Standing up supplies no sideways launch impulse.
		var lift_limit:=lerpf(.34,.78,smoothstep(.12,1.25,rider.mass/maxf(1.,partner.mass)))
		if partner.recovery_fraction()>=lift_limit:
			_release()
			relink_delay=.32
			contact_lock=maxf(contact_lock,.20)
			return true
	rider.slam_target=partner
	rider.slam_aim=ground_strike_point(rider,partner)
	if rider.state=="mount" and rider.action_time>=mount_duration:
		first_strike=true
		rider.begin_pound()
		pounder=rider
	elif rider.state=="pound":
		if input.get("act",false) and rider.action_time>=.41: follow_queued=true
		if pounder==rider and rider.action_time>=.32:
			pounder=null
			var interrupts:bool=not partner.get_meta("dinosaur",false) or rider.mass>=partner.mass*.72
			_land_pound(rider,partner,hold_axis,first_strike,{},interrupts)
			first_strike=false
	elif rider.state=="mounted":
		if follow_queued or input.get("act",false):
			follow_queued=false
			rider.begin_pound()
			pounder=rider
		elif input.get("grab",false) or (not partner.get_meta("dinosaur",false) and partner.finisher_floor<=0.0 and (input.get("move",false) or rider.action_time>1.5)):
			_release()
	return true

func _feed_captive(dt:float,captive_input:Dictionary={}) -> void:
	var eater:=rider
	var meal:=partner
	if eater.swallow_target==null:
		var start:=meal.global_position+Vector3.UP*(meal.launch_lift+.95*meal.size_factor)
		eater.begin_swallow(meal,start)
	if eater.stun_left>0. or eater.mass_lost>eater.swallow_mass_lost or not can_swallow():
		_let_go(false)
		return
	_struggle(dt,captive_input,true)
	if grip_strain>=1.:
		_let_go(true,"입에 닿기 전에 손가락 사이로 빠져나왔어.")
		return
	var bite:=eater.swallow_point()
	var prior:=meal.planar_position()
	var dest:=Vector2(bite.x,bite.z)
	meal.nudge(dest-prior)
	captive_velocity=((meal.planar_position()-prior)/maxf(dt,.0001)).limit_length(9.)
	meal.launch_lift=maxf(0.,bite.y-meal.global_position.y-.95*meal.size_factor)
	if eater.swallow_time<Fighter.SWALLOW_BITE: return
	if dest.distance_to(meal.planar_position())>eater.size_factor*.36:
		_let_go(false)
		return
	if meal.arena_survival:
		var consumed:=meal.lose_mass(meal.mass,true)
		eater.finish_swallow(consumed)
		_release()
		relink_delay=.45
		event.emit("삼키기 ×2 · 남은 1 kg으로 대련을 이어가.")
		return
	var amount:=meal.mass
	eater.finish_swallow(amount)
	_release()
	meal.mass=0.
	meal.enter_action("out")
	meal.hide()
	defeated.emit(meal)
	event.emit("삼키기 ×2 · 질량 흡수")

static func _ground_surface(actor: Fighter, target: Fighter) -> Dictionary:
	var best:Dictionary={}
	var nearest:=INF
	# A long fallen giant may be in reach by its shin or head while its
	# root is far away. Prefer the trunk when surfaces are equally close.
	for point in contact_pose(target):
		var center:Vector3=point.center
		var horizontal:=actor.planar_position()-Vector2(center.x,center.z)
		var distance:=horizontal.length()-.60*float(point.radius)
		var side:=horizontal.normalized()
		var surface:=center+Vector3(side.x*.60,.80,side.y*.60)*float(point.radius)
		if surface.y>actor.global_position.y+2.75*actor.size_factor: continue
		var rank:=distance+(.25*target.size_factor if point.part in ["legs","arms"] else 0.0)
		if rank>=nearest: continue
		nearest=rank
		best={"position":surface,"part":point.part,"joint":point.id,"distance":distance}
	return best

static func ground_strike_point(actor: Fighter, target: Fighter) -> Vector3:
	return _ground_surface(actor,target).get("position",target.global_position)

static func can_leap_mount(actor:Fighter,target:Fighter,from_ride:=false) -> bool:
	if actor.grace>0 or target.grace>0 or target.overlooks(actor) or not target.grounded_target(): return false
	if actor.eliminated() or target.eliminated(): return false
	if from_ride:
		if actor.link_owner==null or actor.link_owner!=target.link_owner or actor.link_owner.connection!="ride": return false
	elif actor.link_owner!=null or target.link_owner!=null: return false
	var point:=_mount_seat(target,actor)
	var start:=actor.global_position+Vector3.UP*.8*actor.size_factor
	point.y=start.y
	if start.distance_to(point)>3.3*actor.size_factor: return false
	var ray:=PhysicsRayQueryParameters3D.create(start,point,1,[actor.get_rid(),target.get_rid()])
	return actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

static func can_ground_strike(actor: Fighter, target: Fighter) -> bool:
	if actor.grace>0.0 or target.grace>0.0 or target.overlooks(actor): return false
	if not target.grounded_target() or target.eliminated() or actor.eliminated(): return false
	if actor.link_owner!=null and actor.link_owner!=target.link_owner: return false
	if actor.planar_position().distance_to(target.planar_position())>1.8*actor.size_factor+2.0*target.size_factor: return false
	var near:=_ground_surface(actor,target)
	return not near.is_empty() and float(near.distance)<=1.69*actor.size_factor and float(near.position.y)-actor.global_position.y<=2.75*actor.size_factor

func _land_pound(actor: Fighter, target: Fighter, axis: Vector2, automatic: bool, surface:Dictionary={},can_interrupt:=true) -> void:
	var near:=_ground_surface(actor,target) if surface.is_empty() else surface
	var part:String=near.get("part","torso")
	if target.state=="rise" and can_interrupt:
		target.fall(axis,1.2,target.landing_style)
		technique.emit("recovery_hit",actor,target)
	target.record_impact(axis,part)
	target.record_joint_contact(near.get("joint",""),near.get("position",target.global_position),Vector3.DOWN,1.22)
	impact.emit(near.get("position",target.global_position),axis,1.22,part)
	if can_interrupt: target.weakpoint_hit(axis,part,4.4,actor.mass,"pound")
	_damage(target,12.0*clampf(actor.mass/maxf(target.mass,1),.7,1.8),axis,false,actor)
	technique.emit("mount_first" if automatic else "pound",actor,target)
	event.emit("착지 파운딩 · 좌클릭으로 연속 타격" if automatic else "내려치기 적중")

func _queue_hold_attack(actor:Fighter,input:Dictionary) -> void:
	if actor.stun_left>0 or actor.grace>0:
		actor.queued_held_strike=""
		return
	var command:String=input.get("held_strike","")
	if command in ["punch","kick"] or (command=="head" and not dual_clinch): actor.queued_held_strike=command
	if actor.held_strike.is_empty() and not actor.queued_held_strike.is_empty():
		actor.held_strike=actor.queued_held_strike
		actor.queued_held_strike=""
		actor.held_strike_time=0.
		actor.held_strike_spent=false

func _hold_attacks(dt:float,input:Dictionary,captive_input:Dictionary) -> void:
	_queue_hold_attack(rider,input)
	var first:=rider
	var second:=partner
	var competing_kicks:=false
	if dual_clinch:
		_queue_hold_attack(partner,captive_input)
		competing_kicks=rider.held_strike=="kick" and partner.held_strike=="kick"
		var partner_first:=partner.held_strike=="kick" and rider.held_strike!="kick"
		if competing_kicks:
			partner_first=partner.held_strike_time>rider.held_strike_time or (is_equal_approx(partner.held_strike_time,rider.held_strike_time) and partner.mass>rider.mass)
		if partner_first:
			first=partner
			second=rider
	if first.held_strike.is_empty() and (not dual_clinch or second.held_strike.is_empty()): return
	var first_parts:=contact_pose(first)
	var second_parts:=contact_pose(second)
	if not first.held_strike.is_empty() and not first.held_strike_spent:
		_strike_if_touching(first,second,first_parts,second_parts,[],[],dt,true)
	if not dual_clinch or connection!="hold" or first.grace>0 or second.grace>0 or first.eliminated() or second.eliminated(): return
	# A slower-started kick may land only after the earlier one has missed.
	if competing_kicks and first.held_strike_time<=.54: return
	if not second.held_strike.is_empty() and not second.held_strike_spent:
		_strike_if_touching(second,first,second_parts,first_parts,[],[],dt,true)

func _palm_at_slam_surface(actor:Fighter, target:Fighter) -> Dictionary:
	var skin:=contact_pose(target)
	for palm in contact_pose(actor):
		if palm.id not in ["left_hand","right_hand"]: continue
		for joint in skin:
			var reach:float=palm.radius+joint.radius+.045*actor.size_factor
			if palm.center.distance_squared_to(joint.center)<=reach*reach:
				var normal:Vector3=joint.center.direction_to(palm.center)
				return {"part":joint.part,"joint":joint.id,"position":joint.center+normal*float(joint.radius)}
	return {}

func _strike_if_touching(actor:Fighter, victim:Fighter, parts:Array[Dictionary], skin:Array[Dictionary], old_parts:Array[Dictionary], old_skin:Array[Dictionary], dt:float, held:=false) -> bool:
	var kind:=actor.held_strike if held else actor.state
	if not held and kind!="clothesline" and is_instance_valid(actor.aimed_enemy) and actor.aimed_enemy!=victim: return false
	var elapsed:=actor.held_strike_time if held else actor.action_time
	if not held and (actor.hand_spent or victim.link_owner==actor.link_owner and actor.link_owner!=null): return false
	var limb_ids:Array
	match kind:
		"punch":
			if elapsed<.095 or elapsed>.43: return false
			limb_ids=["left_hand","left_forearm"] if actor.strike_followup and not held else ["right_hand","right_forearm"]
			if actor.get_meta("dino_bite",false): limb_ids=["muzzle","jaw"]
		"kick":
			if elapsed<.155 or elapsed>.54: return false
			limb_ids=["right_knee","right_shin","right_foot"] if held and dual_clinch else (["right_knee","right_shin"] if held else ["right_foot","right_shin"])
		"head":
			# Headbutt skill: the captive is hauled up to the face and met with the forehead.
			if not held or elapsed<.20 or elapsed>.52: return false
			limb_ids=["head"]
		"stomp":
			if elapsed<.26 or elapsed>.58 or actor.slam_target!=victim or not victim.grounded_target(): return false
			limb_ids=["right_foot"]
		"clothesline":
			if elapsed<.15 or actor.move_speed<actor.charge_exit_speed() or victim.get_instance_id() in actor.clothesline_targets: return false
			var right:=Vector2(actor.facing.y,-actor.facing.x)
			if right.dot(victim.planar_position()-actor.planar_position())<.40*actor.size_factor: return false
			limb_ids=["right_hand","right_forearm","right_elbow","right_arm"]
		_: return false
	var limbs:Array[Dictionary]=[]
	var old_limbs:Array[Dictionary]=[]
	for i in parts.size():
		if parts[i].id not in limb_ids: continue
		limbs.append(parts[i])
		if old_parts.size()==parts.size(): old_limbs.append(old_parts[i])
	var surfaces:Array[Dictionary]=[]
	var previous:Array[Dictionary]=[]
	for i in skin.size():
		if (held or kind=="clothesline") and skin[i].part=="arms": continue
		if kind=="kick" and not held and (actor.low_kick or actor.strike_followup) and not crushable_size(actor,victim) and not victim.grounded_target() and victim.state!="jump" and skin[i].part!="legs": continue
		surfaces.append(skin[i])
		if old_skin.size()==skin.size(): previous.append(old_skin[i])
	var hit:=_first_contact(limbs,surfaces,old_limbs,previous,actor,victim,dt)
	if hit.is_empty() and kind in ["punch","kick","head"] and not limbs.is_empty():
		# Allow a small skin margin around the moving hand or boot, only
		# after testing exact contact so an earlier near miss cannot steal it.
		var forward:=victim.planar_position()-actor.planar_position()
		if not held and actor.facing.dot(forward.normalized())<.28: return false
		var margin:float=(.80 if kind=="head" else (.25 if held else .20))*actor.size_factor
		for i in limbs.size():
			limbs[i]=limbs[i].duplicate()
			limbs[i].radius+=margin
		hit=_first_contact(limbs,surfaces,old_limbs,previous,actor,victim,dt)
	if hit.is_empty(): return false
	if kind in ["punch","kick"]:
		var joint_origin:=actor.global_position+Vector3.UP*(1.10 if kind=="kick" else 1.95)*actor.size_factor
		var ray:=PhysicsRayQueryParameters3D.create(joint_origin,hit.point,1,[actor.get_rid(),victim.get_rid()])
		if not actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	var relative:Vector3=hit.va-hit.vb
	var floor_speed:=3.5 if kind=="punch" else (4.6 if kind=="kick" else (5.4 if kind=="head" else 4.4))
	var speed:=clampf(maxf(floor_speed,hit.speed),0.0,11.5)
	if kind=="kick" and not held and _block_contact(actor,victim,kind,hit.a,hit.b,hit.point,actor.facing,speed): return true
	if kind=="clothesline":
		# A stationary target is swept by the runner; a target running alongside
		# feels no clothesline when it happens to brush the outstretched arm.
		speed=clampf(maxf(float(hit.speed),relative.dot(Vector3(actor.facing.x,0,actor.facing.y))*.90),0.0,12.0)
		if speed<2.0: return false
	var direction:=actor.facing
	var where:Vector3=hit.point
	var joint:Dictionary=hit.b
	var normal:Vector3=hit.normal
	if kind=="stomp": normal=Vector3.DOWN
	var local_weight:=actor.mass/(actor.mass+victim.mass)
	var effect:=1.0 if held or kind=="stomp" else actor.attack_effect_against(victim)
	var high_hook:bool=kind=="clothesline" and joint.part=="head" and _can_lose_footing(victim)
	var impulse:=speed*.70
	var severity:=clampf(impulse*(.11+.12*local_weight),.13,1.35)
	if kind=="punch":
		# A fist can stun the head without moving the entire body as far as
		# a shoulder charge. Keep the attacker close enough to follow up.
		impulse*=.35
		# An even jab only jolts the body. The mass behind a fist or bite and its
		# speed decide how far it rocks: a much heavier blow can take the feet away.
		var ratio:=actor.mass/maxf(.01,victim.mass)
		severity=minf(1.1,(.16+.05*speed)*clampf(pow(ratio,.6),.35,2.6))
	if held:
		actor.held_strike_spent=true
	elif kind=="clothesline": actor.clothesline_targets.append(victim.get_instance_id())
	else: actor.hand_spent=true
	# The power band only gates mass loss. A blow that lands still jolts the
	# body it lands on, scaled by the mass behind it.
	var sway:=effect
	if effect<=0.0 and kind!="stomp" and actor.attack_ratio_against(victim)>0.:
		sway=.55*clampf(sqrt(actor.mass/maxf(.01,victim.mass)),.3,1.)
	if not held:
		if sway>0.0:
			_unbalance(victim,actor,direction,joint,impulse*local_weight*sway,severity*sway,victim.state=="jump")
		actor.recoil-=direction*impulse*(1.0-local_weight)*(.65 if kind=="clothesline" else .28)
		if kind=="clothesline":
			actor.move_speed=maxf(0.0,actor.move_speed-impulse*(1.0-local_weight)*.35)
	if effect<=0.0 and sway>0.0:
		victim.record_joint_contact(joint.id,where,normal,severity*sway)
	if effect>0.0:
		victim.record_impact(direction,joint.part)
		victim.record_joint_contact(joint.id,where,normal,severity*effect)
		if kind=="kick" and not held and _lower_limb(joint) and _can_lose_footing(victim) and actor.size_factor>=victim.size_factor*.48:
			var guard:=victim.brace_amount*maxf(0.,-victim.facing.dot(direction))
			var leverage:float=6.8 if actor.low_kick or actor.strike_followup else 5.85
			var support_loss:=maxf(leverage,speed*effect)*_foot_load(victim,joint,skin)*(1.-.52*guard)
			victim.weakpoint_hit(direction,"legs",speed,actor.mass,"support_sweep",0.,support_loss)
			if victim.grounded_target(): technique.emit("support_sweep",actor,victim)
		elif not (held and dual_clinch):
			victim.weakpoint_hit(direction,joint.part,speed*effect,actor.mass,kind)
	var base:=5.5 if kind=="punch" else (10.0 if kind=="stomp" else (9.5 if kind=="head" else 7.3))
	var butt_power:float=actor.get_meta("headbutt_power",1.) if kind=="head" else 1.
	base*=butt_power
	var damage:=base*(.62+.76*local_weight)*clampf(speed/5.0,.80,1.30)
	var hooked_fall:bool=high_hook and effect>0. and (victim.state=="down" or (victim.state=="launched" and victim.launch_knockdown))
	if hooked_fall:
		# Landing on the back adds trauma only when the arm actually topples
		# an upright target by the head or neck. Keep the usual damage protections.
		var fall_load:=lerpf(.13,.20,smoothstep(3.5,8.5,speed))
		var trauma:=minf(actor.mass*.24,victim.mass*fall_load)
		damage+=trauma/maxf(.0001,_strike_scale(actor,victim))
	var kick_break:=held and dual_clinch and kind=="kick"
	if held and dual_clinch:
		damage*=clampf(sqrt(actor.mass/maxf(1.,victim.mass)),.55,1.75)
	if actor.strike_followup and not held and kind in ["punch","kick"]: damage*=1.14
	impact.emit(where,direction,severity,joint.part)
	if kind in ["kick","stomp"] and crushable_size(actor,victim):
		if kind=="kick": _kick_away(actor,victim,direction,speed)
		else: _crush(actor,victim,direction,where)
		return true
	var weak:=_weak_contact(victim,actor,joint,where,speed)
	var before_hit:=victim.mass
	_damage(victim,damage*effect+weak,direction,false,actor,false,false,weak>0.)
	if hooked_fall and victim.mass<before_hit:
		technique.emit("technical_clothesline",actor,victim)
	elif effect>0.0 and (kind!="clothesline" or victim.mass<before_hit):
		technique.emit(("held_" if held else "")+kind,actor,victim)
	if kick_break:
		_release()
		var spread:=clampf(4.7+speed*.19,5.,7.)
		actor.recoil-=direction*spread*(1.-local_weight)
		if not victim.eliminated(): victim.recoil+=direction*spread*local_weight
		actor.impulse_source=victim
		victim.impulse_source=actor
		contact_lock=.46
		technique.emit("clinch_kick",actor,victim)
		event.emit("맞잡기 발차기 · 서로 밀려났어.")
		return true
	contact_lock=.24
	if kind=="head" and not victim.eliminated():
		# Both skulls ring: the captive reels hard, the giant's own head snaps back a little.
		victim.imbalance(direction,(.9+.35*clampf(actor.mass/maxf(.01,victim.mass),.4,2.))*butt_power,"head")
		victim.stun_left=maxf(victim.stun_left,.55*butt_power)
		actor.imbalance(-direction,.18,"head")
	var label:String={"punch":"주먹","kick":"무릎" if held else "발차기","stomp":"밟기","clothesline":"오른팔 걸기","head":"박치기"}[kind]
	if actor.strike_followup and not held:
		if kind=="punch": label="왼손 훅"
		elif kind=="kick": label="하단 돌려차기"
	if kind=="punch" and actor.get_meta("dino_bite",false): label="물기"
	event.emit(label+(" 적중" if effect>0.0 else " 막힘"))
	return true

func _ground_contact(dt: float, standing: Fighter, down: Fighter, input: Dictionary, axis: Vector2, distance: float) -> void:
	if standing.grounded_target() or standing.eliminated() or standing.link_owner!=null:
		return
	var cap := standing.radius() + down.radius()
	# A dinosaur can push itself upright under a lighter striker, even
	# while their fists still reach its back.
	var can_pin:=standing.mass>=down.mass*(1.12 if down.get_meta("dinosaur",false) else .90)
	if input.get("grab",false) and input.get("finisher_target")==down and standing.state in ["grab","idle","brake","run","brace"] and _mount_pair(standing,down,axis):
		down.begin_finisher()
		technique.emit("mount_grab",standing,down)
		event.emit("넘어진 상대를 제압했어 · 좌클릭으로 파운딩.")
		return
	if input.get("act",false) and standing.state in ["idle","run","brace","brake"] and can_ground_strike(standing,down):
		standing.begin_pound()
		pounder=standing
		standing.slam_target=down
		standing.slam_aim=ground_strike_point(standing,down)
	# Contact follows the downward swing of the arms. A target that gets
	# up or a third fighter interrupting the attacker can spoil the blow.
	if pounder==standing and standing.state=="pound":
		standing.slam_aim=ground_strike_point(standing,down)
		var towards:=Vector2(standing.slam_aim.x,standing.slam_aim.z)-standing.planar_position()
		if towards.length()>.12 and standing.action_time<.32:
			var animal:bool=standing.get_meta("dinosaur",false)
			if animal: standing._steer_dinosaur(dt,towards,standing.move_speed)
			else:
				var pivot:=clampf(standing.facing.angle_to(towards),-dt*12.0,dt*12.0)
				standing.facing=standing.facing.rotated(pivot)
			# Plant one short step into the downswing. A fallen giant's head
			# and shoulders can move while settling onto their side.
			var reach_gap:=towards.length()-1.18*standing.size_factor
			if reach_gap>0 and standing.facing.dot(towards.normalized())>.55:
				var step_dir:=standing.facing if animal else towards.normalized()
				standing.nudge(step_dir*minf(reach_gap,2.5*standing.size_factor*dt))
		var surface:=_palm_at_slam_surface(standing,down) if standing.action_time>=.21 else {}
		if not surface.is_empty():
			pounder=null
			_land_pound(standing,down,axis,false,surface,can_pin or not down.get_meta("dinosaur",false))
		elif standing.action_time>=.39:
			pounder=null
	var on_top:=distance < cap*.73 and standing.state in ["idle","run","brace","brake","pound","stomp"] and not down.eliminated()
	if on_top:
		down.add_ground_load(standing,standing.mass*(1.-smoothstep(.42,.74,distance/maxf(.01,cap))))
	if down.link_owner==null and on_top and can_pin:
		pin_clock += dt
		var crushable: bool = down.get_meta("minor",false) and standing.mass>down.mass*1.4
		if pin_clock > (0.46 if crushable else 0.85):
			pin_clock = 0.0
			if crushable: _damage(down,down.start_mass*.72,axis)
			else: _damage(down,3.5,axis,false,standing)
			_contact_feedback(down,axis,0.44,"legs")
			event.emit("짓밟기 · 소형 적 압도" if crushable else "짓밟기 · 기상 억제")
	else:
		pin_clock = 0.0

func _body_history(body:Fighter) -> Array[Dictionary]:
	var points:=contact_pose(body).duplicate()
	points[0]=points[0].duplicate()
	points[0].root=body.global_position
	points[0].pose=body.state
	return points

func _continuous(track: Array[Dictionary],body:Fighter,dt:float) -> bool:
	if track.is_empty(): return false
	var at:Vector3=track[0].root
	var center:=body.planar_position()
	# A teleport or a throw that changed pose after the pair's last sample
	# must not become a high-speed limb swinging across the arena.
	if Vector2(at.x,at.z).distance_to(center)>maxf(.9*body.size_factor,(body.drive.length()+body.recoil.length()+3.0)*dt): return false
	return str(track[0].pose)==body.previous_state or str(track[0].pose)==body.state

# Sweep both moving samples along their relative path. The first root of their
# sphere intersection gives the place and fraction of the physics tick where they met.
func _first_contact(points_a: Array[Dictionary], points_b: Array[Dictionary], old_a: Array[Dictionary], old_b: Array[Dictionary], a: Fighter, b: Fighter, dt: float, rising_only:=false) -> Dictionary:
	var best := {}
	var first := 2.0
	var priority := -INF
	var carry_a:=a.drive+a.recoil
	var carry_b:=b.drive+b.recoil
	var step_a:=Vector3(carry_a.x,0,carry_a.y)*dt
	var step_b:=Vector3(carry_b.x,0,carry_b.y)*dt
	var previous_a:=old_a.size()==points_a.size()
	var previous_b:=old_b.size()==points_b.size()
	var starts_b:=PackedVector3Array()
	var bounds_b:Array[AABB]=[]
	var bounds:=AABB()
	for j in points_b.size():
		var ball:=points_b[j]
		var end:Vector3=ball.center
		var start:Vector3=old_b[j].center if previous_b else end-step_b
		# Include the entire swept skin and a small rounding margin for a
		# tangent contact. The original quadratic still chooses the hit.
		var box:=AABB(start,Vector3.ZERO).expand(end).grow(float(ball.radius)+.0001)
		starts_b.append(start)
		bounds_b.append(box)
		bounds=box if j==0 else bounds.merge(box)
	for i in points_a.size():
		var ball_a:=points_a[i]
		if rising_only and ball_a.part=="legs": continue
		var end_a:Vector3=ball_a.center
		var start_a:Vector3=old_a[i].center if previous_a else end_a-step_a
		if rising_only and end_a.y-start_a.y<.38*a.size_factor*dt: continue
		var sweep:=AABB(start_a,Vector3.ZERO).expand(end_a).grow(float(ball_a.radius)+.0001)
		if not sweep.intersects(bounds): continue
		for j in points_b.size():
			if not sweep.intersects(bounds_b[j]): continue
			var ball_b:=points_b[j]
			var end_b:Vector3=ball_b.center
			var start_b:=starts_b[j]
			var separation:=start_b-start_a
			var relative:=(end_a-start_a)-(end_b-start_b)
			var radius:float=ball_a.radius+ball_b.radius
			var c:=separation.length_squared()-radius*radius
			var time:=0.0
			if c>0.0:
				var travel:=relative.length_squared()
				var approach:=relative.dot(separation)
				if travel<.0000001 or approach<=0: continue
				var disc:=approach*approach-travel*c
				if disc<0: continue
				time=(approach-sqrt(disc))/travel
				if time>1.0: continue
			if time>first+.0001: continue
			var ac:=start_a.lerp(end_a,time)
			var bc:=start_b.lerp(end_b,time)
			var normal:=ac.direction_to(bc)
			if normal.is_zero_approx(): normal=relative.normalized()
			var approaching:=relative.dot(normal)/dt
			if rising_only and (normal.y<.55 or relative.y<.52*a.size_factor*dt or approaching<.55 or separation.length()<radius*.64): continue
			# Where more than one part already touches on this tick, select actual
			# closing speed; during a hand stroke favor the palm over its forearm.
			var active_a:bool=ball_a.id in ["left_hand","right_hand"] and a.hand_active()
			var active_b:bool=ball_b.id in ["left_hand","right_hand"] and b.hand_active()
			var rating:=approaching+(3.0 if active_a or active_b else 0.0)
			if absf(time-first)<.0001 and rating<=priority: continue
			first=time
			priority=rating
			best={"a":ball_a,"b":ball_b,"normal":normal,"point":ac+normal*float(ball_a.radius),"va":(end_a-start_a)/dt,"vb":(end_b-start_b)/dt,"time":time,"speed":maxf(0.0,approaching)}
	return best

func _try_rising_launch(actor:Fighter, target:Fighter, limbs:Array[Dictionary], body:Array[Dictionary], old_limbs:Array[Dictionary], old_body:Array[Dictionary], dt:float) -> bool:
	if target.state not in ["jump","launched"] or target.jump_height+target.launch_lift<.13*target.size_factor: return false
	if contact_lock>0. or clash or is_instance_valid(actor.link_owner) or is_instance_valid(target.link_owner): return false
	if actor.stun_left>0. or actor.mass<target.mass*.15 or old_limbs.is_empty() or old_body.is_empty(): return false
	if target.state=="launched" and target.throw_source==actor: return false
	var jumping:=actor.state=="jump" and not actor.special_hit and actor.jump_height>actor.previous_jump_height
	var standing:=actor.state in ["idle","run","brake","brace"] and actor.previous_brace_amount>.12 and actor.brace_velocity<-.5
	if not jumping and not standing: return false
	# A fast side swipe can have a vertical component at the wrist. The
	# attack must originate on the lower body and reach the underside of
	# the higher body, even when their silhouettes overlap on the screen.
	if jumping and actor.jump_height+.07*minf(actor.size_factor,target.size_factor)>=target.jump_height+target.launch_lift: return false
	var hit:=_first_contact(limbs,body,old_limbs,old_body,actor,target,dt,true)
	if hit.is_empty(): return false
	var normal:Vector3=hit.normal
	var limb_speed:Vector3=hit.va
	var relative:Vector3=limb_speed-Vector3(hit.vb)
	var ratio:=2.*actor.mass/(target.mass+actor.mass)
	var force:=minf(limb_speed.y,8.*sqrt(actor.size_factor))*.60+minf(relative.y,12.*sqrt(actor.size_factor))*.40
	var vertical_speed:float=(3.85*sqrt(actor.size_factor)+force*.72)*ratio*lerpf(.75,1.,normal.y)
	if vertical_speed<2.55*sqrt(target.size_factor): return false
	var direction:=Vector2(normal.x,normal.z).normalized()
	if direction.is_zero_approx(): direction=actor.facing
	var height:=target.jump_height+target.launch_lift
	var travel:=target.drive+target.recoil+direction*minf(4.,vertical_speed*.36)
	target.enter_action("launched")
	target.launch_start_height=height
	target.launch_lift=height
	target.jump_height=0.
	target.mount_lift=0.
	# Express the measured upward impulse using the common ballistic arc.
	target.launch_duration=(vertical_speed+sqrt(vertical_speed*vertical_speed+31.*height))/15.5
	target.launch_peak=15.5*target.launch_duration*target.launch_duration/8.
	target.launch_knockdown=true
	target.fall_dir=direction
	target.recoil=travel
	target.drive=Vector2.ZERO
	target.move_speed=0.
	target.throw_source=actor
	target.throw_spin=0.
	target.impulse_source=actor
	actor.recoil-=direction*minf(2.,vertical_speed*.22/ratio)
	if jumping: actor.special_hit=true
	target.record_joint_contact(hit.b.id,hit.point,normal,1.)
	actor.record_joint_contact(hit.a.id,hit.point,-normal,.50)
	var fraction:=clampf(.065+vertical_speed*.016,.08,.22)
	_damage(target,target.mass*fraction,direction,true,actor,true)
	impact.emit(hit.point,direction,1.15,hit.b.part)
	contact_lock=.48
	track_diver=null
	if standing: technique.emit("rise_contact",actor,target)
	technique.emit("rising_launch",actor,target)
	return true

func _catch_contact(holder:Fighter, target:Fighter, hands:Array[Dictionary], body:Array[Dictionary]) -> Dictionary:
	# A selected anatomical grip is owned by the ground/air contact paths.
	# A different palm collision cannot replace an unreachable selection.
	if holder.has_meta("selected_grip_target"): return {}
	if relink_delay>0. or target.overlooks(holder): return {}
	if is_instance_valid(holder.aimed_enemy) and holder.aimed_enemy!=target: return {}
	if holder.state!="grab" or not holder.hand_active() or target.grounded_target() or target.grace>0.: return {}
	if holder.link_owner!=null or target.link_owner!=null or target.state=="slide": return {}
	var ratio:=target.mass/maxf(holder.mass,1.0)
	var incoming:=(target.drive+target.recoil-holder.drive-holder.recoil).length()
	var heavy_trunk:=target.stun_left<=0. and (ratio>2.05 or ratio*(.45+incoming*.065)>1.64)
	var palms:Array[Dictionary]=[]
	for palm in hands:
		if palm.id in ["left_hand","right_hand"]: palms.append(palm)
	if palms.size()!=2: return {}
	var left:Vector3=palms[0].center
	var right:Vector3=palms[1].center
	var best:Dictionary={}
	var best_score:=INF
	for joint in body:
		if heavy_trunk and not str(joint.id).begins_with("tail") and joint.part not in ["arms","legs"]: continue
		var skin:float=joint.radius+maxf(palms[0].radius,palms[1].radius)
		var point:Vector3=joint.center
		var delta:=Vector2(point.x,point.z)-holder.planar_position()
		if delta.length()>.32*holder.size_factor and holder.facing.dot(delta.normalized())<.10: continue
		var nearest:=left if left.is_equal_approx(right) else Geometry3D.get_closest_point_to_segment(point,left,right)
		var palm_gap:=minf(left.distance_to(point),right.distance_to(point))-skin
		var wrapped:=palm_gap<=.36*holder.size_factor and nearest.distance_to(point)<=skin+.23*holder.size_factor
		if not wrapped and palm_gap>.28*holder.size_factor: continue
		var score:=palm_gap
		if target.stun_left>0. and joint.part=="head": score-=.065*holder.size_factor
		if score>=best_score: continue
		best=joint
		best_score=score
	if best.is_empty(): return {}
	# The physical grip must be on our side of a wall, even if a wrist has
	# animated through it already. Raycast from inside the holder's torso.
	var origin:=holder.global_position+Vector3.UP*1.48*holder.size_factor
	var surface:Vector3=best.center+best.center.direction_to(origin)*float(best.radius)
	var ray:=PhysicsRayQueryParameters3D.create(origin,surface,1,[holder.get_rid(),target.get_rid()])
	if not holder.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return {}
	return best

func _try_grip(a: Fighter, b: Fighter, pa: Array[Dictionary], pb: Array[Dictionary], axis: Vector2) -> bool:
	var joint_a:=_catch_contact(a,b,pa,pb)
	var joint_b:=_catch_contact(b,a,pb,pa)
	var catches_a:=not joint_a.is_empty()
	if not catches_a and joint_b.is_empty(): return false
	if catches_a and not joint_b.is_empty():
		# Simultaneous hand contact establishes one hold; mass decides
		# initiative when both entered their grab on the same tick.
		catches_a=a.action_time>b.action_time or (is_equal_approx(a.action_time,b.action_time) and a.mass>=b.mass)
	var holder:=a if catches_a else b
	var target:=b if catches_a else a
	# Palms meeting an active push receive its impact before the grip closes.
	if target.state=="shove" and target.hand_active() and target.facing.dot(-axis if catches_a else axis)>.50: return false
	if guards_grab(holder,target):
		var towards:=holder.planar_position().direction_to(target.planar_position())
		holder.enter_action("recover")
		holder.recoil-=towards*(.85+.44*minf(target.mass/holder.mass,2.))
		target.recoil+=towards*.28*minf(holder.mass/target.mass,1.)
		_contact_feedback(holder,-towards,.36,"arms")
		technique.emit("grab_repelled",holder,target)
		event.emit("공룡이 앞발로 밀쳐냈어 · 옆으로 돌거나 물기가 끝날 때 잡아.")
		return true
	_catch(holder,target,axis if catches_a else -axis,joint_a if catches_a else joint_b)
	return true

static func guards_grab(holder:Fighter, target:Fighter) -> bool:
	if not target.get_meta("dinosaur",false) or target.mass<.70*holder.mass or target.stun_left>0.0: return false
	if target.state not in ["run","idle","brake","brace","punch","kick"]: return false
	if target.state in ["punch","kick"] and target.action_time>.33: return false
	if target.lean.length()>.52 or target.recoil.length()>1.6: return false
	var to_holder:=target.planar_position().direction_to(holder.planar_position())
	return target.facing.dot(to_holder)>.60

func _local_force(f: Fighter, component: Dictionary, velocity_at_part: Vector3, normal: Vector3) -> float:
	var approach:=maxf(0.0,velocity_at_part.dot(normal))
	var state_weight:=1.0
	if f.state=="shove" and f.hand_active() and component.id in ["left_hand","right_hand"]:
		approach+=3.8*f.shove_strength(f.action_time)
	elif f.state=="jump":
		state_weight=1.20 if component.part!="legs" else .74
	elif f.state=="slide":
		state_weight=1.18 if component.part=="legs" else .75
	elif f.state=="down" or f.state=="rise":
		state_weight=.27
	return f.mass*approach*state_weight

func _unbalance(body: Fighter, other: Fighter, direction: Vector2, point: Dictionary, impulse_speed: float, balance: float, aerial: bool) -> void:
	var part:String=point.part
	if body.state=="rise" and balance>.40:
		var style:=body.landing_style
		body.fall(direction,1.20,style)
		body.record_impact(direction,part)
		technique.emit("recovery_hit",other,body)
	else:
		body.imbalance(-direction if part=="legs" else direction,balance,part)
	var knocked_air:=aerial and balance>.72
	body.absorb_impulse(direction,impulse_speed,other.mass,knocked_air,other)

func _rear_head_dive(actor:Fighter, victim:Fighter, limb:Dictionary, struck:Dictionary, relative:Vector3, hit:Dictionary, axis:Vector2) -> float:
	if actor.state!="jump" or actor.special_hit or victim.grounded_target() or victim.link_owner!=null: return 0.0
	if limb.part=="legs" or struck.part!="head": return 0.0
	var approach:=axis.normalized()
	var speed:=Vector2(relative.x,relative.z)
	var exposure:=smoothstep(.28,.81,victim.facing.dot(approach))
	var alignment:=smoothstep(.40,.84,actor.facing.dot(approach))
	var pace:=smoothstep(Fighter.TOP_SPEED*.50,Fighter.TOP_SPEED*.95,actor.jump_entry_speed)
	var contact_speed:=smoothstep(1.6,5.0,minf(float(hit.speed),speed.dot(approach)))
	var skull_rear:Vector3=struck.center-hit.point
	var rear_surface:=Vector2(skull_rear.x,skull_rear.z).dot(victim.facing)/maxf(.01,float(struck.radius))
	# The back of the crown stays vulnerable from above; a contact beyond
	# the middle of the skull is no longer a blow to its rear surface.
	var surface:=smoothstep(-.18,.17,rear_surface)
	var defense:=1.0-smoothstep(.10,.72,victim.brace_amount)
	return pace*exposure*alignment*surface*contact_speed*defense

func _lower_limb(joint: Dictionary) -> bool:
	var id:String=joint.id
	return id.ends_with("_foot") or id.ends_with("_ankle") or id.ends_with("_shin") or id.ends_with("_knee") or id.ends_with("_heel") or id.ends_with("_achilles")

func _can_lose_footing(target:Fighter) -> bool:
	return not target.eliminated() and not target.grounded_target() and target.link_owner==null and target.grace<=0. and target.launch_lift<.13*target.size_factor and target.state not in ["slide","jump","launched"]

func _foot_load(target:Fighter,leg:Dictionary,points:Array[Dictionary]) -> float:
	var foot_id:=str(leg.id).get_slice("_",0)+"_foot"
	for foot in points:
		if foot.id==foot_id:
			var clearance:float=(foot.center.y-foot.radius-target.global_position.y)/target.size_factor
			return lerpf(1.,.70,smoothstep(.14,.64,clearance))
	return 1.

var slip_under:=false
var rng_roll:=RandomNumberGenerator.new()

func _swept_trip(slider:Fighter,target:Fighter,parts:Array[Dictionary],skin:Array[Dictionary],old_parts:Array[Dictionary],old_skin:Array[Dictionary],dt:float,axis:Vector2) -> bool:
	if slider.state!="slide" or slider.special_hit or slider.action_time<.06 or not _can_lose_footing(target): return false
	var boots:Array[Dictionary]=[]
	var previous_boots:Array[Dictionary]=[]
	var legs:Array[Dictionary]=[]
	var previous_legs:Array[Dictionary]=[]
	for i in parts.size():
		if not _lower_limb(parts[i]): continue
		var boot:=parts[i].duplicate()
		boot.radius+=.13*slider.size_factor
		boots.append(boot)
		if old_parts.size()==parts.size(): previous_boots.append(old_parts[i])
	for i in skin.size():
		if not _lower_limb(skin[i]): continue
		legs.append(skin[i])
		if old_skin.size()==skin.size(): previous_legs.append(old_skin[i])
	var hit:=_first_contact(boots,legs,previous_boots,previous_legs,slider,target,dt)
	if hit.is_empty(): return false
	return _sweep_support(slider,target,hit.a,hit.b,hit,hit.normal,axis)

func _sweep_support(slider:Fighter, target:Fighter, boot:Dictionary, leg:Dictionary, hit:Dictionary, normal:Vector3, axis:Vector2) -> bool:
	if slider.state!="slide" or slider.special_hit or not _lower_limb(boot) or not _lower_limb(leg): return false
	if target.grounded_target() or target.state in ["slide","jump","launched","held","holding","mount","mounted"]: return false
	if target.launch_lift>.12*target.size_factor or slider.action_time<.07 or slider.facing.dot(axis)<.45: return false
	var defending_grab:=target.state=="grab"
	var approach:float=(slider.drive-target.drive-target.recoil).dot(slider.facing)
	var closing:float=hit.speed
	if approach<1.25: return false
	var ray_start:Vector3=slider.global_position+Vector3.UP*.24*slider.size_factor
	var ray:=PhysicsRayQueryParameters3D.create(ray_start,hit.point,1,[slider.get_rid(),target.get_rid()])
	if not slider.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	closing=maxf(closing,.55*approach*maxf(0.,slider.facing.dot(axis)))
	if _block_contact(slider,target,"slide",boot,leg,hit.point,slider.facing,closing): return true
	var height_ratio:=slider.size_factor/maxf(target.size_factor,.01)
	var leg_load:=smoothstep(.24,.54,height_ratio)
	var face:=Vector2(normal.x,normal.z)
	var direction:=slider.facing.lerp(face.normalized(),.35).normalized()
	var guard:=target.brace_amount*maxf(0.0,-target.facing.dot(direction))
	var incidence:=clampf(closing/maxf(approach,1.0),0.0,1.0)
	var momentum:=minf(approach,slider.move_speed+maxf(0.0,approach-slider.move_speed)*.52)
	var weight_bearing:=_foot_load(target,leg,contact_pose(target))
	# The boot moves one support, not the opponent's entire body. A grounded
	# sliding fighter still receives horizontal recoil from the contact.
	var effect:=slider.attack_effect_against(target)
	# The power band decides mass loss only. Whether the struck support moves is
	# decided at the contact: momentum, the boot's height on the leg, and how much
	# weight that foot carries. A small slider still rocks a loaded leg.
	var sway:=maxf(effect,1.0 if slider.attack_ratio_against(target)>0. else 0.)
	var trip:=momentum*sqrt(incidence)*(.13+.87*leg_load)*1.75*weight_bearing*(1.0-.70*guard)*sway
	if height_ratio>=.46 and sway>0.:
		var leverage:=7.7*weight_bearing*(1.-.34*guard)*smoothstep(.30,.78,slider.facing.dot(axis))
		trip=maxf(trip,leverage)
	var total:=maxf(slider.mass+target.mass,1.0)
	var impulse:=minf(closing,13.0)*.91*slider.mass*target.mass/total
	var recoil_speed:=impulse/slider.mass
	slider.recoil=(slider.recoil-direction*recoil_speed).limit_length(13.5)
	slider.impulse_source=target
	slider.special_hit=true
	slider.slide_contact_time=slider.action_time
	slider.record_impact(-direction,"recoil")
	slider.record_joint_contact(boot.id,hit.point,-normal,clampf(recoil_speed*.10,.12,.7))
	var severity:=clampf(trip*.105,.025,1.50)
	if sway>0.0:
		target.absorb_impulse(direction,impulse*sway/target.mass,slider.mass,false,slider)
		target.imbalance(-direction,severity,leg.part)
		target.record_joint_contact(leg.id,hit.point,normal,severity)
		target.weakpoint_hit(direction,leg.part,closing,slider.mass,"support_sweep",0.0,trip)
	var trauma:=minf(slider.mass*.38,target.mass*.10)*clampf(trip/9.0,0.0,1.25)
	if effect>0. and crushable_size(slider,target):
		impact.emit(hit.point,direction,.95,"legs")
		_crush(slider,target,direction,hit.point)
		touching=true
		contact_lock=.36
		return true
	var weak:=_weak_contact(target,slider,leg,hit.point,closing)
	if weak>0.:
		target.imbalance(-direction,.35+.32*clampf(approach/Fighter.TOP_SPEED,0.,1.),"legs")
	_damage(target,trauma+weak,direction,false,null,false,false,weak>0.)
	_damage(slider,slider.mass*clampf(recoil_speed*.0035,.0,.065),-direction)
	impact.emit(hit.point,direction,severity,"legs")
	if effect>0.0: technique.emit("slide_legs",slider,target)
	if effect>0.0 and defending_grab: technique.emit("slide_grab",slider,target)
	if guard>.55: technique.emit("low_block",target,slider)
	if target.state=="down":
		technique.emit("support_sweep",slider,target)
		event.emit("지지발을 걷어냈어 · 상대가 넘어져.")
	elif sway==0.0: event.emit("상대가 지지발로 태클을 버텼어.")
	else:
		event.emit("낮춘 자세로 태클을 버텼어." if guard>.55 else "다리에 태클이 닿았어.")
	touching=true
	contact_lock=.36
	return true

func _resolve_parts(a: Fighter,b: Fighter,axis: Vector2,hit: Dictionary) -> void:
	var part_a:Dictionary=hit.a
	var part_b:Dictionary=hit.b
	var normal:Vector3=hit.normal
	var va:Vector3=hit.va
	var vb:Vector3=hit.vb
	var was_a:=a.state
	var was_b:=b.state
	if hit.speed>=.65:
		if was_a in ["jump","slide"] and not a.special_hit and _block_contact(a,b,was_a,part_a,part_b,hit.point,axis,hit.speed): return
		if was_b in ["jump","slide"] and not b.special_hit and _block_contact(b,a,was_b,part_b,part_a,hit.point,-axis,hit.speed): return
	var attack_a:=a.attack_effect_against(b)
	var attack_b:=b.attack_effect_against(a)
	if _sweep_support(a,b,part_a,part_b,hit,normal,axis) or _sweep_support(b,a,part_b,part_a,hit,-normal,-axis): return
	var head_a:=_rear_head_dive(a,b,part_a,part_b,va-vb,hit,axis)*attack_a
	var head_b:=_rear_head_dive(b,a,part_b,part_a,vb-va,hit,-axis)*attack_b
	var push_a:bool=a.state=="shove" and a.hand_active() and part_a.id in ["left_hand","right_hand"] and a.facing.dot(axis)>.25
	var push_b:bool=b.state=="shove" and b.hand_active() and part_b.id in ["left_hand","right_hand"] and b.facing.dot(-axis)>.25
	if push_a and push_b:
		_begin_clash(a,b,axis)
		return
	var a_drive:=_local_force(a,part_a,va,normal)
	var b_drive:=_local_force(b,part_b,vb,-normal)
	var closing:float=hit.speed
	if push_a: closing+=3.8*a.shove_strength(a.action_time)
	if push_b: closing+=3.8*b.shove_strength(b.action_time)
	if closing<.68: return
	# A tiny target's chest or head can sit at boot height. A tackle
	# through that joint is as decisive as sweeping its supporting foot.
	for slider:Fighter in [a,b]:
		if slider.state!="slide" or slider.special_hit or slider.action_time<.07: continue
		var victim:=b if slider==a else a
		var limb:Dictionary=part_a if slider==a else part_b
		var toward:=axis if slider==a else -axis
		if limb.part!="legs" or not crushable_size(slider,victim) or slider.drive.dot(toward)<1.25: continue
		if slider.attack_effect_against(victim)<=0.: continue
		slider.special_hit=true
		slider.slide_contact_time=slider.action_time
		impact.emit(hit.point,toward,.95,"legs")
		_crush(slider,victim,toward,hit.point)
		contact_lock=.36
		return
	var dir:=Vector2(normal.x,normal.z)
	# For a mostly vertical blow the two bodies still unbalance along the
	# incoming horizontal momentum; its vertical component supplies tipping force.
	dir=dir.normalized() if dir.length()>.28 else axis
	# The normal carries ambient collision pressure. Contracting shoulder muscles
	# add a directed palm force even if the two spheres start deeply overlapped.
	if push_a or push_b:
		var planar:=dir*float(hit.speed)
		if push_a: planar+=a.facing*3.8*a.shove_strength(a.action_time)
		if push_b: planar-=b.facing*3.8*b.shove_strength(b.action_time)
		if planar.length_squared()>.001: dir=planar.normalized()
	var total:=a.mass+b.mass
	var reduced:=a.mass*b.mass/maxf(total,1)
	var impulse:=minf(closing,16.0)*1.13*reduced
	var into_a:=impulse/maxf(a.mass,1)
	var into_b:=impulse/maxf(b.mass,1)
	var share_a:=a_drive/(a_drive+b_drive) if a_drive+b_drive>.00001 else .5
	var share_b:=1.0-share_a
	# Reaction is divided by each body's own mass. Foot support and striking
	# with a prepared palm affect angular damage, without deleting the reaction.
	var brace_a:=a.brace_amount*maxf(0.0,a.facing.dot(axis))
	var brace_b:=b.brace_amount*maxf(0.0,b.facing.dot(-axis))
	var balance_a:=_tilt_at_contact(a,part_a,into_a,share_b,push_b,brace_a)
	var balance_b:=_tilt_at_contact(b,part_b,into_b,share_a,push_a,brace_b)
	var posture_a:=a.brace_velocity<-.5 and vb.y<va.y-.5
	var posture_b:=b.brace_velocity<-.5 and va.y<vb.y-.5
	if push_a: a.hand_spent=true
	if push_b: b.hand_spent=true
	if was_a in ["jump","slide"]: a.special_hit=true
	if was_b in ["jump","slide"]: b.special_hit=true
	# Remove incoming drive before giving back the same contact impulse to each
	# body. Retain some forward follow-through when the dive wins the contact.
	var dive_a:=was_a=="jump" and share_a>.57 and not push_b
	var dive_b:=was_b=="jump" and share_b>.57 and not push_a
	var reaction_a:=lerpf(attack_b,1.0,share_a)
	var reaction_b:=lerpf(attack_a,1.0,share_b)
	if reaction_a>0.0:
		_unbalance(a,b,-dir,part_a,into_a*reaction_a,balance_a*reaction_a,was_a=="jump" and not dive_a)
		a.record_joint_contact(part_a.id,hit.point,-normal,balance_a*reaction_a)
	if reaction_b>0.0:
		_unbalance(b,a,dir,part_b,into_b*reaction_b,balance_b*reaction_b,was_b=="jump" and not dive_b)
		b.record_joint_contact(part_b.id,hit.point,normal,balance_b*reaction_b)
	var a_attacks:=head_a>0.0 or (head_b<=0.0 and a_drive>=b_drive)
	var actor:=a if a_attacks else b
	var target:=b if a_attacks else a
	var target_part:String=part_b.part if a_attacks else part_a.part
	var strike_axis:=dir if a_attacks else -dir
	var attack_state:=was_a if a_attacks else was_b
	var striking_limb:Dictionary=part_a if a_attacks else part_b
	if attack_state!="slide" or striking_limb.part=="legs":
		var relative_motion:Vector2=actor.planar_position().direction_to(target.planar_position())
		# Surface angles govern momentum; rear exposure is determined by
		# which side the attacking body actually approached from.
		var from_attack:Vector2=(relative_motion+strike_axis).normalized()
		var rear_quality:=head_a if a_attacks else head_b
		var landed:float=attack_a if a_attacks else attack_b
		# Jumps and slides carry their own momentum into the struck joint even when
		# the power band blocks mass loss; weakpoint_hit weighs the attacker's mass.
		if attack_state in ["jump","slide"] and actor.attack_ratio_against(target)>0.: landed=maxf(landed,.75)
		target.weakpoint_hit(from_attack,target_part,closing*landed,actor.mass,attack_state,rear_quality)
	impact.emit(hit.point,strike_axis,clampf(maxf(balance_a,balance_b),.18,1.50),target_part)
	var contact_scale:=_strike_scale(a,b)
	var loss_a:=into_a*(.20*share_a+1.45*share_b*attack_b)*contact_scale
	var loss_b:=into_b*(.20*share_b+1.45*share_a*attack_a)*contact_scale
	if head_a>0.0:
		var peak:=b.mass*.20*clampf(sqrt(a.mass/maxf(1,b.mass)),.55,1.2)
		loss_b=lerpf(loss_b,maxf(loss_b,peak),head_a)
	if head_b>0.0:
		var peak:=a.mass*.20*clampf(sqrt(b.mass/maxf(1,a.mass)),.55,1.2)
		loss_a=lerpf(loss_a,maxf(loss_a,peak),head_b)
	# Prologue: a much smaller attacker still bites off a little, like a mosquito.
	if a_attacks and attack_a<=0. and a.scaled_world and b.scaled_world and a.attack_ratio_against(b)>0.:
		loss_b=maxf(loss_b,a.mass*.12*clampf(closing/3.,.3,1.))
	if not a_attacks and attack_b<=0. and a.scaled_world and b.scaled_world and b.attack_ratio_against(a)>0.:
		loss_a=maxf(loss_a,b.mass*.12*clampf(closing/3.,.3,1.))
	var weak_a:=0. if a_attacks else _weak_contact(a,b,part_a,hit.point,closing)
	var weak_b:=_weak_contact(b,a,part_b,hit.point,closing) if a_attacks else 0.
	_damage(a,loss_a+weak_a,-dir,head_b>0.0,null,false,false,weak_a>0.)
	_damage(b,loss_b+weak_b,dir,head_a>0.0,null,false,false,weak_b>0.)
	if attack_a>0.0: _special_events(a,b,was_a,was_b,push_a,part_b,brace_b,posture_a)
	if attack_b>0.0: _special_events(b,a,was_b,was_a,push_b,part_a,brace_a,posture_b)
	if dive_a and b.state in ["stagger","launched","down"] and a.state=="jump": _follow_hit(a,b,dir)
	if dive_b and a.state in ["stagger","launched","down"] and b.state=="jump": _follow_hit(b,a,-dir)
	var labels:={"legs":"다리","arms":"팔","head":"머리","torso":"몸통"}
	event.emit("%s 적중 · %s" % [labels[target_part],"기상 중 다시 넘어짐" if was_a=="rise" or was_b=="rise" else ("일어서며 공중 충돌" if posture_a or posture_b else "양쪽에 충격")])
	if maxf(head_a,head_b)>=.70:
		technique.emit("rear_head_dive",actor,target)
		if maxf(head_a,head_b)>=.97 and actor.jump_entry_speed>=Fighter.TOP_SPEED*.95:
			technique.emit("perfect_rear_dive",actor,target)
		event.emit("뒤통수 강타 · 질량 손실과 긴 스턴")
	touching=true
	contact_lock=.36

func _tilt_at_contact(body: Fighter, part: Dictionary, speed: float, opposing_share: float, pushed: bool, brace: float) -> float:
	var height:=clampf((float(part.center.y)-body.global_position.y)/body.size_factor,0,3.1)
	var leverage:=.97+.12*height
	if part.part=="legs": leverage=1.33
	if part.part=="arms": leverage=.82
	var support:=1.0-.45*brace
	if pushed and part.part!="legs": support=1.0+.28*brace
	var severity:=speed*(.048+.245*opposing_share)*leverage*support
	if body.state=="rise": severity*=1.85
	if body.state=="jump" and opposing_share>.32: severity*=1.19
	return clampf(severity,.045,2.8)

func _special_events(actor:Fighter,target:Fighter,act:String,other:String,push:bool,part:Dictionary,brace:float,rising:bool) -> void:
	if push:
		technique.emit("push",actor,target)
		if other=="jump": technique.emit("shove_dive",actor,target)
		if other=="grab": technique.emit("push_grab",actor,target)
		if brace>.50: technique.emit("push_brace",actor,target)
	if act=="slide" and part.part=="legs":
		technique.emit("slide_legs",actor,target)
		if other=="grab": technique.emit("slide_grab",actor,target)
		if brace>.55: technique.emit("low_block",target,actor)
	if act=="jump" and other=="shove" and part.part in ["head","torso"] and not target.hand_spent: technique.emit("jump_push",actor,target)
	if rising and other=="jump": technique.emit("rise_contact",actor,target)

func _follow_hit(actor:Fighter,victim:Fighter,axis:Vector2) -> void:
	# The diving grip can carry a toppling opponent only while the arms
	# are really on them. Take up their separating speed through the grip
	# with equal and opposite impulse before the bodies drift out of reach.
	if _can_land_on(actor,victim):
		var line:=actor.planar_position().direction_to(victim.planar_position())
		var separating:=(victim.drive+victim.recoil-actor.drive-actor.recoil).dot(line)
		if separating>0.0:
			var fraction:=clampf(actor.mass/victim.mass*.88,.22,.95)
			var change:=line*(separating*fraction/(actor.mass+victim.mass))
			actor.recoil+=change*victim.mass
			victim.recoil-=change*actor.mass
	dive_source=actor
	dive_target=victim
	dive_axis=axis
	dive_serial=victim.impact_serial
	source_serial=actor.impact_serial
	dive_window=.83

func _track_clearance(a:Fighter,b:Fighter) -> void:
	if track_diver!=null:
		var other:=b if track_diver==a else a
		var separation:=other.planar_position()-track_diver.planar_position()
		if absf(track_direction.cross(separation))>a.radius()+b.radius() or track_diver.special_hit or (track_diver.state!="jump" and not track_crossed) or (track_pass=="crouch_clear" and other.brace_amount<.60 and not track_crossed):
			track_diver=null
		else:
			if separation.dot(track_direction)<=0 and track_diver.state=="jump": track_crossed=true
			var rear:=INF
			var front:=-INF
			var runner:=last_points_a if track_diver==a else last_points_b
			var obstacle:=last_points_b if track_diver==a else last_points_a
			var along:=Vector3(track_direction.x,0,track_direction.y)
			for part in runner: rear=minf(rear,along.dot(part.center)-float(part.radius))
			for part in obstacle: front=maxf(front,along.dot(part.center)+float(part.radius))
			if track_crossed and rear>front:
				technique.emit(track_pass,track_diver if track_pass=="slide_clear" else other,other if track_pass=="slide_clear" else track_diver)
				track_diver=null
		return
	var diver:=a if a.state=="jump" else b
	var other:=b if diver==a else a
	if diver.state!="jump" or diver.special_hit or (other.state!="slide" and other.brace_amount<.72): return
	var delta:=other.planar_position()-diver.planar_position()
	if delta.dot(diver.facing)>.10 and absf(delta.cross(diver.facing))<(a.radius()+b.radius())*.80:
		track_diver=diver
		track_direction=diver.facing
		track_pass="slide_clear" if other.state=="slide" else "crouch_clear"
		track_crossed=false

func _remaining_dive_clear(jumper:Fighter,avoider:Fighter) -> bool:
	if combatants.is_empty(): return false
	var time_left:=maxf(0.,Fighter.JUMP_DURATION-jumper.action_time)
	var origin:=jumper.planar_position()
	var end:=origin+jumper.facing*jumper.move_speed*(time_left+.22)
	for body:Fighter in combatants:
		if body==jumper or not is_instance_valid(body) or body.eliminated(): continue
		if body==avoider:
			var behind:float=(origin-body.planar_position()).dot(jumper.facing)
			var duration:=time_left+.22
			var free_time:=maxf(0.,duration-body.stun_left)
			var toward:float=maxf(0.,(body.drive+body.recoil).dot(jumper.facing))
			var pursuit:=toward*duration+5.5*free_time*free_time
			var flight:=maxf(0.,jumper.move_speed-.65*time_left)*time_left
			var reach:=.94*jumper.size_factor+body.size_factor*(2.6 if body.get_meta("dinosaur",false) else 1.12)
			if behind>reach+maxf(0.,pursuit-flight): continue
		# Cover extended limbs, dinosaur tails and opponents moving into
		# the remaining flight or landing path. Only a confirmed near-pass
		# pays for this broad phase, and it can finish before touchdown.
		var shape_reach:=2.15*jumper.size_factor+body.size_factor*(3.3 if body.get_meta("dinosaur",false) else 2.15)
		var time_to_move:=maxf(0.,time_left+.22-body.stun_left)
		var travel:=maxf(Fighter.TOP_SPEED,body.move_speed)*time_to_move+body.recoil.length()*(time_left+.22)
		var closest:=Geometry2D.get_closest_point_to_segment(body.planar_position(),origin,end)
		if closest.distance_squared_to(body.planar_position())<=pow(shape_reach+travel,2): return false
	return true

func _emit_dive_miss(jumper:Fighter,other:Fighter) -> void:
	jumper.jump_miss_target=null
	jumper.jump_miss_offset=-INF
	technique.emit("jump_miss",jumper,other)

func _track_dive_miss(jumper:Fighter,other:Fighter) -> void:
	if jumper.state!="jump":
		dive_approach.erase(jumper)
		if jumper.jump_miss_target!=other: return
		if jumper.special_hit or jumper.state!="down" or jumper.landing_style!="dive" or jumper.link_owner!=null or other.eliminated():
			jumper.jump_miss_target=null
		elif jumper.action_time>.22:
			# The landing can still hit a third fighter under the jumper. Wait
			# until this dive's last damaging landing tick has resolved.
			_emit_dive_miss(jumper,other)
		return
	if jumper.special_hit or jumper.link_owner!=null or other.eliminated() or other.grace>0. or jumper.grace>0.: return
	if jumper.jump_miss_offset==-INF: return
	if jumper.jump_miss_target==other and _remaining_dive_clear(jumper,other):
		_emit_dive_miss(jumper,other)
		return
	if jumper.overlooks(other) or other.overlooks(jumper): return
	var direction:=jumper.facing
	var before:=other.before_move-jumper.before_move
	var after:=other.planar_position()-jumper.planar_position()
	var along:=before.dot(direction)
	var remaining:=after.dot(direction)
	var width:=jumper.radius()+other.radius()
	if along>0. and along<jumper.move_speed*.55+width and absf(direction.cross(before))<=width:
		dive_approach[jumper]=true
	if along<0. or remaining>0. or along-remaining<.001: return
	if (jumper.planar_position()-jumper.before_move).dot(direction)<=.001: return
	var crossing:=before.lerp(after,clampf(along/(along-remaining),0.,1.))
	var offset:=absf(direction.cross(crossing))
	# An opponent who actually left the flight path can clear it slightly
	# sideways. A stationary bystander outside that path never qualifies.
	var dodge_margin:=.55*other.radius() if dive_approach.has(jumper) else 0.
	if offset<=width+dodge_margin and offset/width<jumper.jump_miss_offset:
		jumper.jump_miss_offset=offset/width
		jumper.jump_miss_target=other

func resolve(dt: float, a: Fighter, b: Fighter, ia: Dictionary, ib: Dictionary) -> void:
	relink_delay=maxf(0.,relink_delay-dt)
	# Hunt AI pairs have no pursuit, recovery or attack input to evaluate.
	# Keep stateful pairs on the full path; the 4.9 bound includes even a
	# fatal projectile sweep and is wider than the trample/separation range.
	if ia.get("ally_only",false) and a.link_owner==null and b.link_owner==null and dismount_left<=0.:
		var dormant:=connection.is_empty() and not clash and contact_lock<=0. and not touching and pin_clock<=0. and pounder==null and track_diver==null and dive_source==null
		if dormant and last_points_a.is_empty() and last_points_b.is_empty() and a.planar_position().distance_squared_to(b.planar_position())>pow(4.9*(a.size_factor+b.size_factor),2):
			walk_separation_left=INF
			return
	if dismount_left>0. and is_instance_valid(dismounting):
		var former_host:=b if dismounting==a else a
		# Bones keep changing height while the host gets to its feet. Keep
		# the step-off speed limit until these two bodies have real clearance.
		var clear_distance:=1.85*(former_host.size_factor+dismounting.size_factor)
		var still_close:=former_host.planar_position().distance_squared_to(dismounting.planar_position())<clear_distance*clear_distance
		var settling:=former_host.grounded_target() or dismounting.mount_lift>.02
		if settling and still_close: dismount_left=maxf(dismount_left,.18)
		dismount_left=maxf(0.,dismount_left-dt)
		if former_host.grounded_target() and dismounting.link_owner==null and dismounting.mount_lift<.34*dismounting.size_factor:
			var offset:=dismounting.planar_position()-former_host.planar_position()
			var ground_clearance:=dismounting.radius()+former_host.radius()+.30*dismounting.size_factor
			if offset.length()<ground_clearance:
				var outward:=offset.normalized() if offset.length()>.04 else former_host.facing.orthogonal()
				dismounting.nudge(outward*minf(ground_clearance-offset.length(),2.5*dismounting.size_factor*dt))
		dismount_step=3.4*dismounting.size_factor*dt
		if dismounting.link_owner==null:
			dismounting.mount_lift=move_toward(dismounting.mount_lift,0.,dt*6.5*dismounting.size_factor)
		if dismount_left<=0. or dismounting.link_owner!=null:
			if dismounting.link_owner==null: dismounting.mount_lift=0.
			dismount_left=0.
			dismounting=null
	_resolve_combat(dt,a,b,ia,ib)
	if not ia.get("ally_only",false) and not ib.get("ally_only",false):
		_track_dive_miss(a,b)
		_track_dive_miss(b,a)
	# A turning hand or long tail can sweep far across the separation axis
	# in one pose update. Share a small walking step across this pair's
	# entire tick, including the extra contact-island passes in main.
	walk_separation_left=INF
	var steering:=maxf(absf(a.turning_rate),absf(b.turning_rate))>.45
	if steering and maxf(a.move_speed,b.move_speed)<=2.9 and minf(a.size_factor,b.size_factor)>=.78*maxf(a.size_factor,b.size_factor):
		if a.state in ["idle","run","brake","brace"] and b.state in ["idle","run","brake","brace"]:
			walk_separation_left=10.*minf(a.size_factor,b.size_factor)*dt
	for body:Fighter in [a,b]:
		if body.grace>0.0 and is_instance_valid(body.link_owner):
			body.link_owner._release()
	stabilize(a,b)

func _grip_collision(body:Fighter, other:Fighter, hit:Dictionary, body_is_a:bool) -> bool:
	var grip=body.link_owner
	var held:bool=body.state=="held" and is_instance_valid(grip) and grip.connection=="hold" and grip.partner==body and grip!=self
	var thrown:bool=body.state=="launched" and is_instance_valid(body.throw_source)
	if not held and not thrown: return false
	var origin:Fighter=grip.rider if held else body.throw_source
	if origin==other: return false
	var normal3:Vector3=hit.normal if body_is_a else -hit.normal
	var axis:=Vector2(normal3.x,normal3.z).normalized()
	var offset:=Vector2(hit.point.x,hit.point.z)-body.planar_position()
	var captured_motion:Vector2=grip.captive_speed_at(hit.point) if held else body.recoil+Vector2(-offset.y,offset.x)*body.throw_spin
	var other_motion:=other.drive+other.recoil
	var closing:float=(captured_motion-other_motion).dot(axis)
	if captured_motion.dot(axis)<1.05 or closing<1.65 or hit.speed<.25: return false
	var impulse:=minf(20.,closing)*1.12*body.mass*other.mass/maxf(1.,body.mass+other.mass)
	var give:=impulse/maxf(body.mass,1.)
	var take:=impulse/maxf(other.mass,1.)
	var body_trauma:=give*.65
	var other_trauma:=take*1.45
	if thrown:
		body_trauma+=throw_damage(body.mass,give)
		other_trauma+=throw_damage(other.mass,take)
	var part_self:Dictionary=hit.a if body_is_a else hit.b
	var part_other:Dictionary=hit.b if body_is_a else hit.a
	if held:
		grip.captive_velocity-=axis*give
		grip.grip_strain=clampf(grip.grip_strain+give*.16*(other.mass/maxf(1.,body.mass+other.mass))/grip.attachment_security(),0.,1.)
		var resistance:=give/maxf(closing,1.)
		grip.swing_speed*=1.-clampf(resistance*.65,0.,.85)
		if grip.spin_active: grip.spin_rate=grip.swing_speed
		grip.captive_spin*=1.-clampf(resistance*.55,0.,.85)
	else:
		body.recoil-=axis*give
		body.throw_spin*=1.-clampf(give/maxf(closing,1.)*.55,0.,.85)
	var strength:=clampf(take*.26,.14,1.6)
	_unbalance(other,body,axis,part_other,take,strength,other.state=="jump")
	body.record_impact(-axis,part_self.part)
	other.record_joint_contact(part_other.id,hit.point,normal3,strength)
	body.record_joint_contact(part_self.id,hit.point,-normal3,give*.24)
	other.impulse_source=origin
	other.weakpoint_hit(axis,part_other.part,closing,body.mass,"swing")
	impact.emit(hit.point,axis,strength,part_other.part)
	_damage(other,other_trauma,axis,false,body,thrown)
	# The captive hits the bystander through the holder's own swing.
	# Apply the returning load through that grip; it slips at its strain
	# limit. A bystander's independently landed attack still interrupts.
	if held:
		grip._damage(body,give*.65,-axis,false,other)
		if grip.grip_strain>=1. and grip.connection=="hold": grip._let_go(true)
	elif body.fatal_kick_flight:
		_crush(origin,body,axis,hit.point)
	else:
		_damage(body,body_trauma,-axis,false,origin,true)
	technique.emit("swing_impact" if held else "throw_impact",origin,other)
	event.emit("붙잡아 휘두른 몸과 충돌" if held else "던져진 몸과 충돌")
	contact_lock=.45
	return true

func _trample(big:Fighter,small:Fighter) -> bool:
	if big.state=="grab" or (big.aimed_enemy==small and big.get_meta("seeking_grip",false)): return false
	if not small.get_meta("dinosaur",false) and not small.get_meta("minor",false) and not (big.versus_rules and big.size_factor>=3.*small.size_factor): return false
	if not crushable_size(big,small): return false
	if big.state not in ["run","stomp","brake","clothesline"] or (big.state!="stomp" and big.move_speed<.45): return false
	if small.jump_height+small.launch_lift+small.mount_lift>.55*big.size_factor: return false
	if small.planar_position().distance_to(big.planar_position())>1.4*big.size_factor+small.radius(): return false
	for foot in contact_pose(big):
		if foot.id not in ["left_foot","right_foot"] or foot.center.y-foot.radius>.40*big.size_factor: continue
		var pad:=Vector2(foot.center.x,foot.center.z)
		if pad.distance_to(small.planar_position())>small.radius()+foot.radius+.24*big.size_factor: continue
		impact.emit(foot.center,big.facing,.8,"legs")
		_crush(big,small,big.facing,foot.center)
		return true
	return false

func _crush_dive_landing(big:Fighter,small:Fighter) -> bool:
	# A low tail can be touched shortly before the feet meet the floor.
	# Resolve the actual downward landing load before an ordinary grazing
	# impulse ejects the whole animal from beneath the same foot or torso.
	var landing:bool=big.state=="down" and big.landing_style=="dive" and big.action_time<=.22
	if big.state=="jump":
		landing=big.action_time>=Fighter.JUMP_DURATION*.86 and big.previous_jump_height>big.jump_height and big.jump_height<=minf(.50*big.size_factor,1.25*small.size_factor)
	if not landing: return false
	if big.eliminated() or small.eliminated() or small.grace>0. or big.grace>0. or not crushable_size(big,small): return false
	if not small.get_meta("dinosaur",false) and not small.get_meta("minor",false) and not (big.versus_rules and big.size_factor>=3.*small.size_factor): return false
	if small.link_owner!=null or small.jump_height+small.launch_lift+small.mount_lift>.32*small.size_factor: return false
	if big.planar_position().distance_squared_to(small.planar_position())>pow(4.1*big.size_factor+2.*small.size_factor,2): return false
	var skin:=contact_pose(small)
	for load in contact_pose(big):
		if load.id not in ["left_foot","right_foot","abdomen","hips","back","chest"]: continue
		var at:Vector3=load.center
		for joint in skin:
			var center:Vector3=joint.center
			var cap:float=center.y+joint.radius
			# The overhead load must meet the joint's upper surface before
			# it reaches the ground. Side-by-side brushes remain normal hits.
			if at.y<center.y or at.y-load.radius>cap: continue
			var reach:float=float(load.radius)+float(joint.radius)*.55
			var lateral:=Vector2(at.x-center.x,at.z-center.z)
			if lateral.length_squared()>=reach*reach: continue
			var underside:=at.y-sqrt(reach*reach-lateral.length_squared())
			if underside>cap or underside>small.position.y+small.size_factor*2.9: continue
			var point:=Vector3(center.x,maxf(small.position.y,underside),center.z)
			impact.emit(point,big.fall_dir,1.,load.part)
			_crush(big,small,big.fall_dir,point)
			return true
	return false

func _crush_beneath_giant(big:Fighter,small:Fighter) -> bool:
	if not big.versus_rules or big.size_factor<3.*small.size_factor or big.eliminated() or small.eliminated() or small.grace>0.: return false
	if big.state!="down" or big.action_time>.95 or big.action_time<.12: return false
	if big.planar_position().distance_squared_to(small.planar_position())>pow(4.*big.size_factor,2): return false
	var floor_y:=small.global_position.y
	var altitude:=small.jump_height+small.launch_lift+small.mount_lift
	var points:=contact_pose(big)
	if connection=="ride" and giant_cling and rider==small and partner==big:
		var seat:=ride_contact_joint()
		if not seat.is_empty():
			var skin:=ride_skin_point(seat)
			var normal:Vector3=seat.center.direction_to(skin)
			# Only a rider on the floor-facing patch is trapped between this
			# surface and the ground. A rider on top rides the fall with it.
			if normal.y<-.20 and skin.y-floor_y<1.45*small.size_factor:
				_crush(big,small,big.fall_dir,skin)
				return true
			if normal.y>.05: return false
	if altitude>1.25*small.size_factor: return false
	for part in points:
		if part.id not in ["back","chest","hips","head","left_thigh","right_thigh"]: continue
		var delta:=small.planar_position()-Vector2(part.center.x,part.center.z)
		var reach:float=part.radius+.24*small.size_factor
		if delta.length_squared()>=reach*reach: continue
		var underside:float=part.center.y-sqrt(reach*reach-delta.length_squared())
		if underside<=floor_y+altitude+1.55*small.size_factor and part.center.y>floor_y+altitude+.35*small.size_factor:
			_crush(big,small,big.fall_dir,Vector3(small.position.x,underside,small.position.z))
			return true
	return false

func _resolve_combat(dt: float, a: Fighter, b: Fighter, ia: Dictionary, ib: Dictionary) -> void:
	if _crush_dive_landing(a,b) or _crush_dive_landing(b,a): return
	if _crush_beneath_giant(a,b) or _crush_beneath_giant(b,a): return
	if a.fatal_kick_flight or b.fatal_kick_flight:
		# Resolve this pair as a projectile before independent AI actions,
		# trample or grasp can interrupt the committed arc.
		var body:=a if a.fatal_kick_flight else b
		var other:=b if body==a else a
		if other.eliminated() or body.throw_source==other: return
		if body.planar_position().distance_squared_to(other.planar_position())>pow(4.9*(body.size_factor+other.size_factor),2):
			last_points_a.clear()
			last_points_b.clear()
			return
		var pa:=_body_history(a)
		var pb:=_body_history(b)
		var old_a:=last_points_a
		var old_b:=last_points_b
		if not _continuous(old_a,a,dt): old_a=[]
		if not _continuous(old_b,b,dt): old_b=[]
		var hit:=_first_contact(pa,pb,old_a,old_b,a,b,dt)
		last_points_a=pa
		last_points_b=pb
		if not hit.is_empty(): _grip_collision(body,other,hit,body==a)
		return
	var overlooked:=a.overlooks(b) or b.overlooks(a)
	if not a.eliminated() and not b.eliminated() and a.grace<=0 and b.grace<=0 and connection!="ride":
		if not ia.get("ally_only",false) and not ib.get("ally_only",false):
			if _try_ground_cling(a,b,ia) or _try_ground_cling(b,a,ib): return
			if overlooked and (ia.get("air_grab",false) or ib.get("air_grab",false)):
				var a_joints:=contact_pose(a)
				var b_joints:=contact_pose(b)
				if _try_air_ride(a,b,ia,a_joints,b_joints) or _try_air_ride(b,a,ib,b_joints,a_joints): return
		if _trample(a,b) or _trample(b,a): return
	if a.grace>0.0 or b.grace>0.0 or (overlooked and connection!="ride"):
		if connection!="": _release()
		if clash:
			clash=false
			for body: Fighter in [a,b]:
				if body.state=="clash": body.enter_action("recover")
				body.clash_time_left=0.0
				body.clash_meter=0.0
		dive_source=null
		pounder=null
		track_diver=null
		touching=false
		pin_clock=0.0
		contact_lock=0.0
		last_points_a.clear()
		last_points_b.clear()
		return
	if pounder!=null and connection!="ride" and (pounder.state!="pound" or not (a.grounded_target() or b.grounded_target())):
		pounder=null
	if clash and (a.state!="clash" or b.state!="clash"):
		clash = false
		for p: Fighter in [a,b]:
			if p.state=="clash": p.state="idle"
			p.clash_time_left=0.0
			p.clash_meter=0.0
		contact_lock=.40
	if not ia.get("ally_only",false):
		_chase_dive(dt)
		if _advance_link(dt,ia if rider==a else ib,ib if rider==a else ia): return
	if a.eliminated() or b.eliminated():
		return
	contact_lock = maxf(0.0, contact_lock - dt)
	var offset := b.planar_position() - a.planar_position()
	var gap := offset.length()
	var axis := offset / gap if gap > 0.0001 else a.facing
	# Distant pairs need no narrow phase. Keep the previous shapes only between
	# nearby ticks so an arena reset cannot sweep a fighter across the whole field.
	if gap>3.6*(a.size_factor+b.size_factor):
		last_points_a.clear()
		last_points_b.clear()
		touching=false
		track_diver=null
		pin_clock=0.0
		return
	# A much smaller body sliding feet-first passes under the larger one's hip
	# capsule, so its boots meet the legs instead of the body's outer shell.
	var slipping:=(a.state=="slide" and a.size_factor<.6*b.size_factor) or (b.state=="slide" and b.size_factor<.6*a.size_factor)
	if slipping!=slip_under:
		slip_under=slipping
		if slipping: a.add_collision_exception_with(b)
		else: a.remove_collision_exception_with(b)
	if (b.grounded_target() and not a.grounded_target()) or (a.grounded_target() and not b.grounded_target()):
		var standing:=a if b.grounded_target() else b
		var prone:=b if standing==a else a
		var command:=ia if standing==a else ib
		if not ia.get("ally_only",false):
			_ground_contact(dt,standing,prone,command,axis if standing==a else -axis,gap)
			if standing.state=="pound" or connection=="mount": return
	var pa:=_body_history(a)
	var pb:=_body_history(b)
	var old_a:=last_points_a
	var old_b:=last_points_b
	if not _continuous(old_a,a,dt): old_a=[]
	if not _continuous(old_b,b,dt): old_b=[]
	last_points_a=pa
	last_points_b=pb
	if not ia.get("ally_only",false):
		if _try_air_ride(a,b,ia,pa,pb) or _try_air_ride(b,a,ib,pb,pa): return
		if _try_rising_launch(a,b,pa,pb,old_a,old_b,dt) or _try_rising_launch(b,a,pb,pa,old_b,old_a,dt): return
		if _swept_trip(a,b,pa,pb,old_a,old_b,dt,axis) or _swept_trip(b,a,pb,pa,old_b,old_a,dt,-axis): return
		if a.state=="stomp" and a.slam_target==b: a.slam_aim=ground_strike_point(a,b)
		if b.state=="stomp" and b.slam_target==a: b.slam_aim=ground_strike_point(b,a)
		if _strike_if_touching(a,b,pa,pb,old_a,old_b,dt) or _strike_if_touching(b,a,pb,pa,old_b,old_a,dt): return
	if clash:
		_contest(dt,a,b,ia,ib,axis)
		return
	if a.link_owner==self or b.link_owner==self:
		last_points_a.clear()
		last_points_b.clear()
		return
	if not ia.get("ally_only",false) and (a.hand_active() or b.hand_active()) and _try_grip(a,b,pa,pb,axis): return
	var hit:=_first_contact(pa,pb,old_a,old_b,a,b,maxf(dt,.0001))
	if hit.is_empty():
		touching=false
		_track_clearance(a,b)
		return
	if contact_lock<=0 and (_grip_collision(a,b,hit,true) or _grip_collision(b,a,hit,false)): return
	# The newly overlapping hips and feet are already separated by
	# stabilize(). Changes of pose alone do not generate a combat impulse.
	if dismount_left>0. and a.state in ["idle","run","brake","brace","down","rise","recover","stagger"] and b.state in ["idle","run","brake","brace","down","rise","recover","stagger"]:
		var closing:float=(a.drive+a.recoil-b.drive-b.recoil).dot(axis)
		if closing<2.9: return
	# Grip throws use the swept surface normal above. A second center-to-center
	# impact on the same overlap would hit the thrower or hit while separating.
	if (a.state=="launched" and is_instance_valid(a.throw_source)) or (b.state=="launched" and is_instance_valid(b.throw_source)): return
	var thrown_a:=a.recoil.dot(axis)
	var thrown_b:=b.recoil.dot(-axis)
	if contact_lock<=0 and maxf(thrown_a,thrown_b)>2.35 and not (a.state in ["jump","slide"] or b.state in ["jump","slide"]):
		var thrown:=a if thrown_a>=thrown_b else b
		var receiver:=b if thrown==a else a
		var direction:=axis if thrown==a else -axis
		var received:Dictionary=hit.b if thrown==a else hit.a
		var speed:=maxf(thrown_a,thrown_b)
		var strength:=clampf(speed*sqrt(thrown.mass/maxf(receiver.mass,1))*.21,.28,1.35)
		var both:=maxf(1,thrown.mass+receiver.mass)
		var source:=thrown.motion_origin()
		thrown.recoil-=direction*speed*2*receiver.mass/both
		_unbalance(receiver,thrown,direction,received,speed*2*thrown.mass/both,strength,false)
		var source_joint:Dictionary=hit.a if thrown==a else hit.b
		var outward:Vector3=hit.normal if thrown==a else -hit.normal
		receiver.record_joint_contact(received.id,hit.point,outward,strength)
		thrown.record_joint_contact(source_joint.id,hit.point,-outward,strength*receiver.mass/both)
		receiver.impulse_source=source
		receiver.weakpoint_hit(direction,received.part,speed,thrown.mass,"body")
		impact.emit(hit.point,direction,strength,received.part)
		_damage(receiver,strength*5.0,direction,false,thrown)
		event.emit("연쇄 충돌 · 밀려난 몸에 부딪혔다")
		contact_lock=.60
		return
	if ia.get("ally_only",false):
		return
	var special_a:=a.state in ["jump","slide"] and not a.special_hit
	var special_b:=b.state in ["jump","slide"] and not b.special_hit
	# A waking body's animated hand/knee can move quickly relative to its
	# own root. It may make solid contact, but that speed is not an attack
	# on the other waking or fallen fighter.
	var hit_getup:bool=(a.state=="rise" and _score(b,-axis)>1.05) or (b.state=="rise" and _score(a,axis)>1.05)
	var involves_action:=special_a or special_b or a.hand_active() or b.hand_active() or hit_getup
	if involves_action and contact_lock<=0 and not (a.grace>0 or b.grace>0):
		# An open hand sliding along its target seeks a second grip point.
		# Shoves, dives and tackles can still interrupt the reach on contact.
		var active_limb:bool=(a.state=="shove" and a.hand_active() and hit.a.id in ["left_hand","right_hand"]) or (b.state=="shove" and b.hand_active() and hit.b.id in ["left_hand","right_hand"])
		if special_a or special_b or active_limb or a.state=="rise" or b.state=="rise":
			_resolve_parts(a,b,axis,hit)
			if contact_lock>0 or connection!="" or clash:
				track_diver=null
				return
	if a.grounded_target() or b.grounded_target():
		touching=false
		return
	if a.state in ["jump","slide"] or b.state in ["jump","slide"]: return
	if contact_lock>0 or touching or a.grace>0 or b.grace>0: return
	if _walking_contact(a,b,axis,hit):
		touching=true
		return
	var score_a:=_score(a,axis) if a.state in ["run","brace"] else 0.0
	var score_b:=_score(b,-axis) if b.state in ["run","brace"] else 0.0
	if maxf(score_a,score_b)<1.05: return
	var attacker:=a if score_a>=score_b else b
	var defender:=b if attacker==a else a
	var dir:=axis if attacker==a else -axis
	if attacker.shoulder_in_line(dir) and hit.speed>=2.9 and crushable_size(attacker,defender):
		attacker.spend_charge()
		contact_lock=.48
		impact.emit(hit.point,dir,1.0,"torso")
		_crush(attacker,defender,dir,hit.point)
		return
	if defender.get_meta("minor",false) and attacker.mass>defender.mass*3.2 and attacker.move_speed>1.9 and attacker.state=="run":
		touching=true
		contact_lock=.48
		var charged:=attacker.shoulder_in_line(dir)
		if charged:
			attacker.spend_charge()
			technique.emit("shoulder_charge",attacker,defender)
		_fall(defender,dir)
		_damage(defender,defender.start_mass*.23*(Fighter.CHARGE_DAMAGE if charged else 1.0),dir)
		_contact_feedback(defender,dir,1.0,"ground")
		event.emit("발밑의 소형 적 · 전진해서 짓밟기")
		return
	if hit.speed>=.65:
		touching=true
		contact_lock=.48
		_hit(attacker,defender,dir,hit,attacker==a)
