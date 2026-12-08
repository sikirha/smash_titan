extends RefCounted

const Fighter=preload("res://scripts/fighter.gd")
const Duel=preload("res://scripts/duel.gd")
const READY:=["idle","run","brace","brake","clothesline"]

var next_choice:=.24
var next_tap:=.2
var reaction:=.18
var last_posture:=""
var tactic:=0
var lane:=1.
var carry_time:=0.
var push_windup:=0.
var arm_hold:=0.
var air_until:=0.
var tracked:Fighter
var look_time:=0.
var carry_released:=false
var captive_action:=""
var last_captive_action:=""
var captive_actions:Array[String]=[]
var throw_at:Fighter
var throw_lane:=1.

func opponent(game,me:Fighter,dt:float) -> Fighter:
	if is_instance_valid(me.link_owner):
		return me.link_owner.partner if me.link_owner.rider==me else me.link_owner.rider
	if game.trial!=0: return game.fighters[0]
	look_time-=dt
	if is_instance_valid(tracked) and not tracked.eliminated():
		if look_time>0. or me.state in ["punch","kick","jump","slide","shove","grab","pound","stomp","clash"]:
			return tracked
	look_time=game.rng.randf_range(.2,.38)
	var best:=INF
	var selected:Fighter
	for fighter:Fighter in game.fighters:
		if fighter==me or fighter.eliminated(): continue
		var score:=me.planar_position().distance_to(fighter.planar_position())
		if fighter.grace>0.: score+=12.
		if fighter.link_owner!=null:
			if fighter.link_owner.partner==fighter:
				score+=9.
				# A protruding leg can be easier to reach than the fighter sitting on top.
				if fighter.grounded_target() and fighter.mass<me.mass*.40 and Duel.can_ground_strike(me,fighter): score-=17.
			else:
				score-=3.5
		if fighter.state=="pound": score-=2.
		if fighter==tracked: score-=.50
		if score<best:
			best=score
			selected=fighter
	tracked=selected
	return tracked

