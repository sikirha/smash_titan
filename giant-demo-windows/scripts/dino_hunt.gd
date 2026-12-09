extends RefCounted

const MODE := 7
const CHALLENGE_MASS := 65.0
const TERRITORY := Rect2(6.0,-9.0,9.0,11.0)
const SUPPLY_CENTER:=Vector2(-14.,4.7)
# Drawn height per size_factor of each story body plan, in world units, measured
# standing idle (scale31 checks it against the models).
const HEIGHT_PER_SIZE := {"":3.248,"repenomamus":1.665,"compsognathus":2.084,"raptor":2.164,"dilophosaurus":2.635}
const STARTS := [
	{"species":"", "mass":6.4, "home":Vector2(-11.2,5.1), "name":"내 거인"},
	{"species":"raptor", "mass":8.0, "home":Vector2(-7.9,4.1), "name":"어린 랩터"},
	{"species":"raptor", "mass":11.0, "home":Vector2(-11.6,-2.9), "name":"줄무늬 랩터"},
	{"species":"raptor", "mass":13.0, "home":Vector2(-5.6,8.1), "name":"붉은 랩터"},
	{"species":"dilophosaurus", "mass":35.0, "home":Vector2(-2.7,-4.4), "name":"어린 볏공룡"},
	{"species":"dilophosaurus", "mass":62.0, "home":Vector2(2.7,4.7), "name":"큰 볏공룡"},
	{"species":"rex", "mass":1050.0, "home":Vector2(13.55,-4.76), "name":"티라노사우루스"}
]
# Prologue: the fallen giant is beaten small by one Repenomamus, is then
# beneath its notice, regrows on fruit, takes revenge and climbs a ladder of
# ever larger animals across the wide prologue forest.
# Optional per-entry traits (defaults keep the regular hunt unchanged):
#   style: hit_and_run | pounce | territorial
#   ignore_ratio: prey lighter than mass*ratio is not worth attacking
#   engage / leash / speed / chase_speed / cooldown / flee_below / respawn
const PROLOGUE := [
	{"species":"", "mass":1.0, "home":Vector2(-78,21), "name":"내 거인"},
	{"species":"repenomamus", "mass":3.5, "home":Vector2(-73.5,16.5), "name":"레페노마무스",
		"ignore_ratio":.12,"engage":3.,"leash":9.8,"speed":1.3,"chase_speed":4.4,"cooldown":.8,"respawn":false,"story_rat":true},
	{"species":"compsognathus", "mass":14.0, "home":Vector2(-62,4), "name":"콤프소그나투스",
		"style":"hit_and_run","ignore_ratio":.8,"engage":6.,"leash":19.6,"speed":1.7,"chase_speed":4.8,"cooldown":1.05,"flee_below":.55,"respawn":false},
	{"species":"compsognathus", "mass":16.0, "home":Vector2(-59,-1), "name":"줄무늬 콤프소그나투스",
		"style":"hit_and_run","ignore_ratio":.8,"engage":6.,"leash":19.6,"speed":1.7,"chase_speed":4.8,"cooldown":1.15,"flee_below":.55,"respawn":false},
	{"species":"compsognathus", "mass":18.0, "home":Vector2(-65,-2), "name":"콤프소그나투스 무리장",
		"style":"hit_and_run","ignore_ratio":.8,"engage":6.,"leash":19.6,"speed":1.7,"chase_speed":5.1,"cooldown":.95,"flee_below":.55,"respawn":false},
	{"species":"raptor", "mass":128.0, "home":Vector2(-56,36), "name":"사냥꾼 랩터",
		"style":"pounce","ignore_ratio":.5,"engage":10.,"leash":25.2,"speed":1.,"chase_speed":4.4,"cooldown":1.4,"respawn":false},
	{"species":"dilophosaurus", "mass":870.0, "home":Vector2(-44,-12), "name":"어린 볏공룡",
		"ignore_ratio":.45,"engage":13.,"leash":28,"speed":1.,"chase_speed":4.,"cooldown":1.5,"respawn":false},
	{"species":"dilophosaurus", "mass":5000.0, "home":Vector2(-28,26), "name":"볏공룡 우두머리",
		"style":"territorial","ignore_ratio":.5,"engage":16.,"leash":99.,"speed":1.,"chase_speed":4.5,"cooldown":1.4,"respawn":false,"story_boss":true}
]
const REX_ROUTE := [Vector2(11.76,-.45),Vector2(7.45,-2.24),Vector2(9.24,-6.55),Vector2(13.55,-4.76)]
var roster:Array=STARTS
var story:=false
var retreat_until:=[]
# The prologue can set an animal on the player regardless of distance.
var forced_until:=[]
var waypoint := []
var patrol_index := []
var last_attack := []
var alerted_until := []
var return_at := []
var hunts := 0
var boss_alert := false
var rex_returning := false

