extends CharacterBody3D

signal swallowed_food(mouth:Vector3)
signal material_eaten(material:String, amount:float)
signal swing_wall_hit(point:Vector3, direction:Vector2, speed_loss:float, source:Node)
signal thrown_impact(point:Vector3, direction:Vector2, speed_loss:float, source:Node)

## Locomotion and balance move the root. The articulated pose supplies
## the three-dimensional contact locations used between fighters.
const TOP_SPEED = 6.8
const BASE_RADIUS = 0.68
const SHOVE_OPEN := .13
const SHOVE_CLOSE := .42
const GRAB_OPEN := .12
const GRAB_CLOSE := .62
const JUMP_DURATION := 1.06
const SLIDE_DURATION := .90
const SLIDE_MIN_SPEED := 3.4
const BURST_WINDOW := 1.0
const ESCAPE_DURATION := 3.0
const CONTROL_ESCAPE_DELAY := 3.0
const RISE_DURATION := 1.10
const MISSED_DIVE_SETTLE := .92
const MISSED_DIVE_RISE := 2.26
const DUEL_RISE_DURATION := 1.92
const DUEL_DIVE_RISE := 2.72
const DUEL_SLIDE_RISE := 2.30
const BRAKE_DECELERATION := 7.8
const FULL_SPEED_TIME = 3.65
const BALANCE_LIMIT = 1.0
const BALANCE_DAMPING := 1.55
const HELD_STUN_RATE := .45
const CHARGE_SPEED := 5.1
const CHARGE_EXIT_SPEED := 4.4
const CHARGE_DAMAGE := 1.20
const CHARGE_IMPULSE := 1.12
const POWER_EDGE := 1.24
const POWER_BLOCK := .68
const EVEN_HIT_SCALE := .80
const ARENA_MIN_MASS:=1.0
const SWALLOW_BITE := .53
const SWALLOW_END := .87
# Persistent growth nodes. Neutral at 1.0 for every body that has none.
var reach_scale := 1.0
var rise_scale := 1.0
var wear_scale := 1.0
# Prologue scale: bodies may shrink to a few centimetres and small ones move
# slower, so a 10 cm giant and a 3 m dinosaur share one world.
var scaled_world := false
var speed_scale := 1.0
# Seconds from standing to top speed; 0 keeps the size-based rates of the duel modes.
var accel_time := 0.0
# Story bodies: drawn height (world units) per unit of size_factor for this body
# plan, measured from its model. 0 keeps the plain size law.
var height_per_size := 0.0
# A downed animal stays pinned only under a rider at least this share of its mass.
const PIN_HOLD_RATIO := .7
const STORY_HEIGHT := .602 # world units at 1 kg (10 cm at .166 m per unit)

static func story_height(kg:float) -> float:
	return STORY_HEIGHT*pow(maxf(kg,.05),.4)

var swallow_time := -1.
var swallow_target:Node3D
var swallow_from:=Vector3.ZERO
var swallow_mass_lost:=0.

var facing := Vector2.RIGHT
var aimed_enemy:Node
var start_mass := 100.0
var mass := 100.0
var mass_lost := 0.0
var carried_prop_mass := 0.0
var push_windup := 0.0
var upper_ratio := 0.57
var size_factor := 1.0
var state := "idle"
var versus_rules:=false
var arena_survival:=false
var move_speed := 0.0
var jump_height := 0.0
var jump_entry_speed := 0.0
var lean := Vector2.ZERO
var brace_amount := 0.0
var grip_started_low:=false
var brace_velocity := 0.0
var previous_brace_amount := 0.0
var previous_jump_height := 0.0
var previous_action_time := 0.0
var previous_state := "idle"
var previous_facing := Vector2.RIGHT
var landing_style := ""
var rise_time := RISE_DURATION
var drive := Vector2.ZERO
var recoil := Vector2.ZERO
var before_move := Vector2.ZERO
var action_time := 0.0
var down_time := 0.0
var stun_left := 0.0
var stun_span := 0.0
var special_hit := false
var jump_miss_target: Node3D
var jump_miss_offset := INF
var slide_contact_time := -1.0
var clash_meter := 0.0
var clash_time_left := 0.0
var body_shape: CapsuleShape3D
var body_collider: CollisionShape3D
var grace := 0.0
var control_locked_time := 0.0
var control_escape_active := false
var enemy_pressure := false
var finisher_floor := 0.0
var finisher_damage_left := 0.0
var damage_clock := 0.0
# Simulation time and mass immediately before each recent hit.
var recent_hits: Array[Vector2] = []
var was_pinned := false
var ground_loads:Dictionary[int,float]={}
var tilt_velocity := Vector2.ZERO
var impact_dir := Vector2.ZERO
var fall_dir := Vector2.RIGHT
var impact_age := 100.0
var hit_part := "torso"
var contact_joint := ""
var contact_world := Vector3.ZERO
var contact_direction := Vector3.ZERO
var contact_strength := 0.0
var contact_twist := 0.0
# 0..1 while the giant thrashes against cables and nets (set by the city).
var thrash_amount := 0.0
# 0..1 while the giant shakes a dizzy head after the crash (set by the prologue).
var dizzy_amount := 0.0
# Real kilograms per unit of `mass`, for display. The city draws a 100-unit
# giant about 300 m tall, which really weighs hundreds of thousands of tonnes.
var display_mass_scale := 1.0
var contact_age := 100.0
var contact_yaw_speed := 0.0
var foot_phase := TAU*.16
var stride_speed := 0.0
var peak_lean := 0.0
var stagger_t := 0.0
var catch_available := true
var wall_struck := false
var wall_speed := 0.0
var wall_dir := Vector2.ZERO
var turning_rate := 0.0
var escape_cooldown := 0.0
var support_steps := 0
var support_dir := Vector2.ZERO
var support_time := 0.0
var launch_lift := 0.0
var carry_pitch:=0.0
var throw_source:Node
var fatal_kick_flight:=false
var throw_spin:=0.0
var ground_slam_speed:=0.
var prop_throw_age:=999.
var prop_throw_dir:=Vector2.ZERO
var prop_throw_power:=0.
var buck_roll_dir:=Vector2.ZERO
var buck_roll_duration:=0.
var mount_lift := 0.0
var launch_duration := 0.0
var launch_peak := 0.0
var launch_start_height := 0.0
var launch_knockdown := false
var link_owner: Node
var slam_target: Node3D
var grab_target: Node3D
var slam_aim := Vector3.ZERO
var hand_spent := false
var held_strike := ""
var queued_held_strike := ""
var held_strike_time := 0.0
var held_strike_spent := false
var strike_followup := false
var low_kick:=false
var queued_strike := ""
var clothesline_targets: Array[int] = []
var impact_serial := 0
var terrain_contact: Callable
var swing_wall_contacts:Dictionary={}
var last_wall_joints:Array[Dictionary]=[]
var impulse_source: Node
var shoulder_charged := false
var lead_shoulder_sign := -1.0
var charge_recovery_distance := 0.0

func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1
	body_shape = CapsuleShape3D.new()
	body_collider = CollisionShape3D.new()
	body_collider.shape = body_shape
	add_child(body_collider)
	refresh_size()

func configure(value: float, direction: Vector2) -> void:
	fatal_kick_flight=false
	carried_prop_mass=0.
	prop_throw_age=999.
	prop_throw_power=0.
	prop_throw_dir=Vector2.ZERO
	ground_loads.clear()
	was_pinned=false
	buck_roll_dir=Vector2.ZERO
	buck_roll_duration=0.
	swing_wall_contacts.clear()
	last_wall_joints=[]
	cancel_swallow()
	contact_joint=""
	contact_age=100.0
	contact_yaw_speed=0.0
	start_mass = maxf(1.0, value)
	jump_miss_target = null
	jump_miss_offset = INF
	mass = start_mass
	mass_lost=0.0
	push_windup=0.0
	end_finisher()
	grace = 0.0
	control_locked_time=0.0
	control_escape_active=false
	enemy_pressure=false
	stun_left = 0.0
	stun_span = 0.0
	damage_clock = 0.0
	recent_hits.clear()
	facing = direction.normalized() if direction.length_squared() > 0.01 else Vector2.RIGHT
	turning_rate=0.
	refresh_size()

