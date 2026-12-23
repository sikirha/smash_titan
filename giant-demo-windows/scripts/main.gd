extends Node3D

const Fighter := preload("res://scripts/fighter.gd")
const Duel := preload("res://scripts/duel.gd")
const DuelistAI := preload("res://scripts/duelist_ai.gd")
const Model := preload("res://scripts/giant_visual.gd")
const Arena := preload("res://scripts/arena.gd")
const HUD := preload("res://scripts/hud.gd")
const Field := preload("res://scripts/battlefield.gd")
const Tutorial := preload("res://scripts/tutorial.gd")
const Hunt := preload("res://scripts/dino_hunt.gd")
const DinoModel := preload("res://scripts/dino_visual.gd")
const Valley := preload("res://scripts/prehistoric_world.gd")
const Growth := preload("res://scripts/growth.gd")
const Skills := preload("res://scripts/skills.gd")
const Prologue := preload("res://scripts/prologue.gd")
const PrologueWorld := preload("res://scripts/prologue_world.gd")
const CityWorld := preload("res://scripts/city_world.gd")
const CityMode := preload("res://scripts/city_mode.gd")
const CITY := CityMode.MODE
var city := CityMode.new()
const VillageWorld := preload("res://scripts/village_world.gd")
const VillageMode := preload("res://scripts/village_mode.gd")
const VILLAGE := VillageMode.MODE
# Created on first use, so other modes keep their physics setup untouched.
var village:Node3D
var camera_reach := 1.0
var prologue := Prologue.new()
# Ground slam skill unlocked through the persistent growth tree.
const QUAKE_COOLDOWN := 3.0
const QUAKE_RADIUS := 5.0
const QUAKE_IMPACT_TIME := .39
var growth := Growth.new()
var skills := Skills.new(self)
var growth_rng := RandomNumberGenerator.new()
var quake_cooldown := 0.0
var quake_pending := false
var hunt := Hunt.new()
var tutorial = Tutorial.new()
var arena
var field
var camera_bias := 0.0
var camera_jolt := Vector2.ZERO
var freeze_left := 0.0
var last_pose := ["idle","idle"]
var next_skid: Array[float] = []
var rumble: AudioStreamWAV
var camera: Camera3D
var hud
var fighters: Array = []
var models: Array = []
var duel
var pairs: Array = []
var opposition:Array[DuelistAI]=[]
var cursor: Node3D
var focus_point := Vector3(0,0.8,0)
var trial := 0
var opening_pin:=false
var pin_practice_mass:=0.
var pin_practice_rear:=false
var tail_practice_waiting:=false
var opening_defender:=2
var playing := false
var ended := false
var elapsed := 0.0
var drops: Array = []
var rng := RandomNumberGenerator.new()
var aim_world := Vector3.ZERO
var aim_screen := Vector2.ZERO
var grip_mouse_origin := Vector2.ZERO
var grip_mouse_armed := false
var heel_hover_host:Fighter
var heel_hover_joint:=""
var heel_hover_screen:=Vector2.INF
var heel_hover_until:=-1.
var struggle_mouse_steps:Array[Vector2]=[]
var struggle_link:Node
var keys := {}
var drive: bool:
	get: return not keys.get(&"brake",false) and (not click.enabled or click.has_goal)
# Click-to-move and fist-cursor attacks (dinosaur age and the Jurassic tutorial).
const ClickControl := preload("res://scripts/click_control.gd")
var click: Node3D
# Tests and drills that steer with the old auto-run can turn click control off.
var click_controls_allowed := true
const TutorialGuide := preload("res://scripts/tutorial_guide.gd")
var guide: CanvasLayer
# Physics tests turn the tutorial walking pace off to drive bodies at full speed.
var tutorial_pace_allowed := true
var has_pointer_aim := false
var taps := {}
const PUSH_HOLD_TIME := .26
var left_hold := 0.0
var hand_gesture := false
var gesture_target:Fighter
var gesture_joint:=""
var buffered_action:=""
var buffered_target:Fighter
var buffered_joint:=""
var buffered_prop:Dictionary={}
var buffer_left:=0.
var pending_item:Node3D
var item_approach_left:=0.
# Village: the person R pointed at beyond reach, walked to and then taken.
var village_chase:=-1
var village_chase_left:=0.
var village_chase_two:=false
var rock_hp:=24.
var carried_items:Dictionary={}
var carry_velocities:Dictionary={}
var prop_turn_rates:Dictionary={}
var prop_hit_locks:Dictionary={}
var carried_rock_shape:=SphereShape3D.new()
var prop_strikes:Dictionary={}
var held_prop:
	get: return carried_prop(fighters[0]) if not fighters.is_empty() else null
var prop_velocity:Vector3:
	get: return carry_velocities.get(fighters[0],Vector3.ZERO) if not fighters.is_empty() else Vector3.ZERO
var flying_props:Array[Dictionary]=[]
# R throws: wind-up and release toward a cursor point, per carrier.
var throw_windups:Dictionary={}
# One hand carries up to this share of the carrier's mass; both hands (key 1) up to the second.
# The village weighs things at real scale (a 70 kg giant lifts a 10 kg crate in one
# hand); the duel arenas keep their original, more generous one-hand limit.
const ONE_HAND_SHARE:=.15
const ARENA_ONE_HAND_SHARE:=.35

func one_hand_share() -> float:
	return ONE_HAND_SHARE if trial==VILLAGE else ARENA_ONE_HAND_SHARE
const TWO_HAND_SHARE:=.6
# Village people wrestle like the duel's equals: both hands take a person up to a
# little over the giant's own weight (one hand still only takes the light ones).
const VILLAGE_PERSON_SHARE:=1.25

func village_person(item) -> bool:
	return trial==VILLAGE and item!=null and is_instance_valid(item) and item.has_meta("village_person")

func two_hand_share(item) -> float:
	return VILLAGE_PERSON_SHARE if village_person(item) else TWO_HAND_SHARE

func carried_prop(actor):
	return carried_items.get(actor)

func clear_carried_prop(actor) -> void:
	if actor.swallow_target!=null and actor.swallow_target==carried_prop(actor):
		actor.cancel_swallow()
	carried_items.erase(actor)
	actor.carried_prop_mass=0.
	carry_velocities.erase(actor)
	prop_turn_rates.erase(actor)
	prop_hit_locks.erase(actor)
	prop_strikes.erase(actor)
	if not fighters.is_empty() and actor==fighters[0]: keys.erase(&"prop_swing")
	if actor.has_meta("prop_braced"): actor.remove_meta("prop_braced")
	if actor.has_meta("prop_spin_sign"): actor.remove_meta("prop_spin_sign")
	if actor.has_meta("carried_prop"): actor.remove_meta("carried_prop")
	if actor.has_meta("two_hand"): actor.remove_meta("two_hand")
	if actor.has_meta("lift_time"): actor.remove_meta("lift_time")
	throw_windups.erase(actor)

func prop_mass(item) -> float:
	return field.ROCK_MASS if item==field.rock else float(item.get_meta("structure_mass"))

func prop_material(item) -> String:
	if item==field.rock: return "mineral"
	if item.get("material")!=null: return "mineral" if item.material=="amber" else str(item.material)
	return str(item.get_meta("material","mineral"))

func prop_contact_radius(item) -> float:
	if item==field.rock: return field.ROCK_RADIUS
	return clampf(minf(item.size_box.x,minf(item.size_box.y,item.size_box.z))*.5,.06,1.2)

func prop_edible(item,actor) -> bool:
	if trial==0 and item==field.rock: return false
	var width:float=1.2 if item==field.rock else item.size_box[item.size_box.max_axis_index()]
	return prop_mass(item)<=actor.mass*.07 and width<=1.25*actor.size_factor

func prop_layers(item,enabled:bool) -> void:
	if item==field.rock: return
	item.collision_layer=item.get_meta("original_layer",5) if enabled else 0
	for child in item.get_children():
		if child is Area3D: child.collision_layer=4 if enabled else 0

func move_prop(item,point:Vector3) -> void:
	item.global_position=point
	if item.has_method("_grounded_transform"): item.pos=point

func available_prop(actor,item,share:=-1.) -> bool:
	if share<0.: share=one_hand_share()
	if not is_instance_valid(item) or not item.visible or carried_items.values().has(item) or prop_mass(item)>actor.mass*share: return false
	if item==field.rock: return field.carrier==null and field.momentum.length()<=2.
	return not item.broken and item.collision_layer!=0

func prop_surface(actor,item) -> Vector3:
	if item==field.rock: return item.global_position
	var local:Vector3=item.to_local(actor.global_position+Vector3.UP*actor.size_factor)
	var half:Vector3=item.size_box*.5
	return item.to_global(local.clamp(Vector3(-half.x,0,-half.z),Vector3(half.x,item.height,half.z)))

func reachable_prop(actor,item,share:=-1.) -> bool:
	if not available_prop(actor,item,share): return false
	var point:=prop_surface(actor,item)
	var hand_height:Vector3=actor.global_position+Vector3.UP*actor.size_factor
	if point.distance_to(hand_height)>2.9*actor.size_factor: return false
	var ray:=PhysicsRayQueryParameters3D.create(hand_height,point,1)
	ray.hit_from_inside=true
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.collider==item

func grab_selection(screen:Vector2) -> Dictionary:
	var hit:=cursor_contact(screen,true)
	var origin:=camera.project_ray_origin(screen)
	var ray:=camera.project_ray_normal(screen)
	var exact:Dictionary=arena.prop_contact(camera,screen,fighters[0])
	var distance:float=hit.get("depth",INF)
	if not exact.is_empty() and origin.distance_to(exact.point)<distance:
		distance=origin.distance_to(exact.point)
		hit={"item":exact.item}
	if field.rock.visible and field.carrier==null and not carried_items.values().has(field.rock):
		var offset:Vector3=field.rock.global_position-origin
		var along:=offset.dot(ray)
		var radial:=offset.distance_to(ray*along)
		var pad:=clampf(6.*camera.size/maxf(1.,get_viewport().get_visible_rect().size.y),.03,.12)
		var radius:float=field.ROCK_RADIUS
		if along>0 and radial<=radius+pad and (radial<=radius or hit.is_empty()):
			var front:=along-sqrt(maxf(0.,radius*radius-radial*radial))
			if front<distance:
				var test:=PhysicsRayQueryParameters3D.create(origin,origin+ray*front,4)
				test.collide_with_areas=true
				if get_world_3d().direct_space_state.intersect_ray(test).is_empty(): hit={"item":field.rock}
	if hit.has("target") and not Duel.precise_grip_target(fighters[0],hit.target):
		if hit.get("part","")=="head" and (fighters[0].state=="jump" or keys.get(KEY_E,false) or taps.has(KEY_E)):
			return hit
		return {"target":hit.target}
	# Village: a person small enough to lift, under the cursor, rides in the hand.
	# One further off is walked to first (village_chase), as the duel walks to a grip.
	if trial==VILLAGE and village!=null and not hit.has("item"):
		var who:int=village.person_at(camera,screen)
		if who>=0:
			if village.person_near(who): return {"item":village.take_person(who)}
			return {"person_far":who}
	return hit

func begin_prop_strike(actor:Fighter,item,aim:Vector2) -> void:
	if prop_strikes.has(actor): return
	var height:=1.35
	if actor==fighters[0] and has_pointer_aim:
		var screen:Vector2=taps.get(&"palm_press",aim_screen)
		var hit:=cursor_contact(screen)
		var target:Dictionary=arena.prop_contact(camera,screen,actor)
		var point:Vector3=aim_world
		if not hit.is_empty():
			point=camera.project_ray_origin(screen)+camera.project_ray_normal(screen)*float(hit.depth)
		elif not target.is_empty(): point=target.point
		aim=Vector2(point.x,point.z)-actor.planar_position()
		height=clampf((point.y-actor.position.y)/actor.size_factor,.62,2.45) if not hit.is_empty() or not target.is_empty() else 1.35
	var direction:=aim.normalized() if aim.length()>.05 else actor.facing
	var weight:=smoothstep(.015,.35,prop_mass(item)/actor.mass)
	prop_strikes[actor]={"time":0.,"duration":lerpf(.55,.82,weight),"axis":direction,"height":height,"spent":false}
	play_sound(swish,-15.,lerpf(1.02,.76,weight))

# Durability uses the normal component of impact and the mass that resists it.
# A glancing touch can leave a fragile object intact; an arena practice rock is permanent.
func damage_impact_prop(item,point:Vector3,axis:Vector2,speed:float,other_mass:float,owner_fighter:Fighter) -> bool:
	if speed<1.3 or not is_instance_valid(owner_fighter): return false
	var mass_kg:=prop_mass(item)
	var reduced:=mass_kg*other_mass/maxf(.01,mass_kg+other_mass)
	var wear:=.12*reduced*pow(speed-1.3,2.)
	if item==field.rock: return damage_rock(wear,point)
	return item.impact_wear(wear,point,axis,owner_fighter)

func prop_hits_fighter(actor:Fighter,item,hit:Dictionary,speed:float,reference_speed:float) -> bool:
	var normal:Vector3=hit.normal
	var axis:=Vector2(normal.x,normal.z)
	var mass_kg:=prop_mass(item)
	var shattered:=damage_impact_prop(item,hit.point,axis,speed,hit.fighter.mass,actor)
	var before:float=hit.fighter.mass
	hit.weapon_contact=true
	hit.shattered=shattered
	var match_duel=duel
	for pair in pairs:
		var first:Fighter=fighters[pair.i]
		var second:Fighter=fighters[pair.j]
		if (first==actor and second==hit.fighter) or (first==hit.fighter and second==actor):
			match_duel=pair.node
			break
	match_duel.environment_hit(hit.fighter,axis,speed/reference_speed,hit.part,actor,hit,mass_kg)
	if shattered:
		hud.add_verdict(hit.fighter,"TECHNICAL","무기 파괴 · 피해 ×3" if hit.fighter.mass<before else "무기 파괴")
	return shattered

func prop_hits_surface(actor:Fighter,item,body:Node,point:Vector3,axis:Vector2,speed:float,kind:String) -> bool:
	var resisting:float=body.get_meta("structure_mass",1000000.) if is_instance_valid(body) else 1000000.
	var mass_kg:=prop_mass(item)
	var shattered:=damage_impact_prop(item,point,axis,speed,resisting,actor)
	var before:float=body.hp if is_instance_valid(body) and body.has_method("impact_wear") else 0.
	var impact_kind:=kind
	if shattered: impact_kind="shatter_charge" if kind=="carried_charge" else "shatter"
	var struck:bool=arena.contact_structure(body,point,axis,speed,mass_kg,actor,impact_kind)
	if shattered or (struck and body.broken):
		var detail:="사물 격파"
		if shattered: detail="무기 파괴 · 피해 ×3" if struck and body.hp<before else "무기 파괴"
		hud.add_verdict(actor,"TECHNICAL",detail)
	return shattered

func _swing_prop(actor:Fighter,item,dt:float,aim:Vector2,braced:bool) -> void:
	var strike:Dictionary=prop_strikes.get(actor,{})
	if braced and not strike.is_empty():
		prop_strikes.erase(actor)
		strike={}
	var progress:=0.
	if not strike.is_empty():
		strike.time+=dt
		progress=clampf(strike.time/strike.duration,0.,1.)
	var was_braced:bool=actor.get_meta("prop_braced",false)
	actor.set_meta("prop_braced",braced)
	var weight:=smoothstep(.015,.35,prop_mass(item)/maxf(.01,actor.mass))
	var scale_factor:=actor.size_factor
	var box_half:=Vector3.ZERO if item==field.rock else Vector3(item.size_box)*.5
	var orientation:Basis=item.global_basis.orthonormalized()
	var base_offset:Vector3=orientation.y*box_half.y
	var start:Vector3=item.position+base_offset
	var arm:=Vector2(start.x,start.z)-actor.planar_position()
	var heading:=actor.facing if arm.length()<.04 else arm.normalized()
	var rate:=float(prop_turn_rates.get(actor,0.))
	var bearing:=actor.facing
	var max_rate:=lerpf(8.8,5.7,weight)
	# Past one-hand loads (a person held in both hands) the spin keeps slowing with weight.
	max_rate*=lerpf(1.,.45,smoothstep(.35,1.25,prop_mass(item)/maxf(.01,actor.mass)))
	if braced:
		var gap:=heading.angle_to(aim.normalized()) if aim.length()>.12*scale_factor else 0.
		var turn:float
		if actor==fighters[0]:
			# The initial cursor direction chooses the winding side. Keeping the
			# button held drives the next revolution even with a stationary cursor.
			if not was_braced:
				actor.set_meta("prop_spin_sign",signf(gap) if absf(gap)>.10 else -1.)
				rate=0.
			var winding:float=actor.get_meta("prop_spin_sign",-1.)
			rate=move_toward(rate,winding*max_rate,dt*lerpf(3.35,1.95,weight))
			turn=rate*dt
		else:
			# NPCs wind up and release toward a chosen target.
			var acceleration:=lerpf(16.,5.2,weight)
			var target_rate:=signf(gap)*minf(lerpf(4.3,1.85,weight),sqrt(2.*acceleration*absf(gap)))
			rate=move_toward(rate,target_rate,dt*acceleration)
			turn=rate*dt
			if absf(turn)>=absf(gap) and turn*gap>=0.:
				turn=gap
				rate=0.
		bearing=heading.rotated(turn)
	else:
		rate=0.
	if not strike.is_empty():
		var windup:=smoothstep(0.,.26,progress)
		var swing:=smoothstep(.26,.68,progress)
		var recover:=smoothstep(.68,1.,progress)
		var attack_axis:Vector2=strike.axis
		bearing=actor.facing.rotated(actor.facing.angle_to(attack_axis)*windup*(1.-recover))
		bearing=bearing.rotated((.58*windup-.94*swing)*(1.-recover))
	prop_turn_rates[actor]=rate
	# Anchor the near surface, not the center, ahead of the chest. This also
	# keeps a long log or a broad piece of masonry outside the running body.
	var along:=Vector3(bearing.x,0.,bearing.y)*orientation
	var thickness:float=field.ROCK_RADIUS if item==field.rock else box_half.dot(along.abs())
	var effort:=clampf(absf(rate)/max_rate,0.,1.)
	var reach:=thickness+lerpf(.84,.66,weight)*scale_factor
	if braced: reach+=scale_factor*(.13+.19*effort)
	var lift:=lerpf(1.77,1.51,weight)+effort*.14
	if not strike.is_empty():
		var extend:=smoothstep(.25,.56,progress)*(1.-smoothstep(.66,.98,progress))
		reach+=1.22*scale_factor*extend
		lift=lerpf(lift+.26*sin(PI*clampf(progress/.36,0.,1.)),strike.height,extend)
	var axis:=bearing*reach
	var goal:=actor.position+Vector3(axis.x,lift*scale_factor,axis.y)
	var follow_speed:=lerpf(7.6,4.3,weight)*scale_factor+actor.move_speed+absf(rate)*reach
	if not strike.is_empty(): follow_speed+=scale_factor*lerpf(6.7,4.5,weight)
	var end:=start.move_toward(goal,dt*follow_speed)
	var velocity:Vector3=(end-start)/maxf(dt,.0001)
	var lock_left:=maxf(0.,float(prop_hit_locks.get(actor,0.))-dt)
	var charging:=strike.is_empty() and not braced and actor.state=="run" and actor.move_speed>.85
	var swinging:bool=not strike.is_empty() and progress>=.26 and progress<=.72 and not strike.spent
	if (braced or charging or not strike.is_empty()) and start.distance_squared_to(end)>.00000001:
		var cast:=PhysicsShapeQueryParameters3D.new()
		if box_half==Vector3.ZERO:
			cast.shape=carried_rock_shape
		else:
			var hull:CollisionShape3D=item.hull if item.has_method("_grounded_transform") else item.collision
			cast.shape=hull.shape
			cast.exclude=[item.get_rid()]
		cast.collision_mask=1
		cast.transform=Transform3D(orientation,start)
		var motion:=end-start
		var travel:=motion.length()
		var skin:=.025*scale_factor
		cast.motion=motion.normalized()*(travel+skin)
		var space:=get_world_3d().direct_space_state
		var limit:=space.cast_motion(cast)
		var contact_motion:=cast.motion
		var stop:=end if limit[0]>=1. else start+motion.normalized()*clampf(limit[0]*(travel+skin)-skin,0.,travel)
		var striking:bool=velocity.length()>1.25 and (swinging or ((braced or charging) and start.distance_squared_to(goal)<pow(1.25*scale_factor,2)))
		if charging:
			# Lifting an item from the ground has vertical velocity of its own.
			# Only forward travel of the carrier drives a running impact.
			striking=striking and arm.dot(actor.facing)>.45*reach and absf(start.y-goal.y)<.31*scale_factor
		var hit:Dictionary=field.projectile_hit(start,stop,fighters,field.ROCK_RADIUS,[actor],box_half,orientation) if striking else {}
		if not hit.is_empty() and lock_left<=0.:
			var normal:Vector3=hit.normal
			var closing:=velocity.dot(normal)
			if charging:
				closing=minf(closing,actor.move_speed*maxf(0.,actor.facing.dot(Vector2(normal.x,normal.z))))
				hit.carry_charge=true
			if closing>.85:
				if swinging: strike.spent=true
				if prop_hits_fighter(actor,item,hit,closing,8.):
					clear_carried_prop(actor)
					return
				prop_turn_rates[actor]=rate*.42
				velocity*=.55
				lock_left=.36
		if limit[0]<1.:
			cast.transform.origin=start+contact_motion*minf(1.,limit[1]+.002)
			cast.motion=Vector3.ZERO
			var wall:=space.get_rest_info(cast)
			if striking and lock_left<=0. and not wall.is_empty():
				var normal:Vector3=wall.normal
				var closing:=maxf(0.,-velocity.dot(normal))
				if charging: closing=minf(closing,actor.move_speed*maxf(0.,-actor.facing.dot(Vector2(normal.x,normal.z))))
				if swinging: strike.spent=true
				if prop_hits_surface(actor,item,instance_from_id(wall.collider_id),wall.point,Vector2(velocity.x,velocity.z).normalized(),closing,"carried_charge" if charging else "rock"):
					clear_carried_prop(actor)
					return
				lock_left=.36
			end=stop
			prop_turn_rates[actor]=0.
			velocity=(end-start)/maxf(.0001,dt)
	prop_hit_locks[actor]=lock_left
	move_prop(item,end-base_offset)
	carry_velocities[actor]=velocity
	if progress>=1.: prop_strikes.erase(actor)