func reset() -> void:
	story_calm=false
	hunts=0
	boss_alert=false
	rex_returning=false
	waypoint.clear()
	patrol_index.clear()
	last_attack.clear()
	alerted_until.clear()
	return_at.clear()
	retreat_until.clear()
	forced_until.clear()
	roster=PROLOGUE if story else STARTS
	for entry in roster:
		retreat_until.append(0.0)
		forced_until.append(0.0)
		waypoint.append(entry.home)
		patrol_index.append(0)
		last_attack.append(-1.0)
		alerted_until.append(0.0)
		return_at.append(-1.0)

func prepare(f, index:int) -> void:
	var entry:Dictionary=roster[index]
	f.set_meta("hunt_index",index)
	if index==0: return
	f.set_meta("opponent_name",entry.name)
	f.set_meta("species",entry.species)
	f.set_meta("dinosaur",true)
	f.set_meta("minor",entry.species in ["raptor","compsognathus","repenomamus"])
	if entry.get("story_boss",false): f.set_meta("story_boss",true)
	if entry.get("story_rat",false): f.set_meta("story_rat",true)
	if entry.species=="rex":
		f.set_meta("rex",true)
		f.set_meta("test_survivor",true)
		f.set_meta("challenge_mass",CHALLENGE_MASS)
	f.upper_ratio=.64 if entry.species=="rex" else (.59 if entry.species=="dilophosaurus" else (.50 if entry.species in ["compsognathus","repenomamus"] else .53))

func defeated(f, clock:float) -> void:
	var index:int=f.get_meta("hunt_index")
	if index>0:
		hunts+=1
		if index<roster.size()-1 and roster[index].get("respawn",true):
			return_at[index]=clock+(22.0 if roster[index].species=="raptor" else 38.0)

func ready_to_respawn(index:int, clock:float, player) -> bool:
	if return_at[index]<0 or clock<return_at[index]: return false
	if player.planar_position().distance_to(roster[index].home)<6.5: return false
	return_at[index]=-1.0
	waypoint[index]=roster[index].home
	alerted_until[index]=0.0
	last_attack[index]=clock+1.0
	return true

func _patrol(index:int, f, boss:bool, now:float) -> Dictionary:
	var here:Vector2=f.planar_position()
	var target:Vector2=waypoint[index]
	var arrival:float=maxf(1.55,.84*f.size_factor) if boss else .8
	if here.distance_to(target)<arrival:
		var n:int=patrol_index[index]
		if boss:
			target=REX_ROUTE[n%REX_ROUTE.size()]
		else:
			var turn:=float(n)*2.39+float(index)*1.8
			target=roster[index].home+Vector2.from_angle(turn)*(1.5+.35*sin(now+index))
		patrol_index[index]=n+1
		waypoint[index]=target
	var direction:=here.direction_to(target)
	return {"aim":direction,"move":true,"speed_limit":1.25 if boss else .74}

func _turn_before_edge(f, orders:Dictionary) -> Dictionary:
	var here:Vector2=f.planar_position()
	var clearance:float=1.05*f.size_factor+.40*f.move_speed
	if TERRITORY.grow(-.12).has_point(here+f.facing*clearance): return orders
	if TERRITORY.grow(-.12).has_point(here+Vector2(orders.aim)*clearance): return orders
	orders.aim=here.direction_to(TERRITORY.get_center())
	orders.speed_limit=minf(orders.speed_limit,1.25)
	return orders