func refresh_size() -> void:
	var relative_mass:=maxf(mass,.05 if scaled_world else 1.)/100.
	# Early prey and grip reach are tuned around constant-density bodies.
	# Above 100 kg, exaggerate growth so a combat-size lead reads in silhouette.
	size_factor=pow(relative_mass,1./3.) if relative_mass<=1. else sqrt(relative_mass)
	# Ease back into volume-based growth beyond a tonne so the world remains playable.
	if relative_mass>10.: size_factor=sqrt(10.)*pow(relative_mass/10.,1./3.)
	# Prologue: one height law from 10 cm (1 kg) to 3 m (5 t), steeper than volume
	# so a few times the mass reads as a clearly bigger body. Each body plan is
	# scaled so its drawn height follows that law: a heavier animal always stands
	# taller than a lighter giant, however long and low its build.
	var law_size:=.215*pow(maxf(mass,.05),.4)
	if scaled_world:
		size_factor=story_height(mass)/height_per_size if height_per_size>0. else law_size
	if not arena_survival: size_factor=maxf(.12 if scaled_world else .40,size_factor)
	speed_scale=clampf(.42+.58*law_size/.6,.6,1.) if scaled_world else 1.
	if body_shape != null:
		update_terrain_shape()

func update_terrain_shape() -> void:
	var scale_y := 2.8 - 1.35 * brace_amount
	var height := scale_y*.5 + .07
	var thickness := BASE_RADIUS
	var lengthwise := 0.0
	if state == "jump":
		lengthwise = dive_extension(action_time)
		scale_y = lerpf(scale_y,3.45,lengthwise)
		height = lerpf(height,.86,lengthwise)
		thickness = lerpf(thickness,.42,lengthwise)
	elif state == "slide":
		lengthwise = smoothstep(0.0,.16,action_time)
		scale_y = lerpf(scale_y,2.32,lengthwise)
		height = lerpf(height,.61,lengthwise)
		thickness = lerpf(thickness,.49,lengthwise)
	elif grounded_target():
		var rise := recovery_fraction()
		lengthwise = 1.0 - rise
		scale_y = lerpf(2.55,2.8,rise)
		height = lerpf(.69,1.47,rise)
		thickness = lerpf(.52,BASE_RADIUS,rise)
	var radius_:float=thickness*size_factor
	var height_:float=scale_y*size_factor
	if not is_equal_approx(body_shape.radius,radius_): body_shape.radius=radius_
	if not is_equal_approx(body_shape.height,height_): body_shape.height=height_
	var y:=height*size_factor+jump_height+launch_lift+mount_lift
	if not is_equal_approx(body_collider.position.y,y): body_collider.position.y=y
	var rotation_:=Quaternion.IDENTITY
	if lengthwise>0.:
		var axis:=Vector3(facing.y,0,-facing.x) if not facing.is_zero_approx() else Vector3.RIGHT
		rotation_=Quaternion(axis.normalized(),lengthwise*PI*.5)
	if not body_collider.quaternion.is_equal_approx(rotation_): body_collider.quaternion=rotation_

func planar_position() -> Vector2:
	return Vector2(global_position.x, global_position.z)

func joint_sample(joint:String) -> Dictionary:
	if joint.is_empty() or not has_meta("joint_rig"): return {}
	var rig:Node=get_meta("joint_rig")
	if not is_instance_valid(rig): return {}
	if rig.has_method("contact_joint"): return rig.contact_joint(joint,self)
	for sample in rig.joint_contacts(self):
		if sample.id==joint: return sample
	return {}

func read_joint_pose(rig:Node) -> Array:
	return rig.contact_pose(self) if rig.has_method("contact_pose") else rig.joint_contacts(self)

func nearest_grip_joint(from:Vector3) -> Dictionary:
	if not has_meta("joint_rig"): return {}
	var rig:Node=get_meta("joint_rig",null)
	if not is_instance_valid(rig): return {}
	var best:Dictionary={}
	var closest:=INF
	for sample in read_joint_pose(rig):
		var gap:float=from.distance_to(sample.center)-float(sample.radius)
		if gap<closest:
			closest=gap
			best=sample
	return best.duplicate()

func grip_reach_point() -> Vector3:
	# A crouching hand approaches the legs, while an upright arm reaches
	# forward at chest height. This is a world-space point, independent of aim selection.
	var target_low:=maxf(brace_amount,.82 if state=="grab" and grip_started_low else 0.)
	var shoulder_height:=lerpf(1.65,.55,target_low)*size_factor
	return global_position+Vector3(facing.x*.88*size_factor,shoulder_height+jump_height+launch_lift+mount_lift,facing.y*.88*size_factor)

func grip_joint_toward(target:Node3D,from:Vector3) -> Dictionary:
	if get_meta("selected_grip_target",self)==target:
		return target.joint_sample(get_meta("selected_grip_joint",""))
	return target.nearest_grip_joint(from)

func radius() -> float:
	return BASE_RADIUS * size_factor

func guarding() -> bool:
	return state=="brace" and brace_amount>=.62 and brace_velocity>=0. and stun_left<=0. and grace<=0. and carried_prop_mass<=0.

func air_grip_height() -> float:
	return global_position.y+jump_height+1.20*size_factor

func carried_power_bonus() -> float:
	return carried_prop_mass * 2.0

func combat_power() -> float:
	# Weight contributes even at rest; only speed the fighter is driving
	# contributes to attack power. Being thrown does not charge an attack.
	if eliminated(): return 0.0
	var pace:=clampf(move_speed/(TOP_SPEED*speed_scale),0.0,1.0)
	return 10.0*pow(maxf(mass,.01)/100.0,.48)*(1.0+4.0*pace)+carried_power_bonus()

func overlooks(other: Node) -> bool:
	return get_meta("rex",false) and other!=null and other.mass<float(get_meta("challenge_mass",65.0))

func attack_ratio_against(target) -> float:
	if grace>0.0 or target.grace>0.0 or eliminated() or target.eliminated(): return 0.0
	if target.overlooks(self): return 0.0
	if stun_left>0.0 or state in ["down","held","caught"]: return 0.0
	if target.state=="rise" and state=="jump": return 1.40
	if target.state=="jump" and brace_velocity<-.5: return 1.32
	if target.grounded_target() or target.stun_left>0.0 or target.state=="held": return 2.0
	var ratio:=combat_power()/maxf(.01,target.combat_power())
	var toward:=planar_position().direction_to(target.planar_position())
	var rear:float=maxf(0.0,target.facing.dot(toward))
	ratio*=1.0+.70*rear*maxf(0.0,facing.dot(toward))
	# A low running attack can displace a planted leg even when it
	# could not drive the entire defender backwards.
	if state=="slide":
		var scale_ratio:float=size_factor/maxf(.01,target.size_factor)
		var incoming:float=maxf(0.0,-target.drive.dot(facing))/TOP_SPEED
		var leg_exposure:float=(1.55+2.1*minf(incoming,1.0))*(1.0-.55*target.brace_amount)
		ratio*=1.0+leg_exposure*smoothstep(.25,.52,scale_ratio)
	if state=="shove" and target.state in ["jump","grab","shove"]: ratio=maxf(ratio,1.32)
	return ratio

func attack_band_against(target) -> int:
	var ratio:=attack_ratio_against(target)
	return 0 if ratio>=POWER_EDGE else (2 if ratio<=POWER_BLOCK else 1)

func attack_effect_against(target) -> float:
	return [1.0,EVEN_HIT_SCALE,0.0][attack_band_against(target)]

func eliminated() -> bool:
	return state == "out"

func grounded_target() -> bool:
	return state == "down" or state == "rise"

func add_ground_load(body:Node, weight:float) -> void:
	if not grounded_target() or weight<=.0001 or grace>0.: return
	var source:=body.get_instance_id()
	ground_loads[source]=maxf(ground_loads.get(source,0.),weight)
	was_pinned=true

func remove_ground_load(body:Node) -> void:
	if is_instance_valid(body): ground_loads.erase(body.get_instance_id())
	was_pinned=not ground_loads.is_empty()

func recovery_fraction() -> float:
	return smoothstep(0.0, rise_time, action_time) if state == "rise" else 0.0