func prop_input(actor,dt:float,grab:bool,release:bool,punch:bool,requested_item=null,aim_offset:=Vector2.ZERO,braced:=false,covering:=false) -> bool:
	var item=carried_prop(actor)
	if covering:
		if not is_instance_valid(item): return false
		# Free both hands without giving the item the spin of a deliberate throw.
		carry_velocities[actor]=Vector3(actor.drive.x+actor.recoil.x,0.,actor.drive.y+actor.recoil.y)
		actor.set_meta("prop_braced",false)
		release=true
	if not is_instance_valid(item):
		if not grab or actor.grace>0 or actor.stun_left>0 or actor.link_owner!=null or actor.state not in ["run","idle","brace","brake"]: return false
		item=requested_item
		if actor==fighters[0] and item==null and has_pointer_aim:
			item=grab_selection(aim_screen).get("item")
		if not reachable_prop(actor,item): return false
		carried_items[actor]=item
		actor.carried_prop_mass=prop_mass(item)
		actor.set_meta("carried_prop",item)
		if item!=field.rock: item.set_meta("original_layer",item.collision_layer)
		prop_layers(item,false)
		carry_velocities[actor]=Vector3.ZERO
		if actor==fighters[0]: arena.clear_hover()
		return true
	var velocity:Vector3=carry_velocities.get(actor,Vector3.ZERO)
	var feeding:bool=actor.swallow_target==item
	if release or actor.eliminated() or actor.stun_left>0 or actor.grounded_target() or actor.link_owner!=null or actor.grace>0 or (feeding and actor.mass_lost>actor.swallow_mass_lost):
		var spin:=0.
		if release and not feeding and actor.get_meta("prop_braced",false) and not actor.eliminated() and not actor.grounded_target() and actor.stun_left<=0. and actor.link_owner==null and actor.grace<=0.:
			var tangent:=Vector2(velocity.x,velocity.z)
			var rate:=float(prop_turn_rates.get(actor,0.))
			if actor==fighters[0]:
				# Don’t count pulling the item into reach as a revolution. Retain
				# the skidding carrier’s translation and the speed around the grip.
				var center:Vector3=item.position if item==field.rock else item.to_global(Vector3.UP*item.height*.5)
				var arm:Vector2=Vector2(center.x,center.z)-actor.planar_position()
				var travel:=Vector2(actor.velocity.x,actor.velocity.z)
				var direction:Vector2=arm.orthogonal().normalized()
				var around:=clampf((tangent-travel).dot(direction),-absf(rate)*arm.length(),absf(rate)*arm.length())
				tangent=direction*around+travel
				velocity.x=tangent.x
				velocity.z=tangent.y
			var speed:=tangent.length()
			var weight:=smoothstep(.015,.35,prop_mass(item)/maxf(.01,actor.mass))
			var effort:=smoothstep(.25,lerpf(5.0,2.25,weight)*actor.size_factor,speed)
			if effort>.025:
				actor.prop_throw_dir=tangent.normalized()
				actor.prop_throw_age=0.
				actor.prop_throw_power=effort
				# Finish the arm stroke along the actual tangent. A motionless
				# release drops, and a slow heavy swing keeps its short arc.
				var wind:=smoothstep(.8,lerpf(8.8,5.7,weight),absf(rate)) if actor==fighters[0] else 0.
				var send:=tangent*(1.+lerpf(.62,.24,weight)*effort+.23*wind)
				var lift:float=(lerpf(.35,2.5,effort)+1.4*wind)*sqrt(actor.size_factor)
				velocity=Vector3(send.x,maxf(velocity.y,0.)+lift,send.y)
				spin=-rate*.75
				actor.recoil-=(send-tangent)*prop_mass(item)/actor.mass
				play_sound(swish,lerpf(-15.,-6.,effort),lerpf(1.16,.77,weight))
		clear_carried_prop(actor)
		if item==field.rock:
			field.momentum=velocity
			field.rock_owner=actor
			field.thrown_by=actor
			field.lockout=.42
		else:
			var sphere:=SphereShape3D.new()
			sphere.radius=prop_contact_radius(item)
			flying_props.append({"item":item,"owner":actor,"velocity":velocity,"shape":sphere,"spin":spin,"struck":[]})
	elif feeding or (grab and prop_edible(item,actor)):
		var offset:=Vector3.ZERO if item==field.rock else Vector3.UP*float(item.height)*.5
		var previous:Vector3=item.global_position
		if not feeding: actor.begin_swallow(item,previous+offset)
		move_prop(item,actor.swallow_point()-offset)
		carry_velocities[actor]=((item.global_position-previous)/maxf(dt,.0001)).limit_length(9.)
		if actor.swallow_time>=Fighter.SWALLOW_BITE:
			actor.finish_swallow(prop_mass(item),prop_material(item))
			clear_carried_prop(actor)
			if item!=field.rock: item.broken=true
			item.hide()
	elif throw_windups.has(actor): _throw_step(actor,item,dt)
	elif actor.get_meta("two_hand",false) and not (braced and trial==VILLAGE and actor==fighters[0]): _carry_overhead(actor,item,dt)
	else:
		var offset:=Vector2(aim_world.x-actor.position.x,aim_world.z-actor.position.z) if actor==fighters[0] else aim_offset
		if punch and not braced: begin_prop_strike(actor,item,offset)
		_swing_prop(actor,item,dt,offset,braced or (actor!=fighters[0] and not prop_strikes.has(actor)))
	return true

# --- Aimed throws and two-hand lifts ------------------------------------------------
# R with an item in hand: turn to the cursor point, draw the item back (over the
# shoulder one-handed, overhead with both hands), whip it forward and let go where
# the arm is fastest, on an arc that lands on the target if the arm is strong
# enough. Heavier items wind up longer and fly flatter and shorter.

const THROW_GRAVITY:=12.

func _item_center_offset(item) -> Vector3:
	return Vector3.ZERO if item==field.rock else Vector3.UP*float(item.height)*.5

func _throw_step(actor,item,dt:float) -> void:
	var th:Dictionary=throw_windups[actor]
	var share:=prop_mass(item)/maxf(.01,actor.mass)
	var weight:=smoothstep(.01,TWO_HAND_SHARE,share)
	var two:bool=actor.get_meta("two_hand",false)
	var s:float=actor.size_factor
	var wind:=lerpf(.2,.5,weight)*(1.2 if two else 1.)
	var whip:=lerpf(.12,.24,weight)
	th.t=float(th.t)+dt
	var target:Vector3=th.target
	var flat:Vector2=Vector2(target.x,target.z)-actor.planar_position()
	var dir:Vector2=flat.normalized() if flat.length()>.05 else actor.facing
	var ahead:=Vector3(dir.x,0,dir.y)
	var right:=Vector3(-dir.y,0,dir.x)
	var base:Vector3=actor.global_position
	var back:Vector3=base+Vector3.UP*2.3*s-ahead*.3*s if two else base+Vector3.UP*1.95*s-ahead*.75*s+right*.45*s
	var release:Vector3=base+Vector3.UP*2.05*s+ahead*.6*s if two else base+Vector3.UP*1.6*s+ahead*.85*s+right*.25*s
	var from:Vector3=th.from
	var point:Vector3
	if th.t<wind:
		var u:=smoothstep(0.,1.,th.t/wind)
		# Arc up and back rather than straight through the body.
		point=from.lerp(back,u)+Vector3.UP*sin(PI*u)*.25*s
	else:
		var u:=clampf((th.t-wind)/whip,0.,1.)
		point=back.lerp(release,u*u)+Vector3.UP*sin(PI*u)*.15*s
	move_prop(item,point-_item_center_offset(item))
	if th.t<wind+whip: return
	# Speed that lands on the target from the release point, capped by arm strength.
	var angle:=deg_to_rad(lerpf(32.,18.,weight))
	var distance:=maxf(.3,Vector2(target.x-release.x,target.z-release.z).length())
	var drop:=release.y-target.y
	var denom:=2.*pow(cos(angle),2)*(distance*tan(angle)+drop)
	var speed:=sqrt(THROW_GRAVITY*distance*distance/maxf(.01,denom))
	var top:=(13.-6.*weight)*sqrt(s)*(.85 if two else 1.)
	var power:=clampf(speed/top,.25,1.)
	if speed>top:
		speed=top
		angle=deg_to_rad(35.)
	var velocity:=ahead*speed*cos(angle)+Vector3.UP*speed*sin(angle)
	actor.prop_throw_dir=dir
	actor.prop_throw_age=0.
	actor.prop_throw_power=power
	actor.recoil-=Vector2(velocity.x,velocity.z)*minf(.5,share)*.3
	play_sound(swish,lerpf(-15.,-6.,power),lerpf(1.16,.77,weight))
	clear_carried_prop(actor)
	if item==field.rock:
		field.momentum=velocity
		field.rock_owner=actor
		field.thrown_by=actor
		field.lockout=.42
	else:
		var sphere:=SphereShape3D.new()
		sphere.radius=prop_contact_radius(item)
		flying_props.append({"item":item,"owner":actor,"velocity":velocity,"shape":sphere,"spin":randf_range(-3.,3.),"struck":[]})

# Both hands under the item: bend down to it, rise and press it overhead.
func _carry_overhead(actor,item,dt:float) -> void:
	var lift:float=float(actor.get_meta("lift_time",0.))+dt
	actor.set_meta("lift_time",lift)
	var s:float=actor.size_factor
	var ahead:=Vector3(actor.facing.x,0,actor.facing.y)
	var low:Vector3=actor.global_position+ahead*.7*s+Vector3.UP*.75*s
	var chest:Vector3=actor.global_position+ahead*.45*s+Vector3.UP*1.6*s
	var high:Vector3=actor.global_position+ahead*.1*s+Vector3.UP*(2.35*s+float(item.height if item!=field.rock else .4)*.5)
	var goal:Vector3
	if lift<.35: goal=low
	elif lift<.75: goal=low.lerp(chest,smoothstep(.35,.75,lift))
	else: goal=chest.lerp(high,smoothstep(.75,1.15,lift))
	var center:Vector3=item.global_position+_item_center_offset(item)
	var previous:=center
	center=center.lerp(goal,1.-exp(-dt*(9. if lift<1.15 else 14.)))
	move_prop(item,center-_item_center_offset(item))
	carry_velocities[actor]=(center-previous)/maxf(dt,.0001)

# Village R: a person out of reach is walked to (and followed while fleeing), then taken
# in one hand or both by weight. R pointed at nothing says so instead of the duel's reach.
func _village_grab_command(player,grab:bool,requested:Dictionary,dt:float,cancel:bool) -> bool:
	if cancel and not grab: village_chase=-1
	if grab and not is_instance_valid(held_prop) and field.carrier!=player:
		village_chase=-1
		if requested.has("person_far"):
			village_chase=int(requested.person_far)
			village_chase_two=false
			village_chase_left=10.
			grab=false
		elif not requested.has("item"):
			hud.say("잡을 사람이나 물건을 커서로 가리켜.",1.2)
			grab=false
	if village_chase>=0:
		village_chase_left-=dt
		if village_chase_left<=0. or is_instance_valid(held_prop) or village==null or not village.person_liftable(village_chase) or player.link_owner!=null or player.stun_left>0. or player.grace>0.:
			village_chase=-1
		elif village.person_near(village_chase):
			var item=village.take_person(village_chase)
			village_chase=-1
			if available_prop(player,item) and not village_chase_two:
				pending_item=item
				item_approach_left=1.9
			else: lift_with_both_hands(player,item)
	return grab

# Key 1: lift something too heavy for one hand (up to TWO_HAND_SHARE of own mass).
func lift_with_both_hands(actor,item) -> void:
	if item==null:
		hud.say("두 손으로 들 물건을 커서로 가리켜.",1.2)
		return
	if not available_prop(actor,item,two_hand_share(item)):
		hud.say("너무 무거워서 두 손으로도 못 들어.",1.2)
		return
	if not reachable_prop(actor,item,two_hand_share(item)):
		hud.say("물건에 더 가까이 가서 1을 눌러.",1.2)
		return
	if actor.grace>0 or actor.stun_left>0 or actor.link_owner!=null or actor.state not in ["run","idle","brace","brake"]: return
	carried_items[actor]=item
	actor.carried_prop_mass=prop_mass(item)
	actor.set_meta("carried_prop",item)
	actor.set_meta("two_hand",true)
	actor.set_meta("lift_time",0.)
	if item!=field.rock: item.set_meta("original_layer",item.collision_layer)
	prop_layers(item,false)
	carry_velocities[actor]=Vector3.ZERO
	if actor==fighters[0]: arena.clear_hover()

func advance_thrown_props(dt:float) -> void:
	for i in range(flying_props.size()-1,-1,-1):
		var flight:=flying_props[i]
		var item=flight.item
		if not is_instance_valid(item) or item.broken:
			flying_props.remove_at(i)
			continue
		flight.velocity.y-=12.*dt
		item.rotate_y(float(flight.get("spin",0.))*dt)
		var offset:=Vector3.UP*float(item.height)*.5
		var start:Vector3=item.position+offset
		var motion:Vector3=flight.velocity*dt
		var cast:=PhysicsShapeQueryParameters3D.new()
		cast.shape=flight.shape
		cast.transform.origin=start
		cast.motion=motion
		cast.collision_mask=1
		var space:=get_world_3d().direct_space_state
		var limit:=space.cast_motion(cast)
		var stop:float=limit[0]
		# The floor sits slightly below zero. Stop on the visible ground.
		var floor_time:=clampf(-item.position.y/motion.y,0.,1.) if motion.y<0. and item.position.y+motion.y<=0. else 1.
		var next:=start+motion*minf(stop,floor_time)
		var ignored:Array=flight.struck.duplicate()
		ignored.append(flight.owner)
		var hit:Dictionary=field.projectile_hit(start,next,fighters,flight.shape.radius,ignored)
		if not hit.is_empty():
			next=hit.center
			var normal:Vector3=hit.normal
			var closing:=maxf(0.,Vector3(flight.velocity).dot(normal))
			if closing>.7:
				if prop_hits_fighter(flight.owner,item,hit,closing,9.4):
					flying_props.remove_at(i)
					continue
			flight.velocity=(flight.velocity-normal*closing)*.72-normal*closing*.25
			flight.struck.append(hit.fighter)
		elif stop<floor_time:
			cast.transform.origin=start+motion*minf(1.,limit[1]+.002)
			cast.motion=Vector3.ZERO
			var contact:=space.get_rest_info(cast)
			var normal:Vector3=contact.get("normal",Vector3.UP)
			if not contact.is_empty():
				var into:=maxf(0.,-Vector3(flight.velocity).dot(normal))
				var axis:=Vector2(flight.velocity.x,flight.velocity.z)
				if prop_hits_surface(flight.owner,item,instance_from_id(contact.collider_id),contact.point,axis.normalized(),into,"rock"):
					flying_props.remove_at(i)
					continue
			if normal.y>.60:
				if not contact.is_empty(): next.y=maxf(0.,contact.point.y)+offset.y
				prop_layers(item,true)
				flying_props.remove_at(i)
			else:
				flight.velocity=Vector3(flight.velocity).bounce(normal)*.28
				next+=normal*.015
		elif floor_time<1.:
			if prop_hits_surface(flight.owner,item,null,next-offset,Vector2(flight.velocity.x,flight.velocity.z).normalized(),maxf(0.,-float(flight.velocity.y)),"rock"):
				flying_props.remove_at(i)
				continue
			next.y=offset.y
			prop_layers(item,true)
			flying_props.remove_at(i)
		move_prop(item,next-offset)