func entry_trait(index:int, key:String, fallback):
	return roster[index].get(key,fallback)

# Small prey is beneath notice. A hit still provokes the animal for a moment.
# The tutorial keeps the rat off the shrunken giant until the revenge lesson.
var story_calm:=false

func ignores(index:int, f, player) -> bool:
	if story_calm and f.get_meta("story_rat",false): return true
	var ratio:float=entry_trait(index,"ignore_ratio",0.)
	return ratio>0. and player.mass<f.mass*ratio and f.impact_age>=.25

func intent(index:int, game) -> Dictionary:
	var f=game.fighters[index]
	if f.eliminated(): return {}
	var player=game.fighters[0]
	var here:Vector2=f.planar_position()
	var prey:Vector2=player.planar_position()
	var distance:=here.distance_to(prey)
	var boss:bool=f.get_meta("rex",false)
	var medium:bool=roster[index].species=="dilophosaurus"
	var now:float=game.elapsed
	if f.state in ["holding","held"]:
		var grip:Dictionary=game.grapple_intent(f)
		if f.state=="held" and f.link_owner!=null and f.stun_left<=0.:
			var ratio:float=f.mass/maxf(1.,f.link_owner.rider.mass)
			var effort:=smoothstep(.45,1.15,ratio)
			var rhythm:=lerpf(3.8,7.5,effort)
			var delay:=lerpf(.65,.18,effort)+(.34 if f.link_owner.rear_grip else 0.)
			grip.escape_taps=int(f.action_time>=delay and floori(f.action_time*rhythm)>floori(f.previous_action_time*rhythm))
		return grip
	if f.grounded_target() and is_instance_valid(f.link_owner) and f.link_owner.connection=="mount" and f.link_owner.partner==f and f.stun_left<=0.:
		# Pinned on its side: thrash to throw off whatever sits on it. The
		# lighter the rider, the sooner and harder the heaves come.
		var ratio:float=f.mass/maxf(.01,f.link_owner.rider.mass)
		var effort:=smoothstep(.9,3.,ratio)
		var rhythm:=lerpf(1.6,7.,effort)
		var delay:=lerpf(1.1,.12,effort)
		return {"escape_taps":int(f.action_time>=delay and floori(f.action_time*rhythm)>floori(f.previous_action_time*rhythm))}
	var allowed:=true
	if boss:
		if rex_returning:
			boss_alert=false
			return {"aim":here.direction_to(TERRITORY.get_center()),"move":true,"speed_limit":1.85}
		allowed=player.mass>=CHALLENGE_MASS and TERRITORY.has_point(prey)
	var style:String=entry_trait(index,"style","")
	if ignores(index,f,player) and now>=alerted_until[index]:
		allowed=false
		alerted_until[index]=0.0
	var engage:float=entry_trait(index,"engage",6.8 if boss else (4.4 if medium else 2.7))
	if style=="territorial" and allowed:
		# The leader only answers prey near its ground, or a giant big enough to threaten it.
		allowed=prey.distance_to(roster[index].home)<engage*1.6 or player.mass>=f.mass*.7 or f.impact_age<.25
	var challenged:bool=style=="territorial" and player.mass>=f.mass*.7
	# Prey below notice is not seen even when it touches; a blow only makes the
	# animal snap at it briefly.
	var unnoticed:bool=float(entry_trait(index,"ignore_ratio",0.))>0. and player.mass<f.mass*float(entry_trait(index,"ignore_ratio",0.))
	if allowed and unnoticed and f.impact_age<.25:
		alerted_until[index]=maxf(alerted_until[index],now+1.1)
	elif allowed and (distance<engage or f.impact_age<.25 or challenged):
		alerted_until[index]=now+3.0
	var forced:bool=forced_until.size()>index and now<forced_until[index] and allowed
	if forced: alerted_until[index]=now+1.
	var engaged:bool=allowed and now<alerted_until[index]
	if not boss and not forced and here.distance_to(roster[index].home)>float(entry_trait(index,"leash",5.4)): engaged=false
	var flee_below:float=entry_trait(index,"flee_below",0.)
	if flee_below>0. and f.mass<f.start_mass*flee_below and allowed and distance<5.:
		# Hurt pack animals scatter instead of trading bites.
		return {"aim":-here.direction_to(prey),"move":true,"speed_limit":float(entry_trait(index,"chase_speed",2.25))*1.1}
	if boss: boss_alert=engaged
	if not engaged:
		var patrol:=_patrol(index,f,boss,now)
		patrol.speed_limit=float(entry_trait(index,"speed",patrol.speed_limit))
		return _turn_before_edge(f,patrol) if boss else patrol
	var direction:=here.direction_to(prey)
	var jaw_length:=2.35 if boss else (2.22 if medium else 1.95)
	var reach:float=jaw_length*f.size_factor+.50*player.size_factor
	var ai:={"aim":direction,"move":true,"speed_limit":float(entry_trait(index,"chase_speed",3.0 if boss else (2.9 if medium else 2.25)))}
	if story:
		# Ease off while closing in so quick small animals turn onto the prey
		# instead of circling past it.
		var settle:float=distance*1.8 if f.facing.dot(direction)>.6 else distance*.9
		ai.speed_limit=minf(ai.speed_limit,maxf(1.1,settle))
	if style=="hit_and_run" and now<retreat_until[index]:
		# Dart out after a bite, then circle back in.
		ai.aim=(-direction).rotated(.9 if index%2 else -.9)
		ai.speed_limit*=.75
		return ai
	if style=="pounce" and distance>reach*1.4 and distance<reach*3.2 and f.facing.dot(direction)>.9:
		# A short sprint closes the last bodylengths before the bite.
		ai.speed_limit*=1.55
	if player.grace>0.0:
		ai.aim=-direction
		ai.speed_limit=1.2
		return _turn_before_edge(f,ai) if boss else ai
	# At close range first bring the jaws into line with short steps.
	# Braking too early would strand an animal beside, or facing past, its prey.
	var alignment:float=f.facing.dot(direction)
	if distance<reach*1.5 and alignment<.83:
		ai.speed_limit=minf(ai.speed_limit,1.05+f.size_factor*.55)
	if distance<reach and alignment>.83:
		ai.move=false
		if now>=last_attack[index] and f.stun_left<=0.0 and f.state in ["idle","brake","run","brace"]:
			last_attack[index]=now+float(entry_trait(index,"cooldown",1.65 if boss or medium else 2.1))
			if style=="hit_and_run": retreat_until[index]=now+.55
			if player.grounded_target() and game.Duel.can_ground_strike(f,player):
				ai.stomp=true
				ai.stomp_target=player
				ai.stomp_aim=game.Duel.ground_strike_point(f,player)
			else:
				var chest:Dictionary=player.joint_sample("chest")
				var height:float=chest.center.y if not chest.is_empty() else player.position.y+1.75*player.size_factor
				# Commit to the prey's height at wind-up. It can still duck,
				# jump or move away while the jaws close.
				f.set_meta("bite_height",(height-f.position.y)/f.size_factor)
				ai.punch=true
	return _turn_before_edge(f,ai) if boss and ai.move else ai

func keep_in_territory(rex) -> void:
	if rex.eliminated(): return
	var here:Vector2=rex.planar_position()
	# Carrying or throwing the boss can take it outside the patrol area.
	# On recovery it walks home under the same steering as the patrol.
	if TERRITORY.grow(-.65).has_point(here): rex_returning=false
	if rex.link_owner!=null or rex.grounded_target() or rex.state=="launched" or rex.recoil.length()>.5:
		if not TERRITORY.has_point(here): rex_returning=true
		return
	if rex_returning: return
	var bounded:=here.clamp(TERRITORY.position,TERRITORY.end)
	if bounded.is_equal_approx(here): return
	rex.position.x=bounded.x
	rex.position.z=bounded.y
	var outward:=bounded.direction_to(here)
	rex.recoil-=outward*maxf(0.,rex.recoil.dot(outward))
	waypoint[-1]=TERRITORY.get_center()