func jump_apex() -> float:
	var pace:=clampf(jump_entry_speed/TOP_SPEED,0.0,1.0)
	# Short legs can vault many body lengths with a run-up. The heavy
	# fighter keeps its familiar running dive, with a shallower standing hop.
	var lightness:=1.0-smoothstep(.40,1.0,size_factor)
	var running:=lerpf(1.62*size_factor,2.90,lightness)
	return minf(2.90,lerpf(.76*size_factor,running,smoothstep(0.,.94,pace)))

static func dive_extension(when: float) -> float:
	return smoothstep(0.0, .20, when)

static func shove_extension(when: float) -> float:
	return smoothstep(.11, .34, when) * (1.0 - smoothstep(.45, .78, when))

static func shove_strength(when: float) -> float:
	# Peak force is in the driving stroke; at full extension the arm can still block.
	var phase := clampf((when - .11) / .23, 0.0, 1.0)
	return .25 + .75 * 4.0 * phase * (1.0 - phase)

static func grab_extension(when: float) -> float:
	return smoothstep(.015,.21,when)*(1.0-smoothstep(.62,.90,when))

func hand_active() -> bool:
	if hand_spent: return false
	return (state=="shove" and action_time>=SHOVE_OPEN and action_time<=SHOVE_CLOSE) or (state=="grab" and action_time>=GRAB_OPEN and action_time<=GRAB_CLOSE)

func shoulder_in_line(axis: Vector2) -> bool:
	if not shoulder_charged or state!="run" or move_speed<charge_exit_speed() or recoil.length()>1.0: return false
	# Allow dead center, with a wider striking arc on the armored side.
	var side:=Vector2(facing.y,-facing.x)*lead_shoulder_sign
	return facing.dot(axis)>=.78 and side.dot(axis)>=-.34

func spend_charge() -> void:
	shoulder_charged=false
	charge_recovery_distance=2.15*size_factor

func update_charge(intent: Dictionary, step: Vector2, dt: float) -> void:
	var forward_travel:=maxf(0.0,step.dot(facing))
	if state!="run" or not intent.get("move",false) or brace_amount>.10 or recoil.length()>1.0 or carried_prop_mass>0.:
		shoulder_charged=false
		return
	charge_recovery_distance=maxf(0.0,charge_recovery_distance-forward_travel)
	var real_speed:=forward_travel/maxf(dt,.00001)
	var stable_turn:=absf(turning_rate)<(1.45 if shoulder_charged else .95)
	var required:=charge_exit_speed() if shoulder_charged else charge_speed()
	shoulder_charged=charge_recovery_distance<=0.0 and stable_turn and minf(real_speed,move_speed)>=required

# Speed thresholds follow the body's own top speed, so a small giant that runs
# flat out still reaches its shoulder charge and its sliding tackle.
func charge_speed() -> float: return CHARGE_SPEED*speed_scale
func charge_exit_speed() -> float: return CHARGE_EXIT_SPEED*speed_scale
func slide_min_speed() -> float: return SLIDE_MIN_SPEED*speed_scale

func enter_action(kind: String) -> void:
	ground_slam_speed=0.
	if kind=="launched":
		buck_roll_dir=Vector2.ZERO
		buck_roll_duration=0.
	if kind=="grab": grip_started_low=brace_amount>=.40
	low_kick=kind=="kick" and (brace_amount>.32 or (is_instance_valid(aimed_enemy) and size_factor>=1.65*aimed_enemy.size_factor) or str(get_meta("aim_joint","")).get_slice("_",1) in ["shin","knee","ankle","foot"])
	strike_followup=false
	queued_strike=""
	if state in ["holding","held"] or kind in ["holding","held"]:
		held_strike=""
		queued_held_strike=""
		held_strike_time=0.0
	if kind=="clothesline": clothesline_targets.clear()
	shoulder_charged=false
	slam_target=null
	state=kind
	action_time=0.0
	hand_spent=false

func absorb_impulse(dir: Vector2, speed: float, other_mass: float, force_fall:=false, source: Node=null) -> void:
	if eliminated() or grace>0.0 or speed<=0.0: return
	if source!=self: enemy_pressure=true
	impulse_source=source
	recoil=(recoil+dir*speed).limit_length(13.5)
	if grounded_target(): return
	var ratio:=other_mass/maxf(mass,1.0)
	if (ratio>1.30 and speed>4.0) or force_fall:
		launch_start_height = launch_lift + jump_height + mount_lift
		launch_lift = launch_start_height
		mount_lift = 0.0
		enter_action("launched")
		launch_duration=clampf(.24+speed*.029,.30,.60)
		launch_peak=clampf((speed-2.0)*.115,.20,1.15)*size_factor
		launch_knockdown=force_fall or speed>7.8
		fall_dir=dir
		jump_height=0.0
		drive=Vector2.ZERO
		move_speed=0.0
		support_steps=0
	elif ratio<.88 and speed>.85 and state not in ["jump","slide","launched","caught","throwing","held","holding","mount","mounted","pound"]:
		support_steps=2 if speed>1.65 else 1
		support_time=0.0
		support_dir=dir
		if state!="stagger":
			enter_action("stagger")
			stagger_t=0.0
			peak_lean=lean.length()
			catch_available=true
		drive=Vector2.ZERO
		move_speed*=.20

var gain_label:Label3D
var gain_tween:Tween
var gain_total:=0.0
var last_bonus:=false

func begin_swallow(item:Node3D, center:Vector3) -> void:
	swallow_target=item
	swallow_time=0.
	swallow_from=center-global_position
	swallow_mass_lost=mass_lost
	held_strike=""
	queued_held_strike=""

func cancel_swallow() -> void:
	swallow_target=null
	swallow_time=-1.

func swallow_point() -> Vector3:
	var rig:Node=get_meta("joint_rig",null)
	var mouth:Vector3=rig.mouth_point() if is_instance_valid(rig) and rig.has_method("mouth_point") else global_position+Vector3(facing.x*.28,2.65,facing.y*.28)*size_factor
	var from:=global_position+swallow_from
	var reach:=smoothstep(0.,SWALLOW_BITE,swallow_time)
	return from.lerp(mouth,reach)+Vector3.UP*(sin(PI*reach)*.20*size_factor)

func finish_swallow(amount:float, material:="protein") -> void:
	if not is_instance_valid(swallow_target): return
	material_eaten.emit(material,amount*2.)
	var mouth:=swallow_point()
	swallow_target=null
	gain_mass(amount*2.,true)
	swallowed_food.emit(mouth)

func gain_mass(amount: float, swallowed:=false) -> void:
	if not eliminated() and amount > 0.0:
		mass += amount
		refresh_size()
		if not is_inside_tree(): return
		if not is_instance_valid(gain_label):
			gain_label=Label3D.new()
			gain_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			gain_label.no_depth_test=true
			gain_label.font_size=42
			gain_label.outline_size=9
			gain_label.pixel_size=.007
			add_child(gain_label)
		if gain_tween and gain_tween.is_running(): gain_tween.kill()
		if swallowed or swallowed!=last_bonus or gain_label.modulate.a<.75: gain_total=0
		last_bonus=swallowed
		gain_total+=amount
		gain_label.text=("삼키기 ×2   " if swallowed else "")+"+"+preload("res://scripts/hud.gd").mass_units(gain_total*display_mass_scale)
		gain_label.modulate=Color("#ffdb74" if swallowed else "#95ffbd")
		gain_label.position=Vector3.UP*3.8*size_factor
		# A tiny story body gets a label in proportion, not one that fills the screen.
		gain_label.pixel_size=.007*(clampf(size_factor*2.,.12,1.) if scaled_world else 1.)
		gain_label.scale=Vector3.ONE*1.3
		gain_tween=create_tween().set_parallel(true)
		gain_tween.tween_property(gain_label,"scale",Vector3.ONE,.22)
		gain_tween.tween_property(gain_label,"position:y",gain_label.position.y+.72,1.)
		gain_tween.tween_property(gain_label,"modulate:a",0.,.4).set_delay(.7)

func begin_finisher() -> void:
	if get_meta("dinosaur",false): return
	if finisher_floor<=0.0:
		finisher_floor=mass*.5
		finisher_damage_left=finisher_floor

func end_finisher() -> void:
	finisher_floor=0.0
	finisher_damage_left=0.0