var pursuit:Fighter
var pursuit_action:=""
var pursuit_left:=0.0
var air_grab_left:=0.
var air_target:Fighter
var back_jump_lead:=0.
var shard_rng := RandomNumberGenerator.new()
var shard_mesh := SphereMesh.new()
var shard_colors: Array[StandardMaterial3D] = []
var sounds: Array[AudioStreamPlayer] = []
var step_sounds: Array[AudioStreamPlayer3D] = []
var step_cursor := 0
var sole: AudioStreamWAV
var swish: AudioStreamWAV
var sound_index := 0
var ping: AudioStreamWAV
var gulp: AudioStreamWAV

func _ready() -> void:
	shard_rng.seed=72913
	shard_mesh.radial_segments=5
	shard_mesh.rings=1
	shard_mesh.radius=.12
	shard_mesh.height=.29
	for tint in ["#e8a65c","#8adfc7","#ce9bd2"]: shard_colors.append(plain_mat(Color(tint)))
	rng.seed = 7319
	var skin := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic","Apple SD Gothic Neo","Noto Sans CJK KR","Noto Sans KR","sans-serif"])
	skin.default_font = font
	# The scene owns its UI font and can run from a published pack.
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("#b4c3ad")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("#d3dddf")
	world.environment.ambient_light_energy = 0.48
	world.environment.ambient_light_sky_contribution = 0.0
	world.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-37,0)
	sun.light_color = Color("#fff0dd")
	sun.light_energy = 0.69
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 85
	add_child(sun)
	field = Field.new()
	add_child(field)
	carried_rock_shape.radius=field.ROCK_RADIUS
	field.weapon_body_hit=prop_hits_fighter
	field.weapon_surface_hit=prop_hits_surface
	field.strike.connect(_terrain_strike)
	field.message.connect(func(words): hud.say(words))
	field.rubble_collected.connect(_on_rubble_collected)
	field.material_absorbed.connect(_on_material_absorbed)
	growth.persist=DisplayServer.get_name()!="headless"
	growth.load_saved()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.7
	camera.far = 165.0
	camera.current = true
	add_child(camera)
	camera_pose()
	click=ClickControl.new()
	add_child(click)
	guide=TutorialGuide.new()
	add_child(guide)
	guide.make_beacon(self)
	cursor = Node3D.new()
	add_child(cursor)
	var marker := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.34
	mesh.outer_radius = 0.39
	mesh.rings = 24
	mesh.ring_segments = 5
	mesh.material = plain_mat(Color("#fff0bd"))
	marker.mesh = mesh
	cursor.add_child(marker)
	hud = HUD.new()
	add_child(hud)
	hud.ui.theme = skin
	hud.resume_requested.connect(resume_game)
	hud.scenario_requested.connect(start_game)
	hud.intervention_requested.connect(start_intervention)
	hud.pin_escape_requested.connect(start_intervention.bind(true))
	hud.grip_practice_requested.connect(start_grip_practice)
	hud.growth=growth
	hud.growth_unlock_requested.connect(unlock_growth_node)
	hud.prologue_requested.connect(start_prologue)
	hud.city_requested.connect(start_city)
	hud.village_requested.connect(start_village)
	hud.dojo_requested.connect(open_dojo)
	hud.jurassic_requested.connect(open_jurassic)
	add_child(city)
	for i in 4:
		var audio := AudioStreamPlayer.new()
		add_child(audio)
		sounds.append(audio)
	for i in 8:
		var step := AudioStreamPlayer3D.new()
		step.unit_size = 24
		step.panning_strength = .42
		add_child(step)
		step_sounds.append(step)
	sole = make_foot_sound()
	swish = make_arm_sound()
	ping = pickup_sound()
	gulp = make_gulp_sound()
	rumble = impact_sound()
	build_round()
	hud.open_menu("거인의 무게","청록 거인과 자줏빛 거인도 서로 싸워. 한 거인이 상대를 깔고 앉으면 옆에서 끼어들어 봐.")
	hud.refresh(0,fighters[0],fighters[1],trial,live_enemies(),drive)
	# Measurement run: GiantArena.exe ... -- --village-bench (writes VILLAGE_BENCH lines, then quits).
	if "--village-bench" in OS.get_cmdline_user_args() or "--village-bench" in OS.get_cmdline_args() or OS.get_environment("VILLAGE_BENCH")=="1":
		start_village()
		village.begin_bench()
	elif OS.get_environment("VILLAGE_SHOT_DIR")!="":
		start_village()
		village.begin_shots(OS.get_environment("VILLAGE_SHOT_DIR"))

func plain_mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.94
	return m