func decide(game, me:Fighter, target:Fighter, index:int, dt:float) -> Dictionary:
	var axis:=me.planar_position().direction_to(target.planar_position())
	var gap:=me.planar_position().distance_to(target.planar_position())
	var ready:=me.state in READY
	me.push_windup=0.
	next_choice-=dt
	next_tap-=dt
	reaction-=dt
	if target.state!=last_posture:
		last_posture=target.state
		reaction=game.rng.randf_range(.12,.24)
	var choose:=next_choice<=0.
	if choose:
		tactic=game.rng.randi_range(0,7)
		next_choice=game.rng.randf_range(.37,.64)
		if game.rng.randf()<.24: lane=-lane
	if me.grace>0.: return {"aim":-axis,"move":true}
	if me.link_owner!=null:
		return _linked(me,target,axis,game)
	captive_action=""
	throw_at=null
	if me.state=="clash": return {"act":_tap(game,.18,.31)}
	if me.eliminated() or me.stun_left>0. or me.grounded_target(): return {}

	var carried=game.carried_prop(me)
	if carried!=null:
		if me.swallow_target==carried: return {"brake":true}
		carry_time+=dt
		var send:=axis*1.7*me.size_factor
		var whack:bool=tactic==4 and gap<4.*me.size_factor and not game.prop_edible(carried,me)
		if whack or game.prop_strikes.has(me):
			return {"aim":axis,"brake":true,"prop_aim":send,"prop_punch":carry_time>.26 and carry_time-dt<=.26,"release":carry_time>1.16}
		# Accelerate from behind the shoulder before opening the hand.
		if carry_time<.40: send=-axis.rotated(lane*.55)*1.35*me.size_factor
		# Release on the tick immediately after the final moving hand step.
		var release_now:=carry_released
		carry_released=carry_time>=.43
		return {"aim":axis,"brake":true,"prop_aim":send,"grab":carry_time>.30 and game.prop_edible(carried,me),"prop_punch":carry_time>.26 and carry_time-dt<=.26 and tactic==4,"release":release_now}
	carry_time=0.
	carry_released=false
	if target.grace>0. or target.eliminated(): return {"aim":axis.orthogonal()*lane,"move":gap<4.}
	if ready and target.grounded_target() and reaction<=0.:
		push_windup=0.
		var can_mount:=Duel.can_leap_mount(me,target)
		if Duel.can_ground_strike(me,target):
			if tactic==6 or (not can_mount and tactic%2==0):
				return {"aim":axis,"brake":true,"stomp":true,"stomp_target":target,"stomp_aim":Duel.ground_strike_point(me,target)}
			if tactic==7 or not can_mount: return {"brake":true,"act":true}
		if can_mount: return {"aim":axis,"brake":true,"grab":true,"finisher_target":target}
		return {"aim":_route(game,me,axis,gap),"move":true}

	var reach:=1.47*me.size_factor+target.radius()*.69
	var lined:=axis.dot(me.facing)>.65
	if ready and lined and tactic==7 and gap<6.5*me.size_factor and (gap>reach or me.state=="clothesline"):
		arm_hold+=dt
	else:
		arm_hold=0.
	if me.state=="jump":
		if air_until<=0. and me.action_time>=.13 and me.action_time<.73 and lined and gap<(me.size_factor+target.size_factor)*1.65:
			air_until=me.action_time+.27
		if air_until>me.action_time:
			me.set_meta("air_reach_target",target)
			return {"air_grab":true,"air_target":target}
		return {}
	air_until=0.
	if me.has_meta("air_reach_target"): me.remove_meta("air_reach_target")
	if me.state in ["punch","kick"]:
		if me.state=="punch" and me.hand_spent and target.stun_left>0. and reaction<=0. and tactic in [4,6]:
			return {"grab":true,"finisher_target":target}
		if me.action_time>=.19 and me.action_time<.51 and gap<reach+.55*me.size_factor and _tap(game,.58,.83):
			var low:=tactic%3==1
			_aim(me,target,"left_shin" if low else "head")
			return {"kick":low,"punch":not low}
		return {}
	if not ready: return {}
	if choose and gap>reach+1.1 and (target.mass>me.mass*.7 or me.mass<me.start_mass):
		var item=_nearby_prop(game,me)
		if item!=null: return {"grab":true,"prop_target":item}
	var drive:={"aim":axis,"move":true}
	if push_windup>0.:
		push_windup-=dt
		me.push_windup=clampf(1.-push_windup/.28,0.,1.)
		if push_windup<=0. and gap<=reach+.65*me.size_factor: drive.push=true
		elif lined and gap<reach+.32*me.size_factor: drive.brake=true
		return drive
	if reaction<=0. and lined and gap<3.8*me.size_factor+target.radius():
		if target.state=="slide" and tactic%3!=0:
			return {"aim":axis,"jump":true,"move":true}
		if target.state=="jump" and tactic<5:
			if tactic<=2: return {"aim":axis,"brake":true,"defend":true}
			if gap<reach: return {"aim":axis,"grab":true}
		if target.state=="run" and target.move_speed>=Fighter.CHARGE_SPEED and target.facing.dot(-axis)>.80 and tactic==0:
			return {"aim":axis,"brake":true,"defend":true}
	var exposed:bool=target.link_owner!=null and target.link_owner.rider==target and target.state in ["mount","pound","mounted","holding"]
	if exposed and gap>reach:
		var pinned:Fighter=target.link_owner.partner
		var obstruction:=pinned.planar_position()-me.planar_position()
		if obstruction.dot(axis)>0 and obstruction.dot(axis)<gap and absf(obstruction.cross(axis))<pinned.radius()+.2:
			drive.aim=axis.rotated(.56 if obstruction.cross(axis)>=0. else -.56)
	if arm_hold>=game.PUSH_HOLD_TIME and (me.move_speed>=Fighter.CHARGE_SPEED or me.state=="clothesline"):
		drive.arm_out=true
		# Run the body past the far shoulder so the extended right arm crosses the target.
		var right:=Vector2(axis.y,-axis.x)
		drive.aim=(axis*gap-right*.65*me.size_factor).normalized()
		return drive
	if lined and gap<=reach:
		if reaction<=0. and target.stun_left>0.:
			_aim(me,target,"head")
			return {"grab":true,"finisher_target":target,"brake":true}
		if choose:
			_aim(me,target,"left_shin" if tactic in [2,3] else ("head" if tactic in [0,4] else "chest"))
			if tactic==5 or (target.brace_amount>.5 and tactic<4):
				push_windup=.28
				return {"aim":axis,"brake":true}
			if tactic in [4,6] and not exposed: return {"grab":true,"aim":axis,"brake":true}
			if me.move_speed>=Fighter.SLIDE_MIN_SPEED and tactic==2: return {"slide":true,"aim":axis}
			if tactic in [2,3]: return {"kick":true,"aim":axis,"brake":true}
			return {"punch":true,"aim":axis,"brake":true}
		drive.brake=true
	elif lined and gap<4.1*me.size_factor+target.radius() and not target.grounded_target():
		if me.move_speed>=Fighter.SLIDE_MIN_SPEED and tactic==3: drive.slide=true
		elif (tactic==1 or (target.brace_amount>.5 and tactic==0)) and me.move_speed>2.:
			_aim(me,target,"head" if me.mass>target.mass else "chest")
			drive.jump=true
	elif index>1 and gap>3.1 and gap<8.:
		drive.aim=axis.rotated(.48 if index%2==0 else -.48)
	if not lined and gap<=reach:
		drive.speed_limit=2.1
	if not drive.has("jump") and not drive.has("slide"):
		drive.aim=_route(game,me,drive.aim,gap)
	return drive