func _start_escape_grace() -> void:
	end_finisher()
	grace=0.0 if get_meta("dinosaur",false) else ESCAPE_DURATION
	stun_left=0.0
	stun_span=0.0
	control_locked_time=0.0
	enemy_pressure=false
	recent_hits.clear()
	was_pinned=false
	ground_loads.clear()
	shoulder_charged=false
	slam_target=null
	tilt_velocity=Vector2.ZERO
	lean=lean.limit_length(.22)
	recoil=recoil.limit_length(3.0)
	support_steps=0
	launch_knockdown=false

func _update_control_escape(dt:float) -> void:
	if fatal_kick_flight: return
	if state=="held" and is_instance_valid(link_owner) and link_owner.monster_swing_locked():
		control_locked_time=0.
		enemy_pressure=false
		return
	var captive:bool=state=="held" and (not is_instance_valid(link_owner) or not link_owner.dual_clinch)
	var fighting_pin:bool=versus_rules and grounded_target() and is_instance_valid(link_owner) and link_owner.connection=="mount" and link_owner.partner==self
	var forced:=stun_left>0.0 or (was_pinned and not fighting_pin) or captive or state=="caught"
	if not fighting_pin and state in ["down","rise","launched","stagger","recover"]:
		forced=forced or enemy_pressure or control_locked_time>0.0
	enemy_pressure=false
	if eliminated() or grace>0.0 or not forced:
		control_locked_time=0.0
		return
	control_locked_time+=dt
	if control_locked_time+.00001<CONTROL_ESCAPE_DELAY: return
	if get_meta("dinosaur",false) and grounded_target():
		# Shake off prolonged stun, then push up under the remaining load.
		# Heavy bodies still need to complete their get-up motion.
		control_locked_time=0.
		stun_left=0.
		return
	if is_instance_valid(link_owner): link_owner._release()
	_start_escape_grace()
	control_escape_active=grace>0.
	enter_action("idle")
	landing_style=""
	down_time=0.
	rise_time=RISE_DURATION
	jump_height=0.
	launch_lift=0.
	mount_lift=0.
	impulse_source=null
	recoil=Vector2.ZERO
	drive=Vector2.ZERO
	move_speed=0.

func lose_mass(amount: float, crushed:=false) -> float:
	if eliminated() or grace>0.0 or amount <= 0.0:
		return 0.0
	if fatal_kick_flight and not crushed: return 0.
	if crushed:
		fatal_kick_flight=false
		end_finisher()
		amount=mass
	elif wear_scale!=1.0:
		amount*=wear_scale
	var old_mass := mass
	enemy_pressure=true
	var animal:bool=get_meta("dinosaur",false)
	var in_finisher:=finisher_floor>0.0
	if in_finisher:
		if not animal: amount=minf(amount,finisher_damage_left)
		finisher_damage_left=maxf(0.0,finisher_damage_left-amount)
	var minimum_mass := ARENA_MIN_MASS if arena_survival else start_mass * (.22 if animal else .03)
	var test_survivor:bool=get_meta("test_survivor",false)
	while not recent_hits.is_empty() and damage_clock - recent_hits[0].x > BURST_WINDOW + .00001:
		recent_hits.pop_front()
	recent_hits.append(Vector2(damage_clock, old_mass))
	var peak := old_mass
	for hit in recent_hits:
		peak = maxf(peak, hit.y)
	mass = maxf(0.0, mass - amount)
	if test_survivor or arena_survival: mass=maxf(mass,minimum_mass)
	var burst_escape:=not crushed and not animal and mass<=peak*.5 and peak*.5>minimum_mass
	var animal_defeated:=animal and mass<=minimum_mass and not test_survivor and not arena_survival
	if arena_survival and crushed:
		# A launched miniature keeps its momentum until the first contact.
		# Consume it there, then resolve the impact as a recoverable knockdown.
		_start_escape_grace()
		throw_source=null
		throw_spin=0.
		recoil=recoil.limit_length(1.8)
		fall(fall_dir)
	elif not animal_defeated and ((in_finisher and finisher_damage_left<=.0001) or burst_escape):
		# A lethal burst leaves a surviving fragment if the half-mass
		# threshold was crossed before the defeat threshold.
		if not in_finisher: mass = maxf(mass, minf(old_mass, maxf(peak*.46,minimum_mass+.01)))
		_start_escape_grace()
		control_escape_active=false
		if state == "down":
			down_time = minf(down_time, .16)
		elif state not in ["rise", "launched", "jump", "slide"]:
			enter_action("recover")
			action_time = .35
			mount_lift = 0.0
			launch_lift = 0.0
	elif arena_survival and mass<=ARENA_MIN_MASS:
		_start_escape_grace()
	elif not arena_survival and not test_survivor and (animal_defeated or (mass <= minimum_mass and not in_finisher)):
		mass = 0.0
		end_finisher()
		state = "out"
		stun_left = 0.0
		move_speed = 0.0
		drive = Vector2.ZERO
		recoil = Vector2.ZERO
		jump_height = 0.0
		launch_lift=0.0
		mount_lift=0.0
	refresh_size()
	mass_lost+=old_mass-mass
	return old_mass - mass

func stand_pose() -> String:
	return "run" if move_speed > 0.18 else "idle"

func fall(direction: Vector2, duration: float = 2.65, landing := "") -> void:
	if eliminated():
		return
	var missed_dive:=landing=="dive" and not special_hit
	var missed_slide:=landing=="slide" and not special_hit
	lean = direction.normalized() if direction.length_squared() > 0.01 else facing
	fall_dir = lean
	tilt_velocity = Vector2.ZERO
	state = "down"
	landing_style = landing
	slam_target = null
	action_time = 0.0
	# Only the landing itself delays a fresh get-up. Stun and an actual
	# pin, when present, independently postpone the first push off the floor.
	var settle:=.22 if landing in ["dive","slide"] else clampf(.53-.026*recoil.length(),.31,.53)
	if missed_dive: settle=MISSED_DIVE_SETTLE
	var base_rise:=MISSED_DIVE_RISE if missed_dive else RISE_DURATION
	if versus_rules:
		base_rise=DUEL_RISE_DURATION
		settle=.49 if landing in ["dive","slide"] else clampf(.78+recoil.length()*.018,.78,1.02)
		if missed_dive:
			settle=1.13
			base_rise=DUEL_DIVE_RISE
		elif missed_slide:
			settle=.97
			base_rise=DUEL_SLIDE_RISE
	var mass_time:=clampf(pow(maxf(mass,1.)/100.,.25),.62,2.6)
	rise_time=base_rise*mass_time*rise_scale
	down_time = minf(duration, .16 if grace>0.0 else settle*sqrt(mass_time)*rise_scale)
	jump_height = 0.0
	drive = Vector2.ZERO
	move_speed = 0.0
	brace_amount = 0.0
	launch_lift=0.0
	mount_lift=0.0
	support_steps=0

func begin_pound() -> void:
	state = "pound"
	action_time = 0.0
	drive = Vector2.ZERO
	move_speed = 0.0

func try_special(kind: String) -> void:
	if kind == "slide" and move_speed < slide_min_speed(): return
	shoulder_charged = false
	state = kind
	action_time = 0.0
	special_hit = false
	slide_contact_time=-1.0
	landing_style = ""
	if kind == "jump":
		jump_miss_target = null
		jump_miss_offset = INF
		jump_entry_speed=move_speed
		move_speed = maxf(move_speed, 3.8)
	drive = facing * move_speed

func balance_height() -> float:
	return clampf(upper_ratio - 0.25 * brace_amount + 0.21 * jump_height / size_factor, 0.10, 0.94)

func record_impact(axis: Vector2, part: String) -> void:
	shoulder_charged=false
	impact_dir = axis
	hit_part = part
	impact_age = 0.0
	impact_serial += 1

func record_joint_contact(joint: String, point: Vector3, incoming: Vector3, strength: float) -> void:
	contact_world=point
	if joint.is_empty() or incoming.length_squared()<.0001 or grace>0.0: return
	contact_joint=joint
	contact_direction=incoming.normalized()
	contact_strength=clampf(strength,0.0,1.65)
	contact_age=0.0
	# The same horizontal blow at opposite edges of the chest produces opposite yaw.
	var arm:Vector3=(point-global_position)/size_factor
	contact_twist=clampf(arm.cross(contact_direction).y,-1.,1.)
	contact_yaw_speed=clampf(contact_yaw_speed+contact_twist*contact_strength*1.10,-1.7,1.7)