func pickup_sound() -> AudioStreamWAV:
	var rate := 22050
	var samples := int(rate*0.18)
	var bytes := PackedByteArray()
	bytes.resize(samples*2)
	for i in samples:
		var t := float(i)/rate
		var env := (1.0-exp(-t*120))*exp(-t*24)
		var value := sin(TAU*(430*t+80*t*t))
		bytes.encode_s16(2*i,int(clampf(value*env,-1,1)*15000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream

func make_gulp_sound() -> AudioStreamWAV:
	var rate:=22050
	var data:=PackedByteArray()
	data.resize(2*int(rate*.46))
	var noise:=RandomNumberGenerator.new()
	noise.seed=17413
	var phase:=0.
	var overtone:=0.
	var breath:=0.
	for i in int(rate*.46):
		var t:=float(i)/rate
		var close:=smoothstep(0.,.025,t)*(1.-smoothstep(.065,.14,t))
		var drop:=smoothstep(.082,.14,t)*(1.-smoothstep(.19,.39,t))
		var pitch:=lerpf(193.,81.,smoothstep(.09,.25,t))
		phase+=TAU*pitch/rate
		overtone+=TAU*lerpf(820.,315.,smoothstep(.07,.22,t))/rate
		breath=lerpf(breath,noise.randf_range(-1.,1.),.22)
		var sound:=close*(.23*sin(phase*2.)+.20*breath)+drop*(.58*sin(phase)+.15*sin(overtone)+.06*breath)
		data.encode_s16(2*i,roundi(clampf(sound,-1.,1.)*27000.))
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=rate
	wave.data=data
	return wave

func swallowed_food(at:Vector3,actor:Fighter) -> void:
	var sound:=AudioStreamPlayer3D.new()
	add_child(sound)
	sound.position=at
	sound.stream=gulp
	sound.unit_size=20.
	sound.volume_db=-4.
	sound.pitch_scale=clampf(1.12/pow(actor.size_factor,.28),.82,1.36)
	sound.finished.connect(sound.queue_free)
	sound.play()

func impact_sound() -> AudioStreamWAV:
	var rate := 22050
	var bytes := PackedByteArray()
	bytes.resize(2*int(rate*.49))
	var noise := RandomNumberGenerator.new()
	noise.seed = 632
	var low := 0.0
	for i in int(bytes.size()/2):
		var t := float(i)/rate
		low = lerpf(low,noise.randf_range(-1,1),.12)
		var crack := noise.randf_range(-1,1)*exp(-t*83)*.36
		var chest := sin(TAU*(44*t+.85*(1-exp(-t*43))))*.54*exp(-t*10)
		var stone := (sin(TAU*106*t)*.16+low*.67)*exp(-t*12)
		bytes.encode_s16(i*2,roundi(30000*(1-exp(-t*240))*(crack+chest+stone)))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = rate
	wave.data = bytes
	return wave

func make_foot_sound() -> AudioStreamWAV:
	var rate := 22050
	var bytes := PackedByteArray()
	bytes.resize(2*int(rate*.38))
	var grit := RandomNumberGenerator.new()
	grit.seed=8147
	var filtered := 0.0
	for i in int(bytes.size()/2):
		var t := float(i)/rate
		var grain := grit.randf_range(-1.0,1.0)
		filtered = lerpf(filtered,grain,.18)
		var heel := sin(TAU*(48*t+.64*(1-exp(-24*t))))*exp(-14*t)
		var ball_time := maxf(0,t-.054)
		var ball := (1-exp(-80*ball_time))*exp(-20*ball_time)
		var crunch := grain*exp(-80*t)*.19+filtered*ball*.65
		var body := heel*.65+ball*sin(TAU*79*ball_time)*.22
		bytes.encode_s16(i*2,roundi(25800*(1-exp(-180*t))*(body+crunch)))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = rate
	wave.data = bytes
	return wave

func make_arm_sound() -> AudioStreamWAV:
	var rate := 22050
	var bytes := PackedByteArray()
	bytes.resize(2*int(rate*.21))
	var grain := RandomNumberGenerator.new()
	grain.seed=932
	var slow := 0.0
	var fast := 0.0
	for i in int(bytes.size()/2):
		var t:=float(i)/rate
		var n:=grain.randf_range(-1,1)
		slow=lerpf(slow,n,.035)
		fast=lerpf(fast,n,.30)
		var env:=pow(sin(PI*t/.21),2)
		bytes.encode_s16(i*2,roundi((fast-slow)*env*20500))
	var wave:=AudioStreamWAV.new()
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate=rate
	wave.data=bytes
	return wave

func play_sound(stream: AudioStreamWAV, db := -8.0, pitch := 1.0) -> void:
	var sound := sounds[sound_index]
	sound_index = (sound_index+1)%sounds.size()
	sound.stream = stream
	sound.volume_db = db
	sound.pitch_scale = pitch
	sound.play()

func select_world() -> void:
	carried_items.clear()
	carry_velocities.clear()
	prop_turn_rates.clear()
	prop_hit_locks.clear()
	prop_strikes.clear()
	rock_hp=24.
	flying_props.clear()
	var wanted:Script=Arena
	if trial==Hunt.MODE: wanted=PrologueWorld if hunt.story else Valley
	elif trial==CITY: wanted=CityWorld
	elif trial==VILLAGE: wanted=VillageWorld
	if arena!=null and arena.get_script()==wanted:
		arena.reset_structures()
		return
	if arena!=null:
		remove_child(arena)
		arena.queue_free()
	arena=wanted.new()
	add_child(arena)
	arena.structure_broken.connect(_structure_broken)
	arena.structure_feedback.connect(_terrain_strike)
	field.arena=arena
	hud.valley_map.half=arena.half_extent

func build_round() -> void:
	skills.reset()
	quake_cooldown=0.
	quake_pending=false
	hud.clear_grip_hover()
	hud.clear_combat_notices()
	opening_pin=false
	has_pointer_aim = false
	grip_mouse_armed=false
	field.reset()
	select_world()
	click.reset(click_controls_allowed and trial==Hunt.MODE)
	guide.clear()
	hud.clean_view=trial==Hunt.MODE and hunt.story
	field.player_collects_rubble=trial in [Hunt.MODE,CITY,VILLAGE]
	field.scale_pieces=trial==Hunt.MODE and hunt.story
	field.rubble_density=150. if trial==CITY else 0.
	city.clear()
	if village!=null: village.clear()
	if trial==Hunt.MODE:
		hunt.reset()
		if not hunt.story: field.refill_supply(0.,Hunt.SUPPLY_CENTER,true)
		field.rock.position=Vector3(-3.4,field.ROCK_RADIUS,2.7)
	for f in fighters:
		remove_child(f)
		f.queue_free()
	fighters.clear()
	models.clear()
	# A one-body mode keeps a solo contact outside pairs; free it too so
	# `duel` never points at a node from the previous round.
	if is_instance_valid(duel) and not pairs.any(func(link): return link.node==duel):
		remove_child(duel)
		duel.queue_free()
	duel=null
	for link in pairs:
		remove_child(link.node)
		link.node.queue_free()
	pairs.clear()
	for d in drops: d.node.queue_free()
	drops.clear()
	last_pose.clear()
	next_skid.clear()
	var count:=hunt.roster.size() if trial==Hunt.MODE else (1 if trial in [CITY,VILLAGE] else (4 if trial==5 else (3 if trial==0 else 2)))
	opposition.clear()
	for i in count:
		var brain:=DuelistAI.new()
		brain.next_choice+=.11*i
		brain.lane=1. if i%2 else -1.
		opposition.append(brain)
	fighters.resize(count)
	models.resize(count)
	for i in count:
		spawn_fighter(i)
		last_pose.append("idle")
		next_skid.append(0.0)
	hud.valley_map.bodies=fighters if trial==Hunt.MODE else []
	for i in fighters.size():
		for j in range(i+1,fighters.size()):
			pairs.append({"node":new_contact(i,j),"i":i,"j":j})
	# Props, thrown bodies and the rock still report hits through a contact
	# when the player is alone (city), so give it one of its own.
	if duel==null: duel=new_contact(0,0)
	cursor.visible = false
	elapsed = 0
	ended = false
	focus_point = Vector3(0,0.8,0)
	freeze_left = 0
	camera_jolt = Vector2.ZERO
	camera.size = 8.7+camera_bias
	if arena.has_method("show_crater"): arena.show_crater(fighters[0].position,trial==Hunt.MODE and hunt.story)
	if trial==Hunt.MODE:
		focus_point=fighters[0].position+Vector3(1.0,.55,-.4)
		camera.size=growth_view(fighters[0].size_factor)+camera_bias
	if trial==CITY:
		focus_point=fighters[0].position+Vector3(0,1.2,0)
		camera.size=growth_view(fighters[0].size_factor)+2.5+camera_bias
		city.begin(self,arena,fighters[0])
	if trial==VILLAGE:
		focus_point=fighters[0].position+Vector3(0,1.2,0)
		camera.size=growth_view(fighters[0].size_factor)+2.5+camera_bias
		village.begin(self,arena,fighters[0])
	camera_pose()

func spawn_fighter(i:int) -> void:
	var f:=Fighter.new()
	f.versus_rules=trial in [0,1,2,3,4,5]
	f.arena_survival=f.versus_rules
	f.lead_shoulder_sign=-1.0 if i==0 else 1.0
	f.terrain_contact=Callable(arena,"contact_structure")
	add_child(f)
	var animal:=trial==Hunt.MODE and i>0
	if trial==Hunt.MODE:
		var entry:Dictionary=hunt.roster[i]
		f.position=Vector3(entry.home.x,0,entry.home.y)
		f.scaled_world=hunt.story
		if hunt.story: f.height_per_size=float(Hunt.HEIGHT_PER_SIZE.get(entry.species,0.))
		f.configure(entry.mass,Vector2(1,-.24) if i==0 else Vector2.LEFT.rotated(i*.72))
		hunt.prepare(f,i)
	elif trial==CITY:
		# Start on an avenue at the edge of downtown, facing the towers.
		f.position=Vector3(-14.5,0,8.7)
		f.configure(CityMode.START_MASS,Vector2(1,-.45).normalized())
	elif trial==VILLAGE:
		# Arrive on the road into the market square, among the townsfolk.
		f.position=Vector3(VillageWorld.SQUARE.x+4.,0,VillageWorld.SQUARE.y+52.)
		f.configure(VillageMode.START_MASS,Vector2(0,-1))
	else:
		var starts:=[Vector3(-3.6,0,0),Vector3(3.6,0,0),Vector3(1.2,0,-3.2),Vector3(2.6,0,3.0)]
		var masses:=[100.,178. if trial in [3,5] else 100.,122. if trial==0 else 48.,26.]
		f.position=starts[i]
		f.configure(masses[i],Vector2.RIGHT if i==0 else Vector2.LEFT)
		if i>0:
			f.set_meta("opponent_name",["","중량 수호자" if trial in [3,5] else ("상체 중량 표적" if trial==4 else "청록 거인"),"자줏빛 거인" if trial==0 else "선봉 거인","척후 거인"][i])
			f.set_meta("minor",trial==5 and i>=2)
		if trial==4 and i==1: f.upper_ratio=.72
	if i==0 and trial in [Hunt.MODE,CITY,VILLAGE]: growth.apply_to(f)
	var visual=DinoModel.new() if animal else Model.new()
	f.add_child(visual)
	if animal: visual.setup_species(hunt.roster[i].species)
	else: visual.setup(i==0,trial==0 and i==2)
	f.set_meta("joint_rig",visual)
	f.swallowed_food.connect(swallowed_food.bind(f))
	f.material_eaten.connect(func(material,amount): gain_growth_material(f,material,amount))
	f.swing_wall_hit.connect(_on_swing_wall_hit.bind(f))
	f.thrown_impact.connect(_on_thrown_impact.bind(f))
	visual.footfall.connect(_footstep.bind(i))
	fighters[i]=f
	models[i]=visual
	visual.sync(.016,f)

func new_contact(i:int,j:int) -> Node:
	var contact:=Duel.new()
	contact.combatants=fighters
	add_child(contact)
	if i==0 and j==1: duel=contact
	if i==0 or trial==0: contact.event.connect(_on_combat)
	contact.mass_hit.connect(_on_mass_hit)
	contact.weak_hit.connect(_on_weak_hit)
	contact.technique.connect(_judge_attack)
	contact.defeated.connect(_on_defeat)
	contact.impact.connect(_contact.bind(i,j))
	return contact

func replenish_hunt() -> void:
	for i in range(1,fighters.size()-1):
		if not fighters[i].eliminated() or not hunt.ready_to_respawn(i,elapsed,fighters[0]): continue
		var previous:Fighter=fighters[i]
		for drop in drops:
			if drop.owner==previous: drop.owner=null
		for link in pairs:
			if i!=link.i and i!=link.j: continue
			if link.node.connection!="": link.node._release()
			remove_child(link.node)
			link.node.queue_free()
			link.node=new_contact(link.i,link.j)
		remove_child(previous)
		previous.queue_free()
		spawn_fighter(i)
		last_pose[i]="idle"

func start_prologue() -> void:
	start_game(Hunt.MODE,true)

func start_city() -> void:
	hunt.story=false
	tail_practice_waiting=false
	pin_practice_mass=0.
	pin_practice_rear=false
	trial=CITY
	build_round()
	resume_game()

func start_village() -> void:
	if village==null:
		village=VillageMode.new()
		add_child(village)
	hunt.story=false
	tail_practice_waiting=false
	pin_practice_mass=0.
	pin_practice_rear=false
	trial=VILLAGE
	build_round()
	resume_game()
	hud.say("중세 마을 · 사람들 사이에 섞여 있어. 노점과 과수원 과일 곁에서 3으로 훔쳐 먹으며 커져 봐.",5.)

func start_game(idx: int, story:=false) -> void:
	hunt.story=story and idx==Hunt.MODE
	if hunt.story: prologue.start()
	tail_practice_waiting=false
	pin_practice_mass=0.
	pin_practice_rear=false
	trial = clampi(idx,0,Hunt.MODE)
	hud.select.select(trial)
	build_round()
	resume_game()
	if trial==Hunt.MODE:
		if not hunt.story: hud.say("미니맵 왼쪽 금빛 지점에 질량 조각이 계속 생겨. 티라노는 쓰러뜨려도 살아남아.",5.0)
		return
	if trial==6:
		tutorial.start(self,hud.lesson_select.selected)
		return
	var hints := ["세 거인이 각자 싸워. 상대 둘이 파운딩 중이면 위나 아래 거인을 겨눠 공격해.","정지 표적의 등 뒤에서 R로 붙잡아. 커서를 옆으로 옮겨 흔들고 우클릭으로 놓아.","정면에서 두 손이 맞물리면 좌클릭을 반복해 밀어내.","중량 거인 · 지지발과 무너진 자세를 노려.","상체 72% · 옆에서 다리를 쳐서 무거운 상체가 쏠리는 걸 확인해.","수호자와 부하 둘 · 작은 적을 짓밟거나 서로 부딪히게 유도해."]
	hud.say(hints[trial],4)

func start_intervention(player_pinned:=false, rider_mass:=100., from_behind:=false) -> void:
	start_game(0)
	opening_defender=0 if player_pinned else 2
	var observer:Fighter=fighters[2 if player_pinned else 0]
	var attacker:Fighter=fighters[1]
	var defender:Fighter=fighters[opening_defender]
	if player_pinned:
		pin_practice_mass=rider_mass
		pin_practice_rear=from_behind
		attacker.configure(rider_mass,Vector2.RIGHT)
	observer.position=Vector3(8,0,6) if player_pinned else Vector3(.45,0,2.95)
	observer.facing=Vector2.UP
	attacker.position=Vector3(-1.25,0,0)
	attacker.facing=Vector2.RIGHT
	defender.position=Vector3(.45,0,0)
	defender.facing=Vector2.RIGHT if pin_practice_rear else Vector2.LEFT
	defender.fall(Vector2.RIGHT)
	defender.stun_left=1.65
	defender.stun_span=1.65
	for i in fighters.size(): models[i].sync(.016,fighters[i])
	opening_pin=true
	hud.say("청록 거인이 올라탄다. 커서를 크게 흔들거나 마우스 버튼을 연타해 떨쳐내." if player_pinned else "청록 거인이 올라탄다. 위쪽을 좌클릭하거나 드러난 다리를 우클릭해. F3으로 다시 연습할 수 있어.",4.)

func start_grip_practice() -> void:
	start_game(0)
	var player:Fighter=fighters[0]
	var light:Fighter=fighters[1]
	var rival:Fighter=fighters[2]
	player.position=Vector3(-2,0,1)
	player.configure(300.,Vector2.RIGHT)
	light.position=Vector3(-.25,0,1.18)
	light.configure(10.,Vector2.RIGHT)
	rival.position=Vector3(6.2,0,-2.1)
	rival.configure(310.,Vector2.LEFT)
	field.rock.position=Vector3(-2.75,field.ROCK_RADIUS,2.55)
	for i in fighters.size(): models[i].sync(.016,fighters[i])
	hud.say("청록 거인 곁에서 R로 잡아. 들고 R을 한 번 더 누르면 커서로 던지고, 3을 누르면 먹어.",5.8)

func start_rex_practice() -> void:
	start_game(Hunt.MODE)
	var player:Fighter=fighters[0]
	var rex:Fighter=fighters.back()
	rex.position=Vector3(10.5,0.,-4.)
	rex.facing=Vector2.RIGHT
	rex.move_speed=1.24
	rex.drive=rex.facing*rex.move_speed
	rex.foot_phase=TAU*.75
	hunt.waypoint[-1]=Vector2(11.4,.80)
	models.back().sync(1./60.,rex)
	var foot:Dictionary=rex.joint_sample("left_ankle")
	player.position=Vector3(foot.center.x,0.,foot.center.z-float(foot.radius)-.38)
	player.facing=Vector2.DOWN
	models.front().sync(1./60.,player)
	focus_point=player.position.lerp(rex.position,.5)+Vector3.UP*1.6
	camera.size=12.5+camera_bias
	camera_pose()
	hud.say("발목 가까이서 R로 매달린 뒤 Q로 버텨. 티라노가 디딤발을 바꿀 때가 기회야.",5.5)

func start_tail_practice() -> void:
	start_game(Hunt.MODE)
	var player:Fighter=fighters[0]
	var dino:Fighter=fighters[5]
	dino.facing=Vector2.RIGHT
	models[5].sync(1./60.,dino)
	var tail:=dino.joint_sample("tail_2")
	var at:Vector3=tail.center
	player.configure(dino.mass,Vector2.RIGHT)
	player.position=Vector3(at.x-.68*player.size_factor,0.,at.z)
	models[0].sync(1./60.,player)
	focus_point=player.position.lerp(dino.position,.45)+Vector3.UP*1.1
	camera.size=growth_view(player.size_factor)+camera_bias
	camera_pose()
	tail_practice_waiting=true
	hud.say("같은 62 kg이야. R로 꼬리를 잡아. Q와 마우스로 당기거나 우클릭을 누르고 돌다가 떼서 던져.",6.)

func resume_game() -> void:
	hud.close_menu()
	playing = true
	clear_input()

func clear_input() -> void:
	struggle_mouse_steps.clear()
	struggle_link=null
	heel_hover_host=null
	air_grab_left=0.
	air_target=null
	back_jump_lead=0.
	pursuit=null
	pending_item=null
	village_chase=-1
	gesture_target=null
	buffered_action=""
	buffered_target=null
	buffered_prop.clear()
	buffer_left=0.
	if not fighters.is_empty():
		fighters[0].aimed_enemy=null
		clear_selected_grip(fighters[0])
	hud.clear_grip_hover()
	keys.clear()
	taps.clear()
	hand_gesture=false
	left_hold=0.0
	if click!=null: click.stop()
	if not fighters.is_empty(): fighters[0].push_windup=0.0

func pause_game() -> void:
	growth.save()
	playing = false
	clear_input()
	cursor.visible = false
	arena.clear_hover()
	hud.open_menu("숨 고르기","다시 시작하거나 훈련 상대를 바꿀 수 있어.")

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and playing and not (village!=null and (village.bench_stage>=0 or village.shot_dir!="")): pause_game()
	if what==NOTIFICATION_WM_CLOSE_REQUEST: growth.save()

func _input(e: InputEvent) -> void:
	if playing and e is InputEventMouse:
		var mouse_delta:Vector2=e.position-aim_screen if has_pointer_aim else Vector2.ZERO
		aim_screen = e.position
		has_pointer_aim = true
		if e is InputEventMouseMotion and carrying_rider(fighters[0]):
			if struggle_link!=fighters[0].link_owner:
				struggle_link=fighters[0].link_owner
				struggle_mouse_steps.clear()
			if not e.relative.is_zero_approx(): mouse_delta=e.relative
			if mouse_delta.length_squared()>.01:
				# Convert screen motion to arena directions before it reaches either fighter.
				var across:=Vector2(camera.global_basis.x.x,camera.global_basis.x.z).normalized()
				var up:=Vector2(camera.global_basis.y.x,camera.global_basis.y.z).normalized()
				var delta:Vector2=(across*mouse_delta.x-up*mouse_delta.y)/maxf(400.,get_viewport().get_visible_rect().size.y)
				if struggle_mouse_steps.size()<96: struggle_mouse_steps.append(delta)
		if e is InputEventMouseMotion and fighters[0].state in ["holding","held"] and e.position.distance_squared_to(grip_mouse_origin)>4.0:
			grip_mouse_armed=true
		if e is InputEventMouseButton and e.pressed and trial==CITY and city.holding() and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
			if e.button_index==MOUSE_BUTTON_LEFT: city.crush_held()
			else: city.throw_held(aim_world)
			get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and guide.waiting():
			# A held tutorial line takes the click instead of the giant.
			if e.pressed: guide.advance()
			get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton and click.enabled and click_button(e):
			get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton:
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					if bool(keys.get(&"left",false))!=e.pressed:
						keys[&"left"]=e.pressed
						if e.pressed:
							var player:Fighter=fighters[0]
							var pointed:=cursor_contact(e.position)
							taps[&"palm_press"]=e.position
							taps[&"escape_taps"]=int(taps.get(&"escape_taps",0))+int((player.state=="held" and not in_mutual_grip(player)) or carrying_rider(player))
							gesture_target=pointed.get("target")
							gesture_joint=pointed.get("joint","")
							hand_gesture=(player.link_owner==null or giant_cling_host(player)) and player.grace<=0 and player.stun_left<=0 and player.state in ["idle","run","brace","brake","clothesline","recover","shove","grab","stomp"] and ground_target_at(player,e.position)==null
							left_hold=0.0
						elif hand_gesture:
							taps[&"shove" if left_hold>=PUSH_HOLD_TIME else &"jab"]=e.position
							hand_gesture=false
					get_viewport().set_input_as_handled()
				MOUSE_BUTTON_RIGHT:
					if bool(keys.get(&"right",false))!=e.pressed:
						keys[&"right"]=e.pressed
						var player:Fighter=fighters[0]
						var link:=player.link_owner
						if not e.pressed and is_instance_valid(held_prop) and keys.get(&"prop_swing",false):
							taps[&"prop_throw"]=true
							keys.erase(&"prop_swing")
						if not e.pressed and keys.has(&"monster_spin"):
							taps[&"spin_release"]=keys[&"monster_spin"]
							keys.erase(&"monster_spin")
						if e.pressed:
							if is_instance_valid(held_prop): keys[&"prop_swing"]=true
							elif is_instance_valid(link) and link.rider==player and link.can_spin_monster():
								keys[&"monster_spin"]=link
								taps[&"spin_press"]=link
							else: taps[&"foot"]=e.position
							taps[&"escape_taps"]=int(taps.get(&"escape_taps",0))+int((fighters[0].state=="held" and not in_mutual_grip(fighters[0])) or carrying_rider(fighters[0]))
					get_viewport().set_input_as_handled()

# Click scheme: the floor is for walking, animals and props are for the fist.
# Returns true when the click was used here; attacks on a target fall through
# to the regular left-click path so the punch logic stays the same.
func click_button(e:InputEventMouseButton) -> bool:
	var player:Fighter=fighters[0]
	var free:bool=player.link_owner==null and not is_instance_valid(held_prop) and player.state not in ["holding","held"]
	if e.button_index==MOUSE_BUTTON_LEFT:
		if not e.pressed:
			if click.follow:
				click.follow=false
				return true
			return false
		if not free: return false
		var kind:String=click.kind_at(self,e.position)
		if kind=="ground":
			var floor_point=Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(e.position),camera.project_ray_normal(e.position))
			if floor_point==null: return false
			click.set_goal(floor_point)
			click.follow=true
			return true
		click.stop()
		if kind=="prop":
			# A prop out of reach: walk up to it first, then the punch goes off.
			var hit:Dictionary=arena.prop_contact(camera,e.position,player)
			if not hit.is_empty() and Vector2(hit.point.x-player.position.x,hit.point.z-player.position.z).length()>click.STRIKE_REACH*player.size_factor:
				click.set_goal(hit.point)
				click.strike_prop=hit.item
				click.strike_point=hit.point
				return true
		return false
	if e.button_index==MOUSE_BUTTON_RIGHT:
		if not e.pressed:
			if click.right_grab:
				click.right_grab=false
				keys[KEY_R]=false
				return true
			return false
		var kind:String=click.kind_at(self,e.position)
		if not free or kind=="ground": return false
		click.stop()
		if kind=="prop":
			var picked:Dictionary=grab_selection(e.position)
			var item=picked.get("item")
			if item!=null and available_prop(player,item) and player.position.distance_to(prop_surface(player,item))>ClickControl.GRAB_REACH*player.size_factor:
				# Too far to reach: walk over first, the pick-up follows on arrival.
				var at:Vector3=item.global_position
				click.set_goal(at)
				click.grab_prop=item
				return true
		click.right_grab=true
		keys[KEY_R]=true
		taps[KEY_R]=true
		taps[&"grip_pick"]=grab_selection(e.position)
		taps[&"grip_screen"]=e.position
		return true
	return false

func open_dojo() -> void:
	get_tree().change_scene_to_file("res://dojo.tscn")

func open_jurassic() -> void:
	get_tree().change_scene_to_file("res://jurassic.tscn")

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and not e.echo:
		var code = e.physical_keycode if e.physical_keycode else e.keycode
		if e.pressed and code==KEY_F9:
			start_city()
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code==KEY_F5:
			open_jurassic()
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code==KEY_F11:
			open_dojo()
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code==KEY_F10:
			start_village()
			get_viewport().set_input_as_handled()
			return
		if e.pressed and trial==VILLAGE and playing and code in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_N]:
			if code==KEY_N: hud.say("마을 사람 %d명" % village.next_crowd(),1.6)
			else:
				village.scale_giant(1.5 if code==KEY_BRACKETRIGHT else 1./1.5)
				hud.say("시험용 크기 · 키 %.1f m" % village.height_meters(),1.2)
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code in [KEY_F7,KEY_F8] and (not playing or trial==Hunt.MODE):
			if code==KEY_F8: start_tail_practice()
			else: start_rex_practice()
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code in [KEY_F3,KEY_F4,KEY_F6] and trial==0:
			if code==KEY_F6: start_intervention(true,pin_practice_mass if pin_practice_mass>0. else 100.,e.shift_pressed)
			elif code==KEY_F4: start_grip_practice()
			else: start_intervention()
			get_viewport().set_input_as_handled()
			return
		if code==KEY_ESCAPE and e.pressed:
			if hud.growth_view!=null and hud.growth_view.visible:
				hud.show_growth(false)
				get_viewport().set_input_as_handled()
				return
			if playing: pause_game()
			elif not ended and not hud.first_menu: resume_game()
			get_viewport().set_input_as_handled()
			return
		if not playing: return
		if e.pressed and pin_practice_mass>0. and code in [KEY_1,KEY_2,KEY_3]:
			start_intervention(true,55. if code==KEY_1 else (100. if code==KEY_2 else 185.),pin_practice_rear)
			get_viewport().set_input_as_handled()
			return
		# 1 lift with both hands / put down · 2 set the held item down · 3 eat it.
		if e.pressed and code in [KEY_1,KEY_2,KEY_3]:
			taps[code]=true
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code==KEY_F:
			if not skills.try_headbutt(): try_quake()
			get_viewport().set_input_as_handled()
			return
		if code==KEY_V and growth_active():
			if e.pressed: skills.begin_inhale()
			else: skills.end_inhale()
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code==KEY_C and growth_active():
			skills.fire_laser()
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code==KEY_TAB and growth_active():
			pause_game()
			hud.show_growth(true)
			get_viewport().set_input_as_handled()
			return
		if e.pressed and trial==CITY and code in [KEY_G,KEY_N,KEY_K]:
			if code==KEY_G: city.thrash()
			elif code==KEY_K:
				city.film_mode=not city.film_mode
				hud.say("촬영 모드 켬 · 질량이 60% 아래로 줄지 않아" if city.film_mode else "촬영 모드 끔",1.6)
			else: city.next_wave=city.clock
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code==KEY_T:
			if trial==6: tutorial.restart_current()
			elif trial==CITY: start_city()
			elif trial==VILLAGE: start_village()
			elif hunt.story: start_prologue()
			else: start_game(trial)
			get_viewport().set_input_as_handled()
			return
		if e.pressed and code in [KEY_ENTER,KEY_KP_ENTER] and guide.busy():
			guide.advance()
			get_viewport().set_input_as_handled()
			return
		if code==KEY_SPACE:
			keys[&"brake"]=e.pressed
			if e.pressed: click.stop()
			get_viewport().set_input_as_handled()
			return
		if code in [KEY_Q,KEY_R,KEY_E,KEY_W,KEY_ENTER,KEY_KP_ENTER]:
			keys[code] = e.pressed
			if e.pressed and code==KEY_R and trial==CITY and has_pointer_aim and city.try_snatch(aim_screen,camera):
				taps[&"jab"]=aim_screen
				get_viewport().set_input_as_handled()
				return
			if e.pressed:
				taps[code] = true
				if code==KEY_R:
					taps[&"grip_pick"]=grab_selection(aim_screen) if has_pointer_aim else {}
					taps[&"grip_screen"]=aim_screen
			get_viewport().set_input_as_handled()
	if playing and e is InputEventMouseButton and e.pressed:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP: camera_bias = maxf(-1.8,camera_bias-.65)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			# The city demo can pull out to a wide shot over the whole skyline.
			# The village pulls out further for a big giant (a 50 m giant can see the countryside).
			var far_cap:=60. if trial!=VILLAGE or fighters.is_empty() else 60.*maxf(1.,fighters[0].size_factor/6.)
			camera_bias = minf(4.0,camera_bias+.65) if trial not in [CITY,VILLAGE] else minf(far_cap,camera_bias+.65*maxf(1.,camera_bias*.3))

func camera_pose() -> void:
	camera.far = 165.0*camera_reach
	camera.position = focus_point+Vector3(14,15.8,22)*camera_reach
	camera.look_at(focus_point, Vector3.UP)
	camera.h_offset = camera_jolt.x
	camera.v_offset = camera_jolt.y

func growth_view(body_scale:float) -> float:
	if trial==Hunt.MODE and hunt.story:
		# The prologue frames the giant at its own scale, from a few centimetres up.
		return maxf(2.4,12.5*body_scale)
	return 5.9+3.2*(body_scale-.4)+4.3*maxf(0.,body_scale-1.)

func live_enemies() -> int:
	var count := 0
	for i in range(1,fighters.size()):
		if not fighters[i].eliminated(): count+=1
	return count

func nearest_enemy():
	var player: Fighter= fighters[0]
	if player.link_owner!=null:
		return player.link_owner.partner if player.link_owner.rider==player else player.link_owner.rider
	if fighters.size()<2: return fighters[0]
	var closest = fighters[1]
	var distance := INF
	for i in range(1,fighters.size()):
		var f = fighters[i]
		if f.eliminated(): continue
		var next: float = f.position.distance_squared_to(fighters[0].position)
		if next<distance:
			distance=next
			closest=f
	return closest