func _linked(me:Fighter, target:Fighter, axis:Vector2,game) -> Dictionary:
	var link=me.link_owner
	var owner:bool=link.rider==me
	if owner and link.connection=="hold" and (link.spin_active or (tactic==5 and link.hold_clock>.38 and link.can_spin_monster())):
		var release_spin:bool=link.spin_active and absf(link.spin_rate)>=5.2
		return {"spin_monster":not release_spin,"spin_release":release_spin,"spin_move":false}
	if link.connection=="hold":
		if link.dual_clinch:
			if me.stun_left>0. or link.hold_clock<.2 or not _tap(game,.42,.66): return {}
			if link.hold_clock>1.2 and tactic==7 and _threatened(game,me,target): return {"release":true}
			var kick:bool=(me.mass<target.mass*.80 or game.rng.randf()<.28)
			return {"held_strike":"kick" if kick else "punch","escape_taps":int(not owner),"aim":-axis}
		if not owner:
			return {"escape_taps":int(me.stun_left<=0. and link.hold_clock>.22 and _tap(game,.15,.27)),"aim":-axis,"move":true}
		if link.can_swallow() or not captive_action.is_empty(): return _use_small_captive(me,target,game)
		var swing:Vector2=link.hold_axis.rotated(lane*1.40*(1. if fmod(link.hold_clock,.80)<.40 else -1.))
		return {"has_hold_aim":true,"hold_aim":swing,"release":link.hold_clock>(1.2 if link.one_hand() else 4.1),"held_strike":("kick" if tactic%3==0 else "punch") if link.hold_clock>.30 and _tap(game,.49,.73) else ""}
	if owner:
		# Tighten the grip during an actual swing; tired hands alone should
		# not lock the rider into bracing through every opening.
		var tilt:float=link.rider_lean.length()
		var precarious:bool=link.hold_clock>.35 and (tilt>.42 or (link.buck_strain>.78 and tilt>.20))
		var release:bool=link.connection=="ride" and link.buck_strain>.90 and me.mass<target.mass*.7 and link.attachment_security()<1.25
		if link.connection=="mount" and me.state=="mounted" and link.hold_clock>1. and _threatened(game,me,target):
			return {"grab":true}
		return {"act":not precarious and _tap(game,.24,.39),"release":release,"defend":precarious}
	if link.connection=="ride" and link.giant_cling and me.state in READY and me.stun_left<=0. and link.hold_clock>.48:
		# A boot can shake a rider off a leg; lift and land with the full
		# body when a small rider reaches the back or neck.
		if _tap(game,.60,.95):
			if link.ride_part=="legs": return {"aim":me.facing,"move":true,"kick":true}
			return {"aim":me.facing,"move":true,"jump":true}
	return {"aim":-axis,"move":true,"escape_taps":int(_tap(game,.16,.29))}