# Speed normal to the struck surface is measured at the striking limb.
# Linear recoil is handled by contact impulse. Losing support additionally
# depends on the angle and height of the hit, even for a lighter attacker.
func weakpoint_hit(incoming:Vector2, part:String, closing_speed:float, attacker_mass:float, attack:String, rear_dive:=0.0, support_loss:=0.0) -> bool:
	if grace>0.0 or eliminated() or closing_speed<1.35: return false
	var axis:=incoming.normalized()
	var rear:=smoothstep(.15,.82,facing.dot(axis))
	var guard:=brace_amount*maxf(0.0,-facing.dot(axis))
	var ratio:=clampf(attacker_mass/maxf(mass,1.0),.04,3.0)
	var leveraged_leg:=part=="legs" and (attack in ["slide","kick","trip","support_sweep"] or (attack in ["body","run","shoulder"] and closing_speed>=5.0))
	var high_hook:=attack=="clothesline" and part=="head"
	var leverage:=1.0
	if part=="head": leverage=1.52 if not high_hook else 1.95
	elif leveraged_leg: leverage=1.68*clampf(upper_ratio/.57,.8,1.3)
	elif part=="arms": leverage=.62
	# In the story's scaled world mass gaps are wide; a far lighter body knocks
	# the leg and sets the body rocking (imbalance) instead of tripping it outright.
	var heft:=sqrt(ratio) if scaled_world else (.47+.53*sqrt(ratio))
	var effective:=closing_speed*heft*leverage
	# A tall story body's limbs move proportionally faster too; judge the blow
	# against the scale of the leg it lands on.
	if scaled_world: effective/=sqrt(maxf(1.,size_factor))*(1.0+.57*rear)*(1.0-.52*guard)
	if attack=="support_sweep": effective=support_loss
	if state=="rise":
		# Grounded strikes can interrupt a get-up before they reach full stun strength.
		if effective>=2.15: fall(axis if part!="legs" else -axis,.22,landing_style)
	if effective<4.9: return false
	var duration:=clampf(.38+(effective-4.9)*.15+rear*.48,.38,2.45)
	if rear_dive>0.0:
		duration=lerpf(duration,maxf(duration,3.35),rear_dive)
	var constrained:=state=="held"
	# A holding hand slows recovery, but repeated short strikes do not
	# reset an active stun and keep the captive incapacitated indefinitely.
	if stun_left<=0.0:
		stun_left=duration
		stun_span=duration
	elif not constrained and duration>stun_left+.28:
		stun_left=duration
		stun_span=duration
	elif constrained:
		return true
	if grounded_target() or constrained: return true
	var trips:=leveraged_leg and effective>=5.65
	var overturns:=high_hook and effective>=6.1
	if state=="launched":
		launch_knockdown=launch_knockdown or trips or overturns
		return true
	if trips or overturns:
		fall(-axis if trips else axis)
		return true
	if state!="stagger":
		stagger_t=0.0
		peak_lean=lean.length()
		catch_available=false
		launch_lift+=jump_height
		jump_height=0.0
		enter_action("stagger")
	recoil=(recoil+drive*.28).limit_length(13.5)
	drive=Vector2.ZERO
	move_speed=0.0
	return true

func imbalance(axis: Vector2, amount: float, part: String) -> void:
	if eliminated() or grace>0.0 or grounded_target() or axis.length_squared() < 0.01:
		return
	var normal := axis.normalized()
	record_impact(normal, part)
	# A top-heavy body has a higher tipping moment when its feet are displaced.
	var leverage := upper_ratio / 0.57
	amount *= leverage if part=="legs" else lerpf(1.0,leverage,0.45)
	# The immediate lean is small; angular momentum carries the body toward
	# its support edge over the next several ticks, even after contact ends.
	lean += normal * amount * 0.26
	# A tall body sways on a slower clock (see balance_step), so the same shove
	# carries it as far, only more slowly; it is not a bigger shove.
	tilt_velocity += normal * amount * 4.65 * sway_clock()
	if (lean + tilt_velocity * 0.18).length() > 0.48 and state!="launched":
		_begin_stagger()

func _begin_stagger() -> void:
	if state == "stagger":
		return
	stagger_t = 0.0
	peak_lean = 0.0
	catch_available = true
	state = "stagger"
	action_time = 0.0
	special_hit = false
	launch_lift += jump_height
	jump_height = 0.0
	mount_lift = 0.0
	drive *= 0.55

# Story bodies taller than the reference giant rock on a slower pendulum clock.
func sway_clock() -> float:
	if scaled_world and size_factor>1.:
		return 1./sqrt(minf(size_factor,6.))
	return 1.

func balance_step(dt: float, intent: Dictionary) -> void:
	# Lean into the run relative to this body's own top speed (long legs run faster).
	var target := facing * (0.31 * move_speed / (TOP_SPEED*maxf(1.,speed_scale)) * (1.0 - brace_amount))
	if state=="shove" and move_speed > 0.2:
		target += facing * 0.06
	var rate := (5.6 + 3.6 * brace_amount) / maxf(0.5, upper_ratio / 0.57)
	# A big body sways slowly: its pendulum is long, so a lean lasts long
	# enough to see and for further blows to stack onto it.
	var slow:=sway_clock()
	rate*=slow*slow
	var damping_scale:=slow
	# Lightly damped: a struck body rocks past upright a few times while the
	# stance fights it, instead of settling in one smooth return.
	tilt_velocity += ((target - lean) * rate - tilt_velocity * (BALANCE_DAMPING + 1.6 * brace_amount) * damping_scale) * dt
	lean += tilt_velocity * dt
	# A sway that keeps building after the blow turns into a stagger, so the
	# body can still step to catch itself or go over.
	if state in ["idle","run","brake","brace"] and lean.length() > 0.55 and grace<=0.0:
		_begin_stagger()
	if state != "stagger":
		return
	stagger_t += dt
	peak_lean = maxf(peak_lean, lean.length())
	# One support step: stepping into the fall, or releasing drive and lowering
	# stance, absorbs modest impacts. Overcommitted strikes cannot recover.
	if catch_available and stagger_t >= 0.19 and peak_lean < 0.84:
		catch_available = false
		var step_aim: Vector2 = intent.get("aim",Vector2.ZERO)
		var toward := step_aim.dot(lean.normalized()) if intent.get("move",false) else 0.0
		var support := 0.17 + maxf(toward,0.0)*0.21 + brace_amount*0.20
		recoil += lean.normalized() * 0.65
		tilt_velocity *= 1.0-support
		lean *= 1.0-support*0.28
	if peak_lean >= BALANCE_LIMIT and stagger_t >= 0.15:
		fall(lean)
	elif stun_left<=0.0 and stagger_t >= 0.46 and lean.length()<0.48 and support_steps==0 and launch_lift<=0.0:
		state = stand_pose()
		action_time = 0.0

func move_planar(motion:Vector3) -> KinematicCollision3D:
	# Each fighter's origin is its projection on the arena, including during
	# flight. A capsule unwedging from a tilted wall must not raise that origin.
	var ground_y:=global_position.y
	var hit:=move_and_collide(Vector3(motion.x,0.,motion.z))
	if global_position.y!=ground_y: global_position.y=ground_y
	return hit

func nudge(offset: Vector2) -> void:
	if offset.length_squared() > 0.000001:
		move_planar(Vector3(offset.x, 0.0, offset.y))

func motion_origin() -> Node:
	if is_instance_valid(impulse_source) and recoil.length()>.28 and (drive.length()<recoil.length() or state in ["launched","stagger","down"]):
		return impulse_source
	return self