func _process(dt: float) -> void:
	if fighters.size()<(1 if trial in [CITY,VILLAGE] else 2): return
	if playing:
		var nearest:Fighter=nearest_enemy()
		var delta_pos: Vector3 = nearest.position-fighters[0].position
		var player:Fighter=fighters[0]
		var body_scale:=player.size_factor
		var altitude:=maxf(player.jump_height,maxf(player.mount_lift,player.launch_lift))
		var middle: Vector3 = player.position+delta_pos*.49
		middle.y=1.08*body_scale+altitude*.52
		var viewport_size := get_viewport().get_visible_rect().size
		var aspect := viewport_size.x/maxf(viewport_size.y,1)
		var spread_x := absf(delta_pos.dot(camera.global_basis.x))
		var spread_y := absf(delta_pos.dot(camera.global_basis.y))
		var required := maxf((spread_x+4.5)/aspect,spread_y+4.4)
		var clearance:=maxf(0.,body_scale-.4)
		var target_size:=maxf(4.4,maxf(growth_view(body_scale)+altitude*.55,required+1.15*clearance)+camera_bias)
		if trial==0:
			var left:=0.
			var right:=0.
			var bottom:=0.
			var top:=0.
			for rival:Fighter in fighters:
				if rival==player or rival.eliminated(): continue
				var offset:Vector3=(rival.position-player.position).limit_length(11.*body_scale)
				var x:=offset.dot(camera.global_basis.x)
				var y:=offset.dot(camera.global_basis.y)
				left=minf(left,x)
				right=maxf(right,x)
				bottom=minf(bottom,y)
				top=maxf(top,y)
			middle=player.position+Vector3.UP*(1.08*body_scale+altitude*.52)
			middle+=camera.global_basis.x*(left+right)*.5+camera.global_basis.y*(bottom+top)*.5
			target_size=maxf(growth_view(body_scale)+altitude*.55,maxf((right-left+4.5)/aspect,top-bottom+4.4))+camera_bias
		if trial==Hunt.MODE:
			# Keep small prey readable, including when the next animal is far away.
			var look:=delta_pos.limit_length(4.8*body_scale)*.32
			var lead:=player.drive.limit_length(player.TOP_SPEED)*(.09*body_scale)
			middle=player.position+look+Vector3(lead.x,.60+body_scale*.64+altitude*.52,lead.y)
			target_size=maxf(2.4 if hunt.story else 4.4,growth_view(body_scale)+altitude*.55+camera_bias)
			var rex:Fighter=fighters.back()
			var distance_to_rex:float=rex.position.distance_to(fighters[0].position)
			if distance_to_rex<10.5 and not rex.eliminated() and rex.get_meta("rex",false):
				var reveal:=1.0-smoothstep(6.5,10.5,distance_to_rex)
				var player_center:=player.position+Vector3.UP*(body_scale*1.4+altitude)
				var right_axis:=camera.global_basis.x
				var up_axis:=camera.global_basis.y
				var low:=Vector2.ONE*(-1.55*body_scale)
				var high:=-low
				# The nose and tail can be many metres from the root of a turning Rex.
				for id in ["muzzle","head","tail_tip","left_foot","right_foot"]:
					var joint:=rex.joint_sample(id)
					if joint.is_empty(): continue
					var offset:Vector3=joint.center-player_center
					var extent:=Vector2.ONE*(float(joint.radius)+.16*rex.size_factor)
					var projected:=Vector2(offset.dot(right_axis),offset.dot(up_axis))
					low=low.min(projected-extent)
					high=high.max(projected+extent)
				var center:Vector2=(high+low)*.5
				var boss_center:=player_center+right_axis*center.x+up_axis*center.y
				middle=middle.lerp(boss_center,reveal)
				var needed:=maxf((high.x-low.x)/aspect,high.y-low.y)*1.18+1.0
				target_size=lerpf(target_size,maxf(target_size,maxf(12.+2.*clearance,needed)+camera_bias),reveal)
		if trial in [CITY,VILLAGE]:
			var lead:=player.drive.limit_length(player.TOP_SPEED)*(.09*body_scale)
			middle=player.position+Vector3(lead.x,.60+body_scale*.64+altitude*.52,lead.y)
			target_size=maxf(4.4,growth_view(body_scale)+2.5+altitude*.55+camera_bias)
			camera_reach=maxf(1.,camera.size/12.)
			arena.update_view(focus_point,camera.size*1.1)
		else: camera_reach=1.
		focus_point = focus_point.lerp(middle,1-exp(-dt*5.6))
		camera.size=lerpf(camera.size,target_size,1.-exp(-dt*(3.3 if target_size>camera.size else 1.9)))
		camera_jolt = camera_jolt.lerp(Vector2.ZERO,1-exp(-dt*20.0))
		camera_pose()
		# Use the camera which will actually draw this frame for both hover and input.
		var hover:=cursor_contact(aim_screen,true) if has_pointer_aim else {}
		var hovered:Fighter=hover.get("target")
		var opponent:Fighter=hovered if hovered!=null and player.link_owner==null else nearest
		if has_pointer_aim:
			var ground = Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(aim_screen),camera.project_ray_normal(aim_screen))
			if ground != null: aim_world = ground
		cursor.visible = playing and has_pointer_aim and not click.enabled
		click.tick(self,dt)
		guide.tick(dt,camera)
		cursor.position = Vector3(aim_world.x,0.06,aim_world.z)
		# In the prologue the aim marker follows the giant's own scale.
		cursor.scale=Vector3.ONE*(clampf(player.size_factor/.45,.25,4.) if trial==Hunt.MODE and hunt.story else 1.)
		cursor.position.y=.06*cursor.scale.y
		if is_instance_valid(held_prop) and player.get_meta("prop_braced",false):
			cursor.position=Vector3(held_prop.position.x,.06,held_prop.position.z)
		field.fx_step(dt)
		for i in range(1,fighters.size()):
			models[i].set_threat_band(-1 if fighters[i].eliminated() else fighters[0].attack_band_against(fighters[i]))
		hud.refresh(dt,fighters[0],opponent,trial,live_enemies(),drive,Vector2(camera.global_basis.x.x,camera.global_basis.x.z).normalized())
		if trial==CITY: city_hud()
		elif trial==VILLAGE: village_hud()
		if pin_practice_mass>0.:
			hud.form.text+="   ·   1–3 탑승자 %.0f kg   ·   F6 정면 / Shift+F6 뒤" % pin_practice_mass
		if trial==Hunt.MODE:
			hud.hunt_readout(fighters[0],hunt,prologue.goal)
		hud.update_skills(skills.slots() if growth_active() else [])
		var info:String=arena.hover_info(camera,aim_screen,fighters[0]) if has_pointer_aim else ""
		if hovered==null and arena.hover_target!=null and available_prop(player,arena.hover_target):
			info+="   ·   R 집기"
		if hovered!=null and fighters[0].link_owner==null:
			var region:=HUD.joint_name(hover.joint,hover.part)
			info="R 올라타기  ·  우클릭 밟기" if hovered.grounded_target() else ("R 제압" if hovered.stun_left>0 else "R 붙잡기")
			if click.enabled: info="좌클릭 때리기  ·  우클릭 "+("올라타기" if hovered.grounded_target() else ("제압" if hovered.stun_left>0 else "붙잡기"))
			if hovered.link_owner!=null and hovered.link_owner.connection=="mount": info=region+"  ·  "+("깔린 거인" if hovered.link_owner.partner==hovered else "위에 탄 거인")+" 공격"
			elif player.state=="jump":
				var joint:=hovered.joint_sample(hover.joint)
				if joint.is_empty() or not Duel.air_grip_in_front(player,joint): info="손이 닿는 높이에서 R"
				elif hover.part=="head" and player.mass>=Duel.HEAD_FALL_MASS_RATIO*hovered.mass: info="R 머리 잡고 함께 넘어지기"
				else: info="R 매달리기"
			elif hovered.overlooks(player): info="다리·꼬리에 접근   ·   R 매달리기"
			elif Duel.guards_grab(fighters[0],hovered): info="잡기 경계  ·  옆이나 등 뒤를 노려"
		var riding:bool=player.link_owner!=null and player.link_owner.connection=="ride" and player.link_owner.rider==player
		var grip_view:Dictionary=hover
		var approaching:=false
		if player.link_owner==null and player.has_meta("selected_grip_target") and ((is_instance_valid(pursuit) and pursuit_action=="grab") or buffered_action=="grab" or player.state=="grab" or air_grab_left>0.):
			var host:Fighter=player.get_meta("selected_grip_target")
			if is_instance_valid(host) and not host.eliminated():
				var limb:=host.joint_sample(player.get_meta("selected_grip_joint",""))
				if not limb.is_empty():
					grip_view={"target":host,"joint":limb.id,"part":limb.part}
					approaching=true
		var grip_hint:String=hud.grip_hover(player,grip_view if (player.link_owner==null or riding) and not is_instance_valid(held_prop) else {})
		if approaching and not grip_hint.is_empty():
			if grip_view.joint=="back" and keys.get(KEY_R,false):
				grip_hint="등 · R을 누른 채 E로 점프" if player.state!="jump" else "등으로 손 뻗는 중"
			else: grip_hint=HUD.grip_part_name(grip_view.joint,grip_view.part)+" 잡으러 접근 중"
		if hovered!=null or approaching: cursor.hide()
		if not grip_hint.is_empty(): info=grip_hint
		if is_instance_valid(held_prop):
			if player.get_meta("prop_braced",false):
				info="회전 %.2f바퀴/초 · 커서 방향 이동 · 우클릭 떼서 던지기" % (absf(float(prop_turn_rates.get(player,0.)))/TAU)
			else:
				info="좌클릭 치기 · 우클릭 유지 회전 던지기 · R 커서로 던지기 · 2 내려놓기"
			if prop_edible(held_prop,player): info+="   ·   3 먹기"
			if player.get_meta("two_hand",false): info="두 손으로 드는 중 · R 머리 위에서 던지기 · 1 또는 2 내려놓기"
		if is_instance_valid(fighters[0].swallow_target): info="입으로 가져가는 중"
		elif is_instance_valid(pending_item): info="물건을 집으러 접근 중"
		elif village_chase>=0: info="사람을 잡으러 접근 중  ·  좌클릭·우클릭으로 취소"
		elif is_instance_valid(pursuit) and pursuit_action=="grab":
			info="잡으러 접근 중" if grip_hint.is_empty() else grip_hint
		elif hovered==null and arena.hover_target==null and has_pointer_aim and available_prop(player,field.rock):
			var rock_screen:=camera.unproject_position(field.rock.position)
			var rock_edge:=camera.unproject_position(field.rock.position+camera.global_basis.x*field.ROCK_RADIUS)
			if aim_screen.distance_to(rock_screen)<=rock_edge.distance_to(rock_screen)+6.:
				if grab_selection(aim_screen).get("item")==field.rock: info="연습용 바위  ·  R 집기  ·  파괴 불가" if trial==0 else "바위  ·  R 집기"
		if riding and player.link_owner.can_climb_back():
			var lower:=HUD.rear_hold_name(player.link_owner.ride_joint,player.link_owner.ride_part)
			info=lower+"에서 등으로 오르는 중 · R을 떼면 멈춤" if player.link_owner.climbing_to_back() else lower+"에 매달림 · R 유지로 등 오르기"
		elif riding and player.link_owner.ride_joint=="back" and keys.get(KEY_R,false):
			info="등에 매달림 · 왼클릭 타격"
		elif riding and player.link_owner.giant_cling and grip_hint.is_empty():
			info="커서를 몸 위로 옮겨 기어가기 · 왼클릭 타격"
		elif giant_cling_host(player) and not player.grounded_target():
			info="상대가 매달렸어 · E 점프해 털기 · 우클릭 발차기"
		hud.show_object_info(info,aim_screen)
		hud.update_targets(camera,fighters[0],opponent,fighters,trial)
		var meal:Node3D
		if is_instance_valid(held_prop) and prop_edible(held_prop,fighters[0]):
			meal=held_prop
		elif fighters[0].state=="holding" and fighters[0].link_owner!=null and fighters[0].link_owner.can_swallow():
			meal=fighters[0].link_owner.partner
		hud.mark_swallow(camera,meal if fighters[0].swallow_target==null else null)
		if hovered!=null and hud.cues!=null:
			hud.cues.reticle=aim_screen-Vector2(0,17)
			hud.cues.queue_redraw()

func enemy_intent(dt:float) -> Dictionary:
	if trial==6: return tutorial.enemy_intent(dt)
	var me:Fighter=fighters[1]
	var other:Fighter=fighters[0]
	var axis:=me.planar_position().direction_to(other.planar_position())
	if trial in [1,4]: return {"aim":axis,"move":false}
	if trial==2:
		var reach:=me.radius()+other.radius()+.4+(me.move_speed+other.move_speed)*.23
		var near:=me.position.distance_to(other.position)<=reach
		return {"aim":axis,"move":not near,"push":near and me.facing.dot(axis)>.70,"act":me.state=="clash" and fmod(me.action_time,.24)<dt}
	return duelist_intent(1,dt)

func flanker_intent(index:int,dt:=1./60.) -> Dictionary:
	return duelist_intent(index,dt)

func duelist_intent(index:int,dt:float) -> Dictionary:
	var me:Fighter=fighters[index]
	var brain:DuelistAI=opposition[index]
	var target:=brain.opponent(self,me,dt)
	if not is_instance_valid(target) or target.eliminated(): return {}
	me.aimed_enemy=target
	var intent:=brain.decide(self,me,target,index,dt)
	intent.combat_target=target
	return intent

func grapple_intent(f: Fighter) -> Dictionary:
	var link=f.link_owner
	if link==null: return {}
	if f.state=="held":
		var away:Vector2=link.rider.planar_position().direction_to(f.planar_position())
		var mash:=f.action_time>.4 and f.stun_left<=0.0 and floori(f.action_time*4.6)>floori(f.previous_action_time*4.6)
		return {"move":f.action_time>.25,"aim":away.rotated(.45*sin(f.action_time*4.0)),"defend":f.action_time>.55,"escape_taps":int(mash)}
	var away:Vector2=link.partner.planar_position()-f.planar_position()
	var swing:=away.normalized().rotated(.95*cos(f.action_time*4.2))
	if link.head_grip:
		return {"held_strike":"punch" if int(f.action_time/.83)%2==0 else "kick"}
	return {"release":f.action_time>5.0,"has_hold_aim":true,"hold_aim":swing}

func standing_enemy_in_reach(actor: Fighter) -> bool:
	for other: Fighter in fighters:
		if other==actor or other.eliminated() or other.grounded_target(): continue
		var offset:=other.planar_position()-actor.planar_position()
		var distance:=offset.length()
		if distance<=actor.radius()+other.radius()+actor.size_factor and (distance<.12 or actor.facing.dot(offset/distance)>.30):
			return true
	return false

func frontal_grab_target(actor: Fighter) -> Fighter:
	var best: Fighter
	var best_score:=INF
	for opponent: Fighter in fighters:
		if opponent==actor or (trial!=0 and actor!=fighters[0] and opponent!=fighters[0]): continue
		if opponent.eliminated() or opponent.grounded_target() or opponent.link_owner!=null: continue
		var offset:=opponent.planar_position()-actor.planar_position()
		if offset.length()>4.9*opponent.size_factor+2.3*actor.size_factor: continue
		var limb:=Duel.reachable_cling_joint(actor,opponent)
		if not limb.is_empty():
			var surface:float=actor.grip_reach_point().distance_to(limb.center)-float(limb.radius)
			if surface<best_score:
				best=opponent
				best_score=surface
			continue
		if opponent.overlooks(actor): continue
		var near:=opponent.nearest_grip_joint(actor.grip_reach_point())
		if not near.is_empty(): offset=Vector2(near.center.x,near.center.z)-actor.planar_position()
		var distance:=offset.length()
		var forward:=actor.facing.dot(offset)
		if forward<distance*.74 or distance>2.3*actor.size_factor+opponent.radius(): continue
		var score:=distance+absf(actor.facing.cross(offset))*.8
		if score<best_score:
			best=opponent
			best_score=score
	return best

func cursor_enemy(screen:Vector2) -> Fighter:
	return cursor_contact(screen).get("target")

func _rear_grip_candidate(screen:Vector2,enemy:Fighter,raw:Dictionary) -> Dictionary:
	var actor:Fighter=fighters[0]
	if not Duel.precise_grip_target(actor,enemy): return {}
	var riding:=is_instance_valid(actor.link_owner)
	if riding and actor.link_owner.partner!=enemy: return {}
	var offset:=actor.planar_position()-enemy.planar_position()
	if not riding and offset.dot(enemy.facing)>.12*offset.length(): return {}
	var raw_part:String=raw.get("part","")
	var raw_joint:String=raw.get("joint","")
	var best:Dictionary={}
	var best_score:=INF
	if not riding and raw_part in ["","legs"]:
		for side in ["left_","right_"]:
			var heel:=enemy.joint_sample(side+"heel")
			var toe:=enemy.joint_sample(side+"foot")
			if heel.is_empty() or toe.is_empty(): continue
			var heel_px:=camera.unproject_position(heel.center)
			var toe_px:=camera.unproject_position(toe.center)
			var along:=toe_px-heel_px
			var span:=along.length_squared()
			var fraction:float=(screen-heel_px).dot(along)/span if span>1. else 0.
			if fraction>.56: continue
			var radius:=heel_px.distance_to(camera.unproject_position(heel.center+camera.global_basis.x*float(heel.radius)))
			var pad:=clampf(radius*.42,2.,7.)
			var aim:=heel_px+along*clampf(fraction,0.,.44)
			var distance:=screen.distance_to(aim)
			if distance>radius+pad: continue
			# Leave the center of the tendon open for a deliberate weak-point grip.
			if raw_joint==side+"achilles":
				var tendon:=enemy.joint_sample(raw_joint)
				var tendon_gap:=screen.distance_to(camera.unproject_position(tendon.center))
				if tendon_gap<maxf(1.,radius*.58) and tendon_gap<distance: continue
			var score:=distance/maxf(1.,radius)+.24*screen.distance_to(heel_px)/maxf(1.,radius)
			if score<best_score:
				best_score=score
				best=heel
	if best.is_empty() and (raw_part in ["","torso"] or raw_joint.ends_with("_hip")):
		var back:=enemy.joint_sample("back")
		if not back.is_empty():
			var at:=camera.unproject_position(back.center)
			var radius:=at.distance_to(camera.unproject_position(back.center+camera.global_basis.x*float(back.radius)))
			if at.distance_to(screen)<=radius*1.14+clampf(radius*.18,2.,6.): best=back
	return best