func _use_small_captive(me:Fighter,target:Fighter,game) -> Dictionary:
	var link=me.link_owner
	if captive_action.is_empty():
		if captive_actions.is_empty(): captive_actions.assign(["swallow","throw","slam"])
		var choices:=captive_actions.duplicate()
		if choices.size()>1: choices.erase(last_captive_action)
		captive_action=choices[game.rng.randi_range(0,choices.size()-1)]
		captive_actions.erase(captive_action)
		last_captive_action=captive_action
		throw_lane=lane
		if captive_action=="throw":
			var closest:=INF
			for other:Fighter in game.fighters:
				if other==me or other==target or other.eliminated() or other.grace>0.: continue
				var distance:=me.planar_position().distance_squared_to(other.planar_position())
				if distance<closest:
					throw_at=other
					closest=distance
	if captive_action=="swallow": return {"grab":link.hold_clock>.42}
	if captive_action=="slam": return {"ground_slam":link.hold_clock>.36}
	var aim:Vector2=-me.planar_position().normalized()
	if is_instance_valid(throw_at) and not throw_at.eliminated():
		aim=target.planar_position().direction_to(throw_at.planar_position()+throw_at.drive*.18)
	if aim.is_zero_approx(): aim=Vector2.RIGHT
	# Wind back opposite the intended throw, then pass through the release
	# bearing. Open the hand when the captive's measured velocity lines up.
	var bearing:=aim.rotated(throw_lane*(2.4 if link.hold_clock<.48 else -.15))
	var velocity:Vector2=link.captive_velocity
	var release:bool=link.hold_clock>.52 and velocity.length()>1.5*me.size_factor and velocity.normalized().dot(aim)>.82
	if link.hold_clock>1.5:
		bearing=link.hold_axis.rotated(-throw_lane*1.25)
	return {"has_hold_aim":true,"hold_aim":bearing,"release":release}

func _threatened(game,me:Fighter,target:Fighter) -> bool:
	if game.trial!=0: return false
	for other:Fighter in game.fighters:
		if other==me or other==target or other.eliminated() or other.grace>0. or other.grounded_target(): continue
		var gap:=me.planar_position()-other.planar_position()
		if gap.length()<2.5*other.size_factor+me.radius() and other.facing.dot(gap.normalized())>.7: return true
	return false

func _tap(game,low:float,high:float) -> bool:
	if next_tap>0.: return false
	next_tap=game.rng.randf_range(low,high)
	return true

func _aim(me:Fighter,target:Fighter,joint:String) -> void:
	me.aimed_enemy=target
	me.set_meta("aim_joint",joint)

func _nearby_prop(game,me:Fighter):
	var best=null
	var nearest:=INF
	var props:Array=game.arena.structures.duplicate()
	props.append(game.field.rock)
	for item in props:
		var gap:float=item.position.distance_squared_to(me.position)
		if gap>=nearest or gap>15.*me.size_factor*me.size_factor: continue
		if game.reachable_prop(me,item):
			best=item
			nearest=gap
	return best

func _route(game,me:Fighter,direction:Vector2,remaining:float) -> Vector2:
	for column in game.arena.pillars:
		if column.broken: continue
		var offset:=Vector2(column.pos.x,column.pos.z)-me.planar_position()
		var along:=offset.dot(direction)
		if along>.25 and along<minf(remaining,3.5) and absf(offset.cross(direction))<me.radius()+.75:
			return direction.rotated(.93 if offset.cross(direction)>=0. else -.93)
	return direction