func _terrain_joint(face: Vector3, into: Vector3, low: float, high: float) -> Dictionary:
	var rig:Node=get_meta("joint_rig",null)
	if not is_instance_valid(rig): return {}
	var best:Dictionary={}
	var nearest:=INF
	var tangent:=Vector3(-into.z,0,into.x)
	for sphere in read_joint_pose(rig):
		var p:Vector3=sphere.center+into*float(sphere.radius)
		if p.y+float(sphere.radius)<low or p.y-float(sphere.radius)>high: continue
		var depth:float=(face-p).dot(into)
		var side_offset:float=absf((face-p).dot(tangent))
		var rank:=depth+.65*side_offset
		if rank>=nearest: continue
		nearest=rank
		p+=into*depth
		p.y=clampf(p.y,low,high)
		best={"id":sphere.id,"part":sphere.part,"position":p}
	return best

func swing_owner() -> Node:
	if state=="held" and is_instance_valid(link_owner) and link_owner.connection=="hold" and link_owner.partner==self and link_owner.rider.swallow_target!=self:
		return link_owner.rider
	if state=="launched" and is_instance_valid(throw_source): return throw_source
	return null

func hit_swing_wall(building:Node,at:Vector3,inward:Vector2,speed:float,joint:Dictionary) -> bool:
	var source:=swing_owner()
	if source==null or not terrain_contact.is_valid() or building.broken: return false
	if speed<1.5 or swing_wall_contacts.get(building.get_instance_id(),-1.)>damage_clock: return true
	var wall_mass:=float(building.get_meta("structure_mass"))
	var before:=mass
	if not terrain_contact.call(building,at,inward,speed,before,source,"swing_body"): return false
	swing_wall_contacts[building.get_instance_id()]=damage_clock+.30
	var lost_speed:=minf(20.,speed)*1.12*wall_mass/maxf(1.,before+wall_mass)
	if building.broken: lost_speed*=.45
	if state=="launched":
		recoil-=inward*lost_speed
		throw_spin*=1.-clampf(lost_speed/speed*.50,0.,.72)
	elif is_instance_valid(link_owner):
		link_owner.captive_velocity-=inward*lost_speed
		link_owner.swing_speed*=1.-clampf(lost_speed/speed*.58,0.,.8)
		link_owner.captive_spin*=1.-clampf(lost_speed/speed*.55,0.,.8)
	record_impact(-inward,joint.get("part","torso"))
	record_joint_contact(joint.get("id",""),at,Vector3(-inward.x,0,-inward.y),lost_speed*.22)
	swing_wall_hit.emit(at,-inward,lost_speed,source)
	return true

func hit_structure(hit: KinematicCollision3D, total: Vector2) -> bool:
	var building = hit.get_collider()
	if not terrain_contact.is_valid() or not building.has_meta("structure_mass"): return false
	var inward := Vector2(-hit.get_normal().x,-hit.get_normal().z).normalized()
	var speed := total.dot(inward)
	if speed<=0.01: return true
	var kind := state if state in ["jump","slide"] and not special_hit else "body"
	var height := (.36 if kind=="slide" or grounded_target() else 1.52)*size_factor+launch_lift+jump_height
	var point := hit.get_position()
	point.y = minf(height,building.height)
	var into_face:=Vector3(inward.x,0,inward.y)
	var joint:=_terrain_joint(point,into_face,building.global_position.y,building.global_position.y+float(building.height))
	if not joint.is_empty(): point=joint.position
	var building_mass:=float(building.get_meta("structure_mass"))
	if swing_owner()!=null:
		if not hit_swing_wall(building,point,inward,speed,joint): return false
		if building.broken: move_planar(hit.get_remainder())
		else: move_planar(hit.get_remainder().slide(hit.get_normal()))
		return true
	var shoulder_hit:=kind=="body" and shoulder_in_line(inward)
	var force_speed:=speed*CHARGE_IMPULSE if shoulder_hit else speed
	var consumed:bool=terrain_contact.call(building,point,inward,force_speed,mass,motion_origin(),kind)
	if not consumed: return false
	if shoulder_hit: spend_charge()
	if kind in ["jump","slide"]: special_hit=true
	var remainder:=hit.get_remainder()
	if building.broken:
		# Continue this step through the space freed by the destroyed building.
		if remainder.length_squared()>.000001: move_planar(remainder)
	else:
		var along_wall:=remainder.slide(hit.get_normal())
		along_wall.y=0.0
		if along_wall.length_squared()>.000001: move_planar(along_wall)
	if not building.broken and speed>2.1:
		var transferred:=building_mass/(mass+building_mass)
		move_speed*=1.0-transferred*.58*maxf(0,facing.dot(inward))
		recoil-=inward*maxf(0,recoil.dot(inward))*transferred
		if speed>3.4 and impact_age>.35:
			var strength:=clampf(speed*transferred*.15,.08,.82)
			var region:String=joint.get("part","torso")
			imbalance(inward,strength,region)
			record_joint_contact(joint.get("id",""),point,-into_face,strength)
	return true

func _steer_dinosaur(dt:float,target:Vector2,pace:float,yaw_load:=0.) -> void:
	# The planted foot needs forward travel to turn the hips. At a sprint
	# lateral grip limits yaw; at a walk the body's length sets the radius.
	# Visible growth is exaggerated above 100 kg. Turning still follows
	# mass inertia, with a minimum radius for the longer visible stride.
	var scale_factor:=maxf(pow(mass/100.,1./3.),size_factor*.82)
	var turn_radius:=1.16*scale_factor
	var agility:=sqrt(scale_factor)
	var angular_limit:=minf(pace/turn_radius,2.60/agility)
	angular_limit=minf(angular_limit,5.7*agility/maxf(.05,pace))/(1.+yaw_load)
	var bearing:=facing.angle_to(target) if not target.is_zero_approx() else 0.
	var acceleration:=5.8/(scale_factor*(1.+yaw_load))
	var desired:=signf(bearing)*minf(angular_limit,sqrt(2.*acceleration*absf(bearing)))
	if absf(bearing)>PI-.14 and absf(turning_rate)>.15: desired=absf(desired)*signf(turning_rate)
	turning_rate=move_toward(turning_rate,desired,acceleration*dt)
	if pace<=.001: turning_rate=0.
	var step:=clampf(turning_rate,-pace/turn_radius,pace/turn_radius)*dt
	if step*bearing>=0. and absf(step)>absf(bearing):
		step=bearing
		turning_rate=0.
	facing=facing.rotated(step).normalized()