func _grip_cursor_contact(screen:Vector2,raw:Dictionary,nearby:Array[Fighter],origin:Vector3,ray:Vector3) -> Dictionary:
	var host:Fighter=raw.get("target")
	var selected:Dictionary={}
	if is_instance_valid(host):
		selected=_rear_grip_candidate(screen,host,raw)
	else:
		var best_depth:=INF
		for body in nearby:
			var candidate:=_rear_grip_candidate(screen,body,{})
			if candidate.is_empty(): continue
			var depth:float=(Vector3(candidate.center)-origin).dot(ray)
			if depth<best_depth:
				selected=candidate
				host=body
				best_depth=depth
	# If a planted boot swings away under a steady cursor, keep its side
	# briefly. Moving the mouse to another limb switches immediately.
	if fighters[0].link_owner==null and elapsed<=heel_hover_until and is_instance_valid(heel_hover_host) and (host==null or host==heel_hover_host) and screen.distance_to(heel_hover_screen)<=5. and str(raw.get("part","")) in ["","legs"] and selected.get("id","")!=heel_hover_joint:
		var old:=heel_hover_host.joint_sample(heel_hover_joint)
		if not old.is_empty() and Duel.precise_grip_target(fighters[0],heel_hover_host):
			var at:=camera.unproject_position(old.center)
			var radius:=at.distance_to(camera.unproject_position(old.center+camera.global_basis.x*float(old.radius)))
			if screen.distance_to(at)<=clampf(3.*radius+7.,12.,55.):
				host=heel_hover_host
				selected=old
				return {"target":host,"joint":old.id,"part":old.part,"depth":(Vector3(old.center)-origin).dot(ray)}
	if selected.is_empty():
		heel_hover_host=null
		return raw
	if str(selected.id).ends_with("_heel"):
		heel_hover_host=host
		heel_hover_joint=selected.id
		heel_hover_screen=screen
		heel_hover_until=elapsed+.20
	else:
		heel_hover_host=null
	var delta:Vector3=selected.center-origin
	var depth:=delta.dot(ray)
	var radius:float=selected.radius
	var front:=depth-sqrt(maxf(0.,radius*radius-delta.distance_squared_to(ray*depth)))
	return {"target":host,"joint":selected.id,"part":selected.part,"depth":front}

func cursor_contact(screen:Vector2,for_grip:=false) -> Dictionary:
	var origin:=camera.project_ray_origin(screen)
	var ray:=camera.project_ray_normal(screen)
	var padding:=clampf(14.*camera.size/maxf(1.,get_viewport().get_visible_rect().size.y),.07,.30)
	var best_score:=INF
	var nearest:Dictionary={}
	var nearby:Array[Fighter]=[]
	var link:Node=fighters[0].link_owner
	var assist:bool=for_grip and (link==null or (link.rider==fighters[0] and link.can_climb_back()))
	for i in range(1,fighters.size()):
		var enemy:Fighter=fighters[i]
		if enemy.eliminated(): continue
		# Loose reject for distant unlinked bodies. Allow all lifted, carried
		# or extended poses through to the exact anatomical samples.
		if enemy.link_owner==null and enemy.state in ["idle","run","brace","brake"] and enemy.mount_lift==0. and enemy.launch_lift==0.:
			var center:Vector3=enemy.global_position+Vector3.UP*enemy.size_factor
			var along:float=(center-origin).dot(ray)
			var reach:=5.5*enemy.size_factor+padding
			if center.distance_squared_to(origin+ray*along)>reach*reach: continue
		if assist: nearby.append(enemy)
		for joint in Duel.contact_pose(enemy):
			var delta:Vector3=joint.center-origin
			var depth:=delta.dot(ray)
			if depth<=0.: continue
			var radius:float=joint.radius
			var radial_sq:=delta.distance_squared_to(ray*depth)
			var bound:=radius+padding
			if radial_sq>bound*bound: continue
			var miss:=maxf(0.,sqrt(radial_sq)-radius) if radial_sq>radius*radius else 0.
			var front:=depth-sqrt(maxf(0.,radius*radius-radial_sq))
			# A direct surface hit takes priority over the screen-space margin.
			var score:=front if miss==0. else camera.far*(1.+miss/padding)+depth
			if score>=best_score: continue
			best_score=score
			nearest={"target":enemy,"joint":joint.id,"part":joint.part,"depth":front}
	if assist: nearest=_grip_cursor_contact(screen,nearest,nearby,origin,ray)
	if not nearest.is_empty():
		var end:=origin+ray*float(nearest.depth)
		var ray_test:=PhysicsRayQueryParameters3D.create(origin,end,4)
		ray_test.collide_with_areas=true
		if not get_world_3d().direct_space_state.intersect_ray(ray_test).is_empty():
			if assist: heel_hover_host=null
			return {}
	return nearest

func ground_target_at(actor: Fighter, click: Vector2) -> Fighter:
	var target: Fighter
	var best:=INF
	var picked:=cursor_enemy(click) if has_pointer_aim else null
	for other: Fighter in fighters:
		if picked!=null and other!=picked: continue
		if other==actor or not other.grounded_target() or not (Duel.can_ground_strike(actor,other) or Duel.can_leap_mount(actor,other)): continue
		var distance:=INF
		for joint in Duel.contact_pose(other):
			var center:=camera.unproject_position(joint.center)
			var edge:=camera.unproject_position(joint.center+camera.global_basis.x*float(joint.radius))
			distance=minf(distance,maxf(0.,click.distance_to(center)-edge.distance_to(center)))
		if has_pointer_aim and picked==null and distance>46.: continue
		if distance<best:
			target=other
			best=distance
	return target

func in_mutual_grip(f:Fighter) -> bool:
	return f.link_owner!=null and f.link_owner.dual_clinch

func carrying_rider(f:Fighter) -> bool:
	return is_instance_valid(f.link_owner) and f.link_owner.partner==f and f.link_owner.connection in ["mount","ride"]

func giant_cling_host(f:Fighter) -> bool:
	return carrying_rider(f) and f.link_owner.connection=="ride" and f.link_owner.giant_cling

func clear_selected_grip(actor:Fighter) -> void:
	if actor.has_meta("selected_grip_target"):
		actor.remove_meta("selected_grip_target")
		actor.remove_meta("selected_grip_joint")

func pair_commands(commands:Dictionary,actor:Fighter,other:Fighter) -> Dictionary:
	var target=commands.get("combat_target")
	if not is_instance_valid(target) or target==other: return commands
	if actor.link_owner!=null and actor.link_owner==other.link_owner: return commands
	var filtered:=commands.duplicate()
	for action in ["grab","act","stomp","air_grab","held_strike"]:
		filtered.erase(action)
	return filtered

func _physics_process(dt: float) -> void:
	if not playing or fighters.size()<(1 if trial in [CITY,VILLAGE] else 2): return
	if freeze_left>0:
		if not (taps.has(&"spin_release") or taps.has(&"prop_throw")):
			freeze_left -= dt
			return
		freeze_left=0.
	if trial==6 and tutorial.step(dt): return
	var player:Fighter = fighters[0]
	var covering:bool=keys.get(KEY_Q,false) and player.state in ["run","idle","brake","brace","clothesline"] and (player.link_owner==null or giant_cling_host(player))
	if covering:
		pursuit=null
		pending_item=null
		buffered_action=""
		hand_gesture=false
	var mutual:=in_mutual_grip(player)
	if keys.has(&"monster_spin") and keys[&"monster_spin"]!=player.link_owner:
		keys.erase(&"monster_spin")
	if player.state in ["holding","held"] or keys.has(&"monster_spin") or is_instance_valid(held_prop):
		if has_pointer_aim:
			var floor_point=Plane(Vector3.UP,0).intersects_ray(camera.project_ray_origin(aim_screen),camera.project_ray_normal(aim_screen))
			if floor_point!=null: aim_world=floor_point
	var steer:Vector3=click.steer_point(aim_world)
	var direction := Vector2(steer.x-player.position.x,steer.z-player.position.z)
	var heading:Vector2=direction.normalized() if has_pointer_aim and direction.length()>.32 else player.facing
	var left_click:=taps.has(&"palm_press")
	if tail_practice_waiting:
		if taps.has(KEY_R) or left_click or taps.has(&"foot") or taps.has(KEY_E) or taps.has(KEY_W):
			tail_practice_waiting=false
		else: return
	elapsed += dt
	if player.grace>0 or player.stun_left>0 or player.link_owner!=null or player.grounded_target():
		hand_gesture=false
	if hand_gesture: left_hold+=dt
	var right_click:=taps.has(&"foot")
	var grab:bool=taps.has(KEY_R) and player.stun_left<=0.0 and not covering
	var requested:Dictionary=taps.get(&"grip_pick",{})
	var grab_screen:Vector2=taps.get(&"grip_screen",aim_screen)
	var regrip:=""
	var holding_r:bool=keys.get(KEY_R,false)
	back_jump_lead=maxf(0.,back_jump_lead-dt) if holding_r else 0.
	if grab and requested.has("target") and (not is_instance_valid(requested.target) or requested.target.eliminated()):
		requested={}
		grab=false
	if grab and requested.has("joint") and player.link_owner!=null and player.link_owner.connection=="ride" and player.link_owner.rider==player and player.link_owner.partner==requested.target:
		if requested.joint!=player.link_owner.ride_joint and not (requested.joint=="back" and player.link_owner.can_climb_back()): regrip=requested.joint
		grab=false
	if grab or (air_grab_left<=0. and buffered_action!="grab" and pursuit==null and player.state!="grab"):
		clear_selected_grip(player)
	if grab and player.link_owner==null and requested.has("joint"):
		player.set_meta("selected_grip_target",requested.target)
		player.set_meta("selected_grip_joint",requested.joint)
		player.aimed_enemy=requested.target
		if requested.joint=="back" and holding_r: back_jump_lead=.30
	var held_back:Fighter
	if holding_r and player.link_owner==null and player.get_meta("selected_grip_joint","")=="back":
		held_back=player.get_meta("selected_grip_target")
		if not is_instance_valid(held_back) or held_back.eliminated() or held_back.grounded_target() or player.stun_left>0. or player.grace>0. or covering:
			held_back=null
	var jump_to_back:=is_instance_valid(held_back) and taps.has(KEY_E) and player.state in ["idle","run","brace","brake","clothesline","grab"]
	if jump_to_back or (grab and player.link_owner==null and (player.state=="jump" or taps.has(KEY_E))):
		air_grab_left=maxf(.4,Fighter.JUMP_DURATION-(player.action_time if player.state=="jump" else 0.))
		air_target=held_back if jump_to_back else requested.get("target")
		if jump_to_back:
			var back:Dictionary=held_back.joint_sample("back")
			if not back.is_empty():
				var bearing:=player.planar_position().direction_to(Vector2(back.center.x,back.center.z))
				if not bearing.is_zero_approx(): heading=bearing
		if is_instance_valid(air_target) and air_target.size_factor<player.size_factor:
			var reachable_height:=player.air_grip_height()
			var below:=true
			for joint in Duel.contact_pose(air_target):
				if joint.center.y+float(joint.radius)>=reachable_height:
					below=false
					break
			if below: air_grab_left=0.
		buffered_action=""
		pursuit=null
		grab=false
	elif player.state!="jump" or player.link_owner!=null:
		air_grab_left=0.
		air_target=null
	if air_grab_left>0. and is_instance_valid(air_target):
		player.set_meta("air_reach_target",air_target)
	elif player.has_meta("air_reach_target"):
		player.remove_meta("air_reach_target")
	var ground_target:Fighter
	if player.link_owner==null and (left_click or right_click or grab):
		ground_target=ground_target_at(player,grab_screen if grab else taps.get(&"foot",taps.get(&"palm_press",aim_screen)))
		if grab and not requested.is_empty() and ground_target!=requested.get("target"): ground_target=null
	var finisher_target:=ground_target if grab else null
	if grab and player.link_owner==null and not requested.has("item"):
		var standing:=frontal_grab_target(player)
		if requested.has("target"): standing=requested.target
		elif standing!=null and not Duel.reachable_cling_joint(player,standing).is_empty(): requested={"target":standing}
		if standing!=null and standing.stun_left>0.0 and not requested.has("joint"):
			if finisher_target==null or camera.unproject_position(standing.position+Vector3.UP*2*standing.size_factor).distance_to(aim_screen)<camera.unproject_position(Duel.ground_strike_point(player,finisher_target)).distance_to(aim_screen):
				finisher_target=standing
				if requested.is_empty(): requested={"target":standing}
	var rock_input:bool=grab and field.carrier==player
	advance_thrown_props(dt)
	if grab or left_click or right_click or taps.has(KEY_E) or taps.has(KEY_W): pending_item=null
	if trial==VILLAGE: grab=_village_grab_command(player,grab,requested,dt,left_click or right_click or covering)
	if grab and requested.has("item") and carried_prop(player)==null and player.link_owner==null and not rock_input:
		var chosen:Node3D=requested.item
		grab=false
		ground_target=null
		finisher_target=null
		pursuit=null
		buffered_action=""
		if available_prop(player,chosen):
			var reach:float=player.position.distance_to(prop_surface(player,chosen))
			if reach<=5.8*player.size_factor:
				pending_item=chosen
				item_approach_left=1.9
			else: hud.say("물건이 멀어. 조금 더 다가가서 R을 눌러.",1.2)
		elif village_person(chosen) and available_prop(player,chosen,two_hand_share(chosen)):
			# Too heavy for one hand: take the person in both hands, as in the duel.
			lift_with_both_hands(player,chosen)
		else: hud.say("지금 들 수 없는 물건이야.",1.2)
	if is_instance_valid(pending_item):
		item_approach_left-=dt
		if item_approach_left<=0. or player.link_owner!=null or player.grace>0 or player.stun_left>0 or player.grounded_target() or not available_prop(player,pending_item):
			pending_item=null
	var set_down:=false
	if is_instance_valid(held_prop) and not throw_windups.has(player):
		if grab and trial!=VILLAGE and prop_edible(held_prop,player):
			pass # Outside the village R still swallows a small enough held item.
		elif grab and has_pointer_aim:
			# R with something in hand: throw it at the ground under the cursor.
			throw_windups[player]={"target":aim_world,"t":0.,"from":held_prop.global_position}
			grab=false
		elif taps.has(KEY_2) or (taps.has(KEY_1) and player.get_meta("two_hand",false)):
			set_down=true
			carry_velocities[player]=Vector3(player.facing.x,-.5,player.facing.y)*.4
			player.set_meta("prop_braced",false)
		elif taps.has(KEY_3) and prop_edible(held_prop,player): grab=true
		else: grab=false
	elif taps.has(KEY_3) and trial==VILLAGE and not is_instance_valid(held_prop): village.try_eat()
	elif taps.has(KEY_1) and not is_instance_valid(held_prop) and has_pointer_aim:
		var chosen:Dictionary=grab_selection(aim_screen)
		if chosen.has("person_far"):
			village_chase=int(chosen.person_far)
			village_chase_two=true
			village_chase_left=10.
		else: lift_with_both_hands(player,chosen.get("item"))
	var prop_command:bool=pending_item!=null or (is_instance_valid(held_prop) and grab)
	var swing_prop:bool=is_instance_valid(held_prop) and keys.get(&"prop_swing",false) and not covering
	var handling_prop:=prop_input(player,dt,prop_command,taps.has(&"prop_throw") or set_down,left_click,pending_item,Vector2.ZERO,swing_prop,covering)
	if handling_prop:
		pending_item=null
		pursuit=null
		rock_input=false
		grab=false
		right_click=false
		left_click=false
		hand_gesture=false
		taps.erase(&"jab")
		taps.erase(&"shove")
	var mobile_host:=giant_cling_host(player)
	var free_attack:bool=not covering and not handling_prop and (player.link_owner==null or mobile_host) and player.stun_left<=0.0 and player.grace<=0.0
	var fast_arm:bool=drive and player.move_speed>=player.charge_speed()
	var arm_extended:=hand_gesture and left_hold>=PUSH_HOLD_TIME and drive and (fast_arm or player.state=="clothesline")
	player.push_windup=clampf(left_hold/PUSH_HOLD_TIME,0.0,1.0) if hand_gesture and not arm_extended else 0.0
	var hand:bool=free_attack and not right_click and ground_target==null
	var running_tackle:bool=player.move_speed>=player.slide_min_speed() and not mobile_host
	if taps.has(KEY_W) and player.grace<=0 and player.state in ["idle","run","brace","brake"] and player.move_speed<player.slide_min_speed():
		hud.say("태클을 쓰려면 직선으로 조금 더 달려. 속도 3.4부터 W를 쓸 수 있어.",1.15)
	var input := {"aim":heading,"move":drive and (player.link_owner==null or mobile_host or (player.state=="held" and has_pointer_aim)) and player.state!="pound",
		"has_hold_aim":grip_mouse_armed and direction.length()>.25,"hold_aim":heading,
		"brake":not drive,"defend":bool(keys.get(KEY_Q,false)),"push":hand and taps.has(&"shove"),"punch":hand and taps.has(&"jab"),
		"arm_out":free_attack and arm_extended,"escape_taps":mini(int(taps.get(&"escape_taps",0)),2),
		"kick":free_attack and right_click and ground_target==null and not running_tackle,
		"stomp":free_attack and right_click and ground_target!=null,"stomp_target":ground_target,
		"stomp_aim":Duel.ground_strike_point(player,ground_target) if right_click and ground_target!=null else Vector3.ZERO,
		"finisher_target":finisher_target,"release":grab if mutual else right_click,
		"held_strike":("head" if taps.has(&"headbutt") and player.state=="holding" else ("kick" if taps.has(KEY_W) or (mutual and right_click) else ("punch" if left_click else ""))) if player.state=="holding" or mutual else "",
		"air_grab":air_grab_left>0.,"air_target":air_target if is_instance_valid(air_target) else null,
		"reach_jump":jump_to_back,
		"grab":grab and not rock_input and not mutual,"jump":taps.has(KEY_E),"slide":free_attack and (taps.has(KEY_W) or (right_click and ground_target==null and running_tackle)),
		"act":left_click and (ground_target!=null or player.state in ["clash","mount","mounted","pound"])}
	if trial==CITY: input.speed_limit=city.speed_limit()
	if throw_windups.has(player):
		# Plant and turn to the target for the throw.
		var at:Vector3=throw_windups[player].target
		var toward:=Vector2(at.x-player.position.x,at.z-player.position.z)
		if toward.length()>.05: input.aim=toward.normalized()
		input.move=false
	elif player.get_meta("two_hand",false) and is_instance_valid(held_prop):
		# Arms full overhead: a slow, careful walk.
		input.speed_limit=minf(float(input.get("speed_limit",99.)),2.2*sqrt(player.size_factor))
	if is_instance_valid(player.link_owner) and player.link_owner.rider==player:
		if player.link_owner.connection=="ride": input.climb_back=holding_r
		if not regrip.is_empty(): input.regrip_joint=regrip
		if player.link_owner.connection=="ride" and player.link_owner.giant_cling and player.state=="mounted":
			var host:Fighter=player.link_owner.partner
			var travel:=cursor_contact(aim_screen) if has_pointer_aim else {}
			if travel.get("target")==host:
				var region:=host.joint_sample(travel.joint)
				if not region.is_empty():
					input.climb_joint=region.id
					input.climb_aim=camera.project_ray_origin(aim_screen)+camera.project_ray_normal(aim_screen)*float(travel.depth) if travel.has("depth") else region.center
		input.spin_monster=keys.get(&"monster_spin")==player.link_owner
		input.spin_press=taps.get(&"spin_press")==player.link_owner
		input.spin_release=taps.get(&"spin_release")==player.link_owner
		input.spin_move=drive and has_pointer_aim and direction.length()>.75*player.size_factor
		input.spin_move_aim=heading
	if carrying_rider(player) and struggle_link==player.link_owner: input.buck_strokes=struggle_mouse_steps.duplicate()
	if player.state=="mounted" and is_instance_valid(player.link_owner) and player.link_owner.connection=="ride" and input.defend and has_pointer_aim:
		# Project onto the grip height. A cursor left on the tail at pickup
		# should not pull toward its displaced ground-plane projection.
		var grip_at:Vector3=player.slam_aim
		var pointed=Plane(Vector3.UP,grip_at.y).intersects_ray(camera.project_ray_origin(aim_screen),camera.project_ray_normal(aim_screen))
		if pointed!=null:
			var pull:=Vector2(pointed.x-grip_at.x,pointed.z-grip_at.z)/maxf(.4,player.size_factor)
			input.tail_pull=pull.normalized()*smoothstep(.45,2.6,pull.length())
	if swing_prop:
		input.move=drive and has_pointer_aim and direction.length()>.75*player.size_factor
		input.brake=not input.move
		input.speed_limit=2.9/(1.+player.carried_prop_mass/maxf(1.,player.mass))
		input.jump=false
		input.slide=false
		input.defend=false
	struggle_mouse_steps.clear()
	if not carrying_rider(player): struggle_link=null
	if pending_item!=null:
		var surface:=prop_surface(player,pending_item)
		var towards:=Vector2(surface.x,surface.z)-player.planar_position()
		input.aim=towards.normalized()
		input.move=true
		input.brake=false
		input.speed_limit=clampf(towards.length()*2.8,1.1,4.8)
	elif trial==VILLAGE and village_chase>=0 and village!=null:
		var spot:Vector3=village.person_spot(village_chase)
		var towards:=Vector2(spot.x,spot.z)-player.planar_position()
		input.aim=towards.normalized()
		input.move=true
		input.brake=false
		input.speed_limit=clampf(towards.length()*2.8,1.1,Fighter.TOP_SPEED)
	var combo_press:=left_click and player.state in ["punch","kick"]
	air_grab_left=maxf(0.,air_grab_left-dt)
	var command:=""
	if grab: command="grab"
	elif right_click and not mobile_host: command="kick"
	elif taps.has(&"shove"): command="push"
	elif taps.has(&"jab") or combo_press or (left_click and ground_target!=null): command="punch"
	var neutral:=player.state in ["idle","brace","run","brake","clothesline"]
	if not free_attack or player.grounded_target() or player.state in ["jump","slide","launched"]:
		buffered_action=""
	if free_attack and command!="":
		var strike_screen:Vector2=taps.get(&"foot",taps.get(&"palm_press",aim_screen))
		var selection:=requested if command=="grab" else (cursor_contact(strike_screen) if has_pointer_aim else {})
		if command in ["punch","push"] and (taps.has(&"jab") or taps.has(&"shove")) and is_instance_valid(gesture_target) and not gesture_target.eliminated():
			selection={"target":gesture_target,"joint":gesture_joint}
		if player.state in ["punch","kick"] and command in ["punch","kick"]:
			input[command]=true
			input.slide=false
			input.stomp=false
			# Keep tracking the original opponent unless the player points to another.
			if selection.has("target"):
				player.aimed_enemy=selection.target
				player.set_meta("aim_joint",selection.joint)
				if player.has_meta("strike_prop_point"): player.remove_meta("strike_prop_point")
		else:
			buffered_action=command
			buffered_target=selection.get("target",ground_target)
			buffered_joint=selection.get("joint","")
			buffered_prop=arena.prop_contact(camera,strike_screen,player) if has_pointer_aim and buffered_target==null and command in ["punch","kick","push"] else {}
			buffer_left=.46 if command=="grab" else .30
	if buffered_action!="" and free_attack:
		buffer_left-=dt
		if neutral:
			var picked:=buffered_target if is_instance_valid(buffered_target) and not buffered_target.eliminated() else null
			var precise:=buffered_action=="grab" and picked!=null and not buffered_joint.is_empty() and Duel.precise_grip_target(player,picked)
			var starting_limb:Dictionary={}
			if buffered_action=="grab" and picked!=null and not picked.grounded_target() and picked!=held_back:
				starting_limb=Duel.ground_grip_for_request(player,picked,buffered_joint) if precise else Duel.reachable_cling_joint(player,picked)
			player.aimed_enemy=picked
			player.set_meta("aim_joint",buffered_joint)
			if player.has_meta("strike_prop_point"): player.remove_meta("strike_prop_point")
			pursuit=null
			var tackle_now:=buffered_action=="kick" and running_tackle and (picked==null or (not picked.grounded_target() and picked.stun_left<=0))
			var timed_shove:=buffered_action=="push" and picked!=null and not picked.grounded_target() and (picked.move_speed>1. or picked.state in ["jump","shove","grab"])
			var target_distance:=INF
			if picked!=null:
				target_distance=player.planar_position().distance_to(picked.planar_position())-picked.radius()
				var selected_joint:=picked.nearest_grip_joint(player.grip_reach_point()) if buffered_action=="grab" and not precise else picked.joint_sample(buffered_joint)
				if not selected_joint.is_empty():
					var at:Vector3=selected_joint.center
					target_distance=player.planar_position().distance_to(Vector2(at.x,at.z))-float(selected_joint.radius)
			if not starting_limb.is_empty():
				input.grab=true
				input.ground_cling_joint=starting_limb
				rock_input=false
			elif tackle_now:
				input.slide=true
				input.kick=false
			elif timed_shove:
				input.push=true
			elif picked!=null and (precise or not picked.overlooks(player)) and (buffered_action=="grab" or click.enabled or target_distance<5.2*player.size_factor):
				pursuit=picked
				pursuit_left=clampf(3.+target_distance/2.8,3.,24.) if buffered_action=="grab" or click.enabled else 1.4
				pursuit_action=buffered_action
				rock_input=false
			elif not (input.slide or input.stomp or input.act):
				input[buffered_action]=true
				if not buffered_prop.is_empty() and is_instance_valid(buffered_prop.item) and not buffered_prop.item.broken:
					var prop_point:Vector3=buffered_prop.point
					var offset:=Vector2(prop_point.x,prop_point.z)-player.planar_position()
					if offset.length()<=2.4*player.size_factor and offset.length()>.02:
						input.aim=offset.normalized()
						player.facing=player.facing.rotated(clampf(player.facing.angle_to(input.aim),-.40,.40))
						player.set_meta("strike_prop_point",prop_point)
			buffered_action=""
		elif buffer_left<=0.: buffered_action=""
	if is_instance_valid(pursuit):
		pursuit_left-=dt
		if pursuit.eliminated() or pursuit_left<=0 or not free_attack or player.state not in ["idle","brace","run","brake","clothesline"]:
			pursuit=null
		else:
			var prone:=pursuit.grounded_target()
			var precise:bool=not prone and pursuit_action=="grab" and player.get_meta("selected_grip_target",self)==pursuit
			var grip_id:String=player.get_meta("selected_grip_joint","") if precise else ""
			var preparing_jump:=precise and pursuit==held_back
			var contact:Dictionary={}
			if preparing_jump:
				contact=Duel.selected_grip_reachable(player,pursuit,"back")
			elif precise:
				contact=Duel.ground_grip_for_request(player,pursuit,grip_id)
			var point:=pursuit.position
			if prone and pursuit_action!="grab": point=Duel.ground_strike_point(player,pursuit)
			elif not prone and pursuit.get_meta("dinosaur",false):
				var rig:Node=pursuit.get_meta("joint_rig")
				point=rig.grip_point(Vector3.ZERO,pursuit.position.direction_to(player.position))
			if not prone and pursuit_action in ["grab","kick"]:
				var sample:Dictionary
				if preparing_jump: sample=pursuit.joint_sample("back")
				elif precise: sample=Duel.ground_grip_approach(player,pursuit,grip_id)
				elif pursuit_action=="grab":
					sample=Duel.reachable_cling_joint(player,pursuit)
					if sample.is_empty(): sample=pursuit.nearest_grip_joint(player.grip_reach_point())
				else: sample=pursuit.joint_sample(player.get_meta("aim_joint",""))
				if not sample.is_empty():
					point=Duel.ground_grip_waypoint(player,pursuit,sample) if precise and contact.is_empty() else sample.center+Vector3(sample.center.direction_to(player.position))*float(sample.radius)*.55
					if preparing_jump and not Duel.ground_grip_in_height(player,sample):
						var rear:=-pursuit.facing
						var stand_off:=float(sample.radius)+player.size_factor*.80
						point=sample.center+Vector3(rear.x,0.,rear.y)*stand_off
			var gap:=Vector2(point.x,point.z)-player.planar_position()
			var dir:=gap.normalized()
			if gap.length()>.05: player.facing=player.facing.rotated(clampf(player.facing.angle_to(dir),-dt*8.,dt*8.))
			input.aim=dir
			for action in ["grab","kick","push","punch","stomp","slide","act"]: input[action]=false
			var reach:=(1.71 if pursuit_action=="kick" else 1.42)*player.size_factor
			if not pursuit.get_meta("dinosaur",false): reach+=.62*pursuit.radius()
			if not prone and pursuit_action=="grab":
				# Open the hands before the approaching shoulders collide. The
				# grab animation supplies the last step and tests both palms.
				reach=2.12*player.size_factor+minf(.38*player.size_factor,pursuit.radius()*.38)
			var ready:=Duel.can_ground_strike(player,pursuit) if prone else gap.length()<=reach
			if precise: ready=not contact.is_empty()
			elif prone and pursuit_action=="grab": ready=Duel.can_leap_mount(player,pursuit)
			var approach:bool=click.enabled or pursuit_action=="grab" or prone or pursuit.stun_left>0 or gap.length()<reach+1.15*player.size_factor
			if preparing_jump and (ready and back_jump_lead>0. or not ready and gap.length()<.35*player.size_factor):
				input.move=false
				input.brake=true
			elif (gap.length()>.1 and player.facing.dot(dir)<.87 and not (precise and ready)) or (not ready and approach):
				input.move=true
				input.brake=false
				input.speed_limit=minf(5.3 if pursuit_action=="grab" else 4.5,maxf(1.0,gap.length()*2.4))
				player.move_speed=move_toward(player.move_speed,input.speed_limit,dt*12.)
			else:
				if prone:
					ground_target=pursuit
					input.finisher_target=pursuit
					input.grab=pursuit_action=="grab"
					input.act=pursuit_action in ["punch","push"]
					input.stomp=pursuit_action=="kick"
					input.stomp_target=pursuit
					input.stomp_aim=point
				else:
					input[pursuit_action]=true
					if precise: input.ground_cling_joint=contact
					input.finisher_target=pursuit if pursuit_action=="grab" and pursuit.stun_left>0 and not precise else null
				pursuit=null
	player.set_meta("seeking_grip",pursuit_action=="grab" and is_instance_valid(pursuit))
	if trial==Hunt.MODE and hunt.story and tutorial_pace_allowed:
		# Tutorial pace: a steady walk measured in body heights, whatever the size.
		var pace:float=prologue.pace_limit(player)/maxf(.01,player.speed_scale)
		input.speed_limit=minf(float(input.get("speed_limit",Fighter.TOP_SPEED)),pace)
	taps.clear()
	if rock_input: field.rock_action(player)
	input.combat_target=ground_target if ground_target!=null else player.aimed_enemy
	var intents := [input]
	for i in range(1,fighters.size()):
		if trial==Hunt.MODE: intents.append(hunt.intent(i,self))
		else: intents.append(enemy_intent(dt) if i==1 else flanker_intent(i,dt))
	if opening_pin:
		opening_pin=false
		fighters[1].aimed_enemy=fighters[opening_defender]
		intents[1]={"brake":true,"grab":true,"finisher_target":fighters[opening_defender],"combat_target":fighters[opening_defender],"aim":Vector2.RIGHT}
	for i in fighters.size():
		var f = fighters[i]
		var cmd:Dictionary=intents[i]
		if i>0 and (carried_prop(f)!=null or cmd.has("prop_target")):
			if prop_input(f,dt,cmd.get("grab",false),cmd.get("release",false),cmd.get("prop_punch",false),cmd.get("prop_target"),cmd.get("prop_aim",Vector2.ZERO),false,cmd.get("defend",false)):
				for action in ["grab","release","kick","punch","push","stomp","jump","slide","arm_out","act","air_grab"]: cmd.erase(action)
		if f.eliminated(): continue
		f.advance(dt,intents[i])
		f.grab_target=(f.aimed_enemy if is_instance_valid(f.aimed_enemy) else frontal_grab_target(f)) if f.state=="grab" else null
		models[i].sync(dt,f)
	for link in pairs:
		if not playing: break
		var a:Fighter=fighters[link.i]
		var b:Fighter=fighters[link.j]
		var a_cmd:=pair_commands(intents[link.i],a,b) if link.i==0 or trial==0 else {"ally_only":true}
		link.node.resolve(dt,a,b,a_cmd,pair_commands(intents[link.j],b,a))
	if playing:
		if fighters.size()>2:
			for iteration in 3:
				var moved:=false
				for link in pairs:
					if link.node.stabilize(fighters[link.i],fighters[link.j]): moved=true
				if not moved: break
		for m in models:
			if m.has_method("settle_feet"): m.settle_feet()
		for f in fighters:
			if f.eliminated(): continue
			arena.strike_carried_body(f,dt)
			if f==player or trial!=Hunt.MODE:
				arena.strike_props(f)
				strike_loose_rock(f)
		if trial==Hunt.MODE:
			if fighters.back().get_meta("rex",false): hunt.keep_in_territory(fighters.back())
			if hunt.story: prologue.step(self,dt)
			else: field.refill_supply(dt,Hunt.SUPPLY_CENTER)
		field.tick(dt,fighters,duel,carried_items.values().has(field.rock))
		arena.step_structures(dt)
		if trial==CITY: city.step(dt)
		elif trial==VILLAGE: village.step(dt)
		for i in fighters.size():
			var f = fighters[i]
			if i==0 and f.state=="grab" and f.previous_action_time<=Fighter.GRAB_CLOSE and f.action_time>Fighter.GRAB_CLOSE:
				var sample:Dictionary={}
				if is_instance_valid(f.grab_target): sample=f.grip_joint_toward(f.grab_target,f.grip_reach_point())
				if f.has_meta("selected_grip_joint") and not sample.is_empty():
					hud.say("%s에 손이 닿지 않았어. 더 가까이 다가가거나 E로 뛰어서 R을 눌러." % HUD.joint_name(sample.id,sample.part))
				elif not sample.is_empty() and sample.part in ["torso","head"] and f.grab_target.mass>f.mass*2.05:
					hud.say("상체를 붙들기에는 무거워. 가까운 팔다리를 노리거나 E로 뛰어서 R을 눌러.")
				else: hud.say("손이 닿지 않았어. 잡을 부위가 드러난 쪽에서 R을 눌러.")
			if i==0 and f.state in ["holding","held"] and f.state!=last_pose[0]:
				grip_mouse_origin=aim_screen
				grip_mouse_armed=false
			if f.state=="brake" and last_pose[i]=="run" and f.move_speed>2.0:
				play_sound(sole,-11,.73)
			if f.state in ["brake","slide"] and elapsed>=next_skid[i]:
				_skid_dust(f)
				next_skid[i]=elapsed+.13
			if f.state!=last_pose[i] and f.state in ["shove","grab","throwing"]:
				play_sound(swish,-16 if f.state=="grab" else -12,.78 if f.state=="throwing" else 1.0)
			if f.state in ["punch","kick","stomp"] and f.previous_action_time<.075 and f.action_time>=.075:
				play_sound(swish,-16 if f.state=="punch" else -13,1.28 if f.state=="punch" else .88)
			if f.wall_struck and trial not in [5,Hunt.MODE]:
				field.burst(f.contact_world,f.wall_dir,.70)
				if (f==player or f.impulse_source==player) and impact_near_player(f.contact_world):
					impact_feedback(f.wall_dir,.70)
					hud.say("지형 충돌 · 몸이 관성으로 쏠린다")
			if f.state=="down" and last_pose[i]!="down":
				field.burst(f.position+Vector3.UP*.12,f.fall_dir,.98,true)
				if (f==player or f.impulse_source==player) and impact_near_player(f.position):
					impact_feedback(f.fall_dir,.82)
					if trial not in [5,Hunt.MODE]: hud.say("균형 붕괴 · 지면 충돌")
				elif impact_near_player(f.position): play_sound(rumble,-6,.79)
			elif f==player and last_pose[i]=="stagger" and f.state in ["idle","run","brace"] and trial not in [5,Hunt.MODE]:
				hud.say("발을 다시 디뎌 중심 회복")
			last_pose[i] = f.state
		step_quake(dt)
		skills.step(dt)
		step_drops(dt)
		if trial==Hunt.MODE: replenish_hunt()

func strike_loose_rock(f:Fighter) -> void:
	if not field.rock.visible or field.carrier!=null or carried_items.values().has(field.rock): return
	if f.hand_spent or f.grace>0. or f.state not in ["punch","kick","shove","clothesline","run"]: return
	if f.state!="run" and f.action_time<=.16: return
	var offset:Vector2=Vector2(field.rock.position.x,field.rock.position.z)-f.planar_position()
	if offset.length()>=f.radius()+field.ROCK_RADIUS+.32*f.size_factor or f.facing.dot(offset.normalized())<=.25: return
	var power:=f.combat_power()
	if power<14.: return
	if f.state!="run":
		f.hand_spent=true
		field.burst(field.rock.position,f.facing,.32)
	if power>=34. or f.state!="run":
		damage_rock(rock_hp if power>=34. else power*.42)

func damage_rock(amount:float,at:=Vector3.INF) -> bool:
	if trial==0 or not field.rock.visible: return false
	rock_hp=maxf(0.,rock_hp-amount)
	if rock_hp>0.: return false
	field.spawn_rubble(field.rock.position if at==Vector3.INF else at,field.ROCK_MASS)
	field.rock.hide()
	return true

func _skid_dust(f:Fighter) -> void:
	var drift:=Vector2(f.velocity.x,f.velocity.z)
	if drift.length_squared()<1.3: return
	for point in Duel.contact_pose(f):
		if point.part!="legs" or point.center.y-point.radius>.28*f.size_factor: continue
		var heel:Vector3=point.center
		heel.y=.04
		field.sole_dust(heel,-drift.normalized(),clampf(drift.length()*.15,.32,.9),f.size_factor)

func _on_combat(words: String) -> void:
	hud.say(words)

func _on_rubble_collected(collector: Node, _amount: float) -> void:
	if collector==fighters[0]: play_sound(ping,-7,.90)

func _footstep(force: float, idx: int) -> void:
	if not playing or idx>=fighters.size(): return
	var f= fighters[idx]
	var pos: Vector3 = models[idx].last_foot_contact
	var step:=step_sounds[step_cursor]
	step_cursor=(step_cursor+1)%step_sounds.size()
	step.position=pos
	step.stream=sole
	step.volume_db = -14.0+clampf(force,0,1.5)*8.0
	step.pitch_scale = clampf(.92/f.size_factor,.63,1.17)*rng.randf_range(.97,1.03)
	step.play()
	if force>.55:
		field.sole_dust(pos,-f.facing,force,f.size_factor)