func advance(dt: float, intent: Dictionary) -> void:
	prop_throw_age=minf(999.,prop_throw_age+dt)
	if state!="launched":
		throw_source=null
		throw_spin=0.
	if state!="held":
		carry_pitch=move_toward(carry_pitch,0.,dt*(1.45 if state=="launched" else 10.))
	if swallow_time>=0.:
		swallow_time+=dt
		if is_instance_valid(swallow_target):
			intent={"brake":true}
		elif swallow_time>=SWALLOW_END:
			cancel_swallow()
	grace=maxf(0.,grace-dt)
	if grace<=0.: control_escape_active=false
	_update_control_escape(dt)
	if stun_left>0.0:
		var recovery_speed:=HELD_STUN_RATE if state=="held" and is_instance_valid(link_owner) else 1.0
		stun_left=maxf(0.0,stun_left-dt*recovery_speed)
		if stun_left>0.0: intent={}
	before_move = planar_position()
	previous_state = state
	previous_action_time = action_time
	previous_facing = facing
	previous_brace_amount = brace_amount
	previous_jump_height = jump_height
	var may_crouch := state in ["idle", "run", "brace", "brake", "stagger", "clothesline"] and carried_prop_mass<=0.
	var crouching := may_crouch and bool(intent.get("defend", false))
	brace_amount = move_toward(brace_amount, 1.0 if crouching else 0.0, dt * (4.0 if crouching else 3.4))
	brace_velocity = (brace_amount - previous_brace_amount) / maxf(.00001, dt)
	wall_struck = false
	impact_age += dt
	damage_clock += dt
	contact_age+=dt
	if absf(contact_yaw_speed)>.005:
		if state in ["idle","run","brake","brace","stagger","launched","recover"] and grace<=0:
			# Positive winding in the XZ movement plane is negative world Y yaw.
			facing=facing.rotated(-contact_yaw_speed*dt)
		contact_yaw_speed*=exp(-dt*6.5)
	escape_cooldown = maxf(0,escape_cooldown-dt)
	# A planted heel takes up the impulse in two discrete loads. In flight
	# there is no ground traction to stop a light body halfway through its arc.
	var friction:=6.8
	if state=="launched": friction=1.9
	elif support_steps>0:
		support_time+=dt
		friction=1.6 if fmod(support_time,.30)<.17 else 9.0
		if support_time>=.32*support_steps: support_steps=0
	recoil = recoil.move_toward(Vector2.ZERO, friction * dt)
	if recoil.length()<.28: impulse_source=null
	# Pair resolution deposits each body's supported share once per tick.
	# Taking a foot off restores speed from the current lift, without
	# restarting either the fall or the push to standing.
	var recovery_speed:=1.
	if grounded_target() and not ground_loads.is_empty():
		var load:=0.
		for weight:float in ground_loads.values(): load+=weight
		recovery_speed=1./(1.+1.45*load/maxf(1.,mass))
		if versus_rules and link_owner!=null and link_owner.connection=="mount" and link_owner.partner==self:
			var mounted_weight:float=ground_loads.get(link_owner.rider.get_instance_id(),0.)
			var ratio:=minf(2.,mounted_weight/maxf(1.,mass))
			# A rider straddling the hips can hold both shoulders back while
			# a simple foot on the chest only contributes the supported weight.
			recovery_speed/=1.+.72*ratio*ratio*link_owner.attachment_security()
	# A secured ground pin keeps the hips down through frame ordering and
	# through a strike. Unseated bodies resume their own recovery clock.
	# Only a rider of comparable weight can hold an animal down outright; a
	# lighter one merely slows the push up while the animal thrashes.
	var pinned_monster:bool=get_meta("dinosaur",false) and is_instance_valid(link_owner) and link_owner.partner==self and link_owner.connection=="mount" and (link_owner.rider.state!="mount" or was_pinned) and link_owner.rider.mass>=mass*PIN_HOLD_RATIO
	if pinned_monster: recovery_speed=0.
	ground_loads.clear()
	was_pinned=false
	action_time += dt*recovery_speed if state=="rise" else dt
	if state in ["holding","held"] and not held_strike.is_empty():
		held_strike_time+=dt
		if held_strike_time>=(.58 if held_strike=="punch" else .80): held_strike=""
	if eliminated():
		return
	var dinosaur:bool=get_meta("dinosaur",false)
	if dinosaur and state not in ["run","idle","brace","brake","clothesline"]:
		turning_rate=move_toward(turning_rate,0.,dt*5.8/size_factor)
	var escape_side := int(intent.get("escape",0))
	if escape_side!=0 and not crouching and mass<=start_mass*.65 and escape_cooldown<=0 and state in ["run","idle","brace","stagger"]:
		var side_dir := Vector2(-facing.y,facing.x)*signi(escape_side)
		recoil += side_dir*4.6
		lean += side_dir*.18
		escape_cooldown = 3.5
	if state == "down":
		if launch_lift>0.:
			launch_lift=move_toward(launch_lift,0.,(1.8+17.*action_time)*dt)
		down_time -= dt*recovery_speed
		if down_time <= 0.0 and stun_left<=0.0 and not pinned_monster:
			state = "rise"
			action_time = 0.0
	elif state == "rise":
		if grace>0.0: action_time += dt*.65
		lean = lean.move_toward(Vector2.ZERO, dt * recovery_speed * 1.6)
		if state == "rise" and action_time >= rise_time:
			state = "idle"
			landing_style = ""
	elif state == "clash":
		pass
	elif state=="launched":
		if is_instance_valid(throw_source):
			facing=facing.rotated(throw_spin*dt)
			throw_spin*=exp(-dt*1.15)
		var flight:=clampf(action_time/maxf(.01,launch_duration),0.0,1.0)
		launch_lift=(1.0-flight)*launch_start_height+4.0*flight*(1.0-flight)*launch_peak
		if flight>=1.0:
			if is_instance_valid(throw_source):
				var vertical_speed:=(launch_start_height+4.*launch_peak)/maxf(.01,launch_duration)
				# A low skim retains much of its horizontal travel. A tumbling
				# body loses more of that speed as a shoulder digs into the floor.
				var slide_loss:=recoil.length()*(.54 if launch_knockdown else .22)
				var downward:=maxf(ground_slam_speed,minf(vertical_speed,sqrt(22.*(launch_start_height+launch_peak))))
				var landing_speed:=Vector2(downward,slide_loss).length()
				var source:=throw_source
				throw_source=null
				thrown_impact.emit(global_position+Vector3.UP*.15*size_factor,fall_dir,landing_speed,source)
				if state!="launched": return
			launch_lift=0.0
			if launch_knockdown or lean.length()>.85:
				fall(fall_dir,2.15,"buck_roll" if buck_roll_duration>0. else "")
			else:
				enter_action("stagger")
				stagger_t=0.0
				peak_lean=lean.length()
				catch_available=true
	elif state in ["throwing","caught","holding","held","mount","mounted"]:
		drive=Vector2.ZERO
		move_speed=0.0
	elif stun_left>0.0:
		state="stagger"
		move_speed=0.0
		drive=Vector2.ZERO
		launch_lift=move_toward(launch_lift,0.0,dt*7.0*size_factor)
	elif state=="grab" and intent.get("reach_jump",false) and intent.get("jump",false) and grace<=0.:
		try_special("jump")
	elif state in ["shove","grab"]:
		var finish:=.84 if state=="shove" else 1.0
		move_speed=move_toward(move_speed,0.0,dt*(2.8 if action_time<.42 else 6.0))
		drive=facing*move_speed
		if state=="grab" and action_time<GRAB_CLOSE and is_instance_valid(grab_target):
			var toward:=Vector2(grab_target.position.x-position.x,grab_target.position.z-position.z)
			var picked:=grip_joint_toward(grab_target,grip_reach_point())
			if not picked.is_empty(): toward=Vector2(picked.center.x-position.x,picked.center.z-position.z)
			if facing.dot(toward.normalized())>.30:
				if dinosaur: _steer_dinosaur(dt,toward,move_speed)
				else: facing=facing.rotated(clampf(facing.angle_to(toward),-dt*5.,dt*5.))
				var gap:=toward.length()-radius()-float(picked.get("radius",grab_target.radius()))-.15*size_factor
				# Plant a short step under the reaching hand, and stop the
				# advancing body before it drives through a close target.
				drive=facing*minf(maxf(move_speed,2.5*size_factor),maxf(0.,gap)*7.)
		if action_time>=finish:
			state=stand_pose()
	elif state in ["punch","kick","stomp"]:
		var finish:=.58 if state=="punch" else (.82 if state=="stomp" else .80)
		if state!="stomp" and grace<=0 and stun_left<=0:
			if intent.get("punch",false): queued_strike="punch"
			elif intent.get("kick",false): queued_strike="kick"
		move_speed=move_toward(move_speed,0.0,dt*7.5)
		drive=facing*move_speed
		# Take one short step into the stroke; terrain still stops the body.
		var kicking:=state=="kick"
		var step_end:=.32 if kicking else .26
		if state!="stomp" and action_time<step_end and is_instance_valid(aimed_enemy) and not aimed_enemy.eliminated():
			var gap:Vector2=aimed_enemy.planar_position()-planar_position()
			var bearing:=facing.angle_to(gap)
			if absf(bearing)<1.18:
				if dinosaur: _steer_dinosaur(dt,gap,move_speed)
				else: facing=facing.rotated(clampf(bearing,-dt*5.,dt*5.))
				var extra:float=gap.length()-radius()-aimed_enemy.radius()-.14*size_factor
				var reach:=1.88 if kicking else 1.55
				if extra>0. and extra<reach*size_factor*reach_scale:
					var step_speed:=2.55 if kicking else 2.
					drive=facing*maxf(move_speed,minf(extra/dt,step_speed*size_factor))
		if state=="stomp" and is_instance_valid(slam_target) and action_time<.30:
			var to_contact:=Vector2(slam_aim.x,slam_aim.z)-planar_position()
			if to_contact.length()>.10:
				if dinosaur: _steer_dinosaur(dt,to_contact,move_speed)
				else: facing=facing.rotated(clampf(facing.angle_to(to_contact),-dt*11.0,dt*11.0)).normalized()
				if to_contact.length()>.70*size_factor and facing.dot(to_contact.normalized())>.5:
					nudge(to_contact.normalized()*minf(to_contact.length()-.70*size_factor,3.6*size_factor*dt))
		if state=="punch" and hand_spent and intent.get("grab",false) and is_instance_valid(intent.get("finisher_target")):
			enter_action("grab")
		elif not queued_strike.is_empty() and action_time>=finish*(.74 if hand_spent else 1.0):
			var alternate:=not strike_followup
			enter_action(queued_strike)
			strike_followup=alternate
		elif action_time>=finish:
			slam_target=null
			state=stand_pose()
	elif state == "stagger":
		launch_lift = move_toward(launch_lift, 0.0, dt * 7.0 * size_factor)
		move_speed = move_toward(move_speed, 0.0, dt * 5.2)
		drive = facing * move_speed * 0.34
	elif state == "recover":
		move_speed = move_toward(move_speed, 0.0, dt * 7.0)
		drive = facing * move_speed
		if action_time > 0.48:
			state = stand_pose()
	elif state == "pound":
		if action_time > 0.68:
			slam_target=null
			state = "mounted" if link_owner!=null else "idle"
			action_time=0.0
	elif state == "jump" or state == "slide":
		var airborne := state == "jump"
		var duration: float = JUMP_DURATION if airborne else SLIDE_DURATION
		var phase := clampf(action_time / duration, 0.0, 1.0)
		jump_height = (4.0 * phase * (1.0 - phase) * jump_apex()) if airborne else 0.0
		move_speed = move_toward(move_speed, .5, dt * (.65 if airborne else 3.55))
		drive = facing * move_speed
		if not airborne and slide_contact_time>=0.0 and action_time-slide_contact_time>=.22:
			# Pull the legs under the hips from the successful tackle while the
			# opponent is still tipping. A miss continues through the full skid.
			fall(facing,.08,"slide")
			slide_contact_time=-1.0
		elif phase >= 1.0:
			var carry := drive * (.32 if airborne else .50)
			var floor_time := (.72 if special_hit else 1.40) if airborne else (.45 if special_hit else .95)
			fall(facing, floor_time, "dive" if airborne else "slide")
			recoil += carry
	else:
		var defending:=crouching
		var is_moving: bool = intent.get("move", false) and not defending
		var braking := bool(intent.get("brake", false))
		var target: Vector2 = intent.get("aim", facing)
		var speed_limit:=clampf(float(intent.get("speed_limit",TOP_SPEED)),0.0,TOP_SPEED)*speed_scale
		var tail_load:=0.
		var yaw_load:=0.
		if link_owner!=null and link_owner.partner==self and link_owner.connection=="ride" and link_owner.ride_part=="tail":
			tail_load=link_owner.rider.mass/mass
			yaw_load=link_owner.tail_turn_inertia
			speed_limit/=1.+tail_load*(.55 if link_owner.tail_planted else .27)
		var target_speed := speed_limit * lerpf(1.0, 0.36, brace_amount) if is_moving and not braking else 0.0
		var change_rate := BRAKE_DECELERATION / pow(size_factor, .65) if braking else 5.8
		if target_speed > move_speed:
			change_rate = (TOP_SPEED/FULL_SPEED_TIME) / pow(size_factor, 1.55)
			change_rate *= lerpf(2.35,1.0,smoothstep(0.0,.57,move_speed/TOP_SPEED))
			change_rate/=1.+tail_load
		if accel_time>0.:
			# Height-scaled pace (village): reach the pace of this body's legs in a set time.
			var top:=TOP_SPEED*speed_scale
			if braking: change_rate=top/(accel_time*.5)
			elif target_speed>move_speed: change_rate=top/accel_time
			else: change_rate=top/(accel_time*.8)
		move_speed = move_toward(move_speed, target_speed, dt * change_rate)
		if defending: move_speed=0.
		if dinosaur:
			_steer_dinosaur(dt,target if is_moving and not braking else facing,move_speed,yaw_load)
		elif is_moving and not braking and move_speed > 0.01 and target.length_squared() > 0.001:
			var turn_rate := lerpf(6.2, 3.05, clampf(move_speed / TOP_SPEED, 0.0, 1.0)) / pow(size_factor, 0.50)
			turn_rate/=1.+yaw_load
			turning_rate = clampf(facing.angle_to(target)/dt,-turn_rate,turn_rate)
			facing = facing.rotated(turning_rate*dt).normalized()
		else: turning_rate=0.
		drive = facing * move_speed
		var arm_held:bool=grace<=0.0 and intent.get("arm_out",false) and is_moving and not braking and not defending and move_speed>=(charge_exit_speed() if state=="clothesline" else charge_speed())
		if arm_held:
			if state!="clothesline": enter_action("clothesline")
		else:
			state = "brace" if defending else ("brake" if braking else stand_pose())
		if grace<=0.0 and not defending:
			if intent.get("stomp",false) and is_instance_valid(intent.get("stomp_target")):
				enter_action("stomp")
				slam_target=intent.stomp_target
				slam_aim=intent.get("stomp_aim",slam_target.global_position)
			elif intent.get("kick",false): enter_action("kick")
			elif intent.get("punch",false) and not arm_held: enter_action("punch")
			elif intent.get("push",false) and not arm_held:
				enter_action("shove")
			elif intent.get("grab",false):
				enter_action("grab")
			elif intent.get("jump", false):
				try_special("jump")
			elif intent.get("slide", false):
				try_special("slide")
	if state in ["run","idle","brace","brake","recover","stagger","clothesline"]:
		balance_step(dt,intent)
	update_terrain_shape()
	var total := drive + recoil
	var motion := Vector3(total.x, 0.0, total.y) * dt
	if motion.length_squared() > 0.0000001:
		var hit := move_planar(motion)
		if hit != null and not hit_structure(hit,total):
			# Glancing along a pillar keeps momentum. Charging straight into it
			# spends the speed, rather than storing a full-speed hit against a wall.
			var tangent := hit.get_remainder().slide(hit.get_normal())
			tangent.y = 0.0
			if tangent.length_squared() > 0.0000001:
				move_planar(tangent)
			var wall_axis := Vector2(hit.get_normal().x, hit.get_normal().z).normalized()
			var into_wall := maxf(0.0, -facing.dot(wall_axis))
			if wall_axis.length_squared()>0.5 and (impact_age>0.20 or fatal_kick_flight) and not grounded_target() and state!="out":
				var normal_speed := -total.dot(wall_axis)
				if normal_speed>3.1 or (fatal_kick_flight and normal_speed>.15):
					wall_struck=true
					wall_speed=normal_speed
					wall_dir=-wall_axis
					var into:=Vector3(-wall_axis.x,0,-wall_axis.y)
					var joint:=_terrain_joint(hit.get_position(),into,0.,INF)
					if state=="launched" and is_instance_valid(throw_source):
						var normal_loss:float=maxf(0.,-recoil.dot(wall_axis))
						if normal_loss>1. or fatal_kick_flight:
							recoil+=wall_axis*normal_loss*1.12
							record_joint_contact(joint.get("id","torso"),hit.get_position(),-into,normal_loss*.15)
							thrown_impact.emit(hit.get_position(),wall_axis,normal_loss,throw_source)
							if eliminated(): return
							impact_age=0.
							return
					var strength:=clampf(normal_speed/6.0,.35,1.26)
					imbalance(-wall_axis,strength,joint.get("part","torso"))
					record_joint_contact(joint.get("id",""),joint.get("position",hit.get_position()),-into,strength)
					recoil = wall_axis * minf(normal_speed*0.22,1.5)
			move_speed *= 1.0 - into_wall * into_wall * 0.35
	var actual := (planar_position() - before_move) / maxf(dt, 0.00001)
	velocity = Vector3(actual.x, 0.0, actual.y)
	update_charge(intent,planar_position()-before_move,dt)
	if state in ["idle","run","brace","shove","grab","stagger","recover","clothesline"]:
		stride_speed=lerpf(stride_speed,actual.length(),1.0-exp(-dt*13.0))
		var pace:=clampf(stride_speed/(TOP_SPEED*size_factor),0.0,1.0)
		var stride_length:=lerpf(.83,3.52,pow(pace,.64))*size_factor
		foot_phase=fmod(foot_phase+TAU*actual.length()*dt/stride_length,TAU)