func _contact(pos: Vector3, dir: Vector2, strength: float, _part: String, first:=0, second:=0) -> void:
	field.burst(pos,dir,strength)
	if first!=0 and second!=0: return
	if not impact_near_player(pos): return
	impact_feedback(dir,strength)

func impact_near_player(pos:Vector3) -> bool:
	var player:Fighter=fighters[0]
	var reach:=maxf(6.,3.6*player.size_factor)
	var hand_height:=player.position+Vector3.UP*(1.3*player.size_factor+player.jump_height+player.mount_lift+player.launch_lift)
	return hand_height.distance_squared_to(pos)<=reach*reach

func _terrain_strike(pos: Vector3, dir: Vector2, strength: float) -> void:
	field.burst(pos,dir,strength,true)
	if not impact_near_player(pos): return
	impact_feedback(dir,strength)

func _structure_broken(point: Vector3, amount: float, _beneficiary: Node, material:="mineral") -> void:
	if material=="amber": field.spawn_rubble(point,amount,0,"mineral",Growth.SPECIAL_CHANCE_AMBER)
	else: field.spawn_rubble(point,amount,0,material)
	if trial not in [CITY,VILLAGE]: hud.say("사물 파괴  ·  흩어진 조각을 밟아 질량을 흡수해." if trial==Hunt.MODE else "건물 붕괴  ·  잔해 위를 지나가면 흡수해.",2.2)

func impact_feedback(dir: Vector2,strength: float) -> void:
	var force := clampf(strength,.18,1.6)
	var world_dir := Vector3(dir.x,0,dir.y)
	camera_jolt = Vector2(world_dir.dot(camera.global_basis.x)*.12,-.065)*force
	if force>.42:
		freeze_left = maxf(freeze_left,clampf((force-.22)*.067,.025,.085))
	play_sound(rumble,-9.5+force*3.5,rng.randf_range(.89,1.05))

func _on_defeat(loser: Node) -> void:
	if trial==6:
		tutorial.on_defeat(loser)
		return
	if trial==Hunt.MODE and loser!=fighters[0]:
		hunt.defeated(loser,elapsed)
		if hunt.story and loser.get_meta("story_boss",false):
			finish_prologue(true)
			return
		if not loser.get_meta("rex",false):
			loser.hide()
			hud.say("%s 사냥 성공 · 몸에서 떨어진 질량을 흡수해." % loser.get_meta("opponent_name"),3)
			return
	if trial!=Hunt.MODE and loser!=fighters[0] and live_enemies()>0:
		loser.visible=false
		hud.say("%s 격파 · 남은 적 %d" % [loser.get_meta("opponent_name","적"),live_enemies()])
		return
	if hunt.story and trial==Hunt.MODE:
		finish_prologue(false)
		return
	playing = false
	ended = true
	growth.save()
	clear_input()
	cursor.hide()
	for i in fighters.size(): models[i].sync(0.016,fighters[i])
	hud.refresh(0,fighters[0],loser if loser!=fighters[0] else nearest_enemy(),trial,live_enemies(),drive)
	if trial==CITY:
		arena.clear_hover()
		hud.open_menu("도시 파괴 종료","%s   ·   %s   ·   T 다시 시작" % [city.city_line(),city.status_line()],true)
	elif trial==Hunt.MODE:
		arena.clear_hover()
		hud.open_menu("티라노사우루스 격파" if loser!=fighters[0] else "사냥 종료","사냥 %d마리   ·   생존 시간 %d분 %02d초" % [hunt.hunts,floori(elapsed/60.0),int(elapsed)%60],true)
	else: hud.open_menu("대련 승리" if loser!=fighters[0] else "대련 패배","거인의 몸 질량이 소진됐어. 다른 진입 각도로 다시 도전해 봐.",true)

func _judge_attack(kind:String,actor:Fighter,target:Fighter) -> void:
	if fighters.is_empty() or not is_instance_valid(actor) or not is_instance_valid(target): return
	if kind=="jump_miss":
		if actor==fighters[0] or target==fighters[0]: hud.add_verdict(actor,"MISS")
		return
	if kind=="crouch_block":
		hud.add_verdict(actor,"BLOCK")
		if actor==fighters[0] or target==fighters[0]: play_sound(sole,-7.,.68)
		return
	if kind=="pin_interrupt":
		hud.add_verdict(target,"제압 해제")
		return
	if actor!=fighters[0] and target!=fighters[0]: return
	if actor==fighters[0] and kind in ["punch","held_punch","kick","stomp","mount_first","pound"]:
		play_sound(sole,-9 if kind in ["punch","held_punch"] else -6,1.32 if kind in ["punch","held_punch"] else .80)
	var word:=""
	var detail:=""
	if kind in ["rising_launch","perfect_rear_dive"]:
		word="AWESOME"
		detail="공중 반격" if kind=="rising_launch" else "전속력 뒤통수 강타"
	elif kind in ["technical_clothesline","rear_head_dive","support_sweep","grab_takedown","cling_trip","rear_trip","neck_collapse"]:
		word="TECHNICAL"
		detail={"technical_clothesline":"목 걸어 넘어뜨리기","rear_head_dive":"뒤통수 강타","support_sweep":"지지발 무너뜨리기","grab_takedown":"잡아 넘어뜨리기","cling_trip":"발걸기","rear_trip":"뒤에서 균형 무너뜨리기","neck_collapse":"목에 체중 싣기"}[kind]
	elif kind in ["shove_dive","catch_jump","slide_grab","push_grab","rise_contact"]:
		word="COUNTER"
	elif kind in ["shoulder_charge","slide_legs","clash_win","clothesline"] or (kind in ["punch","kick","push"] and target.stun_left>0):
		word="GOOD"
	if not word.is_empty(): hud.add_verdict(target,word,detail)

func _on_swing_wall_hit(point:Vector3, direction:Vector2, speed_loss:float, source:Fighter, body:Fighter) -> void:
	if body.state=="launched" and is_instance_valid(body.throw_source):
		_on_thrown_impact(point,direction,speed_loss,source,body)
		return
	var link=body.link_owner if body.link_owner!=null else duel
	link.impact.emit(point,direction,clampf(speed_loss*.18,.18,1.35),body.hit_part)
	link._damage(body,speed_loss*.65,direction,false,source,true)

func _on_thrown_impact(point:Vector3,direction:Vector2,speed_loss:float,source:Fighter,body:Fighter) -> void:
	if body.eliminated() or (speed_loss<=1.15 and not body.fatal_kick_flight): return
	body.contact_world=point
	body.contact_age=0.
	duel.impact.emit(point,direction,clampf(speed_loss*.12,.14,1.4),"torso")
	if body.fatal_kick_flight:
		duel._crush(source,body,direction,point)
		return
	duel._damage(body,Duel.throw_damage(body.mass,speed_loss),direction,true,source,true)

func _on_weak_hit(victim:Fighter,joint:String,pos:Vector3,lost:float,direction:Vector2) -> void:
	field.flesh_burst(pos,direction,lost,victim.size_factor)
	hud.add_verdict(victim,"TECHNICAL","뒷목덜미" if joint=="nape" else "아킬레스건")

func _on_mass_hit(victim:Fighter,pos:Vector3,lost:float,direction:Vector2) -> void:
	hud.add_hit_notice(victim,pos,lost)
	var count:=clampi(ceili(lost/3.4),1,6)
	var outgoing:=direction.normalized() if not direction.is_zero_approx() else -victim.facing
	for i in count:
		var piece:=MeshInstance3D.new()
		piece.mesh=shard_mesh
		var violet:bool=trial==0 and victim==fighters[2]
		piece.material_override=shard_colors[0 if victim==fighters[0] else (2 if violet else 1)]
		piece.scale=Vector3(.83,1.20,.74)*clampf(pow(lost/count,.32)*.88,.65,1.55)
		if field.scale_pieces:
			# Story: a chunk is drawn at the real size of the flesh it carries.
			piece.scale=Vector3(.83,1.20,.74)*field.real_volume_scale(shard_mesh,lost*.5/count,1000.,.52)/pow(.83*1.2*.74,1./3.)
		var collectable:bool=not (hunt.story and trial==Hunt.MODE and victim==fighters[0])
		if collectable: piece.material_overlay=field.pickup_glow()
		add_child(piece)
		piece.position=pos+Vector3.UP*.045
		piece.position.y=maxf(.10,piece.position.y)
		var angle:=outgoing.rotated(shard_rng.randf_range(-1.0,1.0))
		var speed:=shard_rng.randf_range(1.5,3.0)+minf(1.5,lost*.07)
		var velocity:=Vector3(angle.x*speed,shard_rng.randf_range(1.6,3.8),angle.y*speed)
		if field.scale_pieces: velocity*=clampf(sqrt(victim.size_factor),.35,2.)
		drops.append({"node":piece,"amount":lost*.5/count,"age":0.0,"velocity":velocity,"spin":shard_rng.randf_range(-8.0,8.0),"owner":victim})

func step_drops(dt: float) -> void:
	if drops.is_empty(): return
	var collectors:Array=[fighters[0]] if trial in [Hunt.MODE,CITY,VILLAGE] else fighters
	for i in range(drops.size()-1,-1,-1):
		var d: Dictionary = drops[i]
		d.age += dt
		var piece:MeshInstance3D=d.node
		var velocity:Vector3=d.velocity
		if not velocity.is_zero_approx() or piece.position.y>.12001:
			velocity.y-=dt*10.8
			var next:=piece.position+velocity*dt
			var edge:Vector2=field.floor_half()
			next.x=clampf(next.x,-edge.x,edge.x)
			next.z=clampf(next.z,-edge.y,edge.y)
			if next.y<.12:
				next.y=.12
				velocity.y=-velocity.y*.31 if velocity.y<-.90 else 0.0
				var slide:=Vector2(velocity.x,velocity.z).move_toward(Vector2.ZERO,dt*9.0)
				velocity.x=slide.x
				velocity.z=slide.y
			d.velocity=velocity
			piece.position=next
			piece.rotate_z(dt*float(d.spin)*minf(1.0,velocity.length()))
		if hunt.story and trial==Hunt.MODE and d.owner==fighters[0]:
			# In the prologue what is knocked off the giant is lost: it fades out
			# instead of lying there looking collectable.
			if d.age>1.0:
				piece.scale*=maxf(0.,1.-dt*2.2)
				if d.age>2.0:
					piece.queue_free()
					drops.remove_at(i)
			continue
		if d.age<.45: continue
		# Hunted animals leave food for the player. They never reclaim their own drops.
		for f in collectors:
			if d.owner==f and d.age<1.1: continue
			# Measure on the floor: the piece rests a little above the body origin,
			# which used to eat most of a small giant's pickup radius.
			var gap:=Vector2(piece.position.x-f.position.x,piece.position.z-f.position.z).length()
			var reach:float=f.radius()+maxf(.30,.60*f.size_factor) if field.scale_pieces else 1.0
			if f.state not in ["down","rise","out"] and f.finisher_floor<=0.0 and gap<reach:
				f.gain_mass(d.amount)
				gain_growth_material(f,"protein",d.amount)
				d.node.queue_free()
				drops.remove_at(i)
				if f==fighters[0]:
					hud.say("질량 흡수   +"+HUD.mass_units(d.amount))
					play_sound(ping)
				break


# --- Persistent growth -------------------------------------------------------

func growth_active() -> bool:
	return trial in [Hunt.MODE,CITY]

func _on_material_absorbed(collector:Node, material:String, amount:float, special_chance:float) -> void:
	gain_growth_material(collector,material,amount,special_chance)

func gain_growth_material(collector:Node, material:String, amount:float, special_chance:=-1.0) -> void:
	if not growth_active() or fighters.is_empty() or collector!=fighters[0] or amount<=0.: return
	growth.add(material,amount)
	if material!="mineral": return
	var chance:=special_chance if special_chance>=0. else Growth.SPECIAL_CHANCE
	if growth_rng.randf()<chance:
		growth.add("special",1.)
		hud.say("특수광물 발견!  ·  특수 노드를 개방할 수 있어.",2.6)
		play_sound(ping,-4,1.35)

func unlock_growth_node(id:String) -> void:
	if not growth.unlock(id): return
	if growth_active() and not fighters.is_empty(): growth.apply_to(fighters[0])
	hud.refresh_growth()
	play_sound(ping,-5,1.2)

# The village has the ground slam from the start, without the growth tree.
func quake_known() -> bool:
	return trial==VILLAGE or (growth_active() and growth.has_skill("quake"))

func quake_ready() -> bool:
	return quake_known() and quake_cooldown<=0.

func try_quake() -> bool:
	if not playing or fighters.is_empty(): return false
	var player:Fighter=fighters[0]
	if not quake_known(): return false
	if quake_cooldown>0.:
		hud.say(("땅울림" if trial==VILLAGE else "내려찍기")+" 재사용 대기  %.1f초" % quake_cooldown,1.0)
		return false
	if player.eliminated() or player.link_owner!=null or player.grace>0. or player.stun_left>0. or carried_prop(player)!=null: return false
	if player.state not in ["idle","run","brake","brace"]: return false
	player.slam_target=null
	player.enter_action("stomp")
	quake_pending=true
	quake_cooldown=VillageMode.QUAKE_COOLDOWN if trial==VILLAGE else QUAKE_COOLDOWN*growth.quake_cooldown_scale()
	return true

func step_quake(dt:float) -> void:
	quake_cooldown=maxf(0.,quake_cooldown-dt)
	if not quake_pending: return
	var player:Fighter=fighters[0]
	if player.state!="stomp" or player.eliminated():
		quake_pending=false
		return
	if player.action_time<QUAKE_IMPACT_TIME: return
	quake_pending=false
	var center:=player.global_position+Vector3(player.facing.x,0,player.facing.y)*.59*player.size_factor
	center.y=0.
	if trial==VILLAGE: release_quake(player,center,QUAKE_RADIUS*player.size_factor,1.,"땅울림!")
	else: release_quake(player,center)

# The shock travels through the ground. Bodies are pushed through their feet
# with the existing impulse and balance rules; nothing bypasses joint contact.
func release_quake(player:Fighter, center:Vector3, radius:=-1.0, power:=1.0, label:="지면 내려찍기!") -> Dictionary:
	if radius<=0.: radius=QUAKE_RADIUS*player.size_factor*growth.quake_radius_scale()
	if arena.has_method("activate_around"): arena.activate_around(center,radius)
	var flat:=Vector2(center.x,center.z)
	var result:={"fighters":[],"structures":[]}
	for f in fighters:
		if f==player or f.eliminated(): continue
		var offset:Vector2=f.planar_position()-flat
		var gap:=maxf(0.,offset.length()-f.radius())
		if gap>=radius: continue
		var falloff:=1.-gap/radius
		var dir:=offset.normalized() if offset.length_squared()>.0001 else player.facing
		var ratio:=clampf(player.mass/maxf(1.,f.mass),.25,3.)
		var speed:=clampf((2.6+6.4*falloff)*sqrt(ratio)*power,.8,12.)
		f.absorb_impulse(dir,speed,player.mass,falloff>.55/power and ratio>1.25,player)
		f.imbalance(dir,1.1*falloff*clampf(ratio,.3,2.)*power,"legs")
		result.fighters.append(f)
	for prop in arena.structures:
		if prop.broken or prop.collision_layer==0: continue
		var local:Vector3=prop.to_local(center)
		var extent:Vector3=prop.size_box*.5
		var nearest:=Vector3(clampf(local.x,-extent.x,extent.x),0.,clampf(local.z,-extent.z,extent.z))
		var gap:=Vector2(local.x-nearest.x,local.z-nearest.z).length()
		if gap>=radius: continue
		var falloff:=1.-gap/radius
		var point:Vector3=prop.to_global(nearest)
		var dir:=Vector2(point.x-center.x,point.z-center.z)
		dir=dir.normalized() if dir.length_squared()>.0001 else player.facing
		if arena.contact_structure(prop,point,dir,(4.2+3.6*falloff)*power,player.mass*power,player,"stomp"):
			result.structures.append(prop)
	if trial==CITY: city.quake(center,radius)
	elif trial==VILLAGE: village.quake(center,radius)
	for i in 8:
		var spoke:=Vector2.RIGHT.rotated(TAU*i/8.)
		field.burst(center+Vector3(spoke.x,0,spoke.y)*radius*.45,spoke,.9,true)
	impact_feedback(player.facing,1.25*power)
	play_sound(rumble,-3,.62)
	hud.say(label,1.0)
	return result


# --- Crash prologue ------------------------------------------------------------

func finish_prologue(won:bool) -> void:
	guide.clear()
	playing=false
	ended=true
	growth.save()
	clear_input()
	cursor.hide()
	arena.clear_hover()
	for i in fighters.size(): models[i].sync(0.016,fighters[i])
	hud.select.select(Hunt.MODE)
	if won:
		hud.open_menu("복수 완료","작은 무리에게 부서졌던 거인이 우두머리를 쓰러뜨렸어. 이제 공룡 시대에서 더 크게 자라 봐.",true)
	else:
		hud.open_menu("쥬라기 튜토리얼 실패","다시 튜토리얼을 시작하거나 공룡 시대로 넘어갈 수 있어. T로 바로 재시작.",true)


# --- City destruction demo -------------------------------------------------------

func city_hud() -> void:
	var m:Dictionary=hud.meters[1]
	m.nameplate.text="도시 방위군"
	m.mass.text=""
	m.stat.text=city.status_line()
	m.matchup.text=city.city_line()
	m.state.text=city.perf_line()
	m.hp.value=100.*city.snare_scale()
	hud.form.text=hud.form.text.replace(str(hud.options[clampi(trial,0,hud.options.size()-1)]),"도시 파괴 · 키 %d m" % roundi(city.height_meters()))
	hud.form.text+="   ·   G 몸부림 · F 내려찍기 · R 헬기 낚아채기 · N 다음 공격 · K 촬영 모드"

# --- Medieval village ---------------------------------------------------------------

func village_hud() -> void:
	var m:Dictionary=hud.meters[1]
	m.nameplate.text="마을"
	m.mass.text=""
	m.stat.text=village.status_line()
	m.matchup.text=village.village_line()
	m.state.text=village.perf_line()
	m.hp.value=100.
	hud.form.text=hud.form.text.replace(str(hud.options[clampi(trial,0,hud.options.size()-1)]),"중세 마을 · 키 %.1f m" % village.height_meters())
	hud.form.text+="   ·   R 잡기·던지기 · 1 두 손 잡기 · 우클릭 유지 돌리기 · 3 먹기 · 2 내려놓기 · [ ] 시험용 크기 · N 인원 · T 다시 시작"
